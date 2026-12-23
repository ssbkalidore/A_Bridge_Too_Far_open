extends Node
## Sprite bank (autoload "Sprites").
##
## Builds the Green Valley art set (scripts/art/green_valley_art.gd) at
## startup and packs it into one texture atlas, so the project runs straight
## from source with no import step, every pixel is a palette colour, and
## the renderer can batch terrain, props and sprites that share the atlas.
## Water frames are separate small textures because they tile.
##
## get_tex(name) returns an AtlasTexture for Sprite2D or draw_texture();
## terrain drawing uses atlas + region(name) with draw_texture_rect_region.

const GreenValleyArt = preload("res://scripts/art/green_valley_art.gd")
const BiomeArt = preload("res://scripts/art/biome_art.gd")
const NewRiversArt = preload("res://scripts/art/new_rivers_art.gd")
const PixelArt = preload("res://scripts/art/pixel_art.gd")

const ATLAS_W := 512
const PAD := 1

var atlas: ImageTexture
var atlas_image: Image
var water: Array[ImageTexture] = []
var deep: Array[ImageTexture] = []
## Water frames per biome water style ("river", "marsh", "cold", "harbor",
## 0.18.0 "ember"):
## {style: [shallow frames, deep frames]}. `water`/`deep` are the "river" set.
var water_sets := {}
var images := {}
var _regions := {}
var _tex := {}


func _ready() -> void:
	if _tex.is_empty():
		_build_all()


func _build_all() -> void:
	var t0 := Time.get_ticks_msec()
	images = GreenValleyArt.build()
	images.merge(BiomeArt.build(images))
	images.merge(NewRiversArt.build(images))
	apply_png_sprites(images)
	images.merge(high_contrast_set(images))
	_pack(images)
	water.clear()
	deep.clear()
	for img in GreenValleyArt.water_frames(false):
		water.append(ImageTexture.create_from_image(img))
	for img in GreenValleyArt.water_frames(true):
		deep.append(ImageTexture.create_from_image(img))
	water_sets = {"river": [water, deep]}
	for style in ["marsh", "cold", "harbor", "ember", "delta", "alpine"]:
		var sh: Array[ImageTexture] = []
		var dp: Array[ImageTexture] = []
		for f in 4:
			sh.append(ImageTexture.create_from_image(PixelArt.water_tile(f, false, style)))
			dp.append(ImageTexture.create_from_image(PixelArt.water_tile(f, true, style)))
		water_sets[style] = [sh, dp]
	print("[art] atlas %dx%d, %d sprites (Green Valley and the Milestone 5 biome packs), built in %d ms" % [
		atlas_image.get_width(), atlas_image.get_height(), images.size(), Time.get_ticks_msec() - t0])


## 0.27.1: sprites drawn as PNG files (the PixelLab player aircraft).
## A PNG in assets/sprites/ named after a sprite replaces the generated one.
## When "plane" is replaced, its shadow and damaged frames are rebuilt from
## it. Pass --classic-art to fly with the 0.27.0 generated plane instead.
const PNG_SPRITE_DIR := "res://assets/sprites/"


static func png_sprites_enabled() -> bool:
	return not ("--classic-art" in OS.get_cmdline_user_args())


## A source run reads the PNG itself; an exported game has only the
## imported copy (as with the load-screen picture), which is used instead.
static func _load_png_sprite(path: String) -> Image:
	if FileAccess.file_exists(path):
		var img := Image.new()
		if img.load_png_from_buffer(FileAccess.get_file_as_bytes(path)) == OK:
			img.convert(Image.FORMAT_RGBA8)
			return img
	if ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		if tex:
			var img2 := tex.get_image()
			img2.decompress()
			img2.convert(Image.FORMAT_RGBA8)
			return img2
	return null


static func apply_png_sprites(imgs: Dictionary) -> void:
	if not png_sprites_enabled():
		return
	var files := {}
	# An exported game may list a PNG only as "<name>.png.import".
	for f in DirAccess.get_files_at(PNG_SPRITE_DIR):
		var fn := String(f).trim_suffix(".import").trim_suffix(".remap")
		if fn.ends_with(".png"):
			files[fn.get_basename()] = PNG_SPRITE_DIR + fn
	var replaced := []
	for n in files:
		var img := _load_png_sprite(files[n])
		if img == null:
			push_warning("[art] could not load %s" % files[n])
			continue
		imgs[n] = img
		replaced.append(n)
	if "plane" in replaced:
		if not ("plane_shadow" in replaced):
			imgs["plane_shadow"] = PixelArt.dither_shadow(imgs["plane"])
		for v in ["plane", "plane_left", "plane_right", "plane_left_half", "plane_right_half"]:
			if not ((v + "_damaged") in replaced):
				imgs[v + "_damaged"] = _scorch(imgs[v])
	print("[art] %d sprites from PNG files %s" % [replaced.size(), str(replaced)])


