#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
export MACOSX_DEPLOYMENT_TARGET=14.0
app=.build/XRoute.app
mkdir -p "$app"/Contents/{Helpers,MacOS,Resources} .build/XRoute.iconset
cp Info.plist "$app/Contents/"
ditto Resources "$app/Contents/Resources"
cp LICENSE "$app/Contents/Resources/"
swift Tools/Icon.swift
iconutil -c icns .build/XRoute.iconset -o "$app/Contents/Resources/XRoute.icns"
swiftc -O Sources/Shared/{Core,Localization}.swift Sources/Helper/{Routes,Proxy,Helper}.swift -o "$app/Contents/Helpers/RouteSession"
swiftc -O Sources/Shared/{Core,Localization}.swift Sources/App/{Traffic,Model,Style,SpaceCat,Universe,Home,Pages,MenuBar,App}.swift -o "$app/Contents/MacOS/XRoute"
codesign --force --sign - "$app/Contents/Helpers/RouteSession"
codesign --force --sign - "$app"
codesign --verify --deep --strict "$app"
echo "Built $PWD/$app"
