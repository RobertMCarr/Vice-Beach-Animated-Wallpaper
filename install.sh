#!/bin/bash
# Builds, then installs for the current user only. No administrator password needed.
#
#   ./install.sh          the wallpaper extension on macOS 26 or later, otherwise the classic saver
#   ./install.sh saver    the classic screensaver, even on macOS 26 or later
#   ./install.sh wallpaper
set -euo pipefail
source "$(dirname "$0")/Engine/lib.sh"
on_mac || die "Install on a Mac."
what=${1:-auto}
[[ $what == auto ]] && { (( $(macos_major) >= 26 )) && what=wallpaper || what=saver; }

case $what in
  wallpaper)
    "$ROOT/build.sh" wallpaper
    mkdir -p "$HOME/Applications"
    "$LSREGISTER" -u "$APP_BUNDLE" 2>/dev/null || true          # only one copy may be registered
    "$LSREGISTER" -u "$BUILD/WallpaperTest.app" 2>/dev/null || true
    rm -rf "$DEST_APP"
    ditto "$APP_BUNDLE" "$DEST_APP"
    # Plain -f skips the embedded extension; -R registers it too.
    "$LSREGISTER" -f -R "$DEST_APP"
    # macOS remembers where the last copy was, so have it start afresh. Both restart by themselves.
    pkill -f "/$EXT_EXEC.appex/Contents/MacOS/" 2>/dev/null || true   # by path: killall may miss names over 16 characters
    killall WallpaperAgent 2>/dev/null || true
    sleep 2
    open "$DEST_APP"      # macOS only uses an app's extension once the app has been opened
    echo
    echo "Installed. Choose \"$NAME\" in System Settings > Wallpaper, and under Screen Saver… too."
    echo "Choose Palma Motel, Marina or Random on Play in the $NAME app."
    if [[ $DESKTOP == saver ]]; then
      echo "Start the screen saver to see motion. The lock screen and desktop stay still."
    else
      echo "Lock the screen (Control-Command-Q) to see it move."
    fi
    ;;
  saver)
    "$ROOT/build.sh" saver
    mkdir -p "$HOME/Library/Screen Savers"
    rm -rf "$DEST_SAVER"
    cp -R "$SAVER_BUNDLE" "$HOME/Library/Screen Savers/"
    killall legacyScreenSaver 2>/dev/null || true      # drop a copy System Settings still has loaded
    open "x-apple.systempreferences:com.apple.ScreenSaver-Settings.extension" 2>/dev/null || true
    echo
    echo "Installed. Choose \"$NAME\" in System Settings > Screen Saver (look under Other)."
    ;;
  *) die "usage: ./install.sh [wallpaper|saver]" ;;
esac
