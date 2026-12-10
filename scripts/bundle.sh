#!/bin/bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [[ -z "${CODESIGN_IDENTITY:-}" ]]; then
    echo "CODESIGN_IDENTITY is not set. Use a SHA-1 from the list below:" >&2
    security find-identity -v -p codesigning >&2
    echo >&2
    echo "Usage: CODESIGN_IDENTITY=<sha1> scripts/bundle.sh" >&2
    exit 1
fi

APP="build/ClaudeUsage.app"

swift build -c release

BIN_DIR="$(swift build -c release --show-bin-path)"

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS"
cp "$BIN_DIR/ClaudeUsage" "$APP/Contents/MacOS/ClaudeUsage"
cp Resources/Info.plist "$APP/Contents/Info.plist"

codesign --force --options runtime --sign "$CODESIGN_IDENTITY" "$APP"
codesign --verify --strict "$APP"

echo "Built $APP"
