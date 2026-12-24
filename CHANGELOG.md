# Changelog

All notable changes to BareDesk are documented in this file.

## [0.2.0] - Unreleased

### Added
- BareDesk Dock, an optional replacement Dock based on ProperBar (MIT), in English and Traditional Chinese. It runs as a child process, so one set of permissions covers the whole app.
- `BAREDESK_SIGN_IDENTITY` and `BAREDESK_KEYCHAIN` for signing with your own certificate.

### Changed
- Requires macOS 15 and Swift 6.

## [0.1.0] - 2026-12-23

### Added
- `BareDeskCore` library with `PreferencesStore`, `CleanDesktop`, `NativeDock`, and `Wallpapers`.
- Unified `baredesk` executable supporting both an AppKit `NSMenu` menu bar app and a CLI (`status [--json]`, `clean on|off`, `dock hide|show`, `wallpaper remember|set <path>`, `--help`, `--version`).
- Shared state backup via UserDefaults suite `io.github.chase5ws.baredesk.state` with environment overrides (`BAREDESK_WM_DOMAIN`, `BAREDESK_DOCK_DOMAIN`, `BAREDESK_STATE_SUITE`).
- Isolated unit test suite (`BareDeskCoreTests`) and CLI integration test script (`scripts/test-cli.sh`).
- App bundle build script (`scripts/build-app.sh`) producing ad-hoc signed `BareDesk.app` and `BareDesk-0.1.0.zip`.
- `.dmg` installer built by `scripts/make-dmg.sh`.
- GitHub Actions CI workflow (`.github/workflows/ci.yml`).
- Documentation (`README.md`, `README.zh-TW.md`, `AGENTS.md`, `llms.txt`, `CONTRIBUTING.md`).
