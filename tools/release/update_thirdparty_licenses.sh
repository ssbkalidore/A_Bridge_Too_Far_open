#!/usr/bin/env bash
# Regenerates docs/THIRDPARTY_LICENSES.txt for the pinned Godot version
# (tools/pi/GODOT_VERSION). Run it again whenever the engine is upgraded;
# package_linux.sh refuses to build if the file is for another version.
#
# The file holds Godot's MIT licence and its COPYRIGHT.txt for that exact
# release tag: the copyright notices and full licence texts of every
# third-party library built into the engine and its export templates
# (FreeType, zlib, libpng, mbedTLS, ENet, Opus/Vorbis, HarfBuzz, ...).
# It is the same text Godot embeds and returns from
# Engine.get_copyright_info() / Engine.get_license_info().

set -euo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
VER="$(tr -d '[:space:]' < "$ROOT/tools/pi/GODOT_VERSION")"
BASE="https://raw.githubusercontent.com/godotengine/godot/${VER}-stable"
OUT="$ROOT/docs/THIRDPARTY_LICENSES.txt"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

curl -fsSL -o "$TMP/LICENSE.txt" "$BASE/LICENSE.txt"
curl -fsSL -o "$TMP/COPYRIGHT.txt" "$BASE/COPYRIGHT.txt"

{
	cat <<HEADER
A Bridge Too Far: River Assault - third-party licences
======================================================

The game's executable contains the Godot Engine ${VER}-stable and the
third-party libraries built into it. Their copyright notices and licences
are reproduced below, as required by those licences.

The game's own artwork, music, sound effects, font and level data are
original work by Upstairs Room Software; see LICENSING.md.

Godot Engine: https://godotengine.org/license
Source: https://github.com/godotengine/godot/tree/${VER}-stable


------------------------------------------------------------------------
Godot Engine ${VER}-stable - MIT licence (LICENSE.txt)
------------------------------------------------------------------------

HEADER
	cat "$TMP/LICENSE.txt"
	cat <<MID


------------------------------------------------------------------------
Godot Engine ${VER}-stable - third-party components (COPYRIGHT.txt)
------------------------------------------------------------------------

MID
	cat "$TMP/COPYRIGHT.txt"
} > "$OUT"
echo "Wrote $OUT ($(wc -l < "$OUT") lines) for Godot $VER-stable"
