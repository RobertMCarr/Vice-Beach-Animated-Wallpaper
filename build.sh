#!/bin/bash
# Builds into build/. Installs nothing and does not touch the wallpaper.
#
#   ./build.sh            everything this Mac can use: preview, test frame, classic saver,
#                         and on macOS 26 or later the wallpaper extension (with its tests)
#   ./build.sh preview    only build/preview.html; works on any computer
#   ./build.sh frame      only build/test-frame.png, drawn by this Mac's GPU
#   ./build.sh saver      the classic screensaver, build/<Slug>.saver (macOS 12 or later)
#   ./build.sh wallpaper  the wallpaper extension, build/<Name>.app (macOS 26 or later)
#
# Needs Apple's Command Line Tools only (xcode-select --install), not Xcode.
# Set SIGN to a certificate's name or hash to sign with it instead of ad hoc.
set -euo pipefail
source "$(dirname "$0")/Engine/lib.sh"
what=${1:-all}
case $what in all|preview|frame|saver|wallpaper) ;; *) die "usage: ./build.sh [preview|frame|saver|wallpaper]";; esac

generate
build_preview
echo "Preview: $BUILD/preview.html"
copy_scene() {
  cp "$BUILD/gen/Scene.metal" "$1/"
  if [[ -f "$ROOT/Scene/Motion/Palma.metal" ]]; then
    mkdir -p "$1/Marina"
    cp "$ROOT/Scene/Marina/"{day,sunset,blue,night,morning,lightning}.png "$ROOT/Scene/Marina/depth.bin" "$1/Marina/"
    cp "$ROOT/Scene/Motion/"{day,afternoon,sunset,blue,night,predawn,dawn,morning,lightning,front-day,front-night,side-day,side-night,river-day,river-night}.png "$ROOT/Scene/Motion/"{fronds,depth,cars,boats}.bin "$1/"
  fi
}
[[ $what == preview ]] && exit 0

on_mac || die "Only the preview builds on this computer; the rest needs a Mac."
xcrun --find clang >/dev/null 2>&1 || die "Install Apple's Command Line Tools first: xcode-select --install"
OBJC=(-fobjc-arc -O2 -Wall -I"$BUILD/gen" -I"$ENGINE/Common")

# The scene drawn once by Metal, at the tile moment. Catches shader errors before anything else.
build_frame() {
  if [[ -f "$ROOT/Scene/Motion/Traffic.metal" ]]; then
    xcrun clang -O2 "$ENGINE/Tools/check-traffic.c" -o "$BUILD/check-traffic"
    "$BUILD/check-traffic"
  fi
  xcrun clang "${OBJC[@]}" -mmacosx-version-min=12.0 -arch arm64 -arch x86_64 -framework Cocoa -framework Metal \
    "$ENGINE/Common/SCRenderer.m" "$ENGINE/Tools/render.m" -o "$BUILD/render"
  copy_scene "$BUILD"
  "$BUILD/render" "$TILE_TIME" 1920 1080 "$BUILD/test-frame.png" || die "The scene did not render. The Metal error is above; its line numbers are Scene.glsl's."
  echo "Test frame: $BUILD/test-frame.png"
}

build_saver() {
  local contents="$SAVER_BUNDLE/Contents"
  rm -rf "$SAVER_BUNDLE"
  mkdir -p "$contents"/{MacOS,Resources}
  # Classic savers share one process, so the classes get this scene's own names.
  xcrun clang "${OBJC[@]}" -mmacosx-version-min=12.0 -arch arm64 -arch x86_64 -bundle \
    -DSCRenderer="${SLUG}Renderer" -DSCSaverView="${SLUG}SaverView" \
    -framework Cocoa -framework Metal -framework QuartzCore -framework ScreenSaver \
    "$ENGINE/Common/SCRenderer.m" "$ENGINE/Saver/SCSaverView.m" -o "$contents/MacOS/$SLUG"
  copy_scene "$contents/Resources"
  write_plist "$contents/Info.plist" "$SLUG" "$SAVER_ID" BNDL 12.0 "<key>NSPrincipalClass</key><string>${SLUG}SaverView</string>"
  codesign --force --sign - "$SAVER_BUNDLE"
  echo "Screensaver: $SAVER_BUNDLE"
}

