#!/usr/bin/env bash
# shoot_store.sh — repeatable store screenshot capture for Little Lines.
# Reads tools/store_shots.json (sizes x langs x shot order), drives the game
# headless via tests/shoot_jobs.gd (JOB=store), and writes
# store_shots/<store>/<device>/NN_<shot>_<lang>.png.
#
# Usage: tools/shoot_store.sh [config] [outdir]
# Env:   ONLY="google_play/phone:en" to capture a single store/device/lang.
set -euo pipefail
cd "$(dirname "$0")/.."
source ~/tools/env.sh 2>/dev/null || true

CFG="${1:-tools/store_shots.json}"
OUT="${2:-store_shots}"

python3 - "$CFG" <<'PY' > /tmp/store_plan.tsv
import json, sys
c = json.load(open(sys.argv[1]))
for s in c["sizes"]:
    for lang in c["langs"]:
        print("\t".join([s["store"], s["device"], str(s["w"]), str(s["h"]), lang]))
PY

ORDER=$(python3 -c "import json;print(' '.join(json.load(open('$CFG'))['shot_order']))")

while IFS=$'\t' read -r store device w h lang; do
  if [ -n "${ONLY:-}" ] && [ "$ONLY" != "$store/$device:$lang" ]; then continue; fi
  dir="_store_${store}_${device}_${lang}"
  ar=0; [ "$lang" = "ar" ] && ar=1
  echo "== $store/$device ${w}x${h} $lang"
  AR=$ar JOB=store SHOT_W=$w SHOT_H=$h SHOT_DIR=$dir \
    timeout 240 xvfb-run -a -s "-screen 0 ${w}x${h}x24" "$GODOT" \
    --audio-driver Dummy --rendering-driver opengl3 --resolution "${w}x${h}" \
    --script tests/shoot_jobs.gd >/dev/null 2>&1 \
    || echo "WARN: capture failed for $store $device $lang"
  dest="$OUT/$store/$device"
  mkdir -p "$dest"
  i=0
  for shot in $ORDER; do
    i=$((i + 1))
    src="/tmp/shots${dir}/$(printf '%02d' "$i")_${shot#store_}.png"
    if [ -f "$src" ]; then
      cp "$src" "$dest/$(printf '%02d' "$i")_${shot#store_}_${lang}.png"
    else
      echo "WARN: missing $src"
    fi
  done
done < /tmp/store_plan.tsv

echo "done -> $OUT"
