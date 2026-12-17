#!/bin/sh
# Builds Clutch.app in ~/Applications so you can open Clutch from Spotlight,
# Launchpad or the Dock. The app runs the code in this folder, so edits here
# (and changes made in Settings) apply without reinstalling. If you move this
# folder, run this again.
set -e
cd "$(dirname "$0")/.."
ROOT="$(pwd)"
sh scripts/ensure-electron.sh

DEST="$HOME/Applications/Clutch.app"
SRC="node_modules/electron/dist/Electron.app"
PLIST="$DEST/Contents/Info.plist"
PB=/usr/libexec/PlistBuddy

mkdir -p "$HOME/Applications"
pkill -f "$DEST/Contents/MacOS/" 2>/dev/null || true
rm -rf "$DEST"
ditto "$SRC" "$DEST"

# Name, id and icon
$PB -c "Set :CFBundleName Clutch" "$PLIST"
$PB -c "Set :CFBundleDisplayName Clutch" "$PLIST" 2>/dev/null || $PB -c "Add :CFBundleDisplayName string Clutch" "$PLIST"
$PB -c "Set :CFBundleIdentifier local.clutch.app" "$PLIST"
cp build/icon.icns "$DEST/Contents/Resources/electron.icns"

# Point the app at this folder's code (Electron runs Resources/app if it exists)
ln -s "$ROOT" "$DEST/Contents/Resources/app"

# Re-sign after the changes so macOS will run it
codesign --force --deep --sign - "$DEST" >/dev/null 2>&1

# Refresh Spotlight/Launch Services so the name and icon show up
touch "$DEST"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST" >/dev/null 2>&1 || true

echo "Installed $DEST"
echo "Open it with Spotlight (Cmd+Space, type Clutch) or: open -a Clutch"
