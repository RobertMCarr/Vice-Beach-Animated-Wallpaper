#!/bin/bash
set -eu
cd "$(dirname "$0")"
app=build/Blender.app/Contents/MacOS/Blender
if [[ ! -x "$app" ]]; then app=/Applications/Blender.app/Contents/MacOS/Blender; fi
for phase in day night; do
    "$app" -b --factory-startup "Scene/Cycles/Palma-$phase.blend" --python-exit-code 1 -P Scene/Cycles/bake.py -- "$phase"
done

"$app" -b --factory-startup Scene/Cycles/Palma-day.blend --python-exit-code 1 -P Scene/Cycles/depth.py
