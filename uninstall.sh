#!/bin/bash
# Removes whatever install.sh added for this scene. If it is your current wallpaper or
# screen saver, choose another in System Settings first.
set -uo pipefail
source "$(dirname "$0")/Engine/lib.sh"
on_mac || die "Run this on the Mac."
for app in "$DEST_APP" "$APP_BUNDLE" "$BUILD/WallpaperTest.app"; do
  [[ -d "$app" ]] && "$LSREGISTER" -u "$app" 2>/dev/null
done
rm -rf "$DEST_APP" "$DEST_SAVER"
pkill -f "/$EXT_EXEC.appex/Contents/MacOS/" 2>/dev/null
killall WallpaperAgent legacyScreenSaver 2>/dev/null
echo "Removed \"$NAME\". macOS keeps a small folder: ~/Library/Containers/$EXT_ID"
