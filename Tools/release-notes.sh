#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
[[ ${1:-} == "v$version" ]] || { echo "Expected v$version" >&2; exit 1; }
section() {
  awk -v version="$version" '
    /^## / { if (found) exit; found = ($2 == version); next }
    found { print; if (/^- /) items++ }
    END { if (!items) exit 1 }
  ' "$1"
}
echo '## English'
section CHANGELOG.md
echo 'Apple silicon, macOS 14 or later. Ad hoc signed and not notarized by Apple.'
echo
echo '## 简体中文'
section CHANGELOG.zh-CN.md
echo '适用于 Apple 芯片 Mac，macOS 14 及以上。使用临时签名，未经 Apple 公证。'
