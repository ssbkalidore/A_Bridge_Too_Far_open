extends SceneTree
## Exports the palette and art previews from the running art pipeline:
##   godot --headless --path . -s res://tools/export_art_previews.gd
##
## Writes:
##   assets/palettes/master_palette.gpl   GIMP/Aseprite palette
##   assets/palettes/master_palette.hex   one hex colour per line
##   docs/art_previews/atlas_1x.png       the packed sprite atlas at 1x
##   docs/art_previews/sheet_3x.png       every sprite on a dark sheet at 3x
##   docs/art_previews/water_3x.png       water frames (shallow and deep) at 3x
##   docs/art_previews/<name>.png         each sprite at 1x


func _initialize() -> void:
	var root := ProjectSettings.globalize_path("res://")
	var sprites = root_node("Sprites")
	var palette = root_node("Palette")
	sprites.get_tex("plane")

	# Palette files.
	var gpl := "GIMP Palette\nName: A Bridge Too Far master\nColumns: 8\n#\n"
	var hexs := ""
	for key in palette.COLORS:
		var c := Color.html(palette.COLORS[key])
		gpl += "%3d %3d %3d\t%s\n" % [c.r8, c.g8, c.b8, key]
		hexs += "%s\n" % palette.COLORS[key]
	_write(root + "assets/palettes/master_palette.gpl", gpl)
	_write(root + "assets/palettes/master_palette.hex", hexs)

	var out := root + "docs/art_previews/"
	DirAccess.make_dir_recursive_absolute(out)
	sprites.atlas_image.save_png(out + "atlas_1x.png")
	for n in sprites.images:
		if String(n).begins_with("explosion") or String(n).begins_with("t_") or String(n).begins_with("shore") or String(n).begins_with("rotor") or String(n).begins_with("deep"):
			continue
		sprites.images[n].save_png(out + "%s.png" % n)

	# 3x sheet on the HUD background colour, sorted by name.
	var names: Array = sprites.images.keys()
	names.sort()
	var cell := 40
	var cols := 16
	var rows := int(ceil(names.size() / float(cols)))
	var sheet := Image.create_empty(cols * cell, rows * cell, false, Image.FORMAT_RGBA8)
	sheet.fill(palette.color("D"))
	for i in names.size():
		var img: Image = sprites.images[names[i]]
		var p := Vector2i((i % cols) * cell + (cell - img.get_width()) / 2, (i / cols) * cell + (cell - img.get_height()) / 2)
		sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), p)
	sheet.resize(sheet.get_width() * 3, sheet.get_height() * 3, Image.INTERPOLATE_NEAREST)
	sheet.save_png(out + "sheet_3x.png")

	var water := Image.create_empty(64 * 4, 128, false, Image.FORMAT_RGBA8)
	for f in 4:
		water.blit_rect(sprites.water[f].get_image(), Rect2i(0, 0, 64, 64), Vector2i(f * 64, 0))
		water.blit_rect(sprites.deep[f].get_image(), Rect2i(0, 0, 64, 64), Vector2i(f * 64, 64))
	water.resize(water.get_width() * 3, water.get_height() * 3, Image.INTERPOLATE_NEAREST)
	water.save_png(out + "water_3x.png")
	print("[art] previews written to docs/art_previews (%d sprites, %d palette colours)" % [names.size(), palette.count()])
	quit(0)


func root_node(n: String) -> Node:
	return get_root().get_node(n)


func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()
