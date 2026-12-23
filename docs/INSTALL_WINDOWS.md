# A Bridge Too Far: River Assault on Windows

Works on **Windows 10 and Windows 11, 64-bit**. Nothing to install: the
game is one program with everything built in (the Godot engine, the
graphics, the music).

## What you need

* A 64-bit PC with Windows 10 or 11.
* Any graphics that does OpenGL 3.3 or DirectX 11 (every PC from the last
  ten years or so, including Intel laptop graphics).
* A keyboard, and optionally one or two gamepads (Xbox, PlayStation,
  8BitDo and most other USB or Bluetooth pads).
* About 250 MB of free space.

## Install and play

1. Download `abtf-<version>-windows-x86_64.zip`.
2. Right-click it and choose **Extract All...**, then **Extract**. (Running
   the game from inside the zip without extracting it does not work well.)
3. Open the extracted folder and double-click **A Bridge Too Far**.
4. From 1.2.1 the game is code-signed by **Upstairs Room Software, LLC**,
   so Smart App Control lets it run. While the game is new, Windows may
   still show a blue box saying **"Windows protected your PC"** (Microsoft
   Defender SmartScreen), now with **Upstairs Room Software, LLC** as the
   publisher. Click **More info**, check that publisher, then **Run
   anyway**. Windows remembers this, so it only asks once per version.
   (To see the signature: right-click **A Bridge Too Far**, choose
   **Properties > Digital Signatures**.)

The game opens fullscreen. Esc pauses; **QUIT** on the title screen exits.
F11 or Alt+Enter (or **FULLSCREEN** in Options) switches between
fullscreen and a window, and the game remembers your choice.

For a desktop shortcut, right-click **A Bridge Too Far** and choose
**Show more options > Send to > Desktop (create shortcut)** (on Windows
10: **Send to > Desktop**). You can move the folder anywhere first, for
example into `Documents` or `C:\Games`.

To check a download first (optional), open PowerShell in the download
folder and type `Get-FileHash abtf-*-windows-x86_64.zip`; the hash should
match the one in the `.sha256` file.

## Updating and removing

To update, extract the newer zip and use that folder instead; delete the
old folder. To remove the game, delete its folder. Either way your
records, high scores and options are kept (see below).

## Where things are

| What | Where |
|---|---|
| The game | wherever you extracted the folder |
| Saves | `%APPDATA%\Godot\app_userdata\A Bridge Too Far- River Assault\` |
| Last run's log (for bug reports) | `logs\godot.log` in the save folder |

To open the save folder, press Windows+R, paste
`%APPDATA%\Godot\app_userdata` and press Enter. It holds `records.cfg`
(personal bests and high-score tables), `settings.cfg` (options and
remapped controls) and `championship.cfg` (a championship in progress),
each with a `.bak` copy that the game restores by itself if a file is
ever damaged. Delete the folder to start completely fresh.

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
| Fullscreen | F11 or Alt+Enter | | |

## Troubleshooting

* **"Windows protected your PC":** click **More info**, check that the
  publisher is **Upstairs Room Software, LLC**, then **Run anyway** (see
  above). If it says **Unknown publisher**, the file isn't the official
  signed download: download it again from the official page.
* **Your antivirus removes or blocks the game:** some antivirus programs
  are suspicious of any new program, even a signed one. Restore it from the
  antivirus quarantine and allow it, or download it again from the
  official page.
* **Black screen, or an error about OpenGL:** update the graphics driver
  from Intel, AMD or NVIDIA. If it still fails, open a Command Prompt in
  the game folder and run
  `"A Bridge Too Far.exe" --rendering-driver opengl3_angle`, which draws
  through DirectX instead.
* **A gamepad does nothing:** plug it in before starting the game, then
  open **Options > Controller test**; every pad the game sees is listed
  with its buttons.
* **It closed unexpectedly:** start it again. The title screen will say
  that your saves were checked; nothing is lost. If it keeps happening,
  send the log file from the save folder (see above).
* **Licences:** `THIRDPARTY_LICENSES.txt` (next to the game) holds the
  Godot Engine licence and its third-party notices. The game's code is MIT
  (`LICENSE.txt`), its open art and sound are CC BY 4.0
  (`LICENSE-ASSETS.txt`), and its name, branding and music are reserved:
  `LICENSING.txt` explains which is which. `LICENSES.txt` lists the assets.
