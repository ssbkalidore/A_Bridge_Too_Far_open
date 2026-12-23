#!/usr/bin/env bash
# Shared settings for the Raspberry Pi helper scripts. Sourced, not run.

GAME_DIR="${ABTF_GAME_DIR:-$HOME/A_Bridge_Too_Far_open}"
GODOT_DIR="${ABTF_GODOT_DIR:-$HOME/godot}"

# The engine version the project is pinned to (read from the checkout so an
# update can move the pin).
godot_version() {
	local f="$GAME_DIR/tools/pi/GODOT_VERSION"
	if [ -f "$f" ]; then tr -d ' \n\r' < "$f"; else echo "4.7.2"; fi
}

godot_bin() {
	echo "$GODOT_DIR/Godot_v$(godot_version)-stable_linux.arm64"
}

# Downloads the pinned Godot build if it is missing. Godot releases are
# public, so no login is needed for this.
ensure_godot() {
	local bin ver zip url
	bin="$(godot_bin)"
	[ -x "$bin" ] && return 0
	ver="$(godot_version)"
	zip="Godot_v${ver}-stable_linux.arm64.zip"
	url="https://github.com/godotengine/godot/releases/download/${ver}-stable/${zip}"
	echo "Downloading Godot ${ver} (about 70 MB)..."
	mkdir -p "$GODOT_DIR"
	if ! curl -fL --progress-bar -o "$GODOT_DIR/$zip" "$url"; then
		echo "Could not download Godot from $url"
		return 1
	fi
	unzip -o -q "$GODOT_DIR/$zip" -d "$GODOT_DIR" && rm -f "$GODOT_DIR/$zip"
	chmod +x "$bin"
	echo "Godot ${ver} installed."
}

pause_before_close() {
	echo
	read -r -p "Press Enter to close this window." _ || true
}