build_wallpaper() {
  (( $(macos_major) >= 26 )) || die "The wallpaper extension needs macOS 26 or later. Use ./build.sh saver."
  local app="$APP_BUNDLE/Contents"
  local ext="$app/Extensions/$EXT_EXEC.appex/Contents"
  local test="$BUILD/WallpaperTest.app/Contents"
  local obj="$BUILD/obj" sdk w="$ENGINE/Wallpaper"
  rm -rf "$APP_BUNDLE" "$BUILD/WallpaperTest.app" "$obj"
  mkdir -p "$app/MacOS" "$ext"/{MacOS,Resources} "$test"/{MacOS,Resources} "$obj"

  sdk="$(xcrun --sdk macosx --show-sdk-path)"
  # Declared first, then assigned: macOS's bash 3.2 mishandles `local name=(...)`.
  local swift sources file
  swift=(-sdk "$sdk" -O -swift-version 5 -import-objc-header "$w/Extension/Bridging.h"
         -Xcc -I"$ENGINE/Common" -Xcc -I"$BUILD/gen")
  sources=("$w/Picker.swift")
  for file in Clock Presence Surface Stage HostTypes Settings Handler Connection; do sources+=("$w/Extension/$file.swift"); done
  universal() { # output, then swiftc arguments
    local out="$1" arch; shift
    for arch in arm64 x86_64; do
      xcrun clang "${OBJC[@]}" -isysroot "$sdk" -target $arch-apple-macos26.0 -c "$ENGINE/Common/SCRenderer.m" -o "$obj/SCRenderer-$arch.o"
      xcrun swiftc -target $arch-apple-macos26.0 "$@" "$obj/SCRenderer-$arch.o" -o "$obj/part-$arch"
    done
    xcrun lipo -create "$obj"/part-{arm64,x86_64} -output "$out"
  }
  # -e _NSExtensionMain: the entry point Xcode gives extensions. Without it, it never takes the connection.
  universal "$ext/MacOS/$EXT_EXEC" "${swift[@]}" -parse-as-library -application-extension -module-name SceneWallpaper \
    "${sources[@]}" "$w/Extension/Main.swift" -Xlinker -e -Xlinker _NSExtensionMain
  universal "$test/MacOS/WallpaperTest" "${swift[@]}" -module-name WallpaperTest "${sources[@]}" "$w/Test/main.swift"
  universal "$app/MacOS/$SLUG" "${swift[@]}" "$w/Picker.swift" "$w/App/main.swift"
  copy_scene "$ext/Resources"
  copy_scene "$test/Resources"

  write_plist "$app/Info.plist" "$SLUG" "$APP_ID" APPL 26.0 ''
  write_plist "$ext/Info.plist" "$EXT_EXEC" "$EXT_ID" 'XPC!' 26.0 \
    '<key>EXAppExtensionAttributes</key><dict><key>EXExtensionPointIdentifier</key><string>com.apple.wallpaper</string></dict>'
  write_plist "$test/Info.plist" WallpaperTest "$APP_ID.test" APPL 26.0 '<key>LSUIElement</key><true/>'

  # Ad hoc ("-") works: a sandboxed extension needs no private entitlement and no certificate.
  codesign --force --sign "${SIGN:--}" --options runtime --entitlements "$w/Extension/Extension.entitlements" "$APP_BUNDLE/Contents/Extensions/$EXT_EXEC.appex"
  codesign --force --sign "${SIGN:--}" --options runtime "$APP_BUNDLE"
  codesign --force --sign - "$BUILD/WallpaperTest.app"
  codesign --verify --strict --deep "$APP_BUNDLE"

  "$test/MacOS/WallpaperTest" "$BUILD"
  mkdir -p "$app/Resources"
  for index in 0 1 2; do
    cp "$BUILD/tile-$index-"*.png "$app/Resources/choice-$index.png"
  done
  codesign --force --sign "${SIGN:--}" --options runtime "$APP_BUNDLE"
  codesign --verify --strict --deep "$APP_BUNDLE"
  echo "Wallpaper: $APP_BUNDLE"
}

case $what in
  frame) build_frame ;;
  saver) build_frame; build_saver ;;
  wallpaper) build_frame; build_wallpaper ;;
  all)
    build_frame
    build_saver
    if (( $(macos_major) >= 26 )); then build_wallpaper; else echo "Skipped the wallpaper extension: it needs macOS 26 or later."; fi
    ;;
esac
