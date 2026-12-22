#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
plutil -lint Resources/*.lproj/*.strings
ditto Resources .build
swiftc Sources/Shared/{Core,Localization}.swift Sources/Helper/{Routes,Proxy}.swift Tests/Test.swift -o .build/tests
.build/tests
swiftc Sources/Shared/{Core,Localization}.swift Sources/App/{Traffic,Model}.swift Tests/TrafficChecks.swift -o .build/traffic-tests
.build/traffic-tests
swiftc Sources/Shared/{Core,Localization}.swift Sources/App/{Traffic,Model}.swift Tests/LocalizationChecks.swift -o .build/localization-tests
.build/localization-tests
