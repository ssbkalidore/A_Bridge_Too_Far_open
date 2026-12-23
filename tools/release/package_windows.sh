#!/usr/bin/env bash
# Builds the Windows release package (1.1.0):
#   dist/abtf-<version>-windows-x86_64.zip   (Windows 10 / 11, 64-bit)
#
# The zip holds one folder, "A Bridge Too Far <version>", with the game as
# one self-contained "A Bridge Too Far.exe" (Godot engine and game data
# built in, program icon and version details set) plus README.txt (the
# Windows install guide), the licences and the changelog. Nothing to
# install: extract it and double-click the exe. Saves go to the usual
# Godot folder, %APPDATA%\Godot\app_userdata\A Bridge Too Far- River Assault\.
#
# Needs Godot 4.7.2 and its Windows export templates on this machine (Linux
# is fine; no Windows tools are needed):
#   GODOT=/path/to/godot tools/release/package_windows.sh
#   GODOT=/path/to/godot tools/release/package_windows.sh --signed
#
# Code signing: when signing is set up (tools/release/signing.env, see
# docs/CODE_SIGNING.md) the exe is signed before it is zipped, so Smart App
# Control and SmartScreen show the publisher. Without it the package is
# built unsigned with a warning; --signed (or ABTF_REQUIRE_SIGNING=1) makes
# that an error instead, for real releases.

set -euo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
GODOT="${GODOT:-godot}"
VERSION="$(grep -m1 '^config/version' "$ROOT/project.godot" | cut -d'"' -f2)"
DIST="$ROOT/dist"
GODOT_VER="$(tr -d '[:space:]' < "$ROOT/tools/pi/GODOT_VERSION")"
THIRDPARTY="$ROOT/docs/THIRDPARTY_LICENSES.txt"
PRESET="Windows x86_64"
REQUIRE_SIGNING="${ABTF_REQUIRE_SIGNING:-0}"
for arg in "$@"; do
	case "$arg" in
		--signed) REQUIRE_SIGNING=1 ;;
		*) echo "usage: $0 [--signed]" >&2; exit 1 ;;
	esac
done

if ! grep -q "Godot Engine ${GODOT_VER}-stable - MIT" "$THIRDPARTY" 2>/dev/null; then
	echo "docs/THIRDPARTY_LICENSES.txt is missing or not for Godot $GODOT_VER." >&2
	echo "Run tools/release/update_thirdparty_licenses.sh first." >&2
	exit 1
fi
# The exe's file and product version must match the game's version.
if ! grep -q "^application/file_version=\"${VERSION}.0\"" "$ROOT/export_presets.cfg"; then
	echo "export_presets.cfg: set application/file_version and product_version" >&2
	echo "of \"$PRESET\" to \"${VERSION}.0\" first." >&2
	exit 1
fi

# Text files get Windows line endings so every editor shows them properly.
crlf() { sed 's/\r*$/\r/' "$1" > "$2"; }

name="abtf-$VERSION-windows-x86_64"
folder="A Bridge Too Far $VERSION"
work="$DIST/$name"
stage="$work/$folder"
rm -rf "$work" "$DIST/$name.zip" "$DIST/$name.zip.sha256"
mkdir -p "$stage"

echo "A Bridge Too Far $VERSION: building the Windows package"
"$GODOT" --version
"$GODOT" --headless --path "$ROOT" --export-release "$PRESET" "$stage/A Bridge Too Far.exe" >/dev/null
[ -s "$stage/A Bridge Too Far.exe" ] || { echo "Export failed" >&2; exit 1; }
# Sign before anything else touches the exe. The game data sits in the
# exe's "pck" section, which the signature covers and Godot still finds.
sign_rc=0
"$ROOT/tools/release/sign_windows.sh" "$stage/A Bridge Too Far.exe" || sign_rc=$?
if [ "$sign_rc" -eq 3 ]; then
	if [ "$REQUIRE_SIGNING" = 1 ]; then
		echo "Signing is required but not set up; see docs/CODE_SIGNING.md" >&2
		exit 1
	fi
	echo "WARNING: building an UNSIGNED package. Smart App Control will block it." >&2
elif [ "$sign_rc" -ne 0 ]; then
	echo "Signing failed" >&2
	exit 1
fi
crlf "$ROOT/docs/INSTALL_WINDOWS.md" "$stage/README.txt"
crlf "$ROOT/docs/LICENSES.md" "$stage/LICENSES.txt"
crlf "$ROOT/LICENSING.md" "$stage/LICENSING.txt"
crlf "$ROOT/LICENSE" "$stage/LICENSE.txt"
crlf "$ROOT/LICENSE-ASSETS.txt" "$stage/LICENSE-ASSETS.txt"
crlf "$THIRDPARTY" "$stage/THIRDPARTY_LICENSES.txt"
crlf "$ROOT/docs/CHANGELOG.md" "$stage/CHANGELOG.txt"
printf '%s\r\n' "$VERSION" > "$stage/VERSION.txt"
touch -d "@$(git -C "$ROOT" log -1 --format=%ct 2>/dev/null || date +%s)" "$stage"/*
(cd "$work" && zip -q -r -9 -X "$DIST/$name.zip" "$folder")
(cd "$DIST" && sha256sum "$name.zip" > "$name.zip.sha256")
ls -l "$DIST/$name.zip"
echo "Done. Package is in $DIST"
