#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p .build
swiftc Sources/Shared/Core.swift Sources/Helper/{Routes,Proxy}.swift Tests/Test.swift -o .build/tests
.build/tests
swiftc Sources/Shared/Core.swift Sources/App/{Traffic,Model}.swift Tests/TrafficChecks.swift -o .build/traffic-tests
.build/traffic-tests
