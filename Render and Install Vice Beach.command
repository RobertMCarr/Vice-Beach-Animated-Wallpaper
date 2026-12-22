#!/bin/bash
# Rebuild the Marina geometry, export both videos, then install and verify the current wallpaper.
set -euo pipefail
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
cd "$(dirname "$0")"
source Engine/lib.sh
mkdir -p "$BUILD"
run_stage() {
    local stage="$1"
    shift
    local logfile="$BUILD/vice-$stage.log"
    printf 'Running %s...\n' "$stage"
    if ! "$@" >"$logfile" 2>&1; then
        tail -25 "$logfile"
        echo "Stopped at $stage. Full log in $logfile" >&2
        exit 1
    fi
    tail -4 "$logfile"
}
case "${1:-}" in
    "") run_stage lighting ./marina.sh ;;
    --marina-traffic|--shaders) ;;
    *) die "Usage: $0 [--marina-traffic|--shaders]" ;;
esac
run_stage marina-video ./motion.sh marina
if [[ ${1:-} != --marina-traffic ]]; then
    run_stage palma-video ./motion.sh
fi
for scene in Marina Palma; do
    rate=$(ffprobe -v error -select_streams v:0 -show_entries stream=avg_frame_rate -of csv=p=0 "Renders/$scene.mp4")
    [[ "$rate" == 60/1 ]] || die "Unexpected $scene frame rate $rate"
done
run_stage installation ./install.sh wallpaper
codesign --verify --deep --strict "$DEST_APP"
resources="$DEST_APP/Contents/Extensions/$EXT_EXEC.appex/Contents/Resources"
cmp "$BUILD/gen/Scene.metal" "$resources/Scene.metal"
for file in day.png night.png blue.png lightning.png sunset.png morning.png depth.bin; do
    cmp "Scene/Marina/$file" "$resources/Marina/$file"
done
echo "Verified the installed Vice Beach wallpaper and both 60 fps previews."
"$BUILD/render" 0 1920 1200 Renders/Marina-day.png 5 marina
"$BUILD/render" 900 1920 1200 Renders/Marina-night.png 5 marina
echo "Updated the Marina day and night stills."
