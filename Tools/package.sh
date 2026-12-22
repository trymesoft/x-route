#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
build=$(plutil -extract CFBundleVersion raw Info.plist)
if [[ ! $version =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ || ${1:-} != "v$version" || ! $build =~ ^[1-9][0-9]*$ ]]; then
  echo "Check tag v$version and build number $build" >&2
  exit 1
fi
out=${2:-dist}
mkdir -p "$out"
name="XRoute-$version-arm64.dmg"
if [[ -e "$out/$name" ]]; then
  echo "Refusing to overwrite $out/$name" >&2
  exit 1
fi
tmp=$(mktemp -d)
mount="$tmp/mount"
cleanup() {
  if [[ -d "$mount/XRoute.app" ]]; then
    hdiutil detach "$mount" || return 1
  fi
  rm -rf "$tmp"
}
trap cleanup EXIT
mkdir "$tmp/image"
ditto .build/XRoute.app "$tmp/image/XRoute.app"
ln -s /Applications "$tmp/image/Applications"
cat > "$tmp/image/Install - 安装说明.txt" <<TXT
XRoute $version  |  Apple silicon  |  macOS 14 or later

Quit the previous version from the menu bar. Drag XRoute to Applications,
eject the disk image and launch XRoute from Applications.
This app is ad hoc signed and has not been notarized by Apple. Verify the source before opening.
Choose WAN and LAN interfaces in Settings. Add LAN rules, then review the preview before authorizing.
Quitting normally removes temporary routes and the proxy exceptions added by XRoute.
Choose Follow System, English or 简体中文 in Settings → Language.

User guide https://github.com/trymesoft/x-route/blob/v$version/docs/en/usage.md

XRoute $version  |  Apple 芯片 Mac  |  macOS 14 或更高版本

请先从菜单栏退出旧版，将 XRoute 拖到 Applications，推出磁盘映像后从「应用程序」打开。
应用使用临时签名，未经 Apple 公证。请确认下载来源可信。
在「网络设置」确认内外网出口，添加内网规则并核对预览后再授权。
退出应用时会清理本次临时路由和新增的代理例外。

在「网络设置 → 语言」中选择跟随系统、English 或简体中文。

使用指南 https://github.com/trymesoft/x-route/blob/v$version/docs/zh-CN/usage.md
TXT
hdiutil create -fs HFS+ -format UDZO -volname "XRoute $version" -srcfolder "$tmp/image" "$tmp/$name"
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$tmp/$name"
app="$mount/XRoute.app"
plist="$app/Contents/Info.plist"
[[ $(plutil -extract CFBundleShortVersionString raw "$plist") == "$version" ]]
[[ $(plutil -extract CFBundleVersion raw "$plist") == "$build" ]]
[[ $(readlink "$mount/Applications") == /Applications ]]
cmp "$tmp/image/Install - 安装说明.txt" "$mount/Install - 安装说明.txt"
for resource in Resources/*.lproj/*.strings; do
  cmp "$resource" "$app/Contents/$resource"
done
for binary in MacOS/XRoute Helpers/RouteSession; do
  [[ $(lipo -archs "$app/Contents/$binary") == arm64 ]]
done
codesign --verify --deep --strict "$app"
hdiutil detach "$mount"
mv -n "$tmp/$name" "$out/"
(cd "$out" && shasum -a 256 "$name" > "$name.sha256")
