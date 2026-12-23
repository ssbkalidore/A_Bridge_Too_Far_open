# Changelog

## 1.2.2 - Out-of-fuel respawn fix

Released for all three machines at once: the Pi 500 (`.deb` and tar.gz),
PC Linux (`.deb` and tar.gz) and Windows (signed zip).

* **Fixed: the plane was invisible after running out of fuel.** Once the
  plane had ditched in the river, it came back at the checkpoint with no
  sprite and no shadow (it could still fly, shoot and crash) until the
  next time it ran dry. The touchdown flag from the ditch was never
  cleared on respawn; it is now. A test flies past the respawn and checks
  the plane and its shadow are drawn again.

## 1.2.1 - Signed Windows build and open-source licensing

* **The game is now largely open source**, under the Upstairs Room
  Software licensing statement ([LICENSING.md](../LICENSING.md)):
  * Code, level data, tests and tools: MIT License ([LICENSE](../LICENSE)).
  * Pixel art, player aircraft sprites, sound effects, palette, font and
    the technical docs: CC BY 4.0 ([LICENSE-ASSETS.txt](../LICENSE-ASSETS.txt)).
  * Reserved: the game's name and branding, load screen, icons, music,
    river names and descriptions, and the design document.
* The release packages (Pi and PC Linux tar.gz and .deb, Windows zip) now
  carry `LICENSING`, `LICENSE.txt` and `LICENSE-ASSETS.txt`; the .deb
  copyright file names the MIT and CC BY 4.0 licences. `--licenses` prints
  the summary. Nothing in the game itself changed.

* **The Windows build is now code-signed** by Upstairs Room Software,
  LLC, so Smart App Control lets it run and SmartScreen shows a named
  publisher instead of "Unknown publisher". The exe's properties also
  name the company.
  `tools/release/package_windows.sh` signs the exe with Azure Artifact
  Signing (formerly Trusted Signing) through the new
  `tools/release/sign_windows.sh` when it's set up, and `--signed` refuses
  to build an unsigned zip. Setup steps are in
  [CODE_SIGNING.md](CODE_SIGNING.md).

## 1.2.0 - Linux for PCs

* **The game now runs on ordinary 64-bit Linux PCs** (Ubuntu, Linux Mint,
  Debian, Pop!_OS, Fedora, Arch, the Steam Deck and others), as well as
  the Pi and Windows. Two downloads, the same as the Pi:
  * `abtf_1.2.0_amd64.deb`: double-click to install on Ubuntu, Mint,
    Debian and friends. Same layout as the Pi package (`/opt/abtf/`, an
    `abtf` command, a Games menu entry and icon) and removes cleanly.
  * `abtf-1.2.0-linux-x86_64.tar.gz`: for every other Linux, installs for
    your user with `./install.sh` and no password, or runs straight from
    the unpacked folder.
* New PC Linux guide: [INSTALL_LINUX.md](INSTALL_LINUX.md) (it ships in
  the packages as `INSTALL.md`), with Steam Deck notes.
* `tools/release/package_linux.sh --x86_64-only` builds just the PC
  packages; the `.deb` description now says which machine it is for.
* The game itself is the same as 1.1.0 apart from VERSION 1.2.0 on the
  title screen. The Pi 1.0.0 `.deb` and the Windows 1.1.0 zip remain the
  current releases for those machines.

## 1.1.0 - Windows

* **The game now runs on Windows 10 and 11 (64-bit).** The new
  `abtf-1.1.0-windows-x86_64.zip` holds one folder with
  `A Bridge Too Far.exe`: extract it and double-click, nothing to install.
  The engine, graphics, load screen and music are all built into the exe,
  which carries the game's plane icon and version details. Windows guide:
  [INSTALL_WINDOWS.md](INSTALL_WINDOWS.md) (it ships in the zip as
  `README.txt`), including the "Windows protected your PC" box that
  unsigned programs get the first time.
* On Windows the game opens fullscreen the first time, like the installed
  Pi game. F11, Alt+Enter or Options switch to a window, and the choice is
  remembered.
