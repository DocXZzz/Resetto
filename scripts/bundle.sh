#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

# Ad-hoc by default: a certificate would embed its owner's name and email in the app.
CODESIGN_IDENTITY="${CODESIGN_IDENTITY:--}"

APP="build/Resetto.app"

swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/Resetto" "$APP/Contents/MacOS/Resetto"
# Debug symbols hold full source paths, which include the name of the user who built the app.
strip -S "$APP/Contents/MacOS/Resetto"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp -R Resources/Fonts "$APP/Contents/Resources/Fonts"

codesign --force --options runtime --sign "$CODESIGN_IDENTITY" "$APP"
codesign --verify --strict "$APP"

echo "Built $APP"
