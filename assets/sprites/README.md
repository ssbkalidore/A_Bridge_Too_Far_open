# PNG sprites (0.27.1)

Most of the game's art is generated in code (`scripts/art/`). Sprites in
this folder are drawn as PNG files instead and replace the generated sprite
of the same name when the sprite bank is built
(`scripts/services/sprite_bank.gd`, `apply_png_sprites()`).

* **Player aircraft** (`plane*.png`, 24 x 24): drawn with PixelLab in 0.27.1,
  then snapped to the master palette so it follows the same colour rule as
  the rest of the art. The level frame is the PixelLab sprite; the half and
  full bank frames each way are made from it by
  `tools/sprite_art/build_plane.py` (the low wing foreshortened and in
  shadow). The shadow and the damaged frames are rebuilt in the game.
* The hit box is unchanged (`player_hitbox_half` in
  `data/balance/flight_tuning.tres`, 10 x 16 px at the centre).
* `godot --path . -- --classic-art` flies the 0.27.0 generated plane.
* Rebuild from the PixelLab source:

      python3 tools/sprite_art/build_plane.py tools/sprite_art/source/plane_pixellab.png assets/sprites/

  (`plane_style_ref_32px.png` is the larger PixelLab design it was drawn
  to match.)
