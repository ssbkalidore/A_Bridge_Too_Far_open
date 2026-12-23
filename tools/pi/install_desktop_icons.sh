#!/usr/bin/env bash
# One-time setup on the Raspberry Pi 500: installs the pinned Godot engine
# and puts "ABTF Update" and "ABTF Run" icons on the desktop and in the
# Games menu. Safe to run again; it only fills in what is missing.

set -u
source "$(dirname "$(readlink -f "$0")")/common.sh"

echo "=== A Bridge Too Far: Pi setup ==="
if [ "$(uname -m)" != "aarch64" ]; then
	echo "Warning: this is not 64-bit Raspberry Pi OS (uname -m says $(uname -m))."
fi

# Let git use the GitHub login from 'gh auth login' for future updates.
if command -v gh >/dev/null 2>&1; then
	if gh auth status >/dev/null 2>&1; then
		gh auth setup-git >/dev/null 2>&1 && echo "GitHub login found and linked to git."
	else
		echo "Not logged in to GitHub yet. Starting the login (choose GitHub.com, HTTPS, browser)."
		gh auth login --hostname github.com --git-protocol https --web && gh auth setup-git
	fi
fi

if [ ! -d "$GAME_DIR/.git" ]; then
	echo "Game folder $GAME_DIR is missing. Clone it first (see docs/BUILD_PI500.md)."
	exit 1
fi

ensure_godot || exit 1

SCRIPTS="$GAME_DIR/tools/pi"
chmod +x "$SCRIPTS"/*.sh

write_desktop() { # file name comment exec icon terminal
	cat > "$1" <<DESKTOP
[Desktop Entry]
Type=Application
Version=1.0
Name=$2
Comment=$3
Exec=$4
Icon=$5
Terminal=$6
Categories=Game;
StartupNotify=false
DESKTOP
	chmod +x "$1"
}

APPS="$HOME/.local/share/applications"
DESK="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")"
mkdir -p "$APPS" "$DESK"
for dir in "$APPS" "$DESK"; do
	write_desktop "$dir/abtf-update.desktop" "ABTF Update" "Download the newest A Bridge Too Far from GitHub" \
		"bash $SCRIPTS/update_game.sh" "$SCRIPTS/icon_update.png" true
	write_desktop "$dir/abtf-run.desktop" "ABTF Run" "Play A Bridge Too Far: River Assault" \
		"bash $SCRIPTS/run_game.sh" "$SCRIPTS/icon_run.png" false
done
# Mark the desktop launchers as trusted where the file manager supports it.
for f in "$DESK"/abtf-*.desktop; do
	gio set "$f" metadata::trusted true 2>/dev/null || true
done

# The Pi desktop (pcmanfm) asks "Execute / Open?" for launchers unless
# quick_exec is on. Turn it on so a double-click just runs the icon.
LIBFM="$HOME/.config/libfm/libfm.conf"
mkdir -p "$(dirname "$LIBFM")"
if [ ! -f "$LIBFM" ]; then
	printf '[config]\nquick_exec=1\n' > "$LIBFM"
elif grep -q '^quick_exec=' "$LIBFM"; then
	sed -i 's/^quick_exec=.*/quick_exec=1/' "$LIBFM"
elif grep -q '^\[config\]' "$LIBFM"; then
	sed -i 's/^\[config\]/[config]\nquick_exec=1/' "$LIBFM"
else
	printf '\n[config]\nquick_exec=1\n' >> "$LIBFM"
fi

echo
echo "Done. The desktop now has two icons:"
echo "  ABTF Update - double-click to get the newest version from GitHub"
echo "  ABTF Run    - double-click to play (fullscreen; Esc pauses, QUIT in the menu exits)"
echo "They are also in the main menu under Games."
echo "If the icons don't appear, log out and back in."
