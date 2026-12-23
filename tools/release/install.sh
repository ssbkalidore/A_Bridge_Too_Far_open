#!/usr/bin/env bash
# Installs A Bridge Too Far: River Assault for the current user (no sudo).
# Run it from the unpacked folder:  ./install.sh
#
#   game        ~/.local/share/abtf/
#   command     ~/.local/bin/abtf
#   menu entry  Games > A Bridge Too Far (and an icon on the desktop)
#
# Saves (records, high scores, options) live in
# ~/.local/share/godot/app_userdata/A Bridge Too Far- River Assault/
# and are kept when you install a newer version or uninstall.

set -eu
HERE="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
DEST="$HOME/.local/share/abtf"
BIN="$HOME/.local/bin"
APPS="$HOME/.local/share/applications"
DESK="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")"

if [ ! -x "$HERE/abtf" ]; then
	echo "The game file 'abtf' is missing next to install.sh. Unpack the whole package first."
	exit 1
fi
case "$(uname -m)" in
	aarch64|arm64) here_arch=arm64 ;;
	*) here_arch="$(uname -m)" ;;
esac
pkg_arch="$(basename "$HERE" | sed -n 's/.*-linux-//p')"
if [ -n "$pkg_arch" ] && [ "$pkg_arch" != "$here_arch" ]; then
	echo "Warning: this package is for $pkg_arch but this computer is $here_arch."
fi

echo "Installing A Bridge Too Far $(cat "$HERE/VERSION" 2>/dev/null) to $DEST"
mkdir -p "$DEST" "$BIN" "$APPS" "$DESK"
cp "$HERE/abtf" "$DEST/abtf.new"
mv -f "$DEST/abtf.new" "$DEST/abtf"
chmod +x "$DEST/abtf"
for f in abtf.png INSTALL.md LICENSING.md LICENSE.txt LICENSE-ASSETS.txt LICENSES.md THIRDPARTY_LICENSES.txt CHANGELOG.md VERSION uninstall.sh; do
	[ -f "$HERE/$f" ] && cp "$HERE/$f" "$DEST/"
done
chmod +x "$DEST/uninstall.sh" 2>/dev/null || true

# Launcher: fullscreen (until the player picks a window with F11 or Options,
# which the game remembers over this flag since 0.27.0), and GLES on the Pi (its GPU has OpenGL ES 3.1, not
# desktop OpenGL 3.3). The last run's output goes to ~/abtf-last-run.log.
cat > "$DEST/abtf-launch.sh" <<'LAUNCH'
#!/usr/bin/env bash
DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
driver=opengl3
case "$(uname -m)" in aarch64|arm64) driver=opengl3_es ;; esac
exec "$DIR/abtf" --rendering-driver "$driver" --fullscreen "$@" > "$HOME/abtf-last-run.log" 2>&1
LAUNCH
chmod +x "$DEST/abtf-launch.sh"
ln -sf "$DEST/abtf-launch.sh" "$BIN/abtf"

for dir in "$APPS" "$DESK"; do
	cat > "$dir/abtf.desktop" <<DESKTOP
[Desktop Entry]
Type=Application
Version=1.0
Name=A Bridge Too Far
Comment=Top-down river assault arcade game
Exec=$DEST/abtf-launch.sh
Icon=$DEST/abtf.png
Terminal=false
Categories=Game;ArcadeGame;
StartupNotify=false
DESKTOP
	chmod +x "$dir/abtf.desktop"
done
gio set "$DESK/abtf.desktop" metadata::trusted true 2>/dev/null || true
# Raspberry Pi desktop: run launchers on double-click without asking.
LIBFM="$HOME/.config/libfm/libfm.conf"
if [ -d "$HOME/.config/libfm" ] || command -v pcmanfm >/dev/null 2>&1; then
	mkdir -p "$(dirname "$LIBFM")"
	if [ ! -f "$LIBFM" ]; then
		printf '[config]\nquick_exec=1\n' > "$LIBFM"
	elif grep -q '^quick_exec=' "$LIBFM"; then
		sed -i 's/^quick_exec=.*/quick_exec=1/' "$LIBFM"
	elif grep -q '^\[config\]' "$LIBFM"; then
		sed -i 's/^\[config\]/[config]\nquick_exec=1/' "$LIBFM"
	fi
fi

echo
echo "Installed. Start it from the desktop icon, from Games > A Bridge Too Far,"
echo "or by typing: abtf   (a new terminal may be needed the first time)."
echo "To remove it later: ~/.local/share/abtf/uninstall.sh"
