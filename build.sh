#!/bin/sh
# Builds "Lipi Terminal.app" into ./build
set -e
cd "$(dirname "$0")"
APP="build/Lipi Terminal.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp assets/Info.plist "$APP/Contents/"
cp assets/Lipi.icns src/index.html src/main.js src/main.m \
   vendor/xterm/xterm.js vendor/xterm/xterm.css vendor/xterm/LICENSE \
   "$APP/Contents/Resources/"
clang -Wall -fobjc-arc -framework Cocoa -framework WebKit src/main.m \
  -o "$APP/Contents/MacOS/LipiTerminal"
codesign --force --sign - "$APP"
echo "Built: $APP"
[ "$1" = "--install" ] && rm -rf "$HOME/Applications/Lipi Terminal.app" && cp -R "$APP" "$HOME/Applications/" && echo "Installed to ~/Applications"
exit 0
