# AGENTS.md

Instructions for AI coding agents working on or operating BareDesk.

## Build and Test

```bash
swift build
swift test
bash scripts/test-cli.sh
bash scripts/build-app.sh
```

- Requires macOS 14+ and Swift 5.9+ (Xcode Command Line Tools only; no Xcode IDE or third-party packages required).
- Do not add `SwiftUI` `@State` or external SwiftPM dependencies.
- Keep `LICENSE` unmodified. All code and documentation must be in English except `README.zh-TW.md`.

## CLI Usage

```bash
baredesk status --json
baredesk clean on|off
baredesk dock hide|show
baredesk wallpaper remember|set <path>
baredesk --help
baredesk --version
```

- `--json` outputs strictly `{"clean":bool,"dockHidden":bool,"version":"0.1.0","wallpapers":int}`.
- Exit codes: `0` success, `1` operational error, `2` usage error (stderr).

## Safety Rules

1. **Inspect before mutating user settings**: Always run `baredesk status --json` before running `clean`, `dock`, or `wallpaper` commands on a user's machine.
2. **Isolate tests**: Never modify real `com.apple.WindowManager`, `com.apple.dock`, or real wallpapers during automated tests. Always override with temporary domains:
   - `BAREDESK_WM_DOMAIN`
   - `BAREDESK_DOCK_DOMAIN` (when set, BareDesk never executes `killall Dock`)
   - `BAREDESK_STATE_SUITE`
3. **Restore user settings**:
   - `baredesk clean off`
   - `baredesk dock show`
4. **Do not launch the menu bar GUI or run `killall Dock`** in automated test runs.
