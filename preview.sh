#!/bin/bash
# Opens the scene in a browser, with controls for time, speed and the lock/unlock easing.
#
#   ./preview.sh           serves this folder on localhost and reloads the scene every time
#                          Scene/Scene.glsl is saved (needs python3, which macOS has)
#   ./preview.sh --static  opens build/preview.html as a file, without reloading
#
# Settings in scene.conf are read when this starts; restart it after changing them.
set -euo pipefail
source "$(dirname "$0")/Engine/lib.sh"
generate
build_preview
show() { if command -v open >/dev/null; then open "$1"; elif command -v xdg-open >/dev/null; then xdg-open "$1"; else echo "Open $1"; fi; }

if [[ ${1:-} != --static ]] && command -v python3 >/dev/null; then
  PORT=${PORT:-8642}
  url="http://localhost:$PORT/build/preview.html"
  echo "Live preview: $url   (Ctrl-C to stop)"
  (sleep 1; show "$url") &
  cd "$ROOT" && exec python3 -m http.server "$PORT" --bind 127.0.0.1
else
  show "$BUILD/preview.html"
fi
