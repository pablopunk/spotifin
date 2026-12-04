#!/usr/bin/env bash
# Usage: render.sh <dir with duo-open.png duo-split.png duo-closed.png duo-coverflow.png> <output dir>
set -euo pipefail
SHOTS="$(cd "$1" && pwd)"; OUT="$(mkdir -p "$2" && cd "$2" && pwd)"
HERE="$(cd "$(dirname "$0")" && pwd)"
HUB="$(ls -d "$HOME"/.t3/tools/expo-device-hub/*/node_modules/expo-device-hub/dist/client | sort -V | tail -1)"
WORK="$(mktemp -d)"; mkdir -p "$WORK/out"
trap 'kill "${SERVER:-}" 2>/dev/null; agent-browser --session duo-mockups close >/dev/null 2>&1 || true' EXIT

cp "$HUB"/assets/_@expo/hub-client/models/iphone-duo.*.glb "$WORK/duo.glb"
BUNDLE="$(ls "$HUB"/_expo/static/js/web/index-*.js | head -1)"
grep -m1 '_e.createFlexDeformer=' "$BUNDLE" > "$WORK/deformer-module.js"
MODULE_ID="$(grep -o '},[0-9]*,\[\]);$' "$WORK/deformer-module.js" | tr -dc '0-9')"
sed "s/metroModules\[332\]/metroModules[$MODULE_ID]/" "$HERE/render.html" > "$WORK/index.html"
cp "$HERE/server.py" "$WORK/"; cp "$SHOTS"/duo-*.png "$WORK/"

python3 -I "$WORK/server.py" & SERVER=$!
sleep 1

render() {
  agent-browser --session duo-mockups open "http://127.0.0.1:8193/index.html?w=2400&h=1800&$1" >/dev/null
  for _ in $(seq 1 40); do
    title="$(agent-browser --session duo-mockups eval 'document.title' 2>&1 | tail -1)"
    case "$title" in *done*) return 0 ;; *error*) echo "$title" >&2; return 1 ;; esac
    sleep 1
  done
  echo "timed out: $1" >&2; return 1
}

render "tex=duo-open.png&angle=180&yaw=-22&pitch=8&dist=0.36&out=open.png"
render "tex=duo-split.png&angle=120&yaw=18&pitch=14&dist=0.34&out=split.png"
render "tex=duo-closed.png&display=cover&angle=0&yaw=200&pitch=8&dist=0.3&out=closed.png"
render "tex=duo-coverflow.png&display=cover&angle=0&yaw=200&pitch=8&roll=90&rot=1&dist=0.3&out=coverflow.png"

for pose in open split closed coverflow; do
  magick "$WORK/out/$pose.png" -trim +repage -bordercolor none -border 24 -resize '1200x900>' -strip "PNG32:$OUT/duo-$pose.png"
done
echo "$OUT"
