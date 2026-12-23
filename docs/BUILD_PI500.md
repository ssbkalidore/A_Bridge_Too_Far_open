# Running on the Raspberry Pi 500

This covers Milestone 0 (technical spike), Milestone 1 (flight prototype)
and Milestone 2 (the full Green Valley Run course).
The engine is pinned to **Godot 4.7.2-stable**. Use exactly that version so
results are comparable.

## Easiest route: Update and Run icons on the desktop

After a one-time setup, the Pi desktop has two icons:

* **ABTF Update**: double-click to download the newest version from GitHub.
  A window shows what changed; press Enter to close it.
* **ABTF Run**: double-click to play (fullscreen). Esc pauses; QUIT in the
  menu exits.

### One-time setup (about 5 minutes)

Open a terminal (the black icon on the top bar) and paste these lines one at
a time, pressing Enter after each:

```bash
sudo apt install -y git
git clone REPOSITORY_ADDRESS ~/A_Bridge_Too_Far_open
bash ~/A_Bridge_Too_Far_open/tools/pi/install_desktop_icons.sh
```

For `REPOSITORY_ADDRESS`, paste the HTTPS address shown under the green
**Code** button on this project's GitHub page.

(If you already have `~/A_Bridge_Too_Far_open` from earlier, skip the clone line and run
`cd ~/A_Bridge_Too_Far_open && git pull` instead before the install line.)

The install script downloads Godot 4.7.2 into `~/godot` if needed, creates
the two icons on the desktop and under Games in the main menu, and turns off
the desktop's "Execute or open?" question for them. If the icons don't show
up straight away, log out and back in.

The Update icon follows the `main` branch. It never overwrites files
changed on the Pi; if
something blocks an update it says so and stops. If an update moves the game
to a newer Godot version, the right engine is downloaded automatically.
The Run icon writes the game's output to `~/abtf-last-run.log`, which is
handy to send along with bug reports.

## Alternative: the release package (Milestone 6)

From 0.8.0 there is a proper install package, `abtf-<version>-linux-arm64.tar.gz`,
with an installer, a menu entry and a desktop icon. No GitHub login or
Godot download is needed. See [INSTALL.md](INSTALL.md) for the clean-install steps.
From 1.0.0 there is also a one-click `abtf_<version>_arm64.deb`.
Packages are built with `tools/release/package_linux.sh`.

The steps below run the game from source instead.

## 1. Check the OS

Open a terminal on the Pi and run:

```bash
uname -m
```

It must print `aarch64` (64-bit Raspberry Pi OS). Update first if you have not
recently: `sudo apt update && sudo apt full-upgrade`, then reboot.

## 2. Install Godot 4.7.2 (ARM64)

```bash
mkdir -p ~/godot && cd ~/godot
wget https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_linux.arm64.zip
unzip Godot_v4.7.2-stable_linux.arm64.zip
chmod +x Godot_v4.7.2-stable_linux.arm64
ln -sf ~/godot/Godot_v4.7.2-stable_linux.arm64 ~/godot/godot
~/godot/godot --version     # expect 4.7.2.stable.official...
```

(The same zip is on https://godotengine.org/download/archive/4.7.2-stable/
under "Linux ARM64" if you prefer the browser.)

## 3. Get the project

```bash
sudo apt install -y git
git clone REPOSITORY_ADDRESS ~/A_Bridge_Too_Far_open   # the HTTPS address under the green Code button
```

To update later: `cd ~/A_Bridge_Too_Far_open && git pull`.

## 4. Run the game

```bash
~/godot/godot --path ~/A_Bridge_Too_Far_open
```

* The window opens at 1280x720 (2x scale). Press **F11** (or pick
  FULLSCREEN in the menu) to go fullscreen. On a 1080p screen that gives a
  crisp 3x scale; on a 720p screen, 2x.
* To start straight in fullscreen: `~/godot/godot --path ~/A_Bridge_Too_Far_open --fullscreen`
* No import or editor step is needed: all art is generated from code at start-up.
* The terminal prints a start-up report (Godot version, renderer, video
  adapter, screen size, scale, gamepads). Please copy it into your feedback.

