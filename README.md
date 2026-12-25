# Stilldesk · ver 13

<p align="center"><picture><source media="(prefers-color-scheme: dark)" srcset="assets/brand/logo-dark.png"><img src="assets/brand/logo.png" width="128" alt="Stilldesk logo"></picture></p>

A clean desktop, a better Dock and notifications where you want them, on every Mac display. Menu bar app and CLI, free and open source.

![Swift](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white) ![macOS](https://img.shields.io/badge/macOS-15%2B-000000?logo=apple&logoColor=white) [![CI](https://github.com/chase5ws/stilldesk/actions/workflows/ci.yml/badge.svg)](https://github.com/chase5ws/stilldesk/actions/workflows/ci.yml) [![Release](https://img.shields.io/github/v/release/chase5ws/stilldesk)](https://github.com/chase5ws/stilldesk/releases) ![Dependencies](https://img.shields.io/badge/dependencies-0-brightgreen) ![License](https://img.shields.io/badge/license-MIT-blue)

**English** · [繁體中文](README.zh-TW.md) · [Website](https://chase5ws.com/os/stilldesk/) · [Download 0.1.0 (.dmg)](https://github.com/chase5ws/stilldesk/releases/download/v0.1.0/BareDesk-0.1.0.dmg) · [Technical reference](docs/TECHNICAL.md) · [Changelog](CHANGELOG.md) · [For AI agents](AGENTS.md) · Author: https://chase5ws.com

> Stilldesk was called BareDesk until 2026-12-25. Your settings carry over; the 0.1.0 download still carries the old name.

## 1. What it is

On a Mac with several displays, desktop icons and widgets clutter every screen, and the macOS Dock lives on one display at a time. Turning icons and widgets off means digging through `defaults` keys, and getting the original settings back later is easy to get wrong.

Stilldesk is one Swift executable that is both a menu bar app and a CLI. It flips the documented macOS preference keys that hide desktop icons, widgets and the Dock, saves your previous values first, and puts them back when you turn a feature off. The app also ships **Stilldesk Dock**, an optional replacement Dock on every display, based on [ProperBar](https://github.com/manuelLandreau/proper-bar) (MIT).

Version 0.1.0 was released on 2026-12-23; version 0.2.0 (with Stilldesk Dock) is on `main` and not yet released.

![Stilldesk](docs/screenshot.png)

![Stilldesk Dock](docs/dock/dock.png)

## 2. Features

| Feature | How |
|---|---|
| Clean Desktop | Menu bar toggle or `stilldesk clean on`: hides desktop icons and widgets on all displays; `clean off` restores your previous values |
| Hide Dock | Menu bar toggle or `stilldesk dock hide`: moves the macOS Dock out of the way; `dock show` brings it back |
| Stilldesk Dock | Turn it on in the menu bar: the display you are using gets the full Dock, the others list the apps whose windows are on them |
| Window follows the click | Click a Dock icon on one display and that app's window slides over from another display (Accessibility permission; can be turned off) |
| Notifications on any display | In the Dock's settings: show macOS notifications on the display you are using or on one you choose (off by default) |
| Wallpaper memory | `stilldesk wallpaper remember` keeps each display's wallpaper; `wallpaper set <path>` applies one image to every display |
| Scripting | `stilldesk status --json` prints a fixed JSON shape, so scripts and AI agents can check state first |
| Launch at login | Optional login item in the menu |
| Language | The Dock's interface follows the system language (English and Traditional Chinese) |

## 3. Quick Start

Requires macOS 15 (Sequoia) or later to build `main`. The 0.1.0 download below is the last one for macOS 14 and does not include Stilldesk Dock.

**Download the prebuilt app**

1. Download [BareDesk-0.1.0.dmg](https://github.com/chase5ws/stilldesk/releases/download/v0.1.0/BareDesk-0.1.0.dmg).
2. Open it and drag **BareDesk** onto **Applications**.
3. Open BareDesk from Applications. It lives in the menu bar, so no window or Dock icon appears.

**Build from source** (Swift 6, Xcode Command Line Tools: `xcode-select --install`)

```bash
git clone https://github.com/chase5ws/stilldesk.git
cd stilldesk
bash scripts/build-app.sh      # build/Stilldesk.app and build/Stilldesk-0.2.0.zip
bash scripts/make-dmg.sh       # build/Stilldesk-0.2.0.dmg
```

**Use the CLI**

```bash
stilldesk status --json
stilldesk clean on
stilldesk clean off
stilldesk dock hide
stilldesk dock show
```

| Problem | Fix |
|---|---|
| macOS blocks the first launch | The app is ad-hoc signed and not notarized: open **System Settings > Privacy & Security** and click **Open Anyway** |
| Stilldesk Dock cannot list or move windows | Allow **Stilldesk** in **System Settings > Privacy & Security > Accessibility** (and **Screen Recording** for window previews) |
| Desktop icons appear when you click the wallpaper | On macOS Sonoma and later, "Click wallpaper to reveal desktop" can show desktop items |
| Uninstalled before turning features off | Run the `defaults delete` commands under "How to restore" in the [technical reference](docs/TECHNICAL.md) |

Development:

```bash
swift build
./scripts/test.sh --skip ProperBarFunctionalTests   # unit tests
bash scripts/test-cli.sh                            # CLI integration tests
```

Use `scripts/test.sh` rather than plain `swift test`. Optional environment variables (none required):

| Variable | Purpose |
|---|---|
| `STILLDESK_WM_DOMAIN`, `STILLDESK_DOCK_DOMAIN`, `STILLDESK_STATE_SUITE` | Point at other preference domains so tests never touch real settings |
| `STILLDESK_SIGN_IDENTITY`, `STILLDESK_KEYCHAIN` | Code signing identity for `scripts/build-app.sh`, and the keychain that holds it |

## 4. Architecture

```mermaid
flowchart LR
    U["User, script or AI agent"] --> MB["Menu bar app"]
    U --> CLI["CLI"]
    MB --> CORE["StilldeskCore<br/>back up, set, restore"]
    CLI --> CORE
    CORE --> PREF[("macOS preferences<br/>WindowManager, Dock")]
    CORE --> ST[("State suite<br/>previous values")]
    CORE -->|"starts as a child process"| DOCK["Stilldesk Dock"]
```

| Component | Responsibility |
|---|---|
| `Sources/stilldesk/` | One executable: menu bar app with no arguments, CLI with a subcommand |
| `Sources/StilldeskCore/` | Backs up and sets the preference keys, remembers wallpapers, starts and stops the Dock process |
| State suite `io.github.chase5ws.baredesk.state` | Previous values, wallpaper paths and whether the Dock should start; shared by the app and the CLI |
| `Sources/ProperBar/`, `Sources/ProperBarCore/` | Stilldesk Dock (`stilldesk-dock`) and its tested logic |

No server and no network requests. The full component diagram, the sequence diagram, the preference keys and the CI flow are in the [technical reference](docs/TECHNICAL.md).

## 5. Security & Limitations

- **Reversible, standard keys only.** Stilldesk writes six macOS preference keys plus its own state suite; previous values are backed up first and restored on off. It does not delete or move files, and makes no network requests.
- **Permissions.** Clean Desktop, Hide Dock and wallpapers need none. Stilldesk Dock needs Accessibility to list and move windows and Screen Recording for previews.
- **Private APIs in the Dock.** Bluetooth power, display brightness, window lookup and screen locking use private macOS APIs; if a future macOS removes one, only that control stops working.
- **Not notarized.** The release is ad-hoc signed, so macOS asks for approval on first launch. `dock hide` and `dock show` run `killall Dock` so macOS reloads the Dock settings.
- **No reserved screen space.** macOS has no API to reserve space for a third-party Dock; a window dragged under it by hand is left alone.

Stilldesk is an independent open-source project, not affiliated with Apple or ProperBar. Stilldesk Dock is based on [ProperBar](https://github.com/manuelLandreau/proper-bar) by Manuel Landreau (MIT, [LICENSES/ProperBar.txt](LICENSES/ProperBar.txt)). Full list in [section 11 of the technical reference](docs/TECHNICAL.md).

## 6. Decision Tree

Every decision adds a node here: solid lines are what was chosen, dashed lines what was dropped.

```mermaid
flowchart TD
    G(["Goal: a clean desktop on every display, easy to undo"]) --> D1{{"2026-12-23 App or CLI?"}}
    D1 -->|"chosen"| A1["One executable for both, one state suite"]
    A1 --> D2{{"2026-12-23 How to hide the Dock?"}}
    D2 -->|"chosen"| A2["autohide with a 100000 s delay"]
    D2 -.->|"dropped"| X2["Turning the Dock off: no supported way"]
    A2 --> D3{{"2026-12-23 How do tests stay safe?"}}
    D3 -->|"chosen"| A3["Environment overrides for every domain"]
    A3 --> D4{{"2026-12-24 How to ship the Dock?"}}
    D4 -->|"chosen"| A4["Child process of the app, based on ProperBar"]
    A4 --> D5{{"2026-12-24 Which macOS?"}}
    D5 -->|"chosen"| A5["macOS 15 and Swift 6"]
    D5 -.->|"dropped"| X5["macOS 14: 0.1.0 is the last build"]
    A5 --> D6{{"2026-12-25 One project or two?"}}
    D6 -->|"chosen"| A6["Rename to Stilldesk, merge notify-mover"]
    D6 -.->|"retired"| X6["Separate notify-mover repository"]
```

| Date | Decision | Why |
|---|---|---|
| 2026-12-23 | One executable for menu bar app and CLI (`c1d4538`) | Menu and scripts share one code path and one state suite |
| 2026-12-23 | Hide the Dock with `autohide` and a 100000-second delay | macOS has no supported way to turn the Dock off; this is fully reversible |
| 2026-12-23 | Environment overrides for every preference domain | Tests must never change real settings (`AGENTS.md`) |
| 2026-12-24 | Ship Stilldesk Dock as a child process (`94fa826`) | macOS counts a child's permissions as the parent's, so one Accessibility grant covers the app |
| 2026-12-24 | Require macOS 15 and Swift 6 (`CHANGELOG.md`) | The Dock code targets macOS 15 |
| 2026-12-25 | Rename BareDesk to Stilldesk and merge notify-mover (`f2f445a`, `d62713c`) | Only the change is recorded |

## 7. Author & License

<p align="center"><a href="https://chase5ws.com"><img src="https://chase5ws.com/assets/brand/author-card.png" width="640" alt="Chase Tseng, Product-minded Software Engineer. Website chase5ws.com, email support@chase5ws.com, LinkedIn linkedin.com/in/chase5ws, GitHub github.com/chase5ws"></a></p>

<p align="center"><sub>License: MIT (<a href="LICENSE">LICENSE</a>). Stilldesk Dock includes code from ProperBar by Manuel Landreau, also MIT (<a href="LICENSES/ProperBar.txt">LICENSES/ProperBar.txt</a>) · ver N in the title counts human commits</sub></p>
