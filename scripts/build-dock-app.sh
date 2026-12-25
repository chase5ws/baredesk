#!/bin/bash
# Builds the Dock as an app of its own, for people who want it without Stilldesk, and installs it in ~/Applications.
# macOS ties the Accessibility / Screen Recording grants to the signing identity: an ad-hoc signature changes on
# every build and would drop them, so this signs with a self-signed identity kept in .signing/, which stays local.
set -euo pipefail
cd "$(dirname "$0")/.."

NAME="${STILLDESK_DOCK_NAME:-Stilldesk Dock}"
BUNDLE_ID="${STILLDESK_DOCK_ID:-io.github.chase5ws.baredesk.dock}"
VERSION="$(sed -n 's/^VERSION="\(.*\)"$/\1/p' scripts/build-app.sh)"
# These two names must not change: an existing keychain is what keeps the permissions already granted.
IDENTITY="Proper Bar Local Signing"
KEYCHAIN="$PWD/.signing/properbar.keychain-db"
KEYCHAIN_PASSWORD="properbar"

if [ ! -f "$KEYCHAIN" ]; then
    mkdir -p .signing
    work=$(mktemp -d)
    cat > "$work/cert.cnf" <<EOF
[req]
distinguished_name=dn
x509_extensions=ext
prompt=no
[dn]
CN=$IDENTITY
[ext]
keyUsage=critical,digitalSignature
extendedKeyUsage=critical,codeSigning
basicConstraints=critical,CA:false
EOF
    openssl req -x509 -newkey rsa:2048 -nodes -keyout "$work/key.pem" -out "$work/cert.pem" -days 3650 -config "$work/cert.cnf" 2>/dev/null
    openssl pkcs12 -export -legacy -inkey "$work/key.pem" -in "$work/cert.pem" -out "$work/id.p12" -passout pass:x 2>/dev/null \
        || openssl pkcs12 -export -inkey "$work/key.pem" -in "$work/cert.pem" -out "$work/id.p12" -passout pass:x
    security create-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
    security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
    security import "$work/id.p12" -k "$KEYCHAIN" -P x -T /usr/bin/codesign >/dev/null
    security set-key-partition-list -S apple-tool:,apple: -s -k "$KEYCHAIN_PASSWORD" "$KEYCHAIN" >/dev/null
    rm -rf "$work"
fi

source scripts/env.sh
swift build -c release --product stilldesk-dock

APP="build/$NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$(swift build -c release --show-bin-path)/stilldesk-dock" "$APP/Contents/MacOS/"
cp Resources/AppIcon.icns "$APP/Contents/Resources/"
cp LICENSE "$APP/Contents/Resources/LICENSE.txt"
cp LICENSES/ProperBar.txt "$APP/Contents/Resources/LICENSE-ProperBar.txt"
cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleAllowMixedLocalizations</key><true/>
    <key>CFBundleName</key><string>Stilldesk Dock</string>
    <key>CFBundleDisplayName</key><string>Stilldesk Dock</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleExecutable</key><string>stilldesk-dock</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>LSMinimumSystemVersion</key><string>15.0</string>
    <key>LSUIElement</key><true/>
    <key>NSAppleEventsUsageDescription</key><string>Stilldesk Dock uses this to restart, shut down, log out and switch Dark Mode.</string>
    <key>NSBluetoothAlwaysUsageDescription</key><string>Stilldesk Dock uses this to show and switch Bluetooth.</string>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
EOF

security unlock-keychain -p "$KEYCHAIN_PASSWORD" "$KEYCHAIN"
codesign --force --sign "$IDENTITY" --keychain "$KEYCHAIN" "$APP"

mkdir -p "$HOME/Applications"
rm -rf "$HOME/Applications/$NAME.app"
cp -R "$APP" "$HOME/Applications/$NAME.app"
echo "Installed $HOME/Applications/$NAME.app"
