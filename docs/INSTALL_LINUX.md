# A Bridge Too Far: River Assault on Linux (64-bit PC)

For ordinary 64-bit PCs and laptops running Linux: Ubuntu, Linux Mint,
Debian, Pop!_OS, Zorin, elementary, Fedora, openSUSE, Arch, Manjaro, the
Steam Deck's desktop mode and others. (For the Raspberry Pi, use the
`arm64` packages and [INSTALL.md](INSTALL.md) instead.)

The game is one self-contained program with everything built in (the
Godot engine, the graphics, the music). Nothing else needs installing.

## What you need

* A 64-bit PC (`uname -m` in a terminal says `x86_64`) with a Linux
  from about 2022 or newer: for example Ubuntu 22.04, Linux Mint 21,
  Debian 12, Fedora 36 or later, or the Steam Deck.
* Graphics that do OpenGL 3.3: any Intel, AMD or NVIDIA graphics from the
  last ten years or so.
* A keyboard, and optionally one or two gamepads (Xbox, PlayStation,
  8BitDo and most other USB or Bluetooth pads).
* About 100 MB of free space.

## Install (easiest): Ubuntu, Linux Mint, Debian, Pop!_OS, Zorin

1. Download `abtf_<version>_amd64.deb`.
2. Open your **Downloads** folder and double-click the file. The software
   installer opens (Software Manager, App Center or Package Installer,
   depending on your system). Click **Install** and type your password.
3. Done. Open your apps menu and look for **A Bridge Too Far** (under
   **Games** where your menu has categories).

If double-clicking opens an archive window or nothing useful, open a
terminal (Ctrl+Alt+T on Ubuntu and Mint) and type:

```bash
sudo apt install ~/Downloads/abtf_*_amd64.deb
```

To update, install the newer `.deb` the same way. To remove it, use your
software centre, or `sudo apt remove abtf`. Your records, high scores and
options stay in your home folder either way.

## Install (any Linux): the .tar.gz package

For Fedora, openSUSE, Arch, Manjaro, the Steam Deck and anything else
(it works on Ubuntu and Mint too). It installs for your user only and
needs no password.

1. Download `abtf-<version>-linux-x86_64.tar.gz`.
2. Open a terminal and type, pressing Enter after each line:

   ```bash
   cd ~/Downloads
   tar -xzf abtf-*-linux-x86_64.tar.gz
   cd abtf-*-linux-x86_64
   ./install.sh
   ```

3. Done. Start the game from **A Bridge Too Far** in your apps menu, from
   the desktop icon where your desktop shows icons, or by typing `abtf`
   in a terminal.

To update, unpack the newer package and run its `./install.sh` the same
way; it keeps your saves. To remove it:

```bash
~/.local/share/abtf/uninstall.sh                  # keeps your saves
~/.local/share/abtf/uninstall.sh --delete-saves   # removes them too
```

You can also skip installing and just run the game from the unpacked
folder: `./abtf` (add `--fullscreen` for fullscreen).

## Steam Deck

Switch to **Desktop Mode**, then follow the .tar.gz steps above (the
terminal is **Konsole**, in the apps menu under **System**). To play in
Gaming Mode, open Steam in Desktop Mode, choose **Games > Add a Non-Steam
Game to My Library...**, tick **A Bridge Too Far** and click **Add
Selected Programs**. The Deck's controls work as a gamepad.

## Playing

The game opens fullscreen. Esc pauses; **QUIT** on the title screen exits.
F11 (or **FULLSCREEN** in Options) switches between fullscreen and a
window, and the game remembers your choice.

To check a download first (optional): `sha256sum -c <file>.sha256`
should print `OK`.

## Where things are

| What | Where |
|---|---|
| The game (.deb) | `/opt/abtf/`, command `/usr/games/abtf`, licences `/usr/share/doc/abtf/` |
| The game (.tar.gz) | `~/.local/share/abtf/`, command `~/.local/bin/abtf` |
| Saves | `~/.local/share/godot/app_userdata/A Bridge Too Far- River Assault/` |
| Last run's log (for bug reports) | `~/abtf-last-run.log` |

## Controls

Everything works with a gamepad or the keyboard, and every key and button
can be changed in **Options > Controls**.

| Action | P1 keyboard | P2 keyboard | Gamepad |
|---|---|---|---|
| Steer | Left / Right | A / D | Left stick or D-pad |
| Throttle up / down | Up / Down | W / S | RB / LB, triggers, D-pad up/down, right stick |
| Fire | Space (Z spare) | F (G spare) | A |
| Bomb | X | E | B |
| Chaff | C | R | X |
| Pause | Esc (P spare) | T | Start |
| Menus: select / back | Enter / Esc | | A or Start / B |
| Fullscreen | F11 | | |

## Troubleshooting

* **Black screen or an OpenGL error:** make sure your graphics driver is
  installed (on Ubuntu and Mint, **Additional Drivers** for NVIDIA cards).
  Then try `/opt/abtf/abtf --rendering-driver opengl3_es` (or
  `~/.local/share/abtf/abtf --rendering-driver opengl3_es` for the
  .tar.gz install) in a terminal and send the output.
* **Window problems on a Wayland desktop:** add `--display-driver x11`
  (or `--display-driver wayland`) to the same command.
* **A gamepad does nothing:** open **Options > Controller test**; every
  pad the game sees is listed with its buttons.
* **Something else:** send `~/abtf-last-run.log` from your home folder.
* **Licences:** `THIRDPARTY_LICENSES.txt` (in the package, and in
  `/usr/share/doc/abtf/` or `~/.local/share/abtf/` once installed) holds
  the Godot Engine licence and its third-party notices. The game's code is
  MIT (`LICENSE.txt`), its open art and sound are CC BY 4.0
  (`LICENSE-ASSETS.txt`), and its name, branding and music are reserved:
  `LICENSING.md` explains which is which. `LICENSES.md` lists the assets.
