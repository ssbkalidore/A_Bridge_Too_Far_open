# Licensing

A Bridge Too Far: River Assault is made by **Upstairs Room Software**. Most of
it is open: the code is under the MIT License and the designated creative
assets are under CC BY 4.0. The game's name, branding and setting are
reserved. Part 1 is the Upstairs Room Software licensing statement, which
applies to all its games. Part 2 says which files of this game fall under
each heading.

* Code: [LICENSE](LICENSE) (MIT)
* Open creative assets: [LICENSE-ASSETS.txt](LICENSE-ASSETS.txt) (CC BY 4.0, full legal code)
* Godot Engine and its libraries: [docs/THIRDPARTY_LICENSES.txt](docs/THIRDPARTY_LICENSES.txt)
* Asset list and how each asset is made: [docs/LICENSES.md](docs/LICENSES.md)

---

## Part 1: Upstairs Room Software licensing statement

### Upstairs Room Software
### Software and Creative Content Licensing

#### Open-Source Software

The programming code, game engine, programming utilities and designated
development templates identified as open-source components are released
under the MIT License.

Individuals and organizations are welcome to study, modify, reproduce,
distribute and incorporate these components into their own projects,
including commercial products, in accordance with the MIT License.

#### Open Creative Assets

Artwork, graphics, sound effects, music and other creative assets
specifically designated as open creative content are released under the
Creative Commons Attribution 4.0 International License (CC BY 4.0).

These designated materials may be reused, modified and distributed,
including for commercial purposes, subject to the attribution requirements
of that license.

#### Reserved Intellectual Property

The original fictional universe and its proprietary creative content are
expressly excluded from the MIT and Creative Commons licenses.

Reserved intellectual property includes, to the extent protected by
applicable law:

* Original fictional worlds and settings
* World history, mythology and lore
* Original characters and their descriptions
* Fictional organizations, cultures and civilizations
* Geographic descriptions and world maps
* Storylines, adventures and quests
* Narrative text and dialogue
* Setting-specific artwork and illustrations
* Proprietary world-building materials
* Product and company branding

All rights in these reserved materials remain with their respective
copyright and intellectual property owners.

Permission to use the open-source software or designated open creative
assets does not grant permission to reproduce, adapt, publish or distribute
the reserved intellectual property, except as otherwise expressly permitted
by law or separate written authorization.

The original game may be downloaded and played for personal enjoyment free
of charge. This permission does not constitute an open license to its
proprietary creative content.

#### Attribution

Developers incorporating our openly licensed materials into their own
projects are encouraged to include the following acknowledgment in their
credits or documentation:

> "Based in whole or in part on original work by Upstairs Room Software."
> [www.upstairsroomsoftware.com](https://www.upstairsroomsoftware.com)

This suggested acknowledgment is voluntary and does not replace the
attribution and copyright notice requirements of the applicable licenses.

#### Our Philosophy

Upstairs Room Software believes in fostering the creativity, curiosity and
spirit of experimentation that defined the golden age of home computing.

By making selected software and creative assets openly available, we hope
to inspire a new generation of programmers, artists, game designers and
independent developers.

We encourage you to learn from our work, experiment with our technology,
create your own worlds and tell your own stories.

#### Official Licenses

* MIT License: <https://opensource.org/license/mit>
* Creative Commons Attribution 4.0 International:
  <https://creativecommons.org/licenses/by/4.0/>

All rights not expressly granted are reserved.

---

## Part 2: What this means for A Bridge Too Far

Copyright (c) 2026 Upstairs Room Software.

### Open-source software (MIT License)

| What | Where |
|---|---|
| Game code: gameplay, river generator, services, menus and HUDs | `scripts/`, `scenes/` |
| Engine settings and export presets | `project.godot`, `export_presets.cfg` |
| Level layouts, enemy placement, balance and tuning data (not the river names or descriptions, see below) | `data/` |
| Tests | `tests/` |
| Tools: audio generator, sprite builders, layout script, Pi helpers, release packaging | `tools/` |

### Open creative assets (CC BY 4.0)

| What | Where |
|---|---|
| Pixel artwork: sprites, terrain, water, scenery, vehicles, explosions, HUD art (drawn by the code in `scripts/art/`, which is itself MIT) | `scripts/art/`, `scripts/services/sprite_bank.gd`, `docs/art_previews/` |
| Player aircraft sprites and their source drawings | `assets/sprites/`, `tools/sprite_art/source/` |
| Sound effects | `assets/audio/` (made by `tools/make_audio.py`) |
| 64-colour palette | `assets/palettes/`, `scripts/services/palette.gd` |
| 5x7 bitmap font | `scripts/services/pixel_font.gd` |
| Technical documentation: install, build and art guides, changelog | `docs/` (except the design document, see below) |

Credit for CC BY assets: *"&lt;asset&gt;" from A Bridge Too Far: River
Assault by Upstairs Room Software (www.upstairsroomsoftware.com), CC BY 4.0.*
Say if you changed it.

### Reserved (not licensed)

| What | Where |
|---|---|
| Product and company branding: the names "A Bridge Too Far: River Assault" and "Upstairs Room Software", logos, title screen wordmark | throughout |
| Load screen illustration | `assets/load_screen/load_screen.png` |
| Game icons | `assets/icon/`, `tools/pi/icon_run.png`, `tools/pi/icon_update.png` |
| Music: Opening March, Mission Briefing, River Assault, Mission Completed, Mission Failed, High Scores (composed for the game) | `assets/music/` |
| River names, section names and descriptions (Green Valley Run, Iron Harbor, Outer Docks...) | the `display_name`, `description` and section `name` text in `data/courses/` |
| Game design document, pilot's manual, store page text and screenshots | `docs/GAME_DESIGN_DOCUMENT.md`, and the manual and store material kept outside this repository |

Reserved files are in this repository so the game builds and runs. You may
download and play the original game free of charge for personal enjoyment.
If you build your own game from this code, please swap in your own name,
icons, load screen, music and river names.

### Godot Engine

The game runs on the Godot Engine (MIT License, Godot Engine contributors),
which has its own copyright notices and those of its built-in libraries in
[docs/THIRDPARTY_LICENSES.txt](docs/THIRDPARTY_LICENSES.txt). Those
notices must stay with any copy of the executable.
