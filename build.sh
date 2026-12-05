#!/bin/bash
# Builds CSV Viewer.app into ./build. Usage: ./build.sh [run]
set -euo pipefail
cd "$(dirname "$0")"

CONFIG="${CONFIG:-release}"
swift build -c "$CONFIG" --product CSVViewer
BIN_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

APP="build/CSV Viewer.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN_DIR/CSVViewer" "$APP/Contents/MacOS/CSVViewer"
cp Resources/Info.plist "$APP/Contents/Info.plist"
codesign --force --sign - "$APP" >/dev/null

echo "Built $APP"
if [[ "${1:-}" == "run" ]]; then
    open "$APP"
fi