### Controls

| Action | Keyboard | Gamepad |
|---|---|---|
| Steer | Left / Right | Left stick or D-pad |
| Throttle up / down | Up / Down | RT / LT, RB / LB, D-pad up/down, or right stick |
| Fire | Space (or Z) | A (south button) |
| Bomb | X | B (right button) |
| Chaff | C | X (left button) |
| Pause | Esc or P | Start |
| Debug overlay | F3 | Back / Select |
| Fullscreen | F11 or Alt+Enter | (menu item) |
| Menus: move | Arrows | D-pad or left stick |
| Menus: select | Enter | A (bottom button) or Start |
| Menus: back | Esc | B (right button) |

## 5. Milestone 0 checklist (please report back)

1. **Starts and exits cleanly:** launch, choose QUIT from the menu. The app
   should close with no error in the terminal.
2. **Renderer:** the title screen shows a `GPU:` line (also printed as
   `[app] video adapter:` in a terminal). It should name the Pi's V3D GPU. If
   you see `LLVMPIPE`, hardware acceleration is not in use.
3. **Two gamepads:** plug in both pads, open **CONTROLLER TEST**. Each pad
   gets its own card with a device number and a P1 / P2 label. Press buttons
   and move sticks on each pad and check only that pad's card reacts, and the
   "LAST:" line names the right device. Unplug and replug one pad to check
   hotplugging. Hold Start for 2 seconds (or press Esc) to leave.
4. **Benchmark (scrolling scene):** run

   ```bash
   ~/godot/godot --path ~/A_Bridge_Too_Far_open --fullscreen -- --bench --bench-seconds=60
   ```

   An invulnerable autopilot flies the course and the terminal prints the
   average frame rate every 5 seconds and a `[bench] DONE` summary. The target
   is a steady 60 fps. Please send the DONE line. Run it windowed too (drop
   `--fullscreen`) if you have time.
5. **Tests (optional):** `~/godot/godot --headless --path ~/A_Bridge_Too_Far_open -s res://tests/run_tests.gd`
   should end with `== PASS (0 failures)`.

## 5b. Milestone 5 checklist: the four new rivers

Use the **ABTF Update** icon, then **ABTF Run**. In SOLO FLIGHT the course
select screen now lists six rivers (up/down to choose); the panel on the
right shows the chosen river's map and your records.

* **Redstone Gorge:** red canyons, long straights then sharp bends, round
  gun bunkers on the banks (they flash amber, then fire) and jets (a
  flashing orange arrow at the top of the view warns where one comes in).
* **Blackwater Marsh:** the river splits round big islands; pick a channel.
  Both channels have a fuel pad. Some guns hide in the reeds.
* **Frostfall River:** snow and pines, ice floes to steer round (they are
  solid), broken bridges to fly through the gap, snowy wooden bridges.
* **Iron Harbor:** docks and containers, piers sticking into the river,
  narrow canals, slow barges (shoot the white wheelhouse to sink one in a
  single hit), and a fortified steel final bridge.
* **Each river has its own music.** It should sound clean, with no crackle.
* **Frame rate:** press **Select** (or F3) on two or three of the new rivers
  in solo and in a two-player race. It should stay at 60. Measured run, for
  example: `~/A_Bridge_Too_Far_open/tools/pi/run_game.sh -- --bench --race --course=iron_harbor --bench-seconds=60`
  then `grep "bench\]" ~/abtf-last-run.log`.

## 6. Milestone 4 checklist: Green Valley art and audio

Use the **ABTF Update** icon, then **ABTF Run**. Turn the speakers or
monitor sound on.

* **Title screen:** the colour-banded logo, the title music, and a click
  when you move through the menu. **MUSIC** and **EFFECTS** have a ten-step
  meter: press left/right (or Enter) to change them. They are remembered
  next time.
