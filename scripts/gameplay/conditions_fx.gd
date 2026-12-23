extends Node2D
## 0.14.0: the look of NIGHT and FOG flights (see conditions.gd), added to
## a RunWorld as a child. Nothing here changes the game, only the picture.
##
## NIGHT: one overlay centred on the plane darkens the river to a
## moonlit blue (plain alpha blending, which every GL driver does the same) except for a headlight cone ahead of the plane
## and a pool of light round it. Shots, explosions, fuel pads and the
## muzzle flash get small additive glow sprites (shown only while their
## owner is), drawn above the darkness.
## FOG: a haze that thickens with distance ahead of the plane (centred on
## the plane, so close by stays clear at any throttle) and a layer of fog
## banks that scroll down with the river and drift sideways.
##
## Textures are built once per game and shared by both players' worlds.
## 0.14.1: all of it is smooth gradients (no dithering, linear filtering),
## so the darkness and haze fade softly instead of in blocky steps.

const Conditions = preload("res://scripts/gameplay/conditions.gd")

const Z_OVERLAY := 7    ## above everything on the river (RunWorld Z_FX is 6)
const Z_GLOW := 8       ## glows sit on top of the darkness
## Night: the darkness laid over the river, and how thick it is away from
## the headlight.
const NIGHT_SHADE := Color(0.02, 0.04, 0.13)
const NIGHT_ALPHA := 0.84       ## 0.14.3: was 0.80 (0.14.2) and 0.74; each 20% less seen outside the light
const FOG_COLOUR := Color(0.80, 0.84, 0.88)
## Night overlay: 2 px pixels, 320 x 320 texture covering 640 x 640.
const NIGHT_TEX := 320
const CONE_LEN := 190.0         ## px ahead of the plane the headlight reaches
const CONE_HALF_ANGLE := 0.36   ## radians either side of straight ahead
## Fog haze: 160 x 320 texture at 2 px covering 320 x 640, plane at the middle.
const HAZE_W := 160
const HAZE_H := 320
const CLEAR_AHEAD := 24.0       ## px ahead of the plane before the haze starts
const THICK_AT := 210.0         ## px ahead where it is at its thickest
const HAZE_MAX := 0.93
const HAZE_BEHIND := 0.10
const HAZE_NEAR := 0.04         ## round the plane
const HAZE_WOBBLE := 22.0       ## px the haze's thickness lines wander
const HAZE_GRAIN := 3.0 / 255.0 ## faint grain that hides colour steps
const BANK_TEX := 128           ## tiling fog-bank texture (2 px pixels)
const BANK_MAX := 0.34
const BANK_DRIFT := 4.0         ## px/s sideways

static var _cache := {}

var mode := Conditions.DAY
var world: Node2D
var overlay: Sprite2D
var banks: Sprite2D
## [glow sprite, the sprite it follows]
var glows := []
var t := 0.0


func setup(p_world: Node2D, p_mode: int) -> void:
	world = p_world
	mode = Conditions.clamp_mode(p_mode)
	z_as_relative = false
	if mode == Conditions.NIGHT:
		_setup_night()
	elif mode == Conditions.FOG:
		_setup_fog()


func _setup_night() -> void:
	overlay = Sprite2D.new()
	overlay.texture = night_texture()
	overlay.centered = true
	overlay.scale = Vector2(2, 2)
	overlay.z_index = Z_OVERLAY
	overlay.z_as_relative = false
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(overlay)
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var tex := glow_texture()
	for b in world.enemy_bullets:
		_glow(b.sprite, tex, add, Color(1.0, 0.55, 0.2, 0.9), 0.55)
	for b in world.bullets:
		_glow(b.sprite, tex, add, Color(1.0, 0.85, 0.4, 0.5), 0.35)
	for x in world.explosions:
		_glow(x.sprite, tex, add, Color(1.0, 0.6, 0.25, 1.0), 1.8)
	for g in world.fuel_gates:
		_glow(g.sprite, tex, add, Color(0.3, 1.0, 0.45, 0.7), 1.3)
	for p in world.powerups:
		_glow(p.sprite, tex, add, Color(0.9, 0.9, 1.0, 0.5), 1.0)
	_glow(world.muzzle, tex, add, Color(1.0, 0.85, 0.5, 0.9), 0.8)


## An additive glow that follows `owner_sprite` (shown only while it is).
func _glow(owner_sprite: Sprite2D, tex: Texture2D, mat: Material, col: Color, size: float) -> void:
	var g := Sprite2D.new()
	g.texture = tex
	g.material = mat
	g.modulate = col
	g.scale = Vector2(size, size)
	g.z_as_relative = false
	g.z_index = Z_GLOW
	g.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	owner_sprite.add_child(g)
	glows.append(g)


func _setup_fog() -> void:
	overlay = Sprite2D.new()
	overlay.texture = haze_texture()
	overlay.centered = false
	overlay.scale = Vector2(2, 2)
	overlay.z_index = Z_OVERLAY
	overlay.z_as_relative = false
	overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	add_child(overlay)
	banks = Sprite2D.new()
	banks.texture = bank_texture()
	banks.centered = false
	banks.scale = Vector2(2, 2)
	banks.region_enabled = true
	banks.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	banks.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	banks.z_index = Z_OVERLAY
	banks.z_as_relative = false
	add_child(banks)


