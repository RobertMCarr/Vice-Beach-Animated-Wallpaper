#!/bin/bash
name=Palma
if [[ ${1:-} == marina ]]; then name=Marina; fi
# 24-second time-lapse, retaining real-time wind and water motion.
set -euo pipefail
source "$(dirname "$0")/Engine/lib.sh"
generate
mkdir -p "$ROOT/Renders" "$BUILD/motion"
xcrun clang -fobjc-arc -O2 -I"$BUILD/gen" -I"$ENGINE/Common" -framework Cocoa -framework Metal \
  "$ENGINE/Common/SCRenderer.m" "$ENGINE/Tools/motion.m" -o "$BUILD/motion/export"
mkdir -p "$BUILD/motion/Marina"
cp "$ROOT/Scene/Marina/"{day,sunset,blue,night,morning,lightning}.png "$ROOT/Scene/Marina/depth.bin" "$BUILD/motion/Marina/"
cp "$ROOT/Scene/Motion/"{day,afternoon,sunset,blue,night,predawn,dawn,morning,lightning,front-day,front-night,side-day,side-night,river-day,river-night}.png "$ROOT/Scene/Motion/"{fronds,depth,cars,boats}.bin "$BUILD/motion/"
sed 's/^#define LOOP_SECONDS .*/#define LOOP_SECONDS 24.0/' "$BUILD/gen/Scene.metal" > "$BUILD/motion/Preview.metal"
"$BUILD/motion/export" "$BUILD/motion/Preview.metal" "$name" | ffmpeg -v error -y -f rawvideo -pix_fmt bgra -s 1920x1200 -r 60 -i - \
  -vf scale=out_color_matrix=bt709 -colorspace bt709 -pix_fmt yuv420p -c:v libx264 -preset veryfast -crf 15 -movflags +faststart "$BUILD/motion/$name.mp4"
cp "$BUILD/motion/$name.mp4" "$ROOT/Renders/$name.mp4"
