# Contributing to BareDesk

Contributions are welcome.

## Requirements

- macOS 14+
- Swift 5.9+ (Xcode Command Line Tools)
- Zero third-party dependencies

## Development

1. Fork the repository and create a branch for your change.
2. Run the verification suite locally before opening a pull request:
   ```bash
   swift build
   swift test
   bash scripts/test-cli.sh
   ```
3. Ensure tests use isolated preference domains (`BAREDESK_WM_DOMAIN`, `BAREDESK_DOCK_DOMAIN`, `BAREDESK_STATE_SUITE`) and never modify real system settings or run `killall Dock`.
4. Keep code and documentation in English (except `README.zh-TW.md`).
