#!/usr/bin/env bash
# Builds the one-click Debian package (1.0.0) from a staged release folder
# made by package_linux.sh:
#   dist/abtf_<version>_arm64.deb   (Raspberry Pi OS 64-bit: double-click to install)
#   dist/abtf_<version>_amd64.deb   (64-bit PC: Ubuntu, Linux Mint, Debian, Pop!_OS... 1.2.0)
#
#   tools/release/package_deb.sh dist/abtf-<version>-linux-arm64
#   tools/release/package_deb.sh dist/abtf-<version>-linux-x86_64
#
# What it installs (all removed again by the package manager):
#   game         /opt/abtf/abtf (one self-contained executable, Godot built in)
#   command      /usr/games/abtf (fullscreen launcher, GLES on ARM)
#   menu entry   /usr/share/applications/abtf.desktop  (Games > A Bridge Too Far)
#   icon         /usr/share/icons/hicolor/<size>/apps/abtf.png, /usr/share/pixmaps/abtf.png
#   licences     /usr/share/doc/abtf/ (copyright, THIRDPARTY_LICENSES.txt with the
#                Godot Engine licence, LICENSING.md, LICENSE.txt, LICENSE-ASSETS.txt, LICENSES.md, INSTALL.md, CHANGELOG.md.gz)
#
# Saves stay in each player's home folder,
# ~/.local/share/godot/app_userdata/A Bridge Too Far- River Assault/,
# the same place as the .tar.gz install, and are never touched by the package.

set -euo pipefail
ROOT="$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)"
STAGE="$(cd "${1:?usage: package_deb.sh <staged release folder>}" && pwd)"
VERSION="$(cat "$STAGE/VERSION")"
case "$(basename "$STAGE")" in
	*-linux-arm64) DEB_ARCH=arm64
		BUILT_FOR="Built for the Raspberry Pi 500 (64-bit Raspberry Pi OS)." ;;
	*-linux-x86_64) DEB_ARCH=amd64
		BUILT_FOR="Built for 64-bit PCs (Ubuntu, Linux Mint, Debian and others)." ;;
	*) echo "Cannot tell the architecture of $STAGE" >&2; exit 1 ;;
esac
DIST="$(dirname "$STAGE")"
NAME="abtf_${VERSION}_${DEB_ARCH}"
PKG="$DIST/deb-root-$DEB_ARCH"
MAINTAINER="${DEB_MAINTAINER:-Upstairs Room Software}"

rm -rf "$PKG" "$DIST/$NAME.deb"
mkdir -p "$PKG/DEBIAN" "$PKG/opt/abtf" "$PKG/usr/games" "$PKG/usr/share/applications" \
	"$PKG/usr/share/pixmaps" "$PKG/usr/share/doc/abtf"

# The game.
install -m 0755 "$STAGE/abtf" "$PKG/opt/abtf/abtf"
install -m 0644 "$STAGE/VERSION" "$PKG/opt/abtf/VERSION"

# Launcher: the same behaviour as install.sh's abtf-launch.sh.
cat > "$PKG/usr/games/abtf" <<'LAUNCH'
#!/bin/sh
# A Bridge Too Far: River Assault launcher. Fullscreen until the player
# picks a window (F11 or Options, remembered by the game), GLES on ARM
# (the Pi's GPU has OpenGL ES 3.1, not desktop OpenGL 3.3).
# The last run's output goes to ~/abtf-last-run.log for bug reports.
driver=opengl3
case "$(uname -m)" in aarch64|arm64) driver=opengl3_es ;; esac
exec /opt/abtf/abtf --rendering-driver "$driver" --fullscreen "$@" > "$HOME/abtf-last-run.log" 2>&1
LAUNCH
chmod 0755 "$PKG/usr/games/abtf"

cat > "$PKG/usr/share/applications/abtf.desktop" <<'DESKTOP'
[Desktop Entry]
Type=Application
Version=1.0
Name=A Bridge Too Far
GenericName=River Assault Arcade Game
Comment=Top-down river assault arcade game
Exec=/usr/games/abtf
Icon=abtf
Terminal=false
Categories=Game;ArcadeGame;
Keywords=arcade;shooter;river;plane;
StartupNotify=false
DESKTOP
chmod 0644 "$PKG/usr/share/applications/abtf.desktop"

# Icons: the 96 x 96 pixel-art icon, plus sharp (nearest-neighbour) sizes.
ICON="$STAGE/abtf.png"
install -m 0644 "$ICON" "$PKG/usr/share/pixmaps/abtf.png"
for size in 48 64 96 128 256; do
	dir="$PKG/usr/share/icons/hicolor/${size}x${size}/apps"
	mkdir -p "$dir"
	if [ "$size" = 96 ]; then
		install -m 0644 "$ICON" "$dir/abtf.png"
	elif python3 -c 'import PIL' 2>/dev/null; then
		python3 -I - "$ICON" "$dir/abtf.png" "$size" <<'PY'
