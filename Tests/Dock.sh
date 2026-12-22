#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
export MACOSX_DEPLOYMENT_TARGET=14.0
app=.build/DockSmoke.app
mkdir -p "$app/Contents/MacOS"
ditto Resources "$app/Contents/Resources"
plist="$app/Contents/Info.plist"
cp Info.plist "$plist"
plutil -replace CFBundleIdentifier -string local.wang.XRoute.DockSmoke "$plist"
for key in CFBundleExecutable CFBundleName CFBundleDisplayName; do
  plutil -replace "$key" -string DockSmoke "$plist"
done
swiftc -D DOCK_TEST Sources/Shared/{Core,Localization}.swift Sources/App/{Traffic,Model,Style,SpaceCat,Universe,Home,Pages,MenuBar,App}.swift Tests/Dock.swift \
  -o "$app/Contents/MacOS/DockSmoke"
codesign --force --sign - "$app"
"$app/Contents/MacOS/DockSmoke" --menu-only
"$app/Contents/MacOS/DockSmoke"