* **Solo flight:** meadows with fields, hedges, cottages and haystacks;
  pine and oak forests in PINEWOOD and DEEP FOREST; sandy, grassy, rocky,
  muddy and reedy banks; flowing water. The plane has a spinning propeller
  and a shadow; on your last life it shows scorch marks. Boats, helicopters
  (with shadows and spinning rotors), fuel pads, wooden bridges and the
  final bridge should all be easy to pick out, and the magenta enemy shots
  should never get lost in the scenery.
* **Sound:** engine note changes in three steps as you change throttle;
  cannon, explosions, fuel pickup jingle, checkpoint chime, low-fuel beeps,
  the helicopter's warning chirp, the FINAL BRIDGE AHEAD alarm, the bridge
  clang and collapse, and a victory or failure tune at the end.
* **Sharpness:** pixels should look square and crisp at full screen, with
  no blur or shimmering lines.
* **Frame rate (most important):** press **Select** (or F3) in a solo
  flight and in a two-player race. The FPS should stay at 60. For a
  measured run: `~/A_Bridge_Too_Far_open/tools/pi/run_game.sh -- --bench --race --bench-seconds=60`
  then `grep "bench\]" ~/abtf-last-run.log` (it now also prints CPU time
  and draw calls).

## 7. Milestone 3 checklist: Two-Player River Race

Plug in both gamepads first. On the title screen choose **TWO-PLAYER RACE**,
then a river. The course select screen shows which controls each player has
(for example `P1: PAD 0 + ARROWS`, `P2: PAD 1 + WASD`).

* **Two views:** the screen splits into a left view (P1) and a right view
  (P2), each 320 x 256, with each player's score, time, lives, fuel,
  throttle, final bridge hits, kills and progress bar in the strip below.
* **Own controller:** each pad flies only its own plane. With one pad or
  none, the keyboard works too: P1 arrows and Space, P2 W A S D and F.
* **Same start:** both views count down together and say GO! on the same
  frame.
* **Independent:** fly one plane fast and the other slow. Each river
  scrolls at its own speed, enemies one player shoots are still there for
  the other, and a crash costs only that player a life. The strip shows
  AHEAD / BEHIND and the rival's position as a small tick on your progress
  bar.
