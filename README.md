# BareDesk

[Website](https://chase5ws.com/os/baredesk/) | [Traditional Chinese (zh-TW)](README.zh-TW.md)

A clean desktop and a better Dock for every display, from the macOS menu bar or CLI.

![BareDesk](docs/screenshot.png)

## Features

| Feature | Description |
| --- | --- |
| Clean Desktop | Hides desktop icons and widgets across all displays, and restores your previous settings when turned off. |
| Hide Dock | Moves the native macOS Dock out of the way using autohide with a long delay, and restores your previous Dock settings when turned off. |
| BareDesk Dock | An optional replacement Dock on every display. The display you are using gets the full Dock; the others list only the apps open on them. Magnification, launcher, window previews, quick settings and a taskbar mode included. |
| Wallpaper Memory | Remembers per-display wallpapers or applies a chosen image to all displays, re-applying them when Clean Desktop is enabled. |
| Menu Bar & CLI | Launch with no arguments for the menu bar app, or pass subcommands for scripting and automation. |
| Launch at Login | Optional login item support via `SMAppService`. |

## Installation

Requires macOS 15 (Sequoia) or later. Version 0.1.0 below is the last one for macOS 14 and does not include BareDesk Dock.

### Download Prebuilt App

1. Download [BareDesk-0.1.0.dmg](https://github.com/chase5ws/baredesk/releases/download/v0.1.0/BareDesk-0.1.0.dmg).
2. Open it and drag **BareDesk** onto **Applications**.
3. Open BareDesk from Applications. It lives in the menu bar, so no window or Dock icon appears. Because the app is ad-hoc signed and not notarized by Apple, macOS may block the first launch; allow it in **System Settings > Privacy & Security**.

### Build from Source

Requires Swift 6 (Xcode Command Line Tools).

```bash
git clone https://github.com/chase5ws/baredesk.git
cd baredesk
bash scripts/build-app.sh
```

This produces `build/BareDesk.app` and `build/BareDesk-0.2.0.zip`. Run `bash scripts/make-dmg.sh` afterwards to create the `.dmg` installer.

To run the CLI directly from the SwiftPM build:

```bash
swift build -c release
.build/release/baredesk --help
```

## BareDesk Dock

![BareDesk Dock](docs/dock/dock.png)

Turn on **BareDesk Dock** in the menu bar. It comes back when BareDesk opens and leaves with it, and the macOS Dock is restored on the way out.

- **One permission.** The Dock runs as a child of BareDesk, so macOS counts them as one app. Allow **BareDesk** in **System Settings > Privacy & Security > Accessibility** to list and move windows, and in **Screen Recording** if you want window previews. The rest works without either.
- **Coming from ProperBar?** Pins and settings are copied once on first launch.
- **Embedding.** Another app can start `BareDesk.app/Contents/MacOS/baredesk-dock --hosted` as its child process; the Dock then uses that app's permissions and quits when it does.
- Bluetooth power, display brightness, window lookup and screen locking use private macOS APIs. If a future macOS removes one, only that control disappears.

BareDesk Dock is based on [ProperBar](https://github.com/manuelLandreau/proper-bar) by Manuel Landreau.

## CLI

The same `baredesk` executable acts as the CLI when given arguments (also available inside the app bundle at `BareDesk.app/Contents/MacOS/baredesk`):

```bash
baredesk status
baredesk status --json
baredesk clean on
baredesk clean off
baredesk dock hide
baredesk dock show
baredesk wallpaper remember
baredesk wallpaper set /path/to/wallpaper.png
baredesk --help
baredesk --version
```

Exit codes:
- `0`: success
- `1`: operational error (for example, missing wallpaper file or Dock restart failure)
- `2`: usage error (invalid command or arguments; printed to stderr)

## How to Restore

Use the menu bar toggles or run:

```bash
baredesk clean off
baredesk dock show
```

If you uninstalled BareDesk before turning features off, restore the macOS defaults manually:

```bash
defaults delete com.apple.WindowManager StandardHideDesktopIcons
defaults delete com.apple.WindowManager StandardHideWidgets
defaults delete com.apple.WindowManager StageManagerHideWidgets
defaults delete com.apple.dock autohide
defaults delete com.apple.dock autohide-delay
defaults delete com.apple.dock autohide-time-modifier
killall Dock
```

## How It Works

BareDesk reads and writes standard macOS preference domains and backs up your prior values in the shared UserDefaults suite `io.github.chase5ws.baredesk.state` so the menu bar app and CLI stay in sync. Re-enabling an already-active toggle does not overwrite the saved backup.

- **Clean Desktop (`com.apple.WindowManager`)**
  - `StandardHideDesktopIcons` = `true`
  - `StandardHideWidgets` = `true`
  - `StageManagerHideWidgets` = `true`
- **Hide Dock (`com.apple.dock`)**
  - `autohide` = `true`
  - `autohide-delay` = `100000.0`
  - `autohide-time-modifier` = `0.0`
  - Restarts the Dock via `killall Dock` to apply changes.
- **Wallpapers**
  - Maps each display UUID (`CGDisplayCreateUUIDFromDisplayID`) to its wallpaper path in `io.github.chase5ws.baredesk.state` and applies images via `NSWorkspace.setDesktopImageURL`.

## FAQ

**Does Clean Desktop delete my files?**
No. It only toggles macOS display preferences to hide desktop icons and widgets. Your files in `~/Desktop` are untouched.

**Why does Hide Dock use autohide with a long delay?**
macOS does not provide a supported option to completely disable the Dock process. Setting `autohide` to `true` with a `100000`-second delay keeps the Dock from appearing during normal use while remaining cleanly reversible.

**Why do desktop icons briefly appear when I click the wallpaper?**
On macOS Sonoma and later, the "Click wallpaper to reveal desktop" feature can temporarily show desktop items when you click an empty area of the wallpaper.

**Why does macOS warn me on the first launch?**
BareDesk is not notarized with an Apple Developer ID. On first launch, open **System Settings > Privacy & Security** and click **Open Anyway**.

## For AI Agents

BareDesk exposes a deterministic CLI and machine-readable JSON status:

```bash
baredesk status --json
```

Output format:

```json
{"clean":false,"dockHidden":false,"version":"0.2.0","wallpapers":0}
```

Before changing a user's desktop or Dock settings, run `baredesk status --json` to inspect the current state. See [AGENTS.md](AGENTS.md) and [llms.txt](llms.txt) for build, test, and isolation details.

## License

[MIT](LICENSE). BareDesk Dock includes code from ProperBar, also MIT: [LICENSES/ProperBar.txt](LICENSES/ProperBar.txt). BareDesk is an independent open-source project, not affiliated with Apple or ProperBar.