* Saves go to the usual Godot folder,
  `%APPDATA%\Godot\app_userdata\A Bridge Too Far- River Assault\`.
* Built from Linux with the new `Windows x86_64` export preset and
  `tools/release/package_windows.sh`. The icon comes from the Pi launcher
  icon (`assets/icon/abtf.ico`, rebuilt with
  `tools/release/make_windows_icon.sh`).
* The game itself is the same as 1.0.0, and nothing changes for the Pi
  apart from VERSION 1.1.0 on the title screen. The Pi 1.0.0 `.deb`
  remains the current Pi release.

## 1.0.0 - First public release

* **Version 1.0.0.** The game is the same as 0.27.1 (tested and approved
  on the Pi 500); the title screen now shows VERSION 1.0.0.
* **One-click install on the Pi: `abtf_1.0.0_arm64.deb`.** Double-click
  it (or `sudo apt install ./abtf_1.0.0_arm64.deb`) and the game appears
  under Games > A Bridge Too Far. It installs to `/opt/abtf/` with an
  `abtf` command, menu entry and icon, and removes cleanly with Add /
  Remove Software or `sudo apt remove abtf`. Saves stay in your home
  folder (the same place as before), so they carry over and survive
  removal. Licences, including the Godot Engine's, are in
  `/usr/share/doc/abtf/`.
* The `.tar.gz` package with `install.sh` is still built as a no-password
  alternative. Both come from `tools/release/package_linux.sh`
  (the `.deb` via the new `tools/release/package_deb.sh`).
* **The save folder is named correctly in the docs and uninstaller.**
  Godot turns the `:` in the game's name into `-`, so saves are in
  `~/.local/share/godot/app_userdata/A Bridge Too Far- River Assault/`.
  `uninstall.sh --delete-saves` looked in the `:` folder and left the
  saves behind.

## 0.27.1 - New player aircraft

* **A new design for the player's plane**, drawn with PixelLab: a silver
  fighter with yellow nose and wingtips and a blue canopy, 24 x 24 (was
  20 x 27). It banks in two steps each way as before, and its shadow and
  damage marks come from the new design. Everything else keeps the 0.27.0
  art. The hit box is unchanged, so flying feels the same.
* The plane is a PNG file snapped to the master palette
  (`assets/sprites/`, rebuilt with `tools/sprite_art/build_plane.py`).
  `-- --classic-art` on the command line flies the 0.27.0 plane.
* 0.27.0 is kept as it was: its Pi package and a source snapshot are in
  the project's `builds/release/` folder.

## 0.27.0 - Pre-release fixes

* **A championship's final high score is entered only once.** After
  entering initials at the end of a championship, choosing HIGH SCORES and
  going back asked for the initials again and added the same total a
  second time, and again on every visit, filling the table with copies.
* **The attract demo flies all eight rivers.** It only ever picked one of
  the first five, so Ember Basin, Emerald Delta and Cascade Pass never
  appeared in it.
* **A championship has its own day, night or fog.** The championship
  screen has a new FLYING IN row under DIFFICULTY (left/right or A to
  change), every round is flown in it, and it shows in the standings
  heading and on CONTINUE (for example "HARD, FOG"). Rounds used to fly in
  whatever was last picked on the river select screen, with nothing on
  the championship screens to say so. A championship saved before 0.27.0
  carries on by day.
* **Fullscreen or window is remembered in the installed game.** The
  launcher starts the game with `--fullscreen`, which used to win every
  time, so choosing a window (F11 or Options) was forgotten on the next
  start. The player's choice now wins; until one is made the game opens
  fullscreen as before. After a crash it opens in a window, as it was
  always meant to. Settings format 3: the fullscreen value in older
  settings files was written on every save whether chosen or not, so it
  is not read as a choice.
* **The "records file was damaged" title-screen note shows when both the
  records file and its backup are damaged.** The new empty file was
  mistaken for a pre-0.7.0 save and "upgraded", which hid the note.
* **The Hard description on the river select screen is up to date**:
  "15% MORE SHOOTERS, 2 GUNSHIPS A BRIDGE, SHOTS 20% FASTER" (since 0.25.0
  patrol boats, barges and crossing jets are not added on Hard).
* **Solo: only unplugging the pad you are flying with pauses the game.**
  Switching off a spare pad paused a flight flown on another pad or the
  keyboard.
* New tests: `tests/gameplay/test_release_fixes.gd`.

## 0.26.8 - High scores for every river

* **The HIGH SCORES screen now pages through all eight rivers**, then the
  championship (TABLE 1 OF 9 to 9 OF 9). It stopped after the first five,
  so the tables for Ember Basin, Emerald Delta and Cascade Pass were saved
  but could not be viewed, and after entering initials on one of those
  rivers the screen opened on Green Valley Run instead of the new entry.
  The attract mode's high-score tour shows all nine tables too.
* The list now comes from the river select screen's list of rivers, so a
  new river gets its table without another change. A new test checks it.

## 0.26.7 - The load screen shows in the installed game again

* **The load-screen picture was missing from the release package.** When
  Godot builds the game it keeps only its own converted copy of the
  picture, not the original `load_screen.png`, and the load screen only
  looked for the original. Running from the source folder worked, the
  installed game showed nothing. It now uses Godot's copy when the
  original isn't there, the same way the music already did.

## 0.26.6 - Gameplay file split, part 4: building a river (no gameplay change)

* **Building a river's contents has its own file**,
  `scripts/gameplay/run_builder.gd`: every encounter in the course, the
  fuel pads, the wooden bridges with their AA guns and gunships, the
  final-bridge gunboat, the broken bridges and the island props.
  `run_world.gd` goes from 1,813 to 1,446 lines, less than half its size
  before the split (3,431).
* Checked against 0.26.2 with recorded autopilot runs and screen pictures,
  which match frame for frame.

## 0.26.5 - Gameplay file split, part 3: enemy behaviour (no gameplay change)

* **How the enemies move and shoot has its own file**,
  `scripts/gameplay/run_enemies.gd`: boats and barges, helicopters,
  gunships, shore guns, gunboats and the final-bridge gunboat, the bridge
  AA guns, and diving and crossing jets. Shots, hits and scoring stay in
  the world. `run_world.gd` goes from 2,217 to 1,813 lines.
* Three tests that drive one enemy directly now reach it through the
  world's `enemy_ai`; what they check is unchanged.
* Checked against 0.26.2 with recorded autopilot runs and screen pictures,
  which match frame for frame.

## 0.26.4 - Gameplay file split, part 2: drawing (no gameplay change)

* **The river and scenery drawing has its own file**,
  `scripts/gameplay/run_painter.gd`: the land, fields and scenery, the
  river, rapids, islands, floes, piers and vents, checkpoints, both kinds
  of bridge, the jet warnings, the effects layer and the debug overlay.
  `run_world.gd` goes from 3,031 to 2,217 lines.
* Checked against 0.26.2 with recorded screen pictures (every 20 frames on
  all eight rivers, by day, at night and in fog, solo and race, including
  the final bridge), which match pixel for pixel, and with the recorded
  autopilot runs.

## 0.26.3 - Gameplay file split, part 1: autopilot and entity types (no gameplay change)

* **`run_world.gd` is 400 lines shorter** (3,431 to 3,031), the first of a
  few small steps to split it up.
* **The autopilot has its own file**, `scripts/gameplay/run_autopilot.gd`.
  It is the pilot the benchmark, the title screen demo and the tests use;
  the world still answers `autopilot_input()`.
* **Enemies, shots and explosions are defined in their own files**:
  `run_entity.gd`, `run_bullet.gd` and `run_explosion.gd` (they were classes
  inside `run_world.gd`, and `RunWorld.Entity` and friends still name them).
* Checked against 0.26.2 with recorded autopilot runs (all eight rivers
  solo, five races, all three levels, night and fog) and recorded screen
  pictures, which match frame for frame.

## 0.26.2 - Solo and race screens share their code (no gameplay change)

* **The solo game and the two-player race now share one base script**,
  `scripts/gameplay/flight_screen.gd`. It holds what they used to have
  twice: loading the course, building each pilot's view and world, the
  pause menu and its OPTIONS page, the results menu, engine sounds and
  music, the debug overlay toggle and the benchmark readout. Each screen
  keeps its own HUD, records, initials entry and river reports.
* **The solo game's files are renamed** from `flight_prototype` to
  `solo_flight` (`scripts/gameplay/solo_flight.gd`,
  `scenes/world/solo_flight.tscn`). It stopped being a prototype long ago.
* Checked against 0.26.1 with recorded autopilot runs: all eight rivers
  solo, five in the race, all three levels, night and fog. Score, lives,
  fuel, position and every enemy, bullet and pickup match frame for frame,
  and so do scripted runs through the pause menu, OPTIONS, river report and
  results menu, and the benchmark readout.

## 0.26.1 - Tidy-up: old one-off scripts and screenshots removed (no game change)

* **Four one-off layout scripts are gone** from `tools/`:
  `add_gunboats_powerups.gd` (0.9.0), `add_more_powerups.gd` (0.16.0),
  `set_enemy_counts.gd` (0.25.0) and `layout_green_valley.py`. Each one has
  already been applied to the river files and they are kept in the git
  history.
* **The 11 old screenshots in `docs/screenshots/`** (milestones 2 to 4) are
  gone. No page linked to them.
* **The README's current-state paragraph is short again.** It now gives the
  version and points to this changelog instead of repeating it.

## 0.26.0 - Two gunships per bridge on Hard, 0.3 nm apart

* **Hard has two gunships at every wooden bridge again** (0.25.0 had one).
  They no longer wait side by side: the first one you meet waits and holds
  0.3 nm (450 px) further down the river than the second, so it shows up
  and is fought before the second comes on screen. The second holds just
  short of the bridge as before. Each flies in mid-river on its own timing.
  New tuning value `gunship_stagger` (450 px).
* Easy and Normal keep one gunship per bridge. Bridge AA guns and the
  final-bridge gunboat are still the same on every level.

## 0.25.1 - Tidy-up (no gameplay change)

* **Six tuning values that did nothing are gone** from
  `data/balance/flight_tuning.tres`: the crossing jet's old missile timings
  (`fighter_cross_fire_delay`, `fighter_cross_second_shot`,
  `fighter_cross_second_ahead`, `fighter_cross_second_min`) and the gunboat
  and bridge AA range limits (`gunboat_max_range`, unused since 0.9.4, and
  `aa_max_range`, unused since 0.22.0). Every value left in the file is one
  the game reads.
* **Unused code removed:** two sound functions, an old crossing-jet
  constant (the per-level counts stay), the power-up names list, an options
  list, one race-screen helper, six art colour names and one test helper.
* **The unused `warn_critical` sound is gone** (the fuel warnings have had
  their own sounds since 0.10.0); `tools/make_audio.py` no longer makes it.

## 0.25.0 - Balance pass: new enemy counts and difficulty rules

* **New enemy counts on every river (Normal).** Set by hand:

  | River | Boats | Barges | Gunboats | Helis | Dive jets | Cross jets | Shore guns |
  |---|---|---|---|---|---|---|---|
  | Green Valley Run | 117 | 10 | 10 | 20 | 6 | 5 | 6 |
  | Redstone Gorge | 100 | 10 | 10 | 18 | 15 | 5 | 10 |
  | Frostfall River | 100 | 9 | 10 | 23 | 15 | 5 | 10 |
  | Iron Harbor | 95 | 20 | 10 | 15 | 15 | 5 | 14 |
  | Blackwater Marsh | 100 | 8 | 10 | 21 | 14 | 5 | 15 |
  | Ember Basin | 95 | 9 | 10 | 24 | 15 | 5 | 18 |
  | Emerald Delta | 95 | 11 | 10 | 20 | 16 | 5 | 19 |
  | Cascade Pass | 100 | 10 | 12 | 23 | 16 | 5 | 20 |

  Every river also has 4 bridge AA guns, 2 gunships and the final-bridge
  gunboat. Each river's version goes up, so its records start fresh.
  Written by `tools/set_enemy_counts.gd`.
* **Easy: 15% fewer of every enemy type**, crossing jets included (4
  instead of 5).
* **Hard: 15% more shooters only** (gunboats, helicopters, diving jets and
  shore guns). Patrol boats, cargo barges and the 5 crossing jets stay as
  on Normal. Hard shots still fly 20% faster.
* **Bridge AA guns, gunships and the final-bridge gunboat are the same on
  every level**: one gunship per wooden bridge on Hard too (it had two).
  Gunships still fire 3, 4 or 5 rounds a pass by level.
* **Shooters may bunch up.** Blackwater Marsh, Ember Basin, Emerald Delta
  and Cascade Pass now carry more helicopters, jets and guns than fit 300 px
  apart, so some sit closer together, more so on Hard. Random layouts still
  never put three in a row: the shuffler now tries harder to break up a run
  (more passes, guns can move, and travelling boats, barges and pods can
  swap places with a shooter).

## 0.24.0 - Vehicles redrawn to A1200 AGA standard

* **Every vehicle is redrawn so it matches the river scenery.** The player
  plane, the patrol boats (all eight river versions), the gunboat and its
  turret, the final-bridge gunboat, the cargo barge, the helicopters, the
  gunship, the crossing jets, the shore-gun bunkers and the bridge AA guns
  are now lit like hand-shaded 256-colour Amiga AGA sprites instead of the
  old one-size-fits-all bevel: fuselages, hulls and booms are lit as round
  tubes, cabins, turrets and canopies as domes, wings and decks as flat
  plates with a lit leading edge, all from the top left with a glint where
  the light catches. Raised parts (cabins, turrets, the fuselage over the
  wings) throw a short shadow on what is below them.
* **Longer colour ramps.** 30 new palette colours (121 in all, still far
  under the 256 a frame allows): an 8-step steel for the plane only, and
  7- and 8-step ramps for the hostile red, the navy hulls, the gunship's
  olive drab, the canopy glass and the warning glow. Shadows lean blue,
  highlights lean warm, the way AGA artists built their ramps. Vehicles
  now use 14 to 25 colours each (they used 10 to 15), and a river frame
  about 75 colours (it was about 60).
* **Coloured outlines.** The outline round each vehicle is near-black only
  on its shadow side (bottom and right); on the lit side it is the darkest
  shade of the part it wraps, so the edges look softer and richer.
* **The plane banks in two steps each way.** A half bank as it starts to
  slide sideways and a full bank once it is moving fast (over 80 px/s
  sideways): the low wing and tailplane foreshorten and drop into shadow,
  and the whole plane catches more light rolling left and less rolling
  right. The damaged (last life) look has all five frames too. The plane
  is redrawn as a WWII-style fighter with a yellow spinner, round cowling,
  elliptical wings with yellow tips, a bubble canopy and a tailplane, and
  stays 20 x 27 with the same hitbox.
* **Every vehicle keeps its size and hitbox**, its red (or amber when about
  to fire) threat colours, and its river colour versions. Hit flashes are
  now made from the sprite itself (white where it was light, pale grey
  where it was dark, the outline kept), so the shape still reads while it
  flashes.
* **HUD:** an empty smart-bomb slot is drawn as its own dim silhouette in
  the HUD colours. It used to be the bomb drawn see-through, which blended
  9 colours outside the palette into every frame; the frame palette check
  now passes again.
* Art previews in docs/art_previews and the palette exports in
  assets/palettes are regenerated.

## 0.23.0 - Out of fuel: glide, splash, explosion

* **Running out of fuel is no longer an instant explosion.** The engine
  coughs and dies, the propeller winds down, and the plane glides on for
  2.5 s, getting smaller and closing on its shadow as it loses height and
  rocking its wings as it comes down, while the river slows under it. Then
  it hits the water with a splash (a burst of spray, droplets and rings of
  foam, with its own sound) and blows up 0.6 s later. The usual respawn
  follows, about 4.3 s after the tank ran dry. If the glide ends over land
  it blows up there with no splash.
* Nothing can hit the plane during the glide, the controls do nothing, and
  the life (and the usual crash penalty) is lost at the explosion. Same on
  every river and level, and for each player in split screen.

## 0.22.0 - Bridge AA guns keep firing

* **The AA guns on the bridge towers keep shooting the whole time they can
  see the plane.** Each gun fires a flak burst every 1.3 s (was 1.6 s), the
  two guns of a bridge taking turns. They used to stop as you got near the
  bridge and only fired while you were 90 to 230 px away; now they open up
  as soon as they are on screen and carry on while you go past, firing at
  your tail until they scroll off the bottom. The only pause is point
  blank: a gun holds its burst while the plane is within 40 px of it and
  fires as soon as you are clear. Same on every river and level, and in
  split screen.

## 0.21.0 - A second marsh bridge and natural rapids

* **Blackwater Marsh has two small bridges** before the final bridge, like
  the other rivers. The new one is a third of the way along, in the Drowned
  Woods, with its gunship guard and AA guns. The river is re-laid out round
  it (course version 8, so old Marsh records stay separate) with the same
  mix of enemies and the same challenge budget.
* **Cascade Pass rapids look like white water.** The rows of chevrons are
  gone. Instead, short slanted foam streaks, white at the front and fading
  to spray behind, are scattered across the water in loose bands and drift
  the way the current pushes, and foam heaps up against the bank the water
  is pushed towards. The white water thins out at each end, so there is no
  longer a broken line across the river where the rapids start and stop.
  The push itself is unchanged.

## 0.20.0 - Cascade Pass, the eighth river

* **New river: Cascade Pass.** A summer mountain river: alpine meadows
  full of flowers, grey granite slabs and scree, dark pines and golden
  larches, a few stone-roofed chalets, and bright, clear water. It is the
  narrowest river, with two tight narrows. Sections: Alpine Meadows,
  Granite Gorge, Larch Woods, The Cascades, then the final approach to a
  stone viaduct. Two stone bridges on the way.
* **Rapids.** Nine stretches of white water, marked by rows of white
  chevrons sliding the way the current runs. Each one pushes the plane
  sideways at 36 to 46 px/s (about a third of its own sideways speed),
  left and right in turn, building up and dying away at the ends. A
  message calls out each one before you reach it ("RAPIDS: CURRENT PUSHES
  LEFT"). They only sit on fairly straight water, so the plane can always
  beat the push, even at full throttle. Same on every level.
* Granite shore bunkers. The same package and challenge budget as the
  other rivers.
* **The Championship is now eight rounds**, with Cascade Pass last. The
  river select list now scrolls (six rivers at a time).

## 0.19.0 - Emerald Delta, the seventh river

* **New river: Emerald Delta.** A tropical river mouth: jungle canopy and
  palms, mangrove roots and mud banks at the water's edge, stilt villages
  with canoes pulled up, and rice paddies. The water is a wide, muddy
  olive-brown that braids round three big islands and two small ones.
  Sections: Mangrove Mouth, Stilt Villages, The Braids, Paddy Country, then
  the final approach to a timber trestle. Two rope bridges on the way.
* **Sandbars.** 22 low banks of wet sand sit in the open water, off towards
  the banks, in three sizes. They are solid: flying into one crashes the
  plane ("RAN AGROUND"). They stay put in every layout and are the same on
  every level.
* Timber-hulled patrol boats, and shore bunkers hidden under jungle leaves
  that flash before they fire. Fuel pads in both channels of every big
  split. The same package and challenge budget as the other rivers.
* **The Championship is now seven rounds**, with Emerald Delta last.
* Palette: three new colours for the delta water (91 in all).

## 0.18.0 - Ember Basin, the sixth river

* **New river: Ember Basin.** Black basalt banks and grey ash, lava
  glowing in cracks and flowing in fields away from the water, cinder
  cones, obsidian spires and burnt trees. The river is a dark mineral teal
  so boats, shots and fuel pads stay easy to see. Sections: Ash Flats, Lava
  Fields, Cinder Cones, Obsidian Run, then the final approach to a basalt
  arch. Two charred wooden bridges and two small islands on the way.
* **Steam vents.** 22 vents sit in the river, each a ring of basalt rocks
  round a dark, bubbling mouth. Every 3.2 s a vent glows orange for 0.7 s
  as a warning, then blows a column of steam for 0.9 s. Flying through
  the steam crashes the plane ("CAUGHT IN THE STEAM"); flying over a vent
  that isn't blowing is safe. Neighbouring vents blow at different times.
  They stay put in every layout and are the same on every level.
* Same rules as the other rivers: about 6 minutes at medium throttle,
  five fuel pads, 5 gunboats, 5 power-up pods, a gunboat guarding the
  final bridge, gunships on the wooden bridges and 5 crossing jets. Boats
  and shore bunkers come in basalt colours. Its challenge budget sits
  inside the same band as the other rivers.
* **The Championship is now six rounds**, with Ember Basin last. A
  championship saved after five rounds carries on to round six.
* **The river select list scrolls** once there are more than six rivers:
  six show at a time, the list follows the chosen river, and arrows and a
  slim bar left of the list show there is more above or below.
* Palette: three new colours for Ember Basin's water (88 in all).
* Tools: `tools/layout_courses.gd -- --only=<id>` lays out just one river.

## 0.17.3 - River list lines up with the details panel

* **The river list on the river select screen now lines up with the
  details panel on the right.** The list used to start 3 px higher than
  the panel and stop 50 px short of its bottom. Now the first river's frame
  starts on the panel's top edge, the last river's frame ends on its bottom
  edge, and the rivers are spaced evenly between them. Same in Solo Flight
  and the Two-Player River Race.
* The yellow selection ring is now drawn inside the row's frame, so the
  chosen river never sticks out past the panel's edges.
* The spacing works out by itself for six rivers too (2 px gaps).

## 0.17.2 - Third-party licence file in the release

* **Release packages now include `THIRDPARTY_LICENSES.txt`** next to the
  executable: the Godot Engine 4.7.2 MIT licence plus the copyright
  notices and full licence texts of every third-party library built into
  the engine (Godot's `COPYRIGHT.txt` for the 4.7.2-stable tag).
  `install.sh` copies it to `~/.local/share/abtf/` with the other docs.
* `tools/release/update_thirdparty_licenses.sh` regenerates the file for
  the version in `tools/pi/GODOT_VERSION`. `package_linux.sh` stops if the
  file is missing or for another Godot version.
* No change to the game itself.

## 0.17.1 - The Opening March plays on the load screen

* **The Opening March now plays on the load screen**, the picture shown at launch,
  instead of on the title menu. The load screen stays up for the whole
  song (about 68 s, was 7 s). Any key or controller button skips it. The
  music then fades with the picture, and the title menu starts the Mission
  Briefing.
* **The title menu always plays the Mission Briefing.** The attract demo
  starts after 20 s with no input again, as before 0.17.0.
* No separate load screen music is needed, so the game no longer looks for
  `load_screen_music.ogg`.

## 0.17.0 - New music

* **All the music is new, composed for the game**, in `assets/music/` as OGG
  Vorbis (44.1 kHz stereo). The old generated MOD-style tunes are gone.
  * **Title screen: Opening March (1:08), played once.** If nobody presses
    anything, the attract demo starts when it ends (it used to start after
    20 s). The first key or button fades the March out and starts the
    Mission Briefing.
  * **Menus: Mission Briefing (0:50), played once.** It carries on, without
    restarting, across the title menu, river select, championship and
    options screens. When it ends, the menus are quiet until a river is
    played.
  * **Rivers: River Assault (2:13), looping, the same on every river**,
    solo and race (it replaces the five river themes). The menu music
    fades during the countdown and the river music starts at GO. The attract
    demo plays it too.
  * **River report: Mission Completed (0:14)**, or **Mission Failed (0:08)**
    when the run fails, both played once.
  * **Entering initials: no music**, just the sound effects.
  * **Championship win: Mission Completed.**
  * **High scores: High Scores (0:15), played once.**
* **Every track plays at the same loudness.** River Assault and Mission
  Briefing were recorded much quieter (17 dB and 8 dB), so the game turns
  them up; the gains are in `Sound.MUSIC`.
* **Music changes fade:** the old track fades out over half a second
  before the new one starts.
* **Load screen music, ready for when it arrives:** save it as
  `assets/load_screen/load_screen_music.ogg` (or `.wav`) and it plays on
  the load screen and fades out with the picture. Until then the load
  screen is silent.
* After someone has used the title menu, the demo waits 60 s with no
  input (was 20 s) so the briefing isn't cut short.
* `tools/make_audio.py` no longer writes the old music (`--old-music`
  writes it again), and the ten old music files are removed.

## 0.16.0 - More power-ups, knots and nautical miles

* **Every river now has five power-up pods: two smart bombs, two shields
  and one spread shot** (it was one of each). Two patrol boats on each
  river became the new pods (80 to 119 boats per river, so the enemy mix
  barely changes). In the authored layout the five sit evenly along the
  river, at about 20%, 35%, 50%, 65% and 80%, and the two bombs are never
  next to each other. Random layouts move them as before, with the same
  counts. `tools/add_more_powerups.gd` made the change.
* **You can carry two smart bombs (was three).** The solo HUD's SMART
  BOMBS row shows two slots, one per bomb pod on a river. The race strip
  still shows `BOMB n`. The solo help text now says `SAVE BOMBS: PRESS B`.
* **Leftover bonus:** still 250 per unused smart bomb, so now up to 500
  (was up to 750 in theory, but with one bomb pod per river it could only
  ever pay 250).
* **The HUD speaks knots and nautical miles instead of pixels.** One
  nautical mile is 1,500 px (`px_per_nm` in `flight_tuning.tres`).
  * **Airspeed:** `SPEED 257 KTS` in the solo panel and `257 KTS` on each
    race strip: 154 kts at minimum throttle, 257 at half, 360 at full (it
    used to read 95 to 240 with no unit). The race strip's throttle gauge
    is 10 px shorter to fit.
  * **Distance to the final bridge:** the solo panel's TO THE BRIDGE now
    counts down `24.0 NM` to `0.0 NM` in tenths (it showed px). Each race
    strip has a new `TGT 18.3 NM` on the timer row.
  * **Race gap:** `AHEAD 0.25NM` / `BEHIND 0.25NM` (it was px). BOMB and
    CHAFF moved a few px left to make room.
  * **River select:** `LENGTH 24.0 NM  (ABOUT 6 MIN)` (was 36000 PX).
  * Speed and distance agree: at the knots shown, the miles count down in
    real time. Display only: the plane flies exactly as before. The debug
    overlay (F3) still shows px and px/s.
* Course versions are unchanged, so high-score tables and records are kept.

## 0.15.1 - Bomb and chaff counts off the river

* **The smart bombs and chaff you carry are no longer drawn on the river
  view.** They used to sit in the view's top-right corner, over the
  scenery.
  * **Solo:** they're now in the right-hand panel under KILLS and HITS.
    SMART BOMBS shows three bomb slots (bright when carried, faded when
    empty, with the same glint as before). CHAFF shows the count and one
    pip per chaff, and the label turns red when none is left.
  * **Two-Player River Race:** each player's strip shows `BOMB 2  CHAFF 4`
    on the BRIDGE / KILLS row, before AHEAD / BEHIND. The count turns red
    when the chaff is gone.
  * The spread and shield timers stay at the top left of the view.

## 0.15.0 - Leftover bonus

* **A leftover bonus for unused chaff and smart bombs.** When you bring
  down the final bridge, every chaff and smart bomb you are still carrying
  earns points, and the river report lists them as their own lines:
  `CHAFF LEFT 3 X 100 ... 300` and `SMART BOMBS LEFT 2 X 250 ... 500`.
  * **Chaff:** a full load left unused is worth 400 on every level, so each
    one is worth 50 on Easy (8 carried), 100 on Normal (4) and 200 on Hard
    (2). Hard's two count for as much as Easy's eight.
  * **Smart bombs:** 250 each (up to 3 carried, so up to 750), the same as
    a gunboat.
  * Paid only when the river is cleared, like the completion bonus. On a
    failed run the report still shows how many were left, for 0 points.
  * The bonus goes into your score before the high-score check, so it can
    lift you up the table. It doesn't count towards an extra life (the run
    is over by then). Both pilots in a race get their own.
  * The old "LEFT OVER" line is gone: the fuel left now shows on the
    completion bonus line (`COMPLETION BONUS  FUEL 45%`), which is where
    it already earned its points.
* **The short test river is gone from the river select screen.** It was a
  development aid. The automated tests still fly it, and
  `--course=green_valley_proto` still starts it from the command line, but
  players now see just the five rivers.
* The high-score tables are unchanged (top ten per river and difficulty,
  plus the championship, with initials by keyboard or pad, from HIGH SCORES
  on the main menu).

## 0.14.5 - Load screen art

* **The load screen now shows the real title art**: the fighter plane
  over the gorge river, gunships and the great bridge, with the "A Bridge
  Too Far" logo and the "Developed and Published by Upstairs Room
  Software" credit. It replaces the placeholder in
  `assets/load_screen/load_screen.png`, upscaled from 1672 x 941 to
  1920 x 1080 (same 16:9 shape) with a Lanczos filter so it fills the Pi's
  1080p screen.
* "PRESS SPACE OR ANY BUTTON" now has a drop shadow as well as its dark
  backing, so it stays crisp over the bright water. It sits in the bottom
  strip, clear of the title and the credit.

## 0.14.4 - WWII bomb icon

* **The smart bomb now looks like a WWII aerial bomb** instead of a
  cartoon round bomb with a fuse: an olive-drab body with yellow bands, a
  pointed fuze and a box tail fin, nose down. The HUD icon (top right,
  glinting) and the power-up pod's icon both use the new shape.
* The "CHAFF" count moves down a little while a bomb is carried, so it no
  longer touches the bomb icon.

## 0.14.3 - Darker still, slower gunships

* **Night is another 20% darker** outside the headlight and the pool of
  light round the plane (the darkness is now 84% thick, was 80%).
* **Bridge gunships move 10% slower** again: 101.25 px/s sliding to a pass
  (was 112.5) and 70.875 px/s raking across the river (was 78.75).

## 0.14.2 - Darker nights, band-free fog

* **Night is 20% darker** outside the headlight and the pool of light round
  the plane (the darkness is now 80% thick, was 74%).
* **No more bands in the fog.** The clear strip round the plane had hard
  edges, and the haze ahead had straight contour lines that showed as
  stacked bands on some screens. The haze is now one continuous eased
  curve whose edges wander softly, with a grain too faint to see that hides
  colour steps.
* Same textures and draw count, so the frame rate is unchanged. Gameplay is
  untouched.

## 0.14.1 - Smoother night and fog

* **Night and fog no longer look pixelated.** The darkness, headlight,
  glows, haze and fog banks are now smooth gradients drawn with linear
  filtering, instead of a few dithered steps in chunky blocks. The
  headlight cone has a softer edge.
* Same textures and draw count as 0.14.0, so the frame rate is unchanged
  (solo and split-screen). Gameplay is untouched.

## 0.14.0 - Night and fog flying

* **Fly any river by DAY, at NIGHT or in FOG.** Choose on the river select
  screen with **X on the pad (C on the keyboard)**, which cycles day,
  night, fog; the choice is shown at the top ("FLYING IN NIGHT") and
  saved for next time. It works for solo flights, races and
  championships.
  * **Night:** the river is dark blue; the plane's headlight lights a
    cone ahead and a pool round the plane. Shots, explosions, fuel pads,
    power-up pods and the muzzle flash glow.
  * **Fog:** a haze that thickens with distance ahead of the plane
    (close by stays clear at any throttle), with fog banks scrolling down
    the river and drifting sideways. Targets appear late.
* Only the picture changes: enemies, scoring and records are the same, so
  high-score tables are shared with day flights. The HUD shows "NIGHT
  FLIGHT" / "FLYING IN FOG", and the river report names it.
* Cheap on the Pi: one or two overlays per view plus small glow sprites
  (no 2D lights). `--conditions=night` (or `fog`) runs the benchmark that
  way; the benchmark and the title demo otherwise fly by day. Code:
  `scripts/gameplay/conditions.gd`, `scripts/gameplay/conditions_fx.gd`.

## 0.13.1 - Slower gunships

* Helicopter gunships move **25% slower** side to side: sliding over to
  start a strafing pass 112.5 px/s (was 150), raking across the river
  78.75 px/s (was 105), and their hover drift. The strip they rake is the
  same width, so a pass now lasts longer and its rounds are spread over
  more time. Backing off up the river ahead of the plane is unchanged
  (it keeps pace with the plane). Values: `gunship_move_speed` and
  `gunship_rake_speed` in `scripts/gameplay/flight_tuning.gd`.

## 0.13.0 - Gunships, river report, pause options, load screen

* **Helicopter gunships guard the lesser (wooden) bridges**, never the
  final bridge (that has its gunboat). A gunship waits in front of the
  bridge; as you come up it backs off up the river ahead of you, staying
  near the top of the view, until it is just short of the bridge, and
  holds there. Every couple of seconds it flashes amber, slides over your
  line and **strafes**: it rakes a strip about 96 px wide with cannon
  rounds fired straight down the river. Dodge out of the strip or through
  a gap between rounds. **Three hits** bring one down (400 points); a
  smart bomb does it at once; flying into one costs a life.
  * Easy: one gunship per bridge, 3 rounds a pass, 2.1 s between passes.
  * Normal: one per bridge, 4 rounds, 1.6 s.
  * Hard: two per bridge (they take turns), 5 rounds, 1.25 s, and their
    rounds fly 20% faster like every Hard shot.
  * Values: the "0.13.0 helicopter gunships" group in
    `scripts/gameplay/flight_tuning.gd`, and `GUNSHIPS`,
    `GUNSHIP_ROUNDS`, `GUNSHIP_PAUSE` in `scripts/gameplay/difficulty.gd`.
* **River report** at the end of every river (solo, and side by side for
  both pilots in a race), before the results and any high-score
  initials: each kind of target destroyed out of how many the river had,
  with the points it earned, the completion bonus, points lost to
  crashes, the total, and the **chaff, smart bombs and fuel left over**.
  Then six **medals**: Cleared (final bridge down), No Losses (cleared
  without losing a plane), Marksman (half your shots hit, at least 20
  fired), Demolition (every lesser bridge down), Gunship Ace (every
  gunship down) and Big Game (the final-bridge gunboat sunk). Rows tick
  in; A shows it all at once, A again continues. Leftovers don't add
  points (yet).
* **Pause menu: OPTIONS.** Music and effects volume, **SHOW FPS** (a
  frame-rate counter in the corner of the view; one counter at the top of
  the divider in a race) and a **CONTROLS** page listing the keys for
  both keyboard players and the gamepad buttons. Controls are still
  remapped in Options on the title screen, which also has SHOW FPS now.
  Saved straight away.
* **Load screen** at launch: a full-screen picture for 7 seconds, or
  until Space, any key or any controller button is pressed, then the
  title screen. To use your own picture, save a **1920 x 1080 PNG** as
  `assets/load_screen/load_screen.png` (a `.jpg` with the same name works
  too). It is shown at the screen's own resolution, so a 1080p picture
  stays sharp; other sizes are scaled to fit, with black bars if it
  isn't 16:9. The game reads the file directly, so no import is needed.
  The benchmark and autopilot skip it.
* New sounds (generated by `tools/make_audio.py --m11`): the gunship's
  chin gun, a medal chime and the report's tally tick.

## 0.12.1 - Crossing jets fire at 2.1 s

* A crossing jet fires its heat seeker **2.1 s after it appears** (0.12.0:
  2.75 s). That is before it leaves the view (it takes about 2.4 s to
  cross), so the seeker comes from the jet itself, which you can see. It
  still flashes for the last half second first.

## 0.12.0 - Five crossing jets, later seekers, extra lives

* **Crossing jets fire 2.75 s after they appear** (0.11.1: 2 s), still
  flashing for the last half second first.
* **Exactly 5 crossing (diagonal) jets on every river, on every level.**
  They are no longer scaled with the other enemies. Before, Green Valley
  had none, Blackwater Marsh 2, Frostfall River 1 / 2 / 3 (Easy / Normal /
  Hard), Iron Harbor 8 / 10 / 12 and Redstone Gorge 10. Rivers with more
  keep 5 evenly spread ones; rivers with fewer get new ones in open river
  (alternating sides), placed with the random layout's fairness rules.
  Diving jets are still scaled by level. With chaff at 8 / 4 / 2, Easy
  has chaff to spare, Normal has to outrun one seeker and Hard three.
* **Extra life every 10,000 points** (10,000, 20,000, 30,000 ...), with an
  "EXTRA LIFE!" message and a rising jingle. Each threshold counts once,
  so losing points to a crash and passing it again gives nothing more. In
  a race each player earns their own. With more than 6 lives (4 in a
  race) the HUD shows one plane icon and a count. Value:
  `extra_life_every` in `scripts/gameplay/flight_tuning.gd`.

## 0.11.1 - Crossing jets fire sooner

* A crossing jet now fires its heat seeker **2 s after it comes into
  view** (it flashes for the last half second as a warning) instead of
  waiting until it has flown past the plane. The seeker starts from the
  jet, ahead of and to the side of the plane, and turns to chase it.
  Shooting the jet down within those 2 s still means no missile. Speed,
  the speed cap and chaff are unchanged. Value: `seeker_launch_delay` in
  `scripts/gameplay/flight_tuning.gd`.

## 0.11.0 - Heat-seeking missiles and chaff

* **Crossing jets fire heat seekers.** The jets that come in diagonally
  from a top corner no longer fire their two missiles on the way in.
  Instead, once a jet has flown past the plane (off the side of the view,
  24 px below the plane's row) it fires one **heat seeker** that chases the
  plane from behind. It comes in from the bottom corner on the jet's side
  and steers after the plane (up to 2.4 radians a second). The jets that
  dive straight down the river are unchanged. Shooting a crossing jet down
  before it gets past you means no missile.
  * **Speed:** the seeker flies 1.25x the plane's speed, but never faster
    than 1.25x the speed at 25% throttle (minimum speed plus a quarter of
    the throttle range: 85.5 px/s, so the cap is 106.9 px/s, about 50%
    throttle). Fly faster than that and it falls behind and is lost; fly
    slower and it catches you. While it is catching up it stays in sight
    at the bottom edge of the view (the plane sits close to the bottom at
    low throttle); off screen at launch, a blinking red marker shows where
    it is. Out of fuel after 8 s it blows up by itself.
  * **Hard does not speed it up:** the cap above is the same on every
    level (Hard's +20% still applies to every other enemy shot).
  * **Chaff:** press **X** on the pad (**C** on the P1 keyboard, **R** on
    the P2 keyboard; remappable in Options) to drop a cloud of chaff
    behind the plane. Every heat seeker in the air goes after it instead,
    can no longer hurt you, and blows up 2 s later. Each press uses one
    chaff whether or not a seeker is coming.
  * **Chaff per river:** Easy 8, Normal 4, Hard 2. It does not come back
    when you lose a plane; each river (and each championship round)
    starts with a full load. The count is shown at the top right of the
    view, under the smart bomb ("CHAFF 4", red at 0); in a race each
    player sees their own.
  * Pad X used to be a spare Fire button; it drops chaff now (A still
    fires). Keyboard X is still the smart bomb.
  * New sounds: a lock-on warble with a rocket roar when a seeker
    launches, and a pop and crackle for chaff (`tools/make_audio.py --m9`).
  * The demo autopilot drops chaff when a seeker it can't outrun gets
    close. Values: the "0.11.0 heat seekers and chaff" group in
    `scripts/gameplay/flight_tuning.gd`, chaff counts in
    `scripts/gameplay/difficulty.gd`.

## 0.10.0 - Difficulty levels, final-bridge gunboat and sound polish

* **Difficulty levels: Easy, Normal and Hard.** Normal is the game as it
  was in 0.9.4.
  * **Easy:** 15% fewer enemies and 10% less fuel burned
    (`fuel_drain_min` / `fuel_drain_max` x0.9).
  * **Hard:** 15% more enemies, and every enemy shot flies 20% faster:
    helicopter and jet missiles, gunboat and shore-gun shells, and AA flak
    (`enemy_bullet_speed` x1.2, so each shot keeps its own extra scale).
  * "Enemies" means patrol boats, helicopters, jets, shore guns, barges and
    gunboats; each type is scaled on its own and rounded (a river with 4
    gunboats has 3 on Easy and 5 on Hard; Green Valley has 134 / 157 / 180
    enemies in all). The extra Hard enemies are placed with the random
    layout's fairness rules. Floes, piers, fuel pads, power-ups, bridges
    with their AA guns and the new final-bridge gunboat are the same on
    every level. Values: `scripts/gameplay/difficulty.gd`.
  * **Choosing it:** on the course select screen press **left/right** on
    the D-pad (solo and race). Starting a championship, the DIFFICULTY row
    above 1 PLAYER / 2 PLAYERS sets it with left/right; a saved
    championship keeps its level. The level is remembered between games,
    shown on the flight HUD and on the race results.
  * **High scores and personal bests are kept per level.** Your scores
    from before 0.10.0 are the Normal tables. On the high-score screen,
    left/right changes river and up/down changes level.
  * `--difficulty=easy|normal|hard` on the command line; the benchmark
    and the attract demo fly Normal unless told otherwise.
* **Final-bridge gunboat.** One big gunboat (two turrets) guards every
  final bridge, 110 px in front of it. It sails straight across the river
  from bank to bank, side on, so it is an easy target: eight hits sink it
  for 1000 points. While the plane comes up to it the turrets take turns
  firing a shell every 1.2 s (none from closer than 50 px; the shells get
  the Hard speed-up too). It soaks up shots aimed at the bridge while it is
  in the way, and flying into it costs a life (it sails on), so if you
  don't sink it you have to time your pass round it. A shield takes the
  knock instead (the gunboat takes a hit). The demo autopilot was taught
  to steer round it: 60 test flights at the final bridge on Normal and
  Hard lost no lives to it.
* **Sound polish** (all new sounds made by `tools/make_audio.py --m8`):
  * Each power-up has its own pickup sound: three rising zaps for spread
    shot, a blooming shimmer for the shield, a heavy clunk and "armed"
    tone for the smart bomb.
  * The smart bomb going off has its own long blast: a falling whistle, a
    deep thud and a rolling shock wave.
  * Gunboats (and the final-bridge gunboat) fire with a sharp, metallic
    deck-gun bark instead of the shore guns' boom.
  * **Low-fuel warning:** a two-note cockpit chime every 1.6 s below 25%,
    switching at once to urgent triple pips every 0.6 s below 10%. (It used
    to be the same beep the menus use for "not allowed".)
  * **Damage warning:** a "whoop-whoop" siren when your shield is knocked
    out and when you come back on your last plane ("LAST PLANE!").
  * The old shared power-up chime and smart-bomb sound are retired.
* Frame rate: Hard adds about 23 enemies to a river and one gunboat is
  added at the final bridge; the simulation cost is unchanged within
  measurement here (two-player benchmark, software renderer, Normal and
  Hard alike). Please confirm 60 fps on the Pi with
  `-- --bench --race --difficulty=hard`.

## 0.9.4 - Gunboats really fire three shells

* **Fix:** gunboats only fired while the plane was 60 to about 200 px
  behind them, a window the plane crossed in about a second, so at medium
  throttle you saw one shell and at full throttle often none. Now:
  * The burst starts as the gunboat comes on screen: the first shell goes
    0.25 s after it comes into play just above the view
    (`gunboat_first_shot`, was 0.9 s), so in practice as it appears.
  * It keeps firing, 1.2 s apart, for as long as it is on screen, even
    after you have passed it (then the shell chases your tail).
  * Fairness: never from closer than 50 px ahead of you
    (`gunboat_min_range`, was 60) or 30 px once you have passed
    (`gunboat_min_range_behind`); a shell held back goes as soon as it is
    allowed.
* Result, flying past without shooting it: all 3 shells up to about half
  throttle; 2 at three-quarter and full throttle, where you pass the
  gunboat and it leaves the screen before a third at 1.2 s spacing. Slow
  down to see the full burst.

## 0.9.3 - Gunboats stay on screen longer

* **Gunboats** head upriver 10% faster (`gunboat_upriver_scale`), about
  22.9 px/s instead of 20.8, so the plane overtakes them more slowly and
  they stay on screen longer. Their side-to-side speed near the final
  bridge is unchanged.

## 0.9.2 - Faster gunboat fire

* **Gunboats** fire their three shells 1.2 s apart (was 1.3 s,
  `gunboat_fire_interval`), and their shells fly 5% faster
  (`gunboat_shell_speed`, on top of the shore-gun shell speed). Shore guns
  are unchanged.

## 0.9.1 - Saved smart bomb, tougher gunboats and bridges

* **Smart bomb is kept for later:** flying into the white pod no longer
  sets it off. A big black bomb with a lit fuse appears in the top-right
  corner of your view (each player sees their own in a race; "X2" shows if
  you carry more than one, up to 3, `smart_bomb_max`). It is kept if your
  plane goes down.
  * Press **B** on the gamepad (X on the P1 keyboard, E on the P2
    keyboard; remappable in Options) to set it off. Every enemy on screen
    takes 5 hits (`smart_bomb_damage`), as if shot five times, so
    helicopters, jets, shore guns, AA guns, boats, barges and gunboats all
    go down and score. All enemy fire in the air is cleared too. Bridges
    and fuel pads are not hit.
  * The solo controls box lists BOMB, and the help text says to save it.
* **Gunboats:** take 5 hits to sink (was 3). They always head upriver,
  whatever the river layout said, until they are near the final bridge.
  Each one fires up to 3 shells, 1.3 s apart (`gunboat_shots`,
  `gunboat_fire_interval`), then stops; a new life gives them their shells
  back.
* **Bridges:** every bridge takes 6 hits, the wooden bridges (was 2) and
  the final bridge (was 4). A wooden bridge now shows a scorch mark for
  each hit. The race screen's bridge boxes are narrower so six fit.
* High-score tables are kept: course versions are unchanged.

## 0.9.0 - Power-ups, gunboats, bridge AA and attract mode

* **Power-ups:** three rare pods float on every river, one of each kind.
  Fly into a pod to collect it (shooting doesn't hurt it). Each one plays
  a chime and shows its name.
  * **Spread shot** (orange pod): for 15 s (`spread_time`) every burst
    fires three bullets, one straight ahead and two angled out.
  * **Shield** (cyan pod): a bubble round the plane that stops the next
    enemy shot or collision, then pops with a short moment of safety
    (`shield_grace`). It lasts 30 s (`shield_time`) if nothing hits it and
    blinks in its last 3 s. It does not save you from the banks, ice,
    piers or bridge towers.
  * **Smart bomb** (white pod): goes off at once. Every enemy on screen is
    destroyed and scores, and all enemy fire in the air is cleared. A white
    shock wave rings out from the plane.
  * Spread shot and shield are lost when the plane goes down. Their time
    left shows in the top-left corner of your view (both race screens).
* **Armed gunboats:** 4 to 7 per river (Green Valley 4, Redstone and
  Frostfall 5, Blackwater 6, Iron Harbor 7). Grey with red trim, bigger
  than patrol boats, three hits to sink, 250 points. The turret turns to
  follow you, flashes amber, then fires a yellow-orange shell straight at
  you every 2.8 s, never from closer than 60 px.
* **Bridge AA guns:** both stone towers of every wooden bridge carry an AA
  gun. As you come up to the bridge they flash and take turns firing cyan
  flak bursts down the river at you. They stop once you are within 90 px,
  so nothing is fired point blank while you thread a gap. Shoot one off
  its tower for 150 points.
* **Fairness:** gunboats only go on water at least 120 px wide, out of the
  start and checkpoint grace zones, and as far as they can from
  helicopters, jets, shore guns and each other. Every random layout keeps
  the same number of gunboats and pods. They replaced some patrol boats,
  so the rivers are no longer than before.
* **Enemy fire colours:** shells (shore guns and gunboats) yellow-orange,
  helicopter missiles magenta, jet missiles green, AA flak cyan and white.
  High-contrast shots covers the flak too.
* **Attract mode:** leave the title screen alone for 20 s and the game
  flies a silent demo on a random river (from a random checkpoint) for
  40 s, then shows each high-score table for 5 s, then returns to the
  title. Any key or button goes straight back to the title.
* The solo HUD's help text now says the final bridge takes 4 hits.
* High-score tables are kept: course versions are unchanged.

## 0.8.3 - Airspeed readout

* The SPEED figure on the HUD (solo and both race screens) now reads 95 at
  minimum throttle up to 240 at full throttle (`shown_speed_min` /
  `shown_speed_max`). This is display only: the plane flies exactly as
  fast as before. The debug overlay still shows the real px/s.

## 0.8.2 - Two-missile jets, spinning propeller

* **Crossing jets fire twice:** the first missile is aimed to meet your
  plane, 0.35 s after the jet appears, as in 0.8.1. One second later
  (`fighter_cross_second_shot`) a second one goes into your path ahead of
  you, aimed where you will be 1 s after the first would have met you
  (`fighter_cross_second_ahead`), so it is something to steer round.
  * It is only fired from at least 85 px away (`fighter_cross_second_min`),
    so there is always time to see it. Fired closer, it was an unfair
    point-blank hit. At full throttle, where the jet passes close above
    you, it often holds the second missile.
  * It is skipped if you have already gone down.
  * Jet missiles never fly flatter than 45 degrees, so none can sweep
    sideways along your row, where only a change of speed would dodge it.
  * The jet's line now stays at least 40 px above your plane's row
    (was 12), which gives the second missile room.
* **Propeller:** now spins. It has four frames (blades across, turning
  with a glint, end-on, back face) cycled 30 times a second, for both
  players. Before, it flicked between two near-identical frames and looked
  still.

## 0.8.1 - Tougher final bridge, diving crossing jets

* **Final bridge:** takes 4 hits instead of 3. The HUD shows four marks
  and the deck shows a scorch mark for each hit.
* **Crossing jets:** they used to slide in low from the side of the
  screen, over the bank, and were no threat. Now a crossing jet comes in at
  a top corner of the screen (a chevron warns there first), fires a
  missile at where your plane is heading about a third of a second later,
  flies diagonally across the river above you, where you can shoot it
  down, and leaves past the far side. Its line always reaches your
  plane's height only once it is off screen, so it never rams you over the
  river, even at full throttle where the plane sits higher on screen. It turns to point along
  its path. Jets that dive straight down the river are unchanged.
  Tuning: `fighter_cross_time` (2.4 s across), `fighter_cross_exit` (it
  leaves at 72% of the view height at most, and always above the plane) and `fighter_cross_fire_delay` (0.35 s).

## 0.8.0 - Championship, options and release packages

Milestone 6, part 2.

* **Championship** on the title screen: all five rivers in a row, for one
  or two players. Each river is flown once (no retry).
  * **Two players**, per river: 3 points for the fastest finish (only a
    finished run can win it), 2 for the highest score, 1 for destroying the
    final bridge. Tied players both get the full points.
  * **Standings** after every river: each river's times, scores and points,
    the totals, and the places.
  * **Overall order:** most points, then more rivers completed, then lower
    total time over the completed rivers, then higher total score. If all
    of those are level, the championship is shared. The standings say which
    rule decided it.
  * **One player:** your total score and rivers completed.
  * The final total score can enter a **championship high-score table**
    (with initials, one- and two-player alike), next to the river tables.
  * **Progress is saved after every river.** After QUIT TO MENU, a crash or
    a power cut, CHAMPIONSHIP on the title screen offers to continue
    (the river you were flying is flown again).
* **Options** (title screen): music and effects volume, fullscreen
  (now remembered), stick dead zone, autofire (on: hold Fire to keep
  shooting; off: one shot per press), **high-contrast shots** (white and
  black outline on every bullet, missile and shell), **reduce flashing**
  (steady warnings; the plane dims instead of blinking after a respawn)
  and the controller test. Everything is saved straight away.
* **Control remapping:** Options > Controls has a page each for the P1
  keyboard, the P2 keyboard and gamepads. Pick an action and press the new
  key or button. Giving an action a key that another action already has
  swaps the two, so nothing is ever left without a key. On gamepads the
  stick, D-pad left/right and the triggers always work as well. The
  controls box during a flight shows the current keys. P2 can now pause
  from the keyboard (T).
* **Title screen:** SOLO FLIGHT, TWO-PLAYER RACE, CHAMPIONSHIP, HIGH
  SCORES, OPTIONS, QUIT (GDD 13).
* **Audio:** pause and resume sounds, a letter tick in the initials entry,
  a confirm sound for remapping, a high-score jingle when you make the
  table, and a championship fanfare. All original, made by
  `tools/make_audio.py`.
* **Crash recovery:** an unplugged controller now pauses a solo flight
  too. After a crash the game starts in a window once, in case fullscreen
  was the problem.
* **Release packages:** `tools/release/package_linux.sh` builds
  `abtf-<version>-linux-arm64.tar.gz` (and x86_64), each with the game,
  `install.sh` / `uninstall.sh`, the install guide and the licences.
  [docs/INSTALL.md](INSTALL.md) has the clean-install steps.
  [docs/LICENSES.md](LICENSES.md) covers every asset (all original) and the
  Godot licence. `abtf -- --licenses` prints the engine's notices.
* **Tests:** championship scoring and ties, options and remapping, and a
  check that every script and scene loads.

## 0.7.0 - High scores with your initials

Milestone 6, part 1.

* **Top ten per river:** every river has its own arcade high-score table.
  When a run makes the top ten, a NEW HIGH SCORE panel asks for three
  initials before the results:
  * **up / down** (stick, D-pad, triggers or arrow keys) changes the letter
    and scrolls when held; letters, digits, space and . - ! ?
  * **A / Fire / right** moves to the next letter; on the third it saves;
  * **B / left / Backspace** goes back a letter;
  * on the keyboard you can also just type the letters.
  The panel starts with the initials you used last time.
* **Races too:** in a Two-Player River Race both pilots can enter the
  table, each on their own pad (P1 arrows + Space, P2 W A S D + F on the
  keyboard), at the same time. The higher score is written first, so the
  places shown are the places you get. Race runs still don't change the
  solo personal bests.
* **Random layouts:** each game's enemy layout is different, but the river,
  the number of each enemy and the fairness rules are the same, so one
  table per river is a fair contest. Each entry also remembers its layout
  number, finish time (or NOT FINISHED), mode (SOLO / RACE) and date.
  Equal scores: the older entry stays above.
* **HIGH SCORES** on the title screen and on the results menus shows the
  tables (left / right changes river); the entry you just made blinks.
  Course select shows each river's top entry.
* **Saves upgrade themselves:** the records file now has a format number.
  A 0.6.x file is upgraded on first start: your personal bests stay, and
  each river's best scores are copied into its new table with ??? as the
  initials. The original file is kept as `records.cfg.v1.bak`.
* **Crash-safe saving:** saves are written to a temporary file and then
  swapped in, with the previous file kept as `.bak`, so a crash or power
  cut mid-save can't wreck your records. A damaged file is restored from
  the backup automatically (and kept as `.corrupt`).
* **Crash notice:** if the game didn't close normally last time (crash,
  power cut, pulled plug), the title screen says the saves were checked.
* **Tests:** the two-player race test now flies the authored layout; it
  sometimes failed since random layouts arrived in 0.6.0.

## 0.6.1 - Controllers work in every menu

* **A selects, B goes back, everywhere:** Godot 4 gives its menu actions
  no gamepad buttons, so the D-pad moved the cursor but A did nothing on
  the title screen and the pause menu, and B never backed out. Now, on any
  connected pad (either player's):
  * **A** (bottom face button) or **Start** selects;
  * **B** (right face button) goes back: title screen jumps to QUIT,
    course select returns to the title, pause resumes, results go to
    course select;
  * **Start** still pauses and resumes during a flight or race.
* Works the same on Xbox, 8BitDo and PlayStation-style pads (Cross
  selects, Circle backs out), because Godot reads every known pad by
  button position.
* **Controller test:** hold Start *or* B for 2 seconds to leave.
* Pause menus show "A SELECT  B RESUME"; the title and course select
  hints now name A and B.

## 0.6.0 - A fresh layout every game

* **Random layouts:** every time you start or restart a river, its
  enemies, boats and barges move to new spots. Each river keeps exactly
  the same number of each type (the 0.5.8 table) and each one keeps its
  own behaviour (speed, sway, dives, up / down / across travel). The river
  shape, bridges, islands, fuel pads, ice floes and piers stay where they
  are. Made by `scripts/generation/encounter_shuffler.gd`.
* **Two-player:** one random layout per race, shared by both screens, so
  the race stays fair.
* **Fairness rules** for every layout:
  * nothing in the launch stretch, the final approach, on or near a
    bridge, the narrows, an island split or a fuel pad;
  * spots spread evenly down the river, with no clusters and no long
    empty gaps;
  * helicopters, jets and guns at least 300 px apart, never three in a row;
  * none of them in the first 1800 px, or just past a checkpoint, so a
    respawn never drops you straight into fire;
  * guns, helicopters, jets and boats coming downriver at you only
    where there is room to dodge.
* **Best times:** all courses are version 7, so records start fresh for the
  random-layout game.
* **Testing aids:** `--fixed-layout` flies the authored layout (the
  benchmark always does), and `--layout-seed=N` repeats random layout N.

## 0.5.10 - Louder engine

* The plane's engine drone is 2 dB louder (about 15% louder to the ear),
  the same lift the guns got in 0.5.9.

## 0.5.9 - A real explosion when you go down

* **Player crash sound:** replaced. It used to be a short arcade-style
  boom with a falling zap. Now it is a 2.4 s explosion: a hard blast, a
  deep sub-bass boom that drops in pitch, a rolling rumble that dies away,
  two smaller secondary blasts, and falling debris. It carries about twice
  the energy of the old one.
* **Louder player sounds:** your guns and your crash are both 2 dB
  louder (about 15% louder to the ear) than before, so they sit above the
  enemy fire and the music. The Master limiter stops them clipping.

## 0.5.8 - New per-river counts

| River | Shore guns | Helicopters | Jets | Boats | Barges | Total |
|---|---|---|---|---|---|---|
| Green Valley | 3 (+3) | 26 | 3 (+3) | 126 (-8) | 2 (+2) | 160 |
| Redstone Gorge | 18 | 10 | 23 | 95 (+15) | 5 | 151 |
| Blackwater Marsh | 10 | 21 | 5 (+5) | 111 | 11 | 158 |
| Frostfall River | 5 (+5) | 33 | 5 | 103 (+10) | 9 | 155 |
| Iron Harbor | 11 | 8 (+8) | 24 | 90 (+10) | 23 | 156 |

* The new ones are placed with their own random seed after everything
  else, so the rest of each layout is where it was. New boats and barges
  travel up, down or across in thirds, like the other traffic.
* Green Valley's 8 removed boats are evenly spread side-to-side ones.
* The later rivers may now be up to 15% harder than Green Valley (was
  within 5%); Iron Harbor is the hardest at about 11% over.
* Every course is version 6, so records start fresh.

## 0.5.7 - A different band on every river

* Every river now has its own instruments and drum feel, and every tune
  is faster and pushier. All of it is still built from Amiga-style
  samples, with a stereo spread and room echo like a MOD player.
  * **Green Valley:** 144 bpm, the familiar tune with a punchier picked bass.
  * **Redstone Gorge:** 152 bpm rock. Overdriven guitar lead, picked bass,
    hard kick, tight snare and tom fills; little echo, so it hits dry.
  * **Blackwater Marsh:** rewritten. It was the slow one; now 148 bpm
    swamp funk with a reedy lead, a slap bass playing syncopated 16ths,
    shaker hats, off-beat kicks and toms.
  * **Frostfall River:** 150 bpm breakbeat under bright bell leads and a
    deep sub bass, with lots of icy echo and pad.
  * **Iron Harbor:** 156 bpm, the fastest. Rave "hoover" lead, distorted
    bass, hard kick and a metallic snare, with no pad, so it stays harsh.
  * **Title:** 124 bpm.

## 0.5.6 - Lead shots, faster missiles

* **Shore guns:** the second shell of each pair now comes 1 second after
  the first (was 2), and it is a lead shot: the gun works out where your
  plane will be when the shell gets there, from your speed and sideways
  drift, and fires at that spot. If you are flying away faster than a
  shell can follow, it fires 0.6 s ahead of you instead. Keep changing
  speed or direction to make it miss.
* **Missiles:** jet and helicopter missiles fly 20% faster (90 px/s, was
  75). Shells stay at 86 px/s.

## 0.5.5 - Shore guns really fire twice

* In 0.5.4 a gun only started its countdown 220 px ahead and stopped
  firing once it was 20 px ahead, so at anything above minimum throttle you
  flew past before the second shot. Now a gun works the whole time it is on
  screen: it flashes as soon as it scrolls into view, fires its first shell
  0.2 s later (while it is still in front of you), and the second shell
  2 s after that, even from beside or behind you (shells now aim straight
  at the plane in any direction; missiles still only fly down the screen).
  If the gun is about to scroll off the bottom first, it fires the second
  shell then. Measured in an autopilot flight down Redstone Gorge: every
  gun fires twice, 2.0 s apart at low and medium throttle and about 1.4 s
  apart at full throttle (the gun is only on screen that long).
* Shells still fly 15% faster than missiles (86 px/s against 75).

## 0.5.4 - Double-shot guns, more targets

* **Shore guns fire in pairs:** after the first cannon shot a gun fires a
  second one 2 seconds later (with its amber flash again), then pauses as
  before. The follow-up still comes while the gun is just ahead of you, so
  at high throttle you can sometimes fly past before it fires. (The test autopilot now holds its dodge direction for a moment so it copes with the busier rivers.)
* **Faster shells:** cannon shells fly 15% faster than before (missiles
  are unchanged).
* **15% more enemies:** each river's main enemy mix is laid 15% denser
  (Green Valley 65 boats and 23 helicopters become 72 and 26), and the
  river traffic of boats and barges grows 15% too (Green Valley 54 to 62
  extra boats). In all, Green Valley goes from 142 to 160 enemies,
  Redstone Gorge 121 to 136, Blackwater Marsh 136 to 153, Frostfall River
  126 to 140 and Iron Harbor 120 to 138. Every river still carries the same
  danger budget (now about 189). Course versions bumped.

## 0.5.3 - Enemy fire colours, more boats

* **Three kinds of enemy fire, three colours:** shore guns fire a round
  yellow-orange cannon shell; helicopters fire magenta missiles and enemy
  jets fire green ones. Missiles have a white nose and a flame at the tail
  and turn to face the way they fly. All three have a dark outline so they
  stand out on water, sand and grass.
* **25% more boats:** 24 more boats on every river (Green Valley 95 to
  119; Redstone Gorge 51 to 75, Blackwater Marsh 79 to 103, Frostfall
  River 67 to 91, Iron Harbor 47 to 71), split like the 0.5.2 traffic: a
  third head upriver, a third downriver and a third cruise side to side.
  Every river still carries the same danger budget (now 165). Course
  versions bumped (records kept separate from 0.5.2).

## 0.5.2 - River traffic

* **More to shoot on the water:** every river gets about 30 extra boats
  and barges on top of the 0.5.1 enemy level (Green Valley 65 to 95 boats;
  Redstone Gorge, Blackwater Marsh, Frostfall River and Iron Harbor each
  gain about 22 boats and 5 to 9 barges, so barges now show up on every
  river except Green Valley). Every river still carries the same danger
  budget as Green Valley (now 141).
* **Boats and barges that travel:** a third of the new traffic heads
  upriver (away from you, slower than the plane, so you catch it), a third
  comes downriver towards you, and the rest cruise side to side as before.
  Travellers are drawn end-on with their wake behind them, follow the
  bends at their own place across the river, and after 380 to 650 px turn
  and cruise side to side. Their whole path stays clear of bridges,
  islands, fuel pads, piers and ice floes. A travelling barge's wheelhouse
  is at its stern, so one hit there still sinks it.
* Course versions bumped again (records kept separate from 0.5.1).

## 0.5.1 - Polish pass

* **Smaller plane:** the player aircraft is 15% smaller (20 x 27 instead of
  24 x 32, all bank and damaged frames, shadow and propeller), and its
  hitbox shrinks to match (10 x 16 instead of 12 x 18). Bullets leave from
  the new nose.
* **Amiga-style music:** every theme and jingle is re-voiced as an Amiga
  500/1200 MOD. The audio script now builds its own instrument samples
  (chorused synth-brass lead, flute, slap bass, string ensemble, chip
  arpeggio, punchy drum kit with open hats and crash) and plays them on
  eight tracker channels: lead, a dotted-eighth lead echo, bass, a string
  pad that follows the chords, arpeggio, kick, snare and cymbals. Music is
  now in stereo with Amiga-style panning and a small room reverb. Same
  melodies, much fuller sound.
* **50% more enemies:** all five rivers are re-laid with half as many
  enemies again (Green Valley 59 to 88, Redstone Gorge 48 to 70, Blackwater
  Marsh 57 to 87, Frostfall River 48 to 75, Iron Harbor 44 to 69). Every
  river still carries the same danger budget as Green Valley (now 111),
  river shapes, bridges and fuel pads are unchanged, and the autopilot still
  wins every river at medium and full throttle. Course versions are bumped,
  so 0.5.0 records are kept separate.
* **Enemy fire sounds:** shore guns now fire a deep field-gun boom (crack,
  blast, thump, rumble and a faint valley echo); helicopters and fighters
  launch a missile with a pop and a rushing rocket whoosh that drops in
  pitch as it streaks past. The old laser-like enemy shot is gone.

## 0.5.0 - The full course set (Milestone 5)

Four new rivers join Green Valley Run, each built from its own biome pack
(`data/biomes/`) so the player controls and enemy code are shared by all
five. All art and music is original, in the Milestone 4 style. Green Valley
Run itself is unchanged (same layout, records and look).

* **Redstone Gorge:** ochre canyons and red mesas. Long, wide straights
  tempt you to open the throttle before sudden canyon bends. Shore guns on
  bunkers at the water's edge and diving or crossing enemy jets. Two small
  rocky islands.
* **Blackwater Marsh:** dark wetlands, reed beds and drowned woods. The river
  splits round three big islands: one channel is busier (more boats, more
  points), the other quieter, and there is a fuel pad in both. Four small
  islands besides. Patrol boats, helicopters and shore guns hidden in the
  reeds (they flash amber before firing).
* **Frostfall River:** snowfields and snowy pine forest. Ice floes scattered
  in open water, a frozen lake, two broken ice bridges to thread through
  the gap, snow-dusted wooden bridges, and boats and helicopters in winter
  colours. One small island.
* **Iron Harbor:** docks, container yards, warehouses and oil tanks. Piers
  jutting into the river, two narrow concrete canals, slow cargo barges
  (three hits, or one on the wheelhouse), shore guns, jets and patrol boats.
  The final bridge is a fortified steel span.
* **New enemies, used across the rivers:** enemy fighter (200 points; a
  flashing chevron and a jet roar warn where it will come in, it fires one
  shot), shore gun (125; amber tell, then an aimed cannon shot; leaves
  rubble), cargo barge (175). New obstacles: islands, ice floes, piers and
  broken bridges, all as solid as the banks.
* **Same challenge on every river:** each course is about 36,000 px long
  (about 6 minutes at medium throttle) and carries the same danger budget
  as Green Valley (boats count 1, helicopters, jets and guns 2, barges 1.5,
  floes and piers a little), with similar points on offer. Missing any one
  fuel stop still reaches the bridge on every river, at minimum throttle.
* **Course select:** a list of all six rivers (the five plus the short test
  river) with small maps, and a details panel with a bigger map and your
  records. Every map still shares one scale, and now shows islands and each
  river's own land and water colours.
* **Music:** a new looping theme for each river (A minor canyon gallop,
  slow D dorian marsh, bright E major frost, driving C minor harbour), plus
  jet and shore-gun sounds. Same 16-bit, clean-mixing setup as 0.4.1.
* Palette: 85 colours (21 new for the four biomes); frames stay far below
  the 256 limit. Fuel drain, the 35% pads, upright pads, the five-shot burst
  and the louder gun and engine are all unchanged.
* Tests: locked layouts, geometry, fuel, enemy mix, challenge budget and an
  autopilot win at medium and full throttle for every new river; new
  enemies and obstacles each have a behaviour check.

## 0.4.6

* Course select maps now share one scale. Before, each river was squeezed
  to fill the same box, so the long Green Valley Run (three times the
  length) looked three times as twisty as the short river although both
  bend the same amount in flight. Now the short river draws a third as long
  and the bends look the same on both cards.

## 0.4.5

* The gun burst is now five quick shots (was three) and plays 15% louder.
* The engine sound is 15% louder.

## 0.4.4

* New player gun sound: each shot is now a quick burst of three gunshot
  cracks in a row (a short machine-gun rattle) instead of the laser-like
  tone. Original and generated by tools/make_audio.py like the rest; no
  other sound changed.

## 0.4.3

* Flying fast costs 10% more fuel: full throttle now drains 52.8% a minute
  (was 48%); minimum throttle stays at 24%. Drain rises smoothly with the
  throttle between the two. Missing any one fuel pad still reaches the
  bridge.

## 0.4.2

* Fuel drains twice as fast (24% a minute at minimum throttle, 48% at full,
  was 12% and 24%), so running dry is a real risk and the
  fuel pads matter. Applies to both players. The course check still holds:
  skipping every pad runs dry, and missing any single pad still reaches the
  bridge (worst case 11% left).

## 0.4.1

* Smoother sound on the Pi, where the music could crackle and skip
  (worse in two-player): a 60 ms audio buffer instead of 15 ms so busy
  frames can't starve the mixer, a limiter on the main mix so two players'
  effects over the music can't clip, 16-bit samples instead of 8-bit (no
  hiss), click-free loop joins and a softer top end on the square waves.

## 0.4.0 - Green Valley art and audio slice (Milestone 4)

All placeholder art and the silence are replaced with original,
Amiga AGA-inspired Green Valley art and chip-era tracker audio. Gameplay,
hit boxes, scrolling, the throttle camera and the upright fuel pads are
unchanged.

* **Palette:** a 64-colour master palette built as ramps (water, grass,
  pine, earth, stone, metal, hull, red, HUD, fire). Every frame checked so
  far uses 42-55 colours, all from the palette (GDD limit: 256).
* **Terrain:** 16 x 16 tiles (four grasses, flowers, clover, dirt, forest
  floor, broadleaf and pine canopy, wheat, green crop and ploughed fields
  with hedgerows), five shoreline types (sand, grassy bank, rocks, mud,
  reeds) on both banks, and a four-frame water animation with a deep
  channel that flows downstream. The bank line is always light sand and
  white foam.
* **Scenery:** shaded oaks, orchard trees, bushes and three pine sizes,
  rocks, haystacks, slate and thatched cottages and barns, each with a
  cast shadow. Forest sections have solid canopy away from the river.
* **Sprites:** new 24 x 32 player plane with banking and last-life
  "damaged" frames, a spinning propeller, muzzle flash and a dithered drop
  shadow; new patrol boat with turret and wake; new helicopter with a
  four-frame rotor and shadow; brighter hostile shots; 8-frame explosions
  in two sizes; wooden bridges with rails and stone towers.
* **HUD and menus:** bevelled metal panels, recessed instrument wells,
  segmented fuel and throttle gauges, plane-shaped life icons and
  colour-banded titles on the menus, countdown and results.
* **Audio:** original title and river themes, victory and failure stings,
  20 effects (cannon, enemy shot, explosions, bridge clang and collapse,
  fuel pickup, checkpoint, low and critical fuel beeps, final-bridge alarm,
  helicopter warning chirp, countdown, menu clicks) and an engine drone
  with a different pitch for each throttle band (P2's engine sits a little
  higher). Music and effects volumes are set on the title screen and saved.
* Art is built at start-up from `scripts/art/` (about 0.1 s), packed into
  one atlas so the renderer batches it (about 40 draw calls a frame in
  two-player mode). Audio is generated by `tools/make_audio.py` as 8-bit
  samples in `assets/audio/`.
* Tests: palette discipline on every pixel, the vertical-slice art list,
  pixel-scaling settings and audio loading. `tools/check_frame_palette.py`
  checks screenshots. The benchmark also prints CPU time and draw calls.

## 0.3.0 - Two-Player River Race (Milestone 3)

* New **TWO-PLAYER RACE** on the title screen: both players fly the same
  river at the same time in two side-by-side 320 x 256 views, with a 104 px
  HUD strip underneath (P1 left, P2 right).
* Each player has their own world built from the same course: own plane,
  enemies, bullets, fuel pads, bridges, score, lives, fuel and clock.
  Nothing one player does reaches the other.
* Shared countdown: both worlds are stepped from one fixed-timestep loop,
  so GO! lands on the same frame for both.
* Controllers: in two-player mode each pad belongs to one player and keeps
  that player while it stays plugged in (unplugging one no longer moves the
  other player's pad). P2 can also use W A S D and F on the keyboard.
  Unplugging a player's pad pauses the race.
* Results: FASTEST PILOT (lowest finished time including crash penalties;
  failed runs can't win it) and TOP ACE (higher score); ties give both
  players the award. The first finisher waits while the other completes.
  REMATCH / COURSE SELECT / MAIN MENU. Race runs don't touch solo records.
* Strip extras: AHEAD / BEHIND distance to the rival and the rival's tick on
  your progress bar. F3 / Select shows FPS in each view.
* `--race` option: `-- --bench --race` benchmarks two autopilot planes
  flying at different speeds.
* Tests: independent worlds at different speeds, the shared countdown, the
  award rules and a full race through the real race scene.

## 0.2.1

* Fuel pads on the river now stand upright (14 x 23 px, was 24 x 11).
  Their pickup area matches the new shape.

## 0.2.0 - Green Valley Run (Milestone 2)

* The full Green Valley Run: about 36,000 px (6 minutes at medium throttle)
  built from a locked seed, with five scenic sections (meadows with cottages,
  pine forests), one short narrow channel and a centred final approach.
* Helicopters: hover and sway, flash amber, then fire an aimed magenta shot.
* Two optional wooden bridges on stone towers: fly between the towers, or
  shoot the deck down (two hits, 300 points).
* Course generator: sections with their own segment mix, and authored sites
  (bridges, the narrows) that the river is shaped around.
* Personal records saved to `user://records.cfg` per course and version:
  best time, best completed score, best any-run score, fewest lives lost,
  most kills, finishes and attempts. Records are tied to the course hash.
