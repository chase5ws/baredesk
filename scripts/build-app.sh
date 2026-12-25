#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"
source scripts/env.sh

VERSION="0.2.0"
APP_NAME="Stilldesk"
BUNDLE_ID="io.github.chase5ws.baredesk"
BUILD_DIR="$ROOT_DIR/build"
APP_BUNDLE="$BUILD_DIR/${APP_NAME}.app"
ZIP_PATH="$BUILD_DIR/${APP_NAME}-${VERSION}.zip"

rm -rf "$APP_BUNDLE" "$ZIP_PATH"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources"

ARCH_MODE="universal"
if swift build -c release --arch arm64 --arch x86_64; then
    BIN_DIR="$(swift build -c release --arch arm64 --arch x86_64 --show-bin-path)"
else
    ARCH_MODE="$(uname -m)"
    echo "Universal build (arm64 + x86_64) is not available in this environment; falling back to native architecture (${ARCH_MODE})." >&2
    swift build -c release
    BIN_DIR="$(swift build -c release --show-bin-path)"
fi

cp "$BIN_DIR/stilldesk" "$BIN_DIR/stilldesk-dock" "$APP_BUNDLE/Contents/MacOS/"
cp Resources/AppIcon.icns "$APP_BUNDLE/Contents/Resources/"
cp LICENSE "$APP_BUNDLE/Contents/Resources/LICENSE.txt"
cp LICENSES/ProperBar.txt "$APP_BUNDLE/Contents/Resources/LICENSE-ProperBar.txt"

cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleDisplayName</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleExecutable</key>
    <string>stilldesk</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>${VERSION}</string>
    <key>LSMinimumSystemVersion</key>
    <string>15.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSAppleEventsUsageDescription</key>
    <string>Stilldesk uses this to restart, shut down, log out and switch Dark Mode.</string>
    <key>NSBluetoothAlwaysUsageDescription</key>
    <string>Stilldesk uses this to show and switch Bluetooth.</string>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

# An ad-hoc signature changes on every build, and macOS drops the app's permissions with it. Set
# STILLDESK_SIGN_IDENTITY (and STILLDESK_KEYCHAIN) to sign with your own certificate and keep them.
IDENTITY="${STILLDESK_SIGN_IDENTITY:--}"
SIGN=(codesign --force --sign "$IDENTITY")
[ -z "${STILLDESK_KEYCHAIN:-}" ] || SIGN+=(--keychain "$STILLDESK_KEYCHAIN")
"${SIGN[@]}" --identifier "$BUNDLE_ID.dock" "$APP_BUNDLE/Contents/MacOS/stilldesk-dock"
"${SIGN[@]}" "$APP_BUNDLE"
ditto -c -k --keepParent "$APP_BUNDLE" "$ZIP_PATH"

echo "Built $APP_BUNDLE (${ARCH_MODE}) and $ZIP_PATH"
