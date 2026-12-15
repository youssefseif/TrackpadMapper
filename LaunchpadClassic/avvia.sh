#!/bin/bash
set -e
cd "$(dirname "$0")"
swift build -c release
rm -rf LaunchpadClassic.app
mkdir -p LaunchpadClassic.app/Contents/MacOS
cp .build/release/LaunchpadClassic LaunchpadClassic.app/Contents/MacOS/LaunchpadClassic
cp Info.plist LaunchpadClassic.app/Contents/Info.plist
printf 'APPL????' > LaunchpadClassic.app/Contents/PkgInfo
codesign --force --deep --sign - LaunchpadClassic.app >/dev/null 2>&1 || true
rm -rf /Applications/LaunchpadClassic.app
cp -R LaunchpadClassic.app /Applications/LaunchpadClassic.app
open /Applications/LaunchpadClassic.app
echo "LaunchpadClassic installata in /Applications e avviata."