* Course select screen with a river map and saved records for each course;
  results screen shows NEW BEST markers and a RETRY / COURSE SELECT /
  MAIN MENU menu.
* Fuel drain back to the design document's scale (12% to 24% per minute,
  was doubled for the short test course).
* Debug overlay now off by default (F3 toggles it). New `--start-at=PX`,
  `--course=NAME` and `--debug` options for testing.
* Tests: Green Valley layout rules (timing, bridges, narrows, fuel), saved
  records, and full-course autopilot runs at medium and full throttle.

## 0.1.0 - Flight prototype (Milestones 0 and 1)

* Fix: while the throttle was moving, the river scrolled the wrong way
  (slower, even backwards, when speeding up). The camera now scrolls at the
  throttle speed and the plane surges ahead or drops back on screen instead.

* Pi desktop helpers: one-time setup script plus "ABTF Update" and
  "ABTF Run" desktop icons (`tools/pi/`).

* Godot 4.7.2 project, Compatibility renderer, 640x360 canvas with integer
  scaling (verified pixel-exact at 2x 1280x720 and 3x 1920x1080).
* Input actions for keyboard and gamepads, per-player device assignment,
  hotplug handling, and a controller test screen.
* Seeded river generator with slope and width validation and a course hash.
* Flight controller: steering with slight easing, throttle that changes both
  forward speed and the plane's screen position, bank collisions.
* Cannon with pooled bullets, patrol boats, fuel drain and refuel pontoons,
  three lives, checkpoints and respawn, crash penalties, elapsed time, score.
* Final bridge with three hits, collapse animation, COMPLETE / OBJECTIVE
  MISSED / OUT OF LIVES results and retry.
* Debug overlay (collision banks, hitboxes, camera anchor, course seed and
  hash, frame rate, scale) and a `--bench` autopilot benchmark.
* Original placeholder pixel art and bitmap font on a 37-colour master palette.
* Headless tests for course determinism, validation and scoring rules.
