#!/bin/bash
# Builds CSV Viewer.app into ./build. Usage: ./build.sh [run|install]
#   run      build and launch the app
#   install  build, copy to /Applications, and make it the default app for CSV and TSV files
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
case "${1:-}" in
    run)
        open "$APP"
        ;;
    install)
        DEST="/Applications/CSV Viewer.app"
        rm -rf "$DEST"
        cp -R "$APP" "$DEST"
        LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
        "$LSREGISTER" -f "$DEST"
        # Unregister the build copy so Launch Services resolves the bundle ID to /Applications.
        "$LSREGISTER" -u "$PWD/$APP" 2>/dev/null || true
        echo "Installed $DEST"
        swift scripts/set-default-handler.swift "$DEST"
        ;;
esac
