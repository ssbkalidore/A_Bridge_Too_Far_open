#!/usr/bin/env bash
# Builds assets/icon/abtf.ico (1.1.0), the Windows program icon, from the
# 96 x 96 pixel-art launcher icon tools/pi/icon_run.png. Large sizes are
# scaled with hard pixel edges; the small taskbar sizes are smoothed so the
# plane still reads at 16 and 24 pixels. Needs ImageMagick (convert).
#   tools/release/make_windows_icon.sh

set -euo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
SRC="$ROOT/tools/pi/icon_run.png"
OUT="$ROOT/assets/icon/abtf.ico"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for s in 256 192 128 96 64; do
	convert "$SRC" -filter point -resize "${s}x${s}" "PNG32:$TMP/$s.png"
done
for s in 48 32 24 16; do
	convert "$SRC" -filter Lanczos -resize "${s}x${s}" "PNG32:$TMP/$s.png"
done
mkdir -p "$(dirname "$OUT")"
convert "$TMP"/{256,192,128,96,64,48,32,24,16}.png "$OUT"
echo "Wrote $OUT"