* **Finish:** the first to finish sees their result and WAITING FOR P2
  (or P1) while the other keeps flying. When both are done, RACE RESULTS
  shows both columns plus **FASTEST PILOT** (lowest finished time, crash
  penalties included; a player who failed can't win it) and **TOP ACE**
  (higher score, finished or not). Ties give both players the award.
  REMATCH, COURSE SELECT or MAIN MENU (left/right, then fire or Enter).
* **Pause:** Start on either pad (or Esc) pauses both players. Unplugging a
  player's pad pauses the race and says which one; plug it back in and
  resume. Race runs don't change the solo records.
* **Frame rate (most important):** press **Select** (or F3) during a race.
  Each view shows `FPS` in its top-left corner; it should stay at 60 the
  whole time, including when both planes are at full throttle. For a
  measured run, open a terminal and type
  `~/A_Bridge_Too_Far_open/tools/pi/run_game.sh -- --bench --race --bench-seconds=60`.
  Both planes fly on autopilot at different speeds for a minute; then
  `grep DONE ~/abtf-last-run.log` shows the average and worst frame.

## 8. Milestone 2 checklist: Green Valley Run

Choose **SOLO FLIGHT**, then **GREEN VALLEY RUN**. (The short test river
left the river select screen in 0.15.0; for a quick check of the finish,
run `~/A_Bridge_Too_Far_open/tools/pi/run_game.sh -- --autopilot --course=green_valley_proto`.)

* **A full course:** about 6 minutes at medium throttle, 4 at full throttle
  and 9 at the slowest. It passes through MEADOW BENDS, PINEWOOD, MILL VALLEY
  (with THE NARROWS, one tight channel) and DEEP FOREST; the section name
  shows on the left and in a message as you enter it.
* **Enemies and bullets:** patrol boats as before, plus helicopters that
  hover and sway. A helicopter flashes amber just before it fires a magenta
  shot at you. Shooting one is worth 150 points.
* **Wooden bridges:** two optional bridges stand on stone towers. Fly
  through one of the three gaps (hitting a tower costs a life). Two hits
  knock the deck down for 300 points.
* **Fuel:** five green fuel pads. Fuel drains at 24% a minute slow and 52.8%
  at full throttle (0.4.3), so skipping pads is a real risk: skipping every
  pad runs you dry well before the end, but missing any one pad is
  survivable.
* **Saved records:** when a run ends, the results screen marks a NEW BEST
  time or score, and the course select card shows best time, best score,
  most kills and how many runs you finished. Quit the game, start it again,
  and the records are still there. Only finished runs can set a best time.
  Records are saved in
  `~/.local/share/godot/app_userdata/A Bridge Too Far- River Assault/records.cfg`.
* **Results menu:** RETRY, COURSE SELECT or MAIN MENU (up/down, then fire or
  Enter). The pause menu (Esc / Start) also has COURSE SELECT.
* **Debug panel:** now off by default; F3 (or Select) still toggles it.

Testing aid: `-- --start-at=30000` starts a flight 30,000 px into the
course (for example to check the final bridge quickly). Runs started that way
are never saved as records.

## 9. Milestone 1 checklist: the flight prototype

These still apply on any course.

* **Speed changes both scrolling and screen position:** hold throttle up and
  the plane climbs up the screen as the river speeds up; throttle down and it
  drops back near the bottom with more of the river visible ahead. The debug
  panel (F3) shows THR, SPD, ANCHOR Y and LOOKAHEAD.
* **Bank collisions:** touching the sand bank costs a life (with the 10 s and
  500 point penalty), then you respawn at the last checkpoint with 2 seconds
  of flashing invulnerability. The red debug lines show the exact collision
  banks; the yellow box is the plane's hitbox.
* **Also in this build:** cannon, patrol boats, fuel drain and green refuel
  pontoons (fly over to refuel, do not shoot them), three lives, checkpoints,
  timer and score, and the final bridge (three hits) with COMPLETE /
  OBJECTIVE MISSED / OUT OF LIVES results and retry.

Things worth telling me: does steering feel precise at full throttle? Is
there enough look-ahead at top speed? Is the HUD readable from your normal
seat at 720p and 1080p?

## 10. Optional: build a standalone ARM64 executable

This checks Linux ARM64 packaging (part of Milestone 0). It needs the Godot
4.7.2 export templates (about 1.3 GB download):

```bash
cd ~/godot
wget https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz
mkdir -p ~/.local/share/godot/export_templates/4.7.2.stable
unzip -j Godot_v4.7.2-stable_export_templates.tpz "templates/linux_*.arm64" "templates/version.txt" \
  -d ~/.local/share/godot/export_templates/4.7.2.stable/
cd ~/A_Bridge_Too_Far_open
mkdir -p exports/linux_arm64
~/godot/godot --headless --path . --export-release "Linux ARM64 (Pi 500)" exports/linux_arm64/abtf.arm64
./exports/linux_arm64/abtf.arm64
```

## Troubleshooting

* **"glx_context" ERROR / "switching to OpenGLES" at start-up:** harmless.
  The Pi's GPU (V3D 7.1) supports OpenGL ES 3.1 rather than desktop OpenGL,
  so Godot falls back to GLES automatically. The Run icon asks for GLES
  directly, so the message does not appear there. To skip it from a terminal,
  add `--rendering-driver opengl3_es`.
* **Black window or GL errors:** force the OpenGL ES driver:
  `~/godot/godot --path ~/A_Bridge_Too_Far_open --rendering-driver opengl3_es`
* **Window problems on the Wayland desktop:** try
  `--display-driver wayland` (or `--display-driver x11`).
* **A pad does nothing:** open CONTROLLER TEST. If the pad is not listed,
  Linux does not see it (check `ls /dev/input/`). If it is listed but buttons
  are mislabelled, note its name and GUID from the card and send them to me;
  we can add an SDL mapping.
* **Sound:** this build has no audio yet, so an ALSA warning in the terminal
  is harmless.
