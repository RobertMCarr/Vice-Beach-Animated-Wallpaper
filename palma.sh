#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
mkdir -p build Renders
xcrun swiftc -O -module-cache-path build/modules Scene/Palma/*.swift -o build/palma
build/palma day
build/palma night
