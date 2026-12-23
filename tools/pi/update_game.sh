#!/usr/bin/env bash
# "Update" desktop icon: fetches the newest game from GitHub.
# Safe to run any time; it never deletes your work and stops if anything
# looks unusual.

source "$(dirname "$(readlink -f "$0")")/common.sh"

echo "=== A Bridge Too Far: update ==="
cd "$GAME_DIR" || { echo "Game folder $GAME_DIR not found. Run the setup again."; pause_before_close; exit 1; }

if ! git fetch --prune origin; then
	echo
	echo "Could not reach GitHub. Check the internet connection."
	echo "If it says authentication failed, open a terminal and run: gh auth login"
	pause_before_close
	exit 1
fi

branch="$(git rev-parse --abbrev-ref HEAD)"

# Once the prototype has been merged, move over to main automatically.
if [ "$branch" != "main" ] && git cat-file -e origin/main:project.godot 2>/dev/null \
	&& git merge-base --is-ancestor HEAD origin/main; then
	echo "The game is now on the main branch. Switching to it."
	git checkout -q main 2>/dev/null || git checkout -q -b main --track origin/main
	branch="main"
fi

before="$(git rev-parse --short HEAD)"
if ! git pull --ff-only -q; then
	echo
	echo "The update could not be applied automatically (files on this Pi were changed)."
	echo "Nothing was overwritten. Send this window's text to the developer."
	git status --short
	pause_before_close
	exit 1
fi
after="$(git rev-parse --short HEAD)"

if [ "$before" = "$after" ]; then
	echo "Already up to date ($after on $branch)."
else
	echo "Updated $before -> $after on $branch. What changed:"
	git log --oneline --no-decorate "$before..$after" | head -15
fi

ensure_godot || { pause_before_close; exit 1; }
echo
echo "Version: $(grep -m1 '^config/version' project.godot | cut -d'"' -f2)"
echo "Done. Double-click the Run icon to play."
pause_before_close
