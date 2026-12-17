#!/bin/sh
# Makes sure Electron's program is fully unpacked. On some Node versions Electron's
# own installer quits partway through unzipping, which leaves a broken copy.
set -e
cd "$(dirname "$0")/.."
E=node_modules/electron
[ -d "$E" ] || { echo "Run npm install first."; exit 1; }
VERSION=$(node -p "require('./$E/package.json').version")
if [ -f "$E/dist/version" ] && [ "$(cat "$E/dist/version")" = "$VERSION" ] && [ -f "$E/path.txt" ]; then
  exit 0
fi
echo "Unpacking Electron $VERSION…"
node "$E/install.js" || true
if [ ! -f "$E/dist/version" ]; then
  ZIP=$(find "$HOME/Library/Caches/electron" -name "electron-v$VERSION-darwin-*.zip" 2>/dev/null | head -1)
  [ -n "$ZIP" ] || { echo "Electron download not found; check your internet connection and run npm install again."; exit 1; }
  rm -rf "$E/dist" && mkdir "$E/dist"
  ditto -x -k "$ZIP" "$E/dist"
  [ -f "$E/dist/electron.d.ts" ] && mv "$E/dist/electron.d.ts" "$E/"
  printf 'Electron.app/Contents/MacOS/Electron' > "$E/path.txt"
fi
echo "Electron ready."