import sys
from PIL import Image
src, dst, size = sys.argv[1], sys.argv[2], int(sys.argv[3])
Image.open(src).convert("RGBA").resize((size, size), Image.NEAREST).save(dst)
PY
		chmod 0644 "$dir/abtf.png"
	else
		rmdir "$dir"
	fi
done

# Documentation and licences (Debian keeps them in /usr/share/doc/<package>).
DOC="$PKG/usr/share/doc/abtf"
install -m 0644 "$STAGE/THIRDPARTY_LICENSES.txt" "$STAGE/LICENSES.md" "$STAGE/LICENSING.md" "$STAGE/LICENSE.txt" "$STAGE/LICENSE-ASSETS.txt" "$STAGE/INSTALL.md" "$DOC/"
gzip -9n < "$STAGE/CHANGELOG.md" > "$DOC/CHANGELOG.md.gz"
chmod 0644 "$DOC/CHANGELOG.md.gz"
cat > "$DOC/copyright" <<COPYRIGHT
Format: https://www.debian.org/doc/packaging-manuals/copyright-format/1.0/
Upstream-Name: A Bridge Too Far: River Assault
Upstream-Contact: $MAINTAINER

Files: *
Copyright: 2026 Upstairs Room Software
License: Expat and CC-BY-4.0 and other
 The game's code and level data are under the MIT (Expat) licence
 (/usr/share/doc/abtf/LICENSE.txt). Its designated open creative assets
 (sprites, sound effects, palette, font) are under CC BY 4.0
 (/usr/share/doc/abtf/LICENSE-ASSETS.txt). The game's name and branding,
 load screen, icons, music and river names are reserved and not licensed;
 the game may be played free of charge for personal enjoyment. Which part
 is under which licence: /usr/share/doc/abtf/LICENSING.md.

Files: opt/abtf/abtf
Copyright: 2014-present Godot Engine contributors
           2007-2014 Juan Linietsky, Ariel Manzur
License: Expat
 The executable contains the Godot Engine $(tr -d '[:space:]' < "$ROOT/tools/pi/GODOT_VERSION")-stable and the
 third-party libraries built into it. Their full copyright notices and
 licences are in /usr/share/doc/abtf/THIRDPARTY_LICENSES.txt.
COPYRIGHT
chmod 0644 "$DOC/copyright"

# Refresh the menu and icon caches; nothing in players' home folders is touched.
cat > "$PKG/DEBIAN/postinst" <<'POSTINST'
#!/bin/sh
set -e
if [ "$1" = "configure" ]; then
	command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q /usr/share/applications || true
	command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
fi
exit 0
POSTINST
cat > "$PKG/DEBIAN/postrm" <<'POSTRM'
#!/bin/sh
set -e
if [ "$1" = "remove" ] || [ "$1" = "purge" ]; then
	command -v update-desktop-database >/dev/null 2>&1 && update-desktop-database -q /usr/share/applications || true
	command -v gtk-update-icon-cache >/dev/null 2>&1 && gtk-update-icon-cache -q -t -f /usr/share/icons/hicolor || true
	[ -d /opt/abtf ] && rmdir --ignore-fail-on-non-empty /opt/abtf || true
fi
exit 0
POSTRM
chmod 0755 "$PKG/DEBIAN/postinst" "$PKG/DEBIAN/postrm"

SIZE_KB="$(du -sk --exclude=DEBIAN "$PKG" | cut -f1)"
cat > "$PKG/DEBIAN/control" <<CONTROL
Package: abtf
Version: $VERSION
Architecture: $DEB_ARCH
Maintainer: $MAINTAINER
Installed-Size: $SIZE_KB
Depends: libc6 (>= 2.28)
Section: games
Priority: optional
Description: A Bridge Too Far: River Assault - top-down river arcade game
 Fly a fighter plane up eight rivers, dodge fire, keep your fuel up and
 bring down the bridges. Solo Flight, a two-player split-screen River Race
 and a championship, with keyboard and gamepad support.
 .
 $BUILT_FOR
 Start it from Games > A Bridge Too Far, or type abtf in a terminal.
 Saves are kept in your home folder and survive updates and removal.
CONTROL
(cd "$PKG" && find . -type f ! -path './DEBIAN/*' -printf '%P\0' | sort -z | xargs -0 md5sum) > "$PKG/DEBIAN/md5sums"
chmod 0644 "$PKG/DEBIAN/control" "$PKG/DEBIAN/md5sums"

dpkg-deb --root-owner-group -Zxz --build "$PKG" "$DIST/$NAME.deb" >/dev/null
rm -rf "$PKG"
(cd "$DIST" && sha256sum "$NAME.deb" > "$NAME.deb.sha256")
ls -l "$DIST/$NAME.deb"
