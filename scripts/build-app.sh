#!/bin/bash
# Builds "Desktop Buddy.app" into ./build using only the Swift toolchain
# (Xcode is not required). Usage: scripts/build-app.sh [--debug]
set -euo pipefail

cd "$(dirname "$0")/.."
CONFIG=release
[[ "${1:-}" == "--debug" ]] && CONFIG=debug

echo "▸ Compiling ($CONFIG)…"
swift build -c "$CONFIG"
BIN="$(swift build -c "$CONFIG" --show-bin-path)/DesktopBuddy"

APP="build/Desktop Buddy.app"
echo "▸ Assembling $APP"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/DesktopBuddy"
cp Resources/Info.plist "$APP/Contents/Info.plist"

echo "▸ Rendering app icon"
ICONSET="build/AppIcon.iconset"
rm -rf "$ICONSET"
mkdir -p "$ICONSET"
for size in 16 32 128 256 512; do
  "$BIN" --render-icon "$ICONSET/icon_${size}x${size}.png" "$size"
  "$BIN" --render-icon "$ICONSET/icon_${size}x${size}@2x.png" "$((size * 2))"
done
iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET"

echo "▸ Signing (ad-hoc)"
codesign --force --sign - --timestamp=none "$APP"
codesign --verify "$APP"

echo "✓ Built $APP"
echo "  Run it with: open \"$APP\""
