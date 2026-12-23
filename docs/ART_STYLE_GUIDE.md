# Art and Audio Style Guide (Green Valley slice)

The look is original early-1990s Amiga AGA-inspired pixel art (GDD section
12): rich, shaded and dithered, but always readable. Everything in the
repository is original. Nothing is traced, sampled or copied from existing
games, and no melody is borrowed.

## Canvas and scaling

* Logical canvas: **640 x 360**. Each player's world view: **320 x 256**.
* The canvas is only ever scaled by whole numbers (Godot stretch mode
  `viewport`, scale mode `integer`): 2x at 1280x720, 3x at 1920x1080. Any
  other screen gets the biggest whole-number scale that fits, with borders.
* Texture filtering is nearest-neighbour everywhere; 2D transforms snap to
  whole pixels. No anti-aliased lines, gradients or sub-pixel sprites.
* `tests/art/test_art_audio.gd` checks these settings on every test run.
  Previews at 1x and 3x are in `docs/art_previews/`.

## Palette

* One master palette of **121 colours** in `scripts/services/palette.gd`,
  organised as ramps (dark to light). Green Valley's original 64: water 7,
  grass and foliage 8, pine 3, earth and sand 7, crops 2, neutrals 5,
  player accents 4, hostile 5, hostile hulls 3, signals 3, stone 4,
  blossom 1, interface 6, fire and smoke 6. Then 21 for the Milestone 5
  rivers, 3 each for Ember Basin and Emerald Delta, and (0.24.0) 30 for
  the vehicles: long hue-shifted ramps (`steel` 8 for the player plane
  only, `red7`, `navy` 8, `drab` 7, `glass` 5, `trim` 5, `teak` 7, `tell`
  6). Keys are one character each; every ASCII key is taken, so the 0.24.0
  keys are accented letters. Exports for GIMP/Aseprite are in
  `assets/palettes/`.
* The rule is at most **256 colours visible per frame**. In practice a
  frame uses about 75. `python3 tools/check_frame_palette.py shot.png` checks a
  screenshot (take one with `-- --autopilot --screenshot=shot.png`).
* Every pixel of the generated art is a palette colour with alpha either 0
  or 255; the test suite scans the whole atlas.

## Readability hierarchy

Player aircraft > hostile bullets > hazards and solid banks > enemy craft >
decoration.

* The player plane is the only light grey and yellow object on screen
  (0.27.1: the PixelLab design keeps this);
  its dithered shadow shows it is airborne.
* Hostile shots are magenta with a white core; nothing else uses magenta.
* Every bank variant ends in the lightest sand and a white foam line on
  the lethal edge. Scenery keeps 14 px clear of the bank (34 px for forest
  canopy) and never collides.
* Enemies are red (boats, helicopters); helicopters flash amber before
  firing and chirp. Roofs are slate, thatch or timber so nothing in the
  scenery looks like an enemy.
* Fuel pads stay upright 14 x 23 green pontoons with a white drop and amber
  beacons. Fuel state uses colour plus a label and flashing, and beeps.
* Water stays low-contrast (crests are one ramp step above the base).

## How the art is made

`scripts/art/green_valley_art.gd` lists the whole set; `pixel_art.gd`
holds the tools. At start-up (about 0.1 s) the set is built and packed into
one 512 x 128 atlas by `scripts/services/sprite_bank.gd`, so the game runs
from source with no import step and the renderer batches terrain, props and
sprites (about 40 draw calls per frame in two-player mode).

* **Authored sprites** are text grids, one character per pixel.
  Scenery and icons (cottages, barns, fuel pad, icons) use `shade()`:
  characters listed in a sprite's legend are materials that get automatic
  top-left bevel shading from a 3-4 colour ramp; other characters are raw
  palette keys; a black outline is added.
* **Vehicles (0.24.0, A1200 AGA standard)** use `form()`: each legend
  entry is `mat(ramp, shape, part, z, offset)`. The shape says how the
  part is lit from the top left: `cyl_v` / `cyl_h` (tubes: fuselages,
  booms, hulls), `dome` (cabins, turrets, canopies, bunkers), `plate`
  (wings, decks: flat, bevelled a pixel at the edges) or `flat`. Pixels of
  one part are lit as one surface; higher parts throw a short shadow down
  and right; a specular glint lands where the light catches; steps blend
  with only a light ordered dither. The outline is selective: near-black
  on the shadow side, the darkest shade of the part on the lit side.
  `lift()` turns an old 4-step legend into a form() legend with the ramps
  stretched along the long vehicle ramps; `flash()` makes hit frames.
  Every vehicle uses 14 or more colours (a test checks this).
* **Generated art** uses fixed seeds and 4 x 4 ordered (Bayer) dithering
  between ramp steps: grass, forest-floor, field and canopy tiles; the five
  shoreline strips; water frames; trees, pines, rocks and haystacks with
  cast shadows; explosions; rotor and propeller blur.

| Asset | Size |
|---|---|
| Player aircraft | 24 x 24 (0.27.1, a PixelLab PNG in `assets/sprites/` snapped to the palette; 0.5.1 to 0.27.0 the generated 20 x 27): straight, half and full bank each way (0.24.0), damaged (every bank frame damaged too), shadow, 4-frame propeller |
| Patrol boat | 24 x 10, 2-frame wake |
| Helicopter | 15 x 20, amber warning frame, 4-frame 25 x 25 rotor, shadow |
| Fuel pad | 14 x 23: normal, beacon blink, used |
| Terrain tiles | 16 x 16, seamless: 4 grass, flowers, clover, dirt, 2 forest floor, 3 oak canopy, 3 pine canopy, wheat, crop, plough |
| Shorelines | 16 x 32 strips, seamless top to bottom: sand, grass, rocky, mud, reeds; left and mirrored right |
| Water | 64 x 64, 4 frames each for shallow and deep |
| Explosions | 16 x 16 and 32 x 32, 8 frames each |
| Bridges | drawn in code from palette colours, with damage and collapse states |
| Fonts | original 5 x 7 bitmap font; titles use colour bands, outline and shadow |

After changing art, run
`godot --headless --path . -s res://tools/export_art_previews.gd` to refresh
the previews and palette files, then the tests.

## Audio

* Original chip-era tracker style: four voices (bass, pulse lead,
  tracker-speed arpeggio chords, synthesised drums) on 16th-note rows.
* `python3 tools/make_audio.py` (needs numpy) synthesises everything from
  scratch into `assets/audio/` as raw 16-bit signed mono at 22050 Hz.
  Same output every run. Playback uses a 60 ms buffer and a limiter on
  the main mix so it stays clean on the Pi.
* Cues: title theme (E minor, 19 s loop), river theme (D major, 30 s loop),
  victory and failure stings, 20 effects (the player gun is a quick
  five-crack burst) and a seamless 1 s engine loop.
  The engine plays at a different pitch for each throttle band.
* Music and effects have separate buses and 0-10 volume settings on the
  title screen (defaults 6 and 8), saved in `user://settings.cfg`.
  Everything is mono, so nothing depends on stereo.
