# A Bridge Too Far: River Assault

Original top-down river assault arcade game for the Raspberry Pi 500,
Windows 10 / 11 and 64-bit PC Linux, built
with **Godot 4.7.2** (GDScript, Compatibility renderer).

Current state: **1.2.2** (fixes the plane staying invisible after an out-of-fuel respawn; Pi, PC Linux and signed Windows packages). What changed in each version is in
[docs/CHANGELOG.md](docs/CHANGELOG.md). The game has eight complete,
selectable rivers, each with its own original look and enemy mix,
balanced to the same challenge budget: Green Valley Run, Redstone Gorge,
Blackwater Marsh (islands and split channels), Frostfall River (ice floes,
broken bridges), Iron Harbor (piers, canals, barges), Ember Basin (lava
fields, steam vents), Emerald Delta (jungle channels, sandbars) and
Cascade Pass (granite narrows, rapids). Solo Flight and the
Two-Player River Race work on all of them. Every game moves the enemies,
boats and barges to new spots (same counts, same fairness rules); both
screens of a race share the layout. `--fixed-layout` flies the authored one. Gamepads drive every menu: A or Start
selects, B goes back.

* Install it (release package): [docs/INSTALL.md](docs/INSTALL.md) (Pi), [docs/INSTALL_LINUX.md](docs/INSTALL_LINUX.md) (PC Linux), [docs/INSTALL_WINDOWS.md](docs/INSTALL_WINDOWS.md) (Windows)
* Run it on the Pi from GitHub: [docs/BUILD_PI500.md](docs/BUILD_PI500.md)
* Licences: [LICENSING.md](LICENSING.md) (what is open and what is reserved), [LICENSE](LICENSE) (MIT, code), [LICENSE-ASSETS.txt](LICENSE-ASSETS.txt) (CC BY 4.0, open art and sound), [docs/LICENSES.md](docs/LICENSES.md) (asset list), [docs/THIRDPARTY_LICENSES.txt](docs/THIRDPARTY_LICENSES.txt) (Godot)
* Design: [docs/GAME_DESIGN_DOCUMENT.md](docs/GAME_DESIGN_DOCUMENT.md)
* Art rules: [docs/ART_STYLE_GUIDE.md](docs/ART_STYLE_GUIDE.md)
* Changes: [docs/CHANGELOG.md](docs/CHANGELOG.md)
* Your own load screen: save a **1920 x 1080** PNG as
  `assets/load_screen/load_screen.png` (replacing the placeholder). See
  [docs/CHANGELOG.md](docs/CHANGELOG.md), 0.13.0.

## Quick start (any 64-bit Linux, Windows or macOS with Godot 4.7.2)

```bash
godot --path .                                  # play
godot --path . -- --bench --bench-seconds=60    # autopilot frame-rate benchmark
godot --path . -- --bench --race                # same, two-player split screen
godot --path . -- --bench --course=iron_harbor  # any river: redstone_gorge, blackwater_marsh, ...
godot --path . -- --bench --race --difficulty=hard  # Hard level (more enemies, faster shots)
godot --path . -- --bench --race --conditions=night # night (or fog) flying
godot --headless --path . -s res://tests/run_tests.gd   # tests
tools/release/package_linux.sh --x86_64         # Pi and PC Linux packages in dist/
tools/release/package_windows.sh                # Windows zip in dist/
```

## Layout

```text
project.godot            engine settings (640x360, integer scaling, autoloads)
scenes/                  main menu, course select, controller test, solo flight, river race
scripts/services/        Palette, PixelFont, Sprites, Settings, InputSetup, Records, Sound, App autoloads; SaveFile
scripts/art/             Green Valley art, the Milestone 5 biome packs and enemies (biome_art.gd), later rivers (new_rivers_art.gd)
scripts/generation/      seeded river generator and geometry queries
scripts/gameplay/        RunWorld (one player's world), RunState, tuning, solo and race coordinators, race awards, championship
scripts/ui/              menu, course select, options, championship, high scores, initials entry, controller test, HUDs
data/balance/            flight_tuning.tres (speeds, fuel, penalties, scores)
data/courses/            the eight rivers, plus green_valley_proto.tres (short test river for the tests, not on the river select screen)
data/biomes/             biome packs: scenery rules, water, sprite swaps, bridge colours
assets/palettes/         master palette exports
assets/audio/            generated sound effects (16-bit, 22050 Hz raw PCM)
assets/music/            the game's original music (OGG Vorbis, 44.1 kHz stereo)
tests/                   headless test suites
tools/                   art previews, audio generator, frame palette check, layout script, Pi helpers, release packaging
docs/                    GDD, Pi 500 guide, art guide, changelog, art previews
```

## Licence

Made by **Upstairs Room Software**
([www.upstairsroomsoftware.com](https://www.upstairsroomsoftware.com)).
The code is open source under the [MIT License](LICENSE). The designated
creative assets (pixel art, sound effects, palette, font) are under
[CC BY 4.0](LICENSE-ASSETS.txt). The game's name and branding, load screen,
icons, music and river names are reserved. The game is free to download
and play. [LICENSING.md](LICENSING.md) has the full statement and says
which file falls under which heading.

If you build on this work, please credit it: *"Based in whole or in part on
original work by Upstairs Room Software."*