## Damaged frame for a PNG plane: a few scorch marks and an ember on
## the wings and fuselage, placed relative to the sprite size.
static func _scorch(src: Image) -> Image:
	var img: Image = src.duplicate()
	var w := img.get_width()
	var h := img.get_height()
	var marks := [[0.2, 0.45, "&"], [0.25, 0.48, "I"], [0.75, 0.47, "&"], [0.8, 0.45, "H"],
		[0.55, 0.7, "I"], [0.45, 0.72, "&"], [0.3, 0.42, "I"], [0.7, 0.52, "I"]]
	for m in marks:
		var x := int(m[0] * w)
		var y := int(m[1] * h)
		if img.get_pixel(x, y).a > 0.5:
			img.set_pixel(x, y, Palette.color(m[2]))
	return img


## Projectiles with a white ring and a black rim around them, for the
## high-contrast shots option (Milestone 6 accessibility): "<name>_hc".
const HIGH_CONTRAST_SPRITES := ["bullet_player", "bullet_enemy", "missile_heli", "missile_jet", "missile_seeker", "shell", "flak"]


static func high_contrast_set(src: Dictionary) -> Dictionary:
	var out := {}
	var white := Palette.color("q")
	var black := Palette.color("m")
	for n in HIGH_CONTRAST_SPRITES:
		if not src.has(n):
			continue
		var img: Image = src[n]
		var w := img.get_width() + 4
		var h := img.get_height() + 4
		var dst := Image.create(w, h, false, Image.FORMAT_RGBA8)
		dst.fill(Color(0, 0, 0, 0))
		for y in h:
			for x in w:
				var c := _px(img, x - 2, y - 2)
				if c.a > 0.5:
					dst.set_pixel(x, y, c)
					continue
				var near := 99
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						if _px(img, x - 2 + dx, y - 2 + dy).a > 0.5:
							near = mini(near, maxi(absi(dx), absi(dy)))
				if near == 1:
					dst.set_pixel(x, y, white)
				elif near == 2:
					dst.set_pixel(x, y, black)
		out[n + "_hc"] = dst
	return out


static func _px(img: Image, x: int, y: int) -> Color:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return Color(0, 0, 0, 0)
	return img.get_pixel(x, y)


## Simple shelf packer: tallest first, left to right, with 1 px gaps.
func _pack(src: Dictionary) -> void:
	var names := src.keys()
	names.sort_custom(func(a, b):
		var ha: int = src[a].get_height()
		var hb: int = src[b].get_height()
		return ha > hb if ha != hb else String(a) < String(b))
	var x := 0
	var y := 0
	var shelf_h := 0
	var spots := {}
	for n in names:
		var img: Image = src[n]
		if x + img.get_width() > ATLAS_W:
			x = 0
			y += shelf_h + PAD
			shelf_h = 0
		spots[n] = Vector2i(x, y)
		x += img.get_width() + PAD
		shelf_h = maxi(shelf_h, img.get_height())
	var h := y + shelf_h
	var pow2 := 16
	while pow2 < h:
		pow2 *= 2
	atlas_image = Image.create_empty(ATLAS_W, pow2, false, Image.FORMAT_RGBA8)
	atlas_image.fill(Color(0, 0, 0, 0))
	_regions.clear()
	for n in names:
		var img: Image = src[n]
		atlas_image.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), spots[n])
		_regions[n] = Rect2(spots[n], img.get_size())
	atlas = ImageTexture.create_from_image(atlas_image)
	_tex.clear()
	for n in names:
		var at := AtlasTexture.new()
		at.atlas = atlas
		at.region = _regions[n]
		_tex[n] = at


## Returns the texture for a sprite name. Builds the bank on first use so
## scripts that run before autoload _ready() still work.
func get_tex(sprite_name: String) -> Texture2D:
	if _tex.is_empty():
		_build_all()
	if not _tex.has(sprite_name):
		push_warning("[art] unknown sprite %s" % sprite_name)
	return _tex.get(sprite_name)


## Atlas region of a sprite (for draw_texture_rect_region on `atlas`).
func region(sprite_name: String) -> Rect2:
	if _tex.is_empty():
		_build_all()
	return _regions.get(sprite_name, Rect2())


func has(sprite_name: String) -> bool:
	if _tex.is_empty():
		_build_all()
	return _tex.has(sprite_name)


func names() -> Array:
	if _tex.is_empty():
		_build_all()
	return _tex.keys()
