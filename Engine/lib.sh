# Shared by build.sh, install.sh, uninstall.sh and preview.sh. Reads scene.conf, checks it,
# and derives every name from it. Sourced, not run.

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
ENGINE="$ROOT/Engine"
BUILD="$ROOT/build"
LSREGISTER=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister

die() { echo "$*" >&2; exit 1; }

[[ -f "$ROOT/scene.conf" ]] || die "No scene.conf in $ROOT"
# shellcheck source=/dev/null
source "$ROOT/scene.conf"

# ---- check scene.conf ----
[[ "${SLUG:-}" =~ ^[A-Za-z][A-Za-z0-9]*$ ]] || die "scene.conf: SLUG must be letters and digits, starting with a letter."
[[ "${ID:-}" =~ ^[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)+$ ]] || die "scene.conf: ID must look like local.myscene."
for var in NAME DESCRIPTION; do
  [[ -n "${!var:-}" ]] || die "scene.conf: $var is empty."
  [[ "${!var}" != *[\"\\\<\>\&/]* ]] || die "scene.conf: $var may not contain \" \\ < > & or /."
done
for var in LOOP_SECONDS START_TIME TILE_TIME EASE_IN EASE_OUT; do
  [[ "${!var:-}" =~ ^[0-9]+(\.[0-9]+)?$ ]] || die "scene.conf: $var must be a number."
done
awk "BEGIN { exit !($LOOP_SECONDS > 0 && $EASE_IN >= 0.1 && $EASE_OUT >= 0.1) }" \
  || die "scene.conf: LOOP_SECONDS must be above 0, EASE_IN and EASE_OUT at least 0.1."
[[ "${DESKTOP:-hold}" == hold || "${DESKTOP:-hold}" == move || "${DESKTOP:-hold}" == saver || "${DESKTOP:-hold}" == lock ]] || die "scene.conf: DESKTOP must be hold, move, lock or saver."
DESKTOP=${DESKTOP:-hold}
PHASES=${PHASES:-}

# ---- names ----
KEY=${KEY:-$(printf '%s' "$SLUG" | tr '[:upper:]' '[:lower:]')}   # the Settings choice ID
[[ "$KEY" =~ ^[a-z0-9][a-z0-9-]*$ ]] || die "scene.conf: KEY must be lowercase letters, digits and hyphens."
APP_ID="$ID.wallpaper"              # the carrier app; also the log subsystem
EXT_ID="$APP_ID.extension"          # the wallpaper extension; its sandbox container has this name
SAVER_ID="$ID.saver"
EXT_EXEC="${SLUG}Wallpaper"         # process name of the extension, for killall and log
APP_BUNDLE="$BUILD/$NAME.app"
SAVER_BUNDLE="$BUILD/$SLUG.saver"
DEST_APP="$HOME/Applications/$NAME.app"
DEST_SAVER="$HOME/Library/Screen Savers/$SLUG.saver"

macos_major() { sw_vers -productVersion | cut -d. -f1; }
on_mac() { [[ "$(uname)" == Darwin ]]; }
decimal() { awk -v x="$1" 'BEGIN { printf "%.3f", x }'; }   # 600 -> 600.000: a float in C, Metal, GLSL and Swift

# ---- generated sources, from scene.conf and Scene/Scene.glsl ----
generate() {
  mkdir -p "$BUILD/gen"
  cat > "$BUILD/gen/SceneConfig.h" <<E
// Written by build.sh from scene.conf. Do not edit; edit scene.conf.
#define SCENE_NAME "$NAME"
#define SCENE_KEY "$KEY"
#define SCENE_APP_ID "$APP_ID"
#define SCENE_DESCRIPTION "$DESCRIPTION"
#define SCENE_BUILD "$(date +%Y%m%d%H%M%S)"
#define SCENE_LOOP_SECONDS $(decimal "$LOOP_SECONDS")
#define SCENE_START_TIME $(decimal "$START_TIME")
#define SCENE_TILE_TIME $(decimal "$TILE_TIME")
#define SCENE_EASE_IN $(decimal "$EASE_IN")
#define SCENE_EASE_OUT $(decimal "$EASE_OUT")
#define SCENE_LOCK_MOTION $([[ $DESKTOP == lock ]] && echo 1 || echo 0)
#define SCENE_SAVER_ONLY $([[ $DESKTOP == saver ]] && echo 1 || echo 0)
#define SCENE_DESKTOP_MOVES $([[ $DESKTOP == move ]] && echo 1 || echo 0)
E
  if [[ -f "$ROOT/Scene/Motion/Palma.metal" ]]; then
    {
      echo "#define LOOP_SECONDS $(decimal "$LOOP_SECONDS")"
      (cd "$ROOT" && sed '/^#include "Traffic.metal"/{
        r Scene/Motion/Traffic.metal
        d
      }
      /^#include "Canal.metal"/{
        r Scene/Motion/Canal.metal
        r Scene/Motion/Boats.metal
        d
      }' "$ROOT/Scene/Motion/Palma.metal")
      cat "$ROOT/Scene/Marina/Marina.metal"
    } > "$BUILD/gen/Scene.metal"
    return
  fi
  # One Metal source. The #line directives make compile errors point at Scene.glsl's own lines.
  {
    cat "$ENGINE/Shaders/Prelude.metal"
    echo "#define LOOP_SECONDS $(decimal "$LOOP_SECONDS")"
    echo '#line 1 "Scene.glsl"'
    cat "$ROOT/Scene/Scene.glsl"
    echo
    echo '#line 1 "Kernel.metal"'
    cat "$ENGINE/Shaders/Kernel.metal"
  } > "$BUILD/gen/Scene.metal"
}

# The browser preview: one self-contained HTML file with the scene and settings inlined.
build_preview() {
  if [[ -f "$ROOT/Scene/Motion/Palma.metal" ]]; then
    cat > "$BUILD/preview.html" <<'HTML'
<!doctype html><meta charset="utf-8"><title>Palma Motel & Marina</title>
<style>body{margin:0;background:#101018}video{width:100vw;height:100vh;display:block}nav{position:fixed;top:18px;left:50%;transform:translateX(-50%);display:flex;padding:4px;background:#17151cee;border-radius:22px}button{appearance:none;border:none;background:none;color:white;font:14px system-ui;padding:7px 16px;border-radius:20px;white-space:nowrap}button[aria-pressed=true]{background:#feab89;color:#211919}</style>
<video autoplay loop muted controls playsinline></video>
<nav><button>Palma Motel</button><button>Marina</button><button>Random on Play</button></nav>
<script>
const video=document.querySelector('video'),buttons=[...document.querySelectorAll('button')];
function play(i){
 buttons.forEach((b,j)=>b.setAttribute('aria-pressed',i===j));
 video.src='../Renders/'+((i===2?Math.random()<.5:i===1)?'Marina':'Palma')+'.mp4';
 video.play();
}
buttons.forEach((b,i)=>b.onclick=()=>play(i));play(0);
</script>
HTML
    return
  fi
  local phases="" item label at
  local IFS=','
  for item in $PHASES; do
    label=${item%@*}; at=${item##*@}
    label="${label#"${label%%[![:space:]]*}"}"; label="${label%"${label##*[![:space:]]}"}"
    [[ "$at" =~ ^[0-9]+(\.[0-9]+)?$ && -n "$label" && "$label" != *[\"\\\<\>\&]* ]] \
      || die "scene.conf: PHASES entries look like \"Sunset@150\" (got \"$item\")."
    phases+="${phases:+,}{\"label\":\"$label\",\"t\":$at}"
  done
  unset IFS
  local config="{\"name\":\"$NAME\",\"loop\":$LOOP_SECONDS,\"start\":$START_TIME,\"tile\":$TILE_TIME,\"easeIn\":$EASE_IN,\"easeOut\":$EASE_OUT,\"desktop\":\"$DESKTOP\",\"phases\":[$phases]}"
  awk -v config="$config" -v scene="$ROOT/Scene/Scene.glsl" '
    /^\/\*SCENE\*\/$/ { while ((getline line < scene) > 0) print line; next }
    /\/\*CONFIG\*\// { sub(/\/\*CONFIG\*\//, config) }
    { print }' "$ENGINE/Preview/template.html" > "$BUILD/preview.html"
}

# Info.plist: file, executable, identifier, package type, minimum macOS, extra keys
write_plist() {
  cat > "$1" <<XML
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleExecutable</key><string>$2</string>
  <key>CFBundleIdentifier</key><string>$3</string>
  <key>CFBundleName</key><string>$NAME</string>
  <key>CFBundleDisplayName</key><string>$NAME</string>
  <key>CFBundlePackageType</key><string>$4</string>
  <key>CFBundleShortVersionString</key><string>2.0</string>
  <key>CFBundleVersion</key><string>$(date +%Y%m%d%H%M)</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleSupportedPlatforms</key><array><string>MacOSX</string></array>
  <key>LSMinimumSystemVersion</key><string>$5</string>
  $6
</dict></plist>
XML
  plutil -lint -s "$1"
}
