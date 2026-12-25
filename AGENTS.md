# AGENTS.md

Instructions for AI coding agents working on or operating Stilldesk.

## Build and Test

```bash
swift build
./scripts/test.sh --skip ProperBarFunctionalTests
bash scripts/test-cli.sh
bash scripts/build-app.sh
```

- Requires macOS 15+ and Swift 6 (Xcode Command Line Tools only; no Xcode IDE or third-party packages required).
- Do not add external SwiftPM dependencies. `scripts/env.sh` picks an SDK that can build SwiftUI `@State` with the Command Line Tools alone.
- `Sources/ProperBar` and `Sources/ProperBarCore` are Stilldesk Dock, built as `stilldesk-dock`. Wrap its text in `L("English")` and add the translation to `Sources/ProperBar/Localization.swift`.
- Keep `io.github.chase5ws.baredesk`, `com.chase5ws.baredesk.theme` and `~/Library/Application Support/BareDesk` from the old name: saved settings, permissions and CrewDeck depend on them.
- CrewDeck compiles `Sources/ProperBarCore/NotificationMover.swift` on its own; keep it free of other sources.
- Keep `LICENSE` and `LICENSES/ProperBar.txt` unmodified. All code and documentation must be in English except `README.zh-TW.md` and `Localization.swift`.

## CLI Usage

```bash
stilldesk status --json
stilldesk clean on|off
stilldesk dock hide|show
stilldesk wallpaper remember|set <path>
stilldesk --help
stilldesk --version
```

- `--json` outputs strictly `{"clean":bool,"dockHidden":bool,"version":"0.2.0","wallpapers":int}`.
- Exit codes: `0` success, `1` operational error, `2` usage error (stderr).

## Safety Rules

1. **Inspect before mutating user settings**: Always run `stilldesk status --json` before running `clean`, `dock`, or `wallpaper` commands on a user's machine.
2. **Isolate tests**: Never modify real `com.apple.WindowManager`, `com.apple.dock`, or real wallpapers during automated tests. Always override with temporary domains:
   - `STILLDESK_WM_DOMAIN`
   - `STILLDESK_DOCK_DOMAIN` (when set, Stilldesk never executes `killall Dock`)
   - `STILLDESK_STATE_SUITE`
3. **Restore user settings**:
   - `stilldesk clean off`
   - `stilldesk dock show`
4. `scripts/functional-test.sh` moves the mouse and covers the screen; ask the user first.
5. **Do not launch the menu bar GUI or run `killall Dock`** in automated test runs.