## Called by the world after it has placed its sprites for the frame.
func sync(delta: float, plane_pos: Vector2, cam_top: float) -> void:
	t += delta
	if overlay == null:
		return
	if mode == Conditions.NIGHT:
		# The glows sit at their owners (children); the dark follows the plane.
		overlay.position = (plane_pos + Vector2(0, -6)).round()
	else:
		overlay.position = Vector2(0, roundf(plane_pos.y) - HAZE_H)
		# Banks are fixed to the river (they scroll by with it) and drift.
		banks.position = Vector2(0, cam_top)
		var oy := fposmod(cam_top * 0.5, float(BANK_TEX))
		var ox := fposmod(t * BANK_DRIFT * 0.5, float(BANK_TEX))
		banks.region_rect = Rect2(ox, oy, 160, 128)


# ---------------------------------------------------------------- textures

## Night: dark blue, see-through in the headlight cone and the pool round
## the plane, NIGHT_ALPHA thick elsewhere. The plane is at the
## centre, nose up.
static func night_texture() -> Texture2D:
	if _cache.has("night"):
		return _cache["night"]
	var n := NIGHT_TEX
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n / 2.0, n / 2.0)
	for y in n:
		for x in n:
			var d := (Vector2(x, y) - c) * 2.0   # in screen px
			var light := 0.0
			# Pool of light round the plane.
			light = maxf(light, 0.55 * clampf(1.0 - d.length() / 34.0, 0.0, 1.0))
			# Headlight cone up the screen.
			if d.y < 0.0:
				var dist := -d.y
				var ang := absf(atan2(d.x, -d.y))
				if dist < CONE_LEN and ang < CONE_HALF_ANGLE:
					var edge := smoothstep(0.0, 1.0, (CONE_HALF_ANGLE - ang) / (CONE_HALF_ANGLE * 0.55))
					var fall := clampf(1.0 - dist / CONE_LEN, 0.0, 1.0)
					light = maxf(light, edge * pow(fall, 0.6))
			# Dither to a few steps, so it reads as pixel art.
			img.set_pixel(x, y, Color(NIGHT_SHADE.r, NIGHT_SHADE.g, NIGHT_SHADE.b, NIGHT_ALPHA * (1.0 - clampf(light, 0.0, 1.0))))
	var tex := ImageTexture.create_from_image(img)
	_cache["night"] = tex
	return tex


## A soft round glow (white; the sprite's modulate colours it).
static func glow_texture() -> Texture2D:
	if _cache.has("glow"):
		return _cache["glow"]
	var r := 16
	var img := Image.create(r * 2, r * 2, false, Image.FORMAT_RGBA8)
	for y in r * 2:
		for x in r * 2:
			var d := Vector2(x - r + 0.5, y - r + 0.5).length() / r
			var a := pow(clampf(1.0 - d, 0.0, 1.0), 1.6)
			img.set_pixel(x, y, Color(1, 1, 1, clampf(a, 0.0, 1.0)))
	var tex := ImageTexture.create_from_image(img)
	_cache["glow"] = tex
	return tex


## Fog haze: nearly clear round the plane (the middle row), thickening with
## distance ahead (up), a light haze behind. 0.14.2: one continuous eased
## curve (no steps at the clear zone, no kinks), the distance wobbled by
## soft noise so the haze has no straight edges, and a faint grain below
## one colour step, so the gradient never shows as stacked bands.
static func haze_texture() -> Texture2D:
	if _cache.has("haze"):
		return _cache["haze"]
	var warp := FastNoiseLite.new()
	warp.seed = 5
	warp.frequency = 0.035
	warp.fractal_octaves = 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var img := Image.create(HAZE_W, HAZE_H, false, Image.FORMAT_RGBA8)
	for y in HAZE_H:
		for x in HAZE_W:
			var ahead := (HAZE_H / 2.0 - y) * 2.0   # screen px ahead of the plane
			var a := haze_alpha(ahead + HAZE_WOBBLE * warp.get_noise_2d(x, y) * clampf(absf(ahead) / 60.0, 0.0, 1.0))
			a += (rng.randf() - 0.5) * HAZE_GRAIN
			img.set_pixel(x, y, Color(FOG_COLOUR.r, FOG_COLOUR.g, FOG_COLOUR.b, clampf(a, 0.0, HAZE_MAX)))
	var tex := ImageTexture.create_from_image(img)
	_cache["haze"] = tex
	return tex


## Haze thickness `ahead` px in front of the plane (negative: behind it).
static func haze_alpha(ahead: float) -> float:
	if ahead < 0.0:
		return HAZE_NEAR + (HAZE_BEHIND - HAZE_NEAR) * smoothstep(0.0, 70.0, -ahead)
	return HAZE_NEAR + (HAZE_MAX - HAZE_NEAR) * smoothstep(CLEAR_AHEAD * 0.5, THICK_AT, ahead)


## Drifting fog banks: tiling noise, dithered to a few alpha steps.
static func bank_texture() -> Texture2D:
	if _cache.has("banks"):
		return _cache["banks"]
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.03
	noise.fractal_octaves = 3
	var src: Image = noise.get_seamless_image(BANK_TEX, BANK_TEX)
	var img := Image.create(BANK_TEX, BANK_TEX, false, Image.FORMAT_RGBA8)
	for y in BANK_TEX:
		for x in BANK_TEX:
			var v := src.get_pixel(x, y).r
			var a := clampf((v - 0.45) / 0.4, 0.0, 1.0) * BANK_MAX
			img.set_pixel(x, y, Color(FOG_COLOUR.r + 0.04, FOG_COLOUR.g + 0.04, FOG_COLOUR.b + 0.04, clampf(a, 0.0, BANK_MAX)))
	var tex := ImageTexture.create_from_image(img)
	_cache["banks"] = tex
	return tex
