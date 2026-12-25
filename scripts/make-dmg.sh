#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
APP_BUNDLE="${1:-$ROOT_DIR/build/Stilldesk.app}"

if [[ ! -d "$APP_BUNDLE" ]]; then
    echo "Missing $APP_BUNDLE; run scripts/build-app.sh first." >&2
    exit 1
fi

codesign --verify --deep --strict "$APP_BUNDLE"
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP_BUNDLE/Contents/Info.plist")"
DMG_PATH="$ROOT_DIR/build/Stilldesk-${VERSION}.dmg"
STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT

ditto "$APP_BUNDLE" "$STAGE_DIR/Stilldesk.app"
ln -s /Applications "$STAGE_DIR/Applications"
mkdir -p "$ROOT_DIR/build"
hdiutil create -quiet -volname Stilldesk -srcfolder "$STAGE_DIR" -fs HFS+ -format UDZO -ov "$DMG_PATH"
hdiutil verify -quiet "$DMG_PATH"
echo "Built $DMG_PATH"
