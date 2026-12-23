# Licences and asset credits

GDD acceptance test 15: every shipping asset is documented here and is
appropriate for distribution.

Which licence covers which part of the game (MIT for the code, CC BY 4.0
for the open creative assets, reserved for the name, branding and setting)
is set out in [LICENSING.md](../LICENSING.md), with the licence texts in
[LICENSE](../LICENSE) and [LICENSE-ASSETS.txt](../LICENSE-ASSETS.txt).

## The game's own content

Everything below is original work made for this project, copyright 2026
Upstairs Room Software. No outside samples, fonts, sprites, melodies or
textures are used.

| Asset | How it is made | Source | Licence |
|---|---|---|---|
| All sprites, terrain, water, HUD art | Drawn as palette pixel maps in code and built at start-up | `scripts/art/`, `scripts/services/sprite_bank.gd` | CC BY 4.0 |
| Colour palette | Original 64-colour AGA-style palette | `scripts/services/palette.gd`, `assets/palettes/` | CC BY 4.0 |
| Font | Original 5x7 bitmap font | `scripts/services/pixel_font.gd` | CC BY 4.0 |
| Music (Opening March, Mission Briefing, River Assault, Mission Completed, Mission Failed, High Scores) | Composed for the game (0.17.0) | `assets/music/` | Reserved |
| Sound effects | Synthesised from scratch by the same generator | `tools/make_audio.py` -> `assets/audio/` | CC BY 4.0 |
| Courses and enemy layouts | Original data and seeded generators | `data/`, `scripts/generation/` | MIT (river names and descriptions reserved) |
| Player aircraft sprites | Drawn with PixelLab, snapped to the palette (0.27.1) | `assets/sprites/`, `tools/sprite_art/` | CC BY 4.0 |
| Load screen illustration | Original (0.14.5) | `assets/load_screen/load_screen.png` | Reserved |
| Icons | Original | `tools/pi/icon_run.png`, `tools/pi/icon_update.png`, `assets/icon/abtf.ico` (Windows, made from `icon_run.png`) | Reserved |

## Godot Engine

The game runs on the Godot Engine 4.7.2, which is built into the
executable. Godot is free software under the MIT licence:

```text
Copyright (c) 2014-present Godot Engine contributors (see AUTHORS.md).
Copyright (c) 2007-2014 Juan Linietsky, Ariel Manzur.

Permission is hereby granted, free of charge, to any person obtaining
a copy of this software and associated documentation files (the
"Software"), to deal in the Software without restriction, including
without limitation the rights to use, copy, modify, merge, publish,
distribute, sublicense, and/or sell copies of the Software, and to
permit persons to whom the Software is furnished to do so, subject to
the following conditions:

The above copyright notice and this permission notice shall be
included in all copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND,
EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT.
IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY
CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT,
TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE
SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.
```

Godot includes third-party libraries (FreeType, zlib, libpng, mbedTLS,
ENet, Ogg Vorbis, HarfBuzz and others) under their own permissive
licences. Their copyright notices and full licence texts for Godot
4.7.2-stable are in [THIRDPARTY_LICENSES.txt](THIRDPARTY_LICENSES.txt),
which ships next to the executable in every release package. The same
texts are built into the executable: `abtf -- --licenses` prints them.
After an engine upgrade, regenerate the file with
`tools/release/update_thirdparty_licenses.sh`.
