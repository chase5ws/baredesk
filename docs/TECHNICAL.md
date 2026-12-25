# Stilldesk Technical Reference

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="../assets/brand/logo-dark.png"><img src="../assets/brand/logo.png" width="128" alt="Stilldesk logo"></picture></p>

A clean desktop, a better Dock and notifications where you want them, on every Mac display. Menu bar app and CLI, free and open source.

![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white) ![macOS](https://img.shields.io/badge/macOS-15%2B-000000?logo=apple&logoColor=white) [![CI](https://github.com/chase5ws/stilldesk/actions/workflows/ci.yml/badge.svg)](https://github.com/chase5ws/stilldesk/actions/workflows/ci.yml) [![Release](https://img.shields.io/github/v/release/chase5ws/stilldesk)](https://github.com/chase5ws/stilldesk/releases) ![Dependencies](https://img.shields.io/badge/dependencies-0-brightgreen) ![License](https://img.shields.io/badge/license-MIT-blue)

**English** · [繁體中文](TECHNICAL.zh-TW.md) · [Website](https://chase5ws.com/os/stilldesk/) · [Download 0.1.0 (.dmg)](https://github.com/chase5ws/stilldesk/releases/download/v0.1.0/BareDesk-0.1.0.dmg) · [Changelog](../CHANGELOG.md) · [For AI agents](../AGENTS.md)

![Stilldesk](screenshot.png)

> Stilldesk was called BareDesk until 2026-12-25. Your settings carry over; the 0.1.0 download still carries the old name.

> This is the full technical reference. For usage see the [README](../README.md).

## 1. Overview

**Problem.** On a Mac with several displays, desktop icons and widgets clutter every screen, and the macOS Dock lives on one display at a time. Turning icons and widgets off means digging through `defaults` keys, and getting the original settings back later is easy to get wrong.

**Solution.** Stilldesk is one Swift executable that is both a menu bar app and a CLI. It flips the documented macOS preference keys that hide desktop icons, widgets and the Dock, saves your previous values first, and puts them back when you turn a feature off. The app bundle also ships **Stilldesk Dock**, an optional replacement Dock on every display, based on [ProperBar](https://github.com/manuelLandreau/proper-bar) (MIT).

**Result.** One click (or `stilldesk clean on`) gives every display a bare desktop; one more restores it. The CLI prints machine-readable JSON, so scripts and AI agents can check state before changing anything. Version 0.1.0 was released on 2026-12-23; version 0.2.0 (with Stilldesk Dock) is on `main` and not yet released.

## 2. Features

| Feature | What it does |
|---|---|
| **Clean Desktop** | Hides desktop icons and widgets on all displays (`com.apple.WindowManager`); restores your previous values when turned off. |
| **Hide Dock** | Moves the macOS Dock out of the way with `autohide` and a 100000-second delay, then restarts the Dock; restores the previous values when turned off. |
| **Stilldesk Dock** | Optional replacement Dock on every display. The display you are using gets the full Dock (pinned apps, Finder, Trash); the others list only the apps whose windows are on them. Magnification, click bounce, launch bounce, launcher with search and power options, window previews, quick settings, calendar, taskbar mode, background picture and tint. |
| **Window follows the click** | Clicking a Dock icon on one display slides that app's window over from another display (Accessibility permission; can be turned off). |
| **Notifications on any display** | Shows macOS notifications on the display you are using or on one you choose, instead of the main display. Off by default; in the Dock's settings (Accessibility permission). |
| **Wallpaper memory** | Remembers each display's wallpaper, or applies one image to every display, and re-applies them when Clean Desktop turns on. |
| **Menu bar app and CLI** | Run with no arguments for the menu bar app; pass a subcommand for scripting. `status --json` gives a fixed JSON shape. |
| **Launch at login** | Optional login item through `SMAppService`. |
| **English and Traditional Chinese** | The Dock's interface follows the system language (`Localization.swift`). |

### Stilldesk Dock

![Stilldesk Dock](dock/dock.png)

![Stilldesk Dock launcher](dock/launcher.png)

Turn on **Stilldesk Dock** in the menu bar. It comes back when Stilldesk opens and leaves with it, and the macOS Dock is restored on the way out.

- **One permission.** The Dock runs as a child of Stilldesk, so macOS counts them as one app. Allow **Stilldesk** in **System Settings > Privacy & Security > Accessibility** to list and move windows, and in **Screen Recording** if you want window previews. The rest works without either.
- **Coming from ProperBar?** Pins and settings are copied once on first launch.
- **Embedding.** Another app can start `Stilldesk.app/Contents/MacOS/stilldesk-dock --hosted` as its child process; the Dock then uses that app's permissions and quits when it does.
- Bluetooth power, display brightness, window lookup and screen locking use private macOS APIs. If a future macOS removes one, only that control disappears.

Stilldesk Dock is based on [ProperBar](https://github.com/manuelLandreau/proper-bar) by Manuel Landreau.

## 3. System Architecture

```mermaid
flowchart LR
    U["User"] --> MB["Menu bar app<br/>MenuBarApp.swift"]
    U --> CLI["CLI<br/>CLI.swift"]
    S["Script or AI agent"] --> CLI
    subgraph APP["Stilldesk.app/Contents/MacOS"]
        MAIN["stilldesk<br/>main.swift"]
        MB
        CLI
        DOCK["stilldesk-dock<br/>Sources/ProperBar"]
    end
    MAIN -->|"no arguments"| MB
    MAIN -->|"subcommand"| CLI
    subgraph CORE["StilldeskCore library"]
        CD["CleanDesktop"]
        ND["NativeDock"]
        WP["Wallpapers"]
        DP["DockProcess"]
        PS["PreferencesStore<br/>CFPreferences"]
    end
    MB --> CD
    MB --> ND
    MB --> DP
    CLI --> CD
    CLI --> ND
    CD --> PS
    ND --> PS
    CD --> WP
    DP -->|"spawn --hosted"| DOCK
    PS --> WM[("com.apple.WindowManager")]
    PS --> DK[("com.apple.dock")]
    CD --> ST[("io.github.chase5ws.baredesk.state")]
    ND --> ST
    DP --> ST
    ND -->|"killall Dock"| SYSDOCK["macOS Dock"]
    WP -->|"NSWorkspace setDesktopImageURL"| SCR["Displays"]
    DOCK --> PBC["ProperBarCore<br/>tiles, motion, screens, theme"]
    DOCK --> TH[("~/Library/Application Support/<br/>BareDesk/dock-theme.json")]
```

| Component | Responsibility | Tech |
|---|---|---|
| `Sources/stilldesk/main.swift` | Chooses menu bar app (no arguments) or CLI (any arguments; ignores `-psn_*`) | Swift |
| `Sources/stilldesk/MenuBarApp.swift` | Status item and menu: Clean Desktop, Hide Dock, Stilldesk Dock, wallpaper, launch at login, About, Quit | AppKit `NSStatusItem`, `NSMenu`, `SMAppService` |
| `Sources/stilldesk/CLI.swift` | Subcommands, JSON status, exit codes | Foundation `JSONEncoder` |
| `Sources/StilldeskCore/CleanDesktop.swift` | Backs up and sets three `WindowManager` keys; remembers and applies wallpapers | `PreferencesStore`, `UserDefaults` |
| `Sources/StilldeskCore/NativeDock.swift` | Backs up and sets three `com.apple.dock` keys; restarts the Dock | `CFPreferences`, `/usr/bin/killall` |
| `Sources/StilldeskCore/Wallpapers.swift` | Maps display UUIDs to wallpaper paths | `CGDisplayCreateUUIDFromDisplayID`, `NSWorkspace` |
| `Sources/StilldeskCore/DockProcess.swift` | Starts, stops and remembers the Dock child process | `Process`, `UserDefaults` |
| `Sources/StilldeskCore/Preferences.swift` | Version, domains, env overrides, `PreferencesStore` protocol | `CFPreferences` |
| `Sources/ProperBar/` | The `stilldesk-dock` executable: bars, Dock view, launcher, quick settings, previews, settings window | AppKit, SwiftUI, Accessibility, ScreenCaptureKit, CoreWLAN |
| `Sources/ProperBar/HostLink.swift` | Quits the Dock when its parent exits or on `SIGTERM`; one-time import from ProperBar | `DispatchSource` |
| `Sources/ProperBarCore/` | Pure, tested logic: tile grouping and order, Dock motion, bounces, screen in use, window following, window fitting, theme file | Swift, no AppKit UI |

## 4. Workflow

Turning Clean Desktop on and off from the CLI, and starting Stilldesk Dock from the menu.

```mermaid
sequenceDiagram
    autonumber
    actor U as User
    participant C as stilldesk CLI
    participant CD as CleanDesktop
    participant WM as com.apple.WindowManager
    participant ST as state suite
    participant M as Menu bar app
    participant DP as DockProcess
    participant D as stilldesk-dock
    U->>C: stilldesk clean on
    C->>CD: setEnabled(true)
    CD->>WM: read 3 keys
    CD->>ST: save cleanDesktop.previous
    CD->>WM: set 3 keys to true
    CD->>CD: apply remembered wallpapers
    C-->>U: exit 0
    U->>C: stilldesk clean off
    CD->>ST: read cleanDesktop.previous
    CD->>WM: restore true, false or unset
    CD->>ST: remove backup
    U->>M: click Stilldesk Dock
    M->>DP: setEnabled(true)
    DP->>D: run with --hosted
    DP->>ST: dockEnabled = true
    U->>M: Quit
    M->>DP: stop, wait up to 5 s
    D->>D: restore macOS Dock, exit
```

1. Turning a feature on when it is already on does not overwrite the saved backup, so a second `clean on` cannot lose your original values.
2. On restore, a key that was unset before is deleted again rather than set to `false`.
3. If the Dock child process quits by itself with status 0 (Quit from its own menu), `dockEnabled` is set to `false`; a crash leaves it on, so the Dock returns next launch.
4. `stilldesk-dock --hosted` watches its parent process and quits when it exits, so the macOS Dock is never left hidden.

## 5. Data Model & Interfaces

### CLI

```bash
stilldesk status
stilldesk status --json
stilldesk clean on
stilldesk clean off
stilldesk dock hide
stilldesk dock show
stilldesk wallpaper remember
stilldesk wallpaper set /path/to/wallpaper.png
stilldesk --help
stilldesk --version
```

The same executable is at `Stilldesk.app/Contents/MacOS/stilldesk`. `help` and `-h` also print usage; `-v` prints the version.

| Exit code | Meaning |
|---|---|
| `0` | Success |
| `1` | Operational error (for example, missing wallpaper file or Dock restart failure); message on stderr |
| `2` | Usage error (invalid command or arguments); message on stderr |

`stilldesk status --json` prints exactly these keys, sorted:

```json
{"clean":false,"dockHidden":false,"version":"0.2.0","wallpapers":0}
```

**For AI agents:** run `stilldesk status --json` before changing a user's desktop or Dock settings. See [AGENTS.md](../AGENTS.md) and [llms.txt](../llms.txt) for build, test and isolation details.

### macOS preferences written

| Feature | Domain | Key | Value when on |
|---|---|---|---|
| Clean Desktop | `com.apple.WindowManager` | `StandardHideDesktopIcons` | `true` |
| | | `StandardHideWidgets` | `true` |
| | | `StageManagerHideWidgets` | `true` |
| Hide Dock | `com.apple.dock` | `autohide` | `true` |
| | | `autohide-delay` | `100000.0` |
| | | `autohide-time-modifier` | `0.0` |

`status` reports the Dock as hidden when `autohide` is true and `autohide-delay` is at least 1000. Wallpapers are applied with `NSWorkspace.setDesktopImageURL`, keyed by display UUID.

### Stilldesk state suite

Shared by the menu bar app and the CLI: UserDefaults suite `io.github.chase5ws.baredesk.state`.

| Key | Contents |
|---|---|
| `cleanDesktop.previous` | Previous value of each WindowManager key: `"true"`, `"false"` or `"unset"` |
| `cleanDesktop.wallpapers` | Display UUID → wallpaper file path |
| `nativeDock.previous` | Previous raw values of the three Dock keys |
| `dockEnabled` | Whether Stilldesk Dock should start with the app |

### Environment variables

| Variable | Required | Purpose |
|---|---|---|
| `STILLDESK_WM_DOMAIN` | No | Use another domain instead of `com.apple.WindowManager` (tests) |
| `STILLDESK_DOCK_DOMAIN` | No | Use another domain instead of `com.apple.dock`; when set, Stilldesk never runs `killall Dock` |
| `STILLDESK_STATE_SUITE` | No | Use another state suite instead of `io.github.chase5ws.baredesk.state` |
| `STILLDESK_SIGN_IDENTITY` | No | Code signing identity for `scripts/build-app.sh` (default: ad-hoc `-`) |
| `STILLDESK_KEYCHAIN` | No | Keychain that holds that identity |

### Stilldesk Dock theme file

`~/Library/Application Support/BareDesk/dock-theme.json` holds the Dock's look. Settings writes it, and any other app may too. It is read again when the file changes or when the distributed notification `com.chase5ws.baredesk.theme` is posted; a missing or invalid file means the default look.

```json
{"version":1,"background":{"path":null,"fit":"fill","opacity":1,"blur":0},"tint":null,"tintOpacity":0.3,"clickBounce":true,"magnify":0.5}
```

`version` must be `1`. `path` is an absolute path to a regular image file (64 MB at most, no symlinks) or `null`; `fit` is `fill` or `tile`; `blur` goes from 0 to 40; `tint` is `#RRGGBB` or `null`; the other numbers go from 0 to 1 and are clamped. The JSON file itself is limited to 64 KB.

### Stilldesk Dock settings

Settings (in the Dock's own menu) has sections for Permissions, Taskbar (mode: Taskbar, Full-width Dock, System Dock look; position; height 28–80; auto-hide), Icon (style, size, padding, spacing, indicator, corner radius, hover), Launcher, Windows (grouping, what a click on a grouped app does, app order, keep zoomed windows clear, bring window to this display, previews, badges), Display (every display with its own apps, every display the same, or one display; full Dock on the display in use; where notifications appear), Items (favorites, system icons, date and time, Show Desktop corner), Appearance, System (hide the macOS Dock, open Stilldesk at login) and Dock background and motion (picture, opacity, blur, tint, bounce on click, magnification).

## 6. Tech Stack

| Layer | Technology | Why |
|---|---|---|
| Language | Swift 6 tools, Swift 5 language mode | Native macOS app with no runtime |
| Build | Swift Package Manager (`Package.swift`) | Builds with the Xcode Command Line Tools alone |
| UI | AppKit (`NSStatusItem`, `NSMenu`); SwiftUI in the Dock | Menu bar app with no window or Dock icon (`LSUIElement`) |
| System settings | `CFPreferences`, `NSWorkspace`, `SMAppService` | Same keys `defaults` uses; reversible |
| Dock | Accessibility API, ScreenCaptureKit, CoreWLAN, CoreImage | Window list and moves, previews, Wi-Fi, picture blur |
| Tests | swift-testing (`import Testing`), Bash + Python 3 for the CLI | Unit tests with isolated preference domains |
| CI | GitHub Actions `macos-latest` | Build, test and package on every push to `main` and every PR |
| Packaging | `codesign`, `ditto`, `hdiutil` | Universal `.app`, `.zip` and `.dmg` |
| Dependencies | None | `AGENTS.md` forbids external SwiftPM packages |

## 7. Directory Layout

```text
.
├── Package.swift                 # StilldeskCore, stilldesk, stilldesk-dock, ProperBarCore, 3 test targets
├── Sources/
│   ├── StilldeskCore/             # CleanDesktop, NativeDock, Wallpapers, DockProcess, Preferences
│   ├── stilldesk/                 # main.swift, MenuBarApp.swift, CLI.swift
│   ├── ProperBar/                # Stilldesk Dock app (built as stilldesk-dock), Localization.swift, HostLink.swift
│   └── ProperBarCore/            # Tiles, DockMotion, Bounces, Screens, Following, Fitting, DockTheme, NotificationMover
├── Tests/
│   ├── StilldeskCoreTests/        # CleanDesktop, NativeDock, DockProcess
│   ├── ProperBarCoreTests/       # Tiles, DockMotion, Bounces, Screens, Following, Fitting, DockTheme
│   └── ProperBarFunctionalTests/ # drives the real Dock in --demo mode (opt-in)
├── scripts/
│   ├── env.sh                    # picks an SDK that builds SwiftUI @State with the Command Line Tools
│   ├── test.sh                   # swift test with the swift-testing plugin path
│   ├── test-cli.sh               # CLI integration tests on temporary domains
│   ├── functional-test.sh        # functional Dock tests (moves the mouse)
│   ├── build-app.sh              # build/Stilldesk.app and build/Stilldesk-0.2.0.zip
│   └── make-dmg.sh               # build/Stilldesk-<version>.dmg
├── Resources/AppIcon.icns        # app icon
├── assets/brand/                 # README logo (light and dark)
├── docs/                         # screenshot.png, promo.png, dock/ screenshots
├── .github/workflows/ci.yml      # CI
├── AGENTS.md, llms.txt           # instructions for AI agents
├── CHANGELOG.md, CONTRIBUTING.md
├── LICENSE                       # MIT, Stilldesk
└── LICENSES/ProperBar.txt        # MIT, ProperBar
```

## 8. Setup & Run

Requires macOS 15 (Sequoia) or later. Version 0.1.0 below is the last one for macOS 14 and does not include Stilldesk Dock.

### Download the prebuilt app

1. Download [BareDesk-0.1.0.dmg](https://github.com/chase5ws/stilldesk/releases/download/v0.1.0/BareDesk-0.1.0.dmg).
2. Open it and drag **BareDesk** onto **Applications**.
3. Open BareDesk from Applications. It lives in the menu bar, so no window or Dock icon appears. Because the app is ad-hoc signed and not notarized by Apple, macOS may block the first launch; allow it in **System Settings > Privacy & Security** and click **Open Anyway**.

### Build from source

Requires Swift 6 (Xcode Command Line Tools: `xcode-select --install`).

```bash
git clone https://github.com/chase5ws/stilldesk.git
cd stilldesk
bash scripts/build-app.sh      # build/Stilldesk.app and build/Stilldesk-0.2.0.zip
bash scripts/make-dmg.sh       # build/Stilldesk-0.2.0.dmg
bash scripts/build-dock-app.sh # only the Dock, as ~/Applications/Stilldesk Dock.app
```

`build-app.sh` tries a universal (arm64 + x86_64) release build and falls back to the native architecture. It signs ad-hoc unless `STILLDESK_SIGN_IDENTITY` is set; an ad-hoc signature changes on every build and macOS drops the app's permissions with it.

To run the CLI straight from the SwiftPM build:

```bash
swift build -c release
.build/release/stilldesk --help
```

### How to restore

Use the menu bar toggles or run:

```bash
stilldesk clean off
stilldesk dock show
```

If you uninstalled Stilldesk before turning features off, restore the macOS defaults manually:

```bash
defaults delete com.apple.WindowManager StandardHideDesktopIcons
defaults delete com.apple.WindowManager StandardHideWidgets
defaults delete com.apple.WindowManager StageManagerHideWidgets
defaults delete com.apple.dock autohide
defaults delete com.apple.dock autohide-delay
defaults delete com.apple.dock autohide-time-modifier
killall Dock
```

### FAQ

**Does Clean Desktop delete my files?** No. It only toggles macOS display preferences; your files in `~/Desktop` are untouched.

**Why does Hide Dock use autohide with a long delay?** macOS has no supported way to disable the Dock process. `autohide` with a 100000-second delay keeps it from appearing in normal use and is cleanly reversible.

**Why do desktop icons briefly appear when I click the wallpaper?** On macOS Sonoma and later, "Click wallpaper to reveal desktop" can show desktop items when you click an empty area.

**Why does macOS warn me on the first launch?** Stilldesk is not notarized with an Apple Developer ID. Open **System Settings > Privacy & Security** and click **Open Anyway**.

## 9. Testing

```bash
swift build
./scripts/test.sh --skip ProperBarFunctionalTests   # unit tests
bash scripts/test-cli.sh                            # CLI integration tests
bash scripts/functional-test.sh                     # optional: drives the real Dock
```

Use `scripts/test.sh` rather than plain `swift test`: with only the Command Line Tools installed, `scripts/env.sh` selects an SDK whose SwiftUI `@State` macro can be expanded and adds the swift-testing plugin path.

| Suite | Tests | Covers |
|---|---|---|
| `StilldeskCoreTests` | 21 | Clean Desktop backup and restore (true, false, unset), idempotent on/off, wallpaper remember and apply, Native Dock hide/show and restart failure, Dock child process on/off, quit vs crash, missing binary |
| `ProperBarCoreTests` | 71 | Tile grouping and order, Dock magnification and motion, bounces, screen in use, window following, window fitting, theme file parsing and safe file reads, notification placement |
| `ProperBarFunctionalTests` | 4 | Launcher, Settings in front, tile margin, Show Desktop corner (needs Accessibility; skipped unless run by `functional-test.sh`) |
| `scripts/test-cli.sh` | — | `--version`, `--help`, `status`, JSON shape, `clean`/`dock` round trips, wallpaper errors, nine usage errors with exit code 2 |

Last local run on 2026-12-25: 92 unit tests passed (21 + 71) and `CLI tests passed.` The functional tests were not run.

Tests never touch real settings: they use temporary domains through `STILLDESK_WM_DOMAIN`, `STILLDESK_DOCK_DOMAIN` and `STILLDESK_STATE_SUITE`, and never run `killall Dock`. `functional-test.sh` moves the mouse and briefly covers the screen.

## 10. Deployment & CI/CD

```mermaid
flowchart LR
    DEV["git push to main<br/>or pull request"] --> CI["GitHub Actions ci.yml<br/>macos-latest"]
    CI --> B["swift build"]
    B --> T["scripts/test.sh<br/>skip functional"]
    T --> CT["scripts/test-cli.sh"]
    CT --> P["build-app.sh + make-dmg.sh"]
    REL["Manual GitHub release"] --> DMG["BareDesk-0.1.0.dmg"]
    DMG --> USER["Drag to Applications"]
```

| Workflow | Trigger | Steps |
|---|---|---|
| `.github/workflows/ci.yml` | Push to `main`, any pull request | Build, unit tests (skip functional), CLI tests, package app and DMG; `contents: read` permission |

Releases are published by hand on GitHub. The only release so far is [v0.1.0](https://github.com/chase5ws/stilldesk/releases/tag/v0.1.0) (2026-12-23) with `BareDesk-0.1.0.dmg`. CI builds the DMG but does not upload it.

## 11. Security & Limitations

- **Only standard preference keys.** Stilldesk writes the six keys listed in section 5 plus its own state suite. It does not delete or move files.
- **Reversible.** Previous values are backed up before the first change and restored on off; a key that was unset is unset again.
- **No network.** Neither the app nor the CLI makes network requests.
- **Permissions.** Clean Desktop, Hide Dock and wallpapers need none. Stilldesk Dock needs Accessibility to list and move windows and Screen Recording for previews; it asks the system for Apple Events and Bluetooth use (Info.plist strings) for restart/shut down/log out, Dark Mode and Bluetooth.
- **Private APIs in the Dock.** Bluetooth power, display brightness, window id lookup, screen locking, launch bounce and app hiding use private macOS symbols, loaded defensively; if one disappears, only that control stops working.
- **Not notarized.** The release is ad-hoc signed; macOS asks for approval on first launch.
- **Restarting the Dock.** `dock hide` and `dock show` run `killall Dock` so macOS reloads the Dock settings.
- **No reserved screen space.** macOS has no API to reserve space for a third-party Dock; Stilldesk Dock shrinks windows snapped to the screen edge under it (Keep zoomed windows clear), but a window dragged there by hand is left alone.
- **macOS 15+.** The current `main` needs macOS 15; 0.1.0 is the last build for macOS 14.

Stilldesk is an independent open-source project, not affiliated with Apple or ProperBar.

## 12. Development Method & History

### Method

- **Agent-friendly by design.** `AGENTS.md` and `llms.txt` describe build, test, CLI and safety rules; the CLI has a fixed JSON status and fixed exit codes so agents can check state before changing it.
- **Isolated tests first.** Every preference write goes through the `PreferencesStore` protocol, so tests run against in-memory or temporary domains instead of the real system.
- **Upstream reuse.** Stilldesk Dock is the ProperBar code base (MIT), renamed and extended; its license stays unmodified in `LICENSES/ProperBar.txt`.
- **Small, verified commits.** 8 commits on `main`, all by Chase Tseng, between 2026-12-23 and 2026-12-24.

### Timeline

```mermaid
timeline
    title Stilldesk development
    2026-12-23 : BareDesk 0.1.0 - StilldeskCore, menu bar app, CLI, tests, CI
               : DMG installer and project website
               : Release v0.1.0
    2026-12-24 : Link to the Stilldesk website
               : Stilldesk Dock - one app, one set of permissions
               : Promo image
```

### Key decisions

| Date | Decision | Why | Impact |
|---|---|---|---|
| 2026-12-23 | One executable for menu bar app and CLI (`c1d4538`) | Menu and scripts share one code path and one state suite | `stilldesk` with no arguments opens the menu |
| 2026-12-23 | Hide Dock with `autohide` + 100000 s delay | macOS has no supported way to turn the Dock off (FAQ) | Fully reversible with `dock show` |
| 2026-12-23 | Environment overrides for every domain | Tests must never change real settings (`AGENTS.md`) | CI and local tests run safely |
| 2026-12-24 | Ship Stilldesk Dock as a child process (`94fa826`) | macOS counts a child's permissions as the parent's | One Accessibility grant for the whole app |
| 2026-12-24 | Require macOS 15 and Swift 6 (`CHANGELOG.md`) | The Dock code targets macOS 15 | 0.1.0 stays the last macOS 14 build |

## 13. Glossary

| Term | Meaning |
|---|---|
| Clean Desktop | Stilldesk mode that hides desktop icons and widgets |
| `com.apple.WindowManager` | macOS preference domain for desktop icons, widgets and Stage Manager |
| `com.apple.dock` | macOS preference domain for the Dock |
| State suite | `io.github.chase5ws.baredesk.state`, Stilldesk's backup store |
| `CFPreferences` | Core Foundation API behind the `defaults` command |
| `SMAppService` | macOS API for login items |
| Stilldesk Dock | The optional replacement Dock, executable `stilldesk-dock` |
| ProperBar | The open-source macOS taskbar Stilldesk Dock is based on |
| `--hosted` | Flag that makes the Dock quit when the app that started it quits |
| Display in use | The display the pointer has settled on; it gets the full Dock |
| Dark display | A display that is asleep or listed in `darkScreens`; its apps move to the display in use |
| Accessibility permission | macOS permission to read and move other apps' windows |
| Ad-hoc signing | Code signature without a developer certificate (`codesign --sign -`) |
| Notarization | Apple's malware scan for apps distributed outside the App Store; Stilldesk is not notarized |
| swift-testing | Swift's `import Testing` test framework |

## 14. Versioning, Author & License

Versions are numbered `X.Y.Z` and listed in the [changelog](../CHANGELOG.md). Released: `0.1.0` (2026-12-23, macOS 14+). On `main`: `0.2.0`, unreleased (adds Stilldesk Dock, needs macOS 15). The version lives in `StilldeskInfo.version`, `scripts/build-app.sh` and `scripts/test-cli.sh`.

- Author: Chase Tseng · https://chase5ws.com · GitHub [@chase5ws](https://github.com/chase5ws)
- Website: https://chase5ws.com/os/stilldesk/
- Questions and bug reports: support@chase5ws.com, or open an issue or PR ([CONTRIBUTING.md](../CONTRIBUTING.md))
- License: [MIT](../LICENSE). Stilldesk Dock includes code from ProperBar by Manuel Landreau, also MIT: [LICENSES/ProperBar.txt](../LICENSES/ProperBar.txt).
