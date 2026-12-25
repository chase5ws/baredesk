# Contributing to Stilldesk

Contributions are welcome.

## Requirements

- macOS 15+
- Swift 6 (Xcode Command Line Tools)
- Zero third-party dependencies

## Development

1. Fork the repository and create a branch for your change.
2. Run the verification suite locally before opening a pull request:
   ```bash
   swift build
   ./scripts/test.sh --skip ProperBarFunctionalTests
   bash scripts/test-cli.sh
   ```
3. Ensure tests use isolated preference domains (`STILLDESK_WM_DOMAIN`, `STILLDESK_DOCK_DOMAIN`, `STILLDESK_STATE_SUITE`) and never modify real system settings or run `killall Dock`.
4. Keep code and documentation in English (except `README.zh-TW.md` and `Localization.swift`).
