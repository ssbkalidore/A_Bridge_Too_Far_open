# Installing A Bridge Too Far: River Assault

A clean install takes about two minutes and needs no other software: the
game is one self-contained program (the Godot engine is built in).

## What you need

* **Raspberry Pi 500** (or Pi 4 / Pi 5) with **64-bit Raspberry Pi OS**
  (Bookworm or newer). Check with `uname -m` in a terminal: it must say
  `aarch64`.
* A screen at 1280x720 or larger (1080p gives a crisp 3x picture).
* A keyboard, and optionally one or two USB gamepads (Xbox, 8BitDo,
  PlayStation-style pads all work).
* About 90 MB of free space.

For a 64-bit PC running Linux, see [INSTALL_LINUX.md](INSTALL_LINUX.md).

## Install (easiest): the .deb package

1. Download `abtf_<version>_arm64.deb` (for example into `Downloads`).
2. Double-click it in the file manager. If a package installer opens,
   choose **Install** and type your password when asked. If it opens as an
   archive instead, open a terminal (the black icon on the top bar) and
   type:

   ```bash
   sudo apt install ~/Downloads/abtf_*_arm64.deb
   ```

3. Done. Start the game from the main menu under **Games > A Bridge Too
   Far**, or by typing `abtf` in a terminal.

The game opens fullscreen. Esc pauses; **QUIT** on the title screen exits.
F11 (or **FULLSCREEN** in Options) switches between fullscreen and a
window, and the game remembers your choice next time.

To update, install the newer `.deb` the same way. To remove it, use
**Add / Remove Software**, or `sudo apt remove abtf`. Your records, high
scores and options stay in your home folder either way.

If you installed an earlier version with `install.sh`, run
`~/.local/share/abtf/uninstall.sh` first (your saves are kept), so the
menu shows only one A Bridge Too Far.

## Install (alternative): the .tar.gz package

This installs for your user only and needs no password.

1. Copy `abtf-<version>-linux-arm64.tar.gz` to the Pi, for example into
   `Downloads`.
2. Open a terminal and type, pressing Enter after each line:

   ```bash
   cd ~/Downloads
   tar -xzf abtf-*-linux-arm64.tar.gz
   cd abtf-*-linux-arm64
   ./install.sh
   ```

3. Done. Start the game from the **A Bridge Too Far** icon on the desktop,
   from the main menu under **Games**, or by typing `abtf` in a terminal.

To check a download first (optional): `sha256sum -c <file>.sha256`
should print `OK`.

## Updating (.tar.gz install)

Unpack the newer package and run its `./install.sh` the same way. It
replaces the game and keeps your records, high scores and options.

If you use the **ABTF Update / ABTF Run** icons from
[BUILD_PI500.md](BUILD_PI500.md) instead, nothing changes for you: those
icons run the game from the GitHub copy and share the same saves.

## Uninstalling (.tar.gz install)

```bash
~/.local/share/abtf/uninstall.sh                  # keeps your saves
~/.local/share/abtf/uninstall.sh --delete-saves   # removes them too
```

## Where things are

| What | Where |
|---|---|
| The game (.deb) | `/opt/abtf/`, command `/usr/games/abtf`, menu entry `/usr/share/applications/abtf.desktop`, licences `/usr/share/doc/abtf/` |
| The game (.tar.gz) | `~/.local/share/abtf/` |
| Command | `~/.local/bin/abtf` |
| Menu and desktop icons | `~/.local/share/applications/abtf.desktop`, `~/Desktop/abtf.desktop` |
| Saves | `~/.local/share/godot/app_userdata/A Bridge Too Far- River Assault/` |
| Last run's log (for bug reports) | `~/abtf-last-run.log` |

The save folder holds `records.cfg` (personal bests and high-score tables),
`settings.cfg` (options and remapped controls) and `championship.cfg` (a
championship in progress). Each has a `.bak` copy from the save before;
the game restores it by itself if a file is ever damaged.

## Controls

Everything works with a gamepad or the keyboard, and every key and button
below can be changed in **Options > Controls**.

| Action | P1 keyboard | P2 keyboard | Gamepad |
|---|---|---|---|
| Steer | Left / Right | A / D | Left stick or D-pad |
| Throttle up / down | Up / Down | W / S | RB / LB, triggers, D-pad up/down, right stick |
| Fire | Space (Z spare) | F (G spare) | A |
| Bomb | X | E | B |
| Chaff | C | R | X |
| Pause | Esc (P spare) | T | Start |
| Menus: select / back | Enter / Esc | | A or Start / B |
| Initials: back a letter | Backspace | Q | B |
| Fullscreen | F11 | | |

**Options** also has the music and effects volumes, the stick dead zone,
autofire (on: hold Fire to keep shooting), high-contrast shots, reduce
flashing, and a controller test.

## Troubleshooting

* **Nothing happens on double-click:** right-click the icon, choose
  **Allow Launching** (or run `./install.sh` again), or type `abtf`.
* **Black screen or an OpenGL error:** run
  `~/.local/share/abtf/abtf --rendering-driver opengl3_es` in a terminal
  and send the output.
* **A gamepad does nothing:** open **Options > Controller test**; every pad
  Godot sees is listed with its buttons.
* **It closed unexpectedly:** start it again. The title screen will say
  that your saves were checked; nothing is lost. If it keeps happening,
  send `~/abtf-last-run.log`.
* **Licences:** `THIRDPARTY_LICENSES.txt` (next to the game, and in
  `~/.local/share/abtf/` once installed) holds the Godot Engine licence and
  its third-party notices; `abtf -- --licenses` prints the same. The
  game's code is MIT (`LICENSE.txt`), its open art and sound are CC BY 4.0
  (`LICENSE-ASSETS.txt`), and its name, branding and music are reserved:
  `LICENSING.md` explains which is which. `LICENSES.md` lists the assets.
