#!/usr/bin/env bash
# "Run" desktop icon: starts the game fullscreen from the local copy.
# Extra arguments are passed to Godot, e.g. run_game.sh -- --bench

source "$(dirname "$(readlink -f "$0")")/common.sh"

LOG="$HOME/abtf-last-run.log"
bin="$(godot_bin)"
if [ ! -x "$bin" ]; then
	# Missing engine (for example the pinned version changed): fetch it in a
	# terminal so progress is visible.
	exec x-terminal-emulator -e bash -c "source '$GAME_DIR/tools/pi/common.sh'; ensure_godot && echo 'Now double-click Run again.'; pause_before_close"
fi
cd "$GAME_DIR" || exit 1
# The Pi's V3D driver offers OpenGL ES 3.1 but not desktop OpenGL 3.3, so ask
# for GLES directly instead of failing over (avoids a start-up error line).
"$bin" --path "$GAME_DIR" --rendering-driver opengl3_es --fullscreen "$@" > "$LOG" 2>&1
