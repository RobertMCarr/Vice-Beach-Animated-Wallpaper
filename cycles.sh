#!/bin/bash
set -eu
cd "$(dirname "$0")"
mkdir -p build Renders
app=build/Blender.app/Contents/MacOS/Blender
if [[ ! -x "$app" ]]; then app=/Applications/Blender.app/Contents/MacOS/Blender; fi
"$app" -b --factory-startup --python-exit-code 1 -P Scene/Cycles/palma.py -- "$@"
