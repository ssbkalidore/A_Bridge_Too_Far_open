#!/usr/bin/env bash
# Removes A Bridge Too Far installed by install.sh. Your records, high
# scores and options are kept unless you add --delete-saves.
set -eu
DEST="$HOME/.local/share/abtf"
DESK="$(xdg-user-dir DESKTOP 2>/dev/null || echo "$HOME/Desktop")"
rm -f "$HOME/.local/bin/abtf" "$HOME/.local/share/applications/abtf.desktop" "$DESK/abtf.desktop"
rm -rf "$DEST"
echo "A Bridge Too Far removed."
# Godot writes ':' in the game's name as '-' in the folder name.
SAVES="$HOME/.local/share/godot/app_userdata/A Bridge Too Far- River Assault"
if [ "${1:-}" = "--delete-saves" ]; then
	rm -rf "$SAVES"
	echo "Saves deleted."
else
	echo "Your saves are still in: $SAVES"
fi
