#!/usr/bin/env bash
# Builds the Linux release packages (Milestone 6):
#   dist/abtf-<version>-linux-arm64.tar.gz   (Raspberry Pi 500 / any 64-bit ARM Linux)
#   dist/abtf-<version>-linux-x86_64.tar.gz  (64-bit PC Linux, with --x86_64 or --x86_64-only)
#   dist/abtf_<version>_arm64.deb             (one-click install on Raspberry Pi OS, 1.0.0)
#   dist/abtf_<version>_amd64.deb             (one-click install on Ubuntu, Mint, Debian..., 1.2.0)
#                                             (the .debs are built by package_deb.sh when
#                                              dpkg-deb is present)
#
# Each package holds the game as one self-contained executable, an icon,
# install.sh / uninstall.sh, the install guide, licences (LICENSING.md, LICENSE.txt
# (MIT) and LICENSE-ASSETS.txt (CC BY 4.0) for the game, LICENSES.md for its
# assets, THIRDPARTY_LICENSES.txt for Godot and its libraries) and the changelog.
# Needs Godot 4.7.2 and its export templates on this machine:
#   GODOT=/path/to/godot tools/release/package_linux.sh                 # Pi only
#   GODOT=/path/to/godot tools/release/package_linux.sh --x86_64        # Pi and PC
#   GODOT=/path/to/godot tools/release/package_linux.sh --x86_64-only   # PC only

set -euo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
GODOT="${GODOT:-godot}"
VERSION="$(grep -m1 '^config/version' "$ROOT/project.godot" | cut -d'"' -f2)"
DIST="$ROOT/dist"
GODOT_VER="$(tr -d '[:space:]' < "$ROOT/tools/pi/GODOT_VERSION")"
THIRDPARTY="$ROOT/docs/THIRDPARTY_LICENSES.txt"

# The third-party notices must match the engine built into the executable.
if ! grep -q "Godot Engine ${GODOT_VER}-stable - MIT" "$THIRDPARTY" 2>/dev/null; then
	echo "docs/THIRDPARTY_LICENSES.txt is missing or not for Godot $GODOT_VER." >&2
	echo "Run tools/release/update_thirdparty_licenses.sh first." >&2
	exit 1
fi

case "${1:-}" in
	"") targets=("arm64|Linux ARM64 (Pi 500)") ;;
	--x86_64) targets=("arm64|Linux ARM64 (Pi 500)" "x86_64|Linux x86_64 (desktop)") ;;
	--x86_64-only) targets=("x86_64|Linux x86_64 (desktop)") ;;
	*) echo "usage: package_linux.sh [--x86_64 | --x86_64-only]" >&2; exit 1 ;;
esac

echo "A Bridge Too Far $VERSION: building release packages"
"$GODOT" --version
mkdir -p "$DIST"
for t in "${targets[@]}"; do
	arch="${t%%|*}"
	preset="${t#*|}"
	name="abtf-$VERSION-linux-$arch"
	stage="$DIST/$name"
	rm -rf "$stage" "$DIST/$name.tar.gz"
	mkdir -p "$stage"
	echo "--- $preset -> $name"
	"$GODOT" --headless --path "$ROOT" --export-release "$preset" "$stage/abtf" >/dev/null
	chmod +x "$stage/abtf"
	cp "$ROOT/tools/release/install.sh" "$ROOT/tools/release/uninstall.sh" "$stage/"
	chmod +x "$stage/install.sh" "$stage/uninstall.sh"
	cp "$ROOT/tools/pi/icon_run.png" "$stage/abtf.png"
	# The Pi guide for arm64, the PC Linux guide (1.2.0) for x86_64.
	if [ "$arch" = x86_64 ]; then
		cp "$ROOT/docs/INSTALL_LINUX.md" "$stage/INSTALL.md"
	else
		cp "$ROOT/docs/INSTALL.md" "$stage/INSTALL.md"
	fi
	cp "$ROOT/docs/LICENSES.md" "$stage/LICENSES.md"
	cp "$ROOT/LICENSING.md" "$stage/LICENSING.md"
	cp "$ROOT/LICENSE" "$stage/LICENSE.txt"
	cp "$ROOT/LICENSE-ASSETS.txt" "$stage/LICENSE-ASSETS.txt"
	cp "$THIRDPARTY" "$stage/THIRDPARTY_LICENSES.txt"
	cp "$ROOT/docs/CHANGELOG.md" "$stage/CHANGELOG.md"
	echo "$VERSION" > "$stage/VERSION"
	(cd "$DIST" && tar -czf "$name.tar.gz" "$name")
	(cd "$DIST" && sha256sum "$name.tar.gz" > "$name.tar.gz.sha256")
	ls -l "$DIST/$name.tar.gz"
	if command -v dpkg-deb >/dev/null 2>&1; then
		"$ROOT/tools/release/package_deb.sh" "$stage"
	else
		echo "dpkg-deb not found: skipping the .deb for $arch" >&2
	fi
done
echo "Done. Packages are in $DIST"
