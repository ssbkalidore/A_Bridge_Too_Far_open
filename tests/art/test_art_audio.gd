extends RefCounted
## Milestone 4 checks: palette discipline, the vertical-slice art list
## (GDD 12.2), pixel-scaling settings, and that every sound loads.

const SoundScript = preload("res://scripts/services/sound.gd")


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


## Counts pixels that are half-transparent or not a palette colour.
static func _bad_pixels(img: Image, colours: Dictionary) -> int:
	var bad := 0
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a8 == 0:
				continue
			if c.a8 != 255 or Palette.key_of(c) == "":
				bad += 1
			else:
				colours[Palette.key_of(c)] = true
	return bad


static func run() -> int:
	var f := 0
	# Palette.
	f += check(Palette.count() <= 256, "master palette has at most 256 colours (%d)" % Palette.count())
	var unique := {}
	for k in Palette.COLORS:
		unique[Palette.COLORS[k]] = true
		if String(k).length() != 1 or k == ".":
			f += check(false, "palette key %s is one character and not '.'" % k)
	f += check(unique.size() == Palette.count(), "palette colours are all different")
	for ramp_name in Palette.RAMPS:
		for k in Palette.RAMPS[ramp_name]:
			if not Palette.COLORS.has(k):
				f += check(false, "ramp %s uses palette key %s" % [ramp_name, k])

	# Every pixel of the atlas and the water frames is a palette colour with clean alpha.
	Sprites.get_tex("plane")
	var used := {}
	var bad := _bad_pixels(Sprites.atlas_image, used)
	for t in Sprites.water + Sprites.deep:
		bad += _bad_pixels(t.get_image(), used)
	f += check(bad == 0, "atlas and water use only palette colours with clean alpha (%d bad pixels)" % bad)
	f += check(used.size() <= 256, "art uses %d colours (frame limit 256)" % used.size())

	# Vertical-slice art list.
	var need := ["plane", "plane_left", "plane_right", "plane_damaged", "boat", "heli", "bullet_player",
		"bullet_enemy", "shell", "missile_heli", "missile_jet", "fuel_gate", "tree", "rock", "t_dirt", "t_grass_0", "t_floor_0", "t_canopy_0",
		"life_icon", "fuel_icon", "wake_a", "wake_b", "rotor_0"]
	var missing := []
	for n in need:
		if not Sprites.has(n):
			missing.append(n)
	f += check(missing.is_empty(), "vertical-slice sprites present %s" % ("" if missing.is_empty() else str(missing)))
	var props := {}
	for n in ["prop_a", "prop_b", "prop_c", "prop_d"]:
		if Sprites.has(n):
			props[Sprites.get_tex(n).get_image().get_data()] = true
	f += check(props.size() == 4, "propeller has four different spin frames (%d)" % props.size())
	# 0.27.1: the PixelLab player aircraft (assets/sprites/), 24 x 24.
	f += check(Sprites.get_tex("plane").get_size() == Vector2(24, 24), "player aircraft is 24 x 24")
	var plane_frames_ok := true
	for n in ["plane_left", "plane_left_half", "plane_right", "plane_right_half", "plane_shadow", "plane_damaged", "plane_left_damaged"]:
		if not Sprites.has(n) or Sprites.get_tex(n).get_size() != Vector2(24, 24):
			plane_frames_ok = false
	f += check(plane_frames_ok, "every player aircraft frame, its shadow and damaged frames are 24 x 24")
	f += check(Sprites.get_tex("plane_damaged").get_image().get_data() != Sprites.get_tex("plane").get_image().get_data(), "the damaged plane shows its damage")
	f += check(Sprites.get_tex("fuel_gate").get_size() == Vector2(14, 23), "fuel pads stay upright at 14 x 23")
	# 0.24.0 AGA pass: two bank steps each way (all different), every
	# vehicle keeps its size, and the vehicles use long colour ramps.
	var banks := {}
	for n in ["plane", "plane_left_half", "plane_left", "plane_right_half", "plane_right"]:
		if Sprites.has(n) and Sprites.has(n + "_damaged"):
			banks[Sprites.get_tex(n).get_image().get_data()] = true
	f += check(banks.size() == 5, "plane has straight, half and full bank frames each way (%d different)" % banks.size())
	var sizes := {"boat": Vector2(24, 10), "heli": Vector2(15, 20), "gunboat": Vector2(32, 12), "boss_gunboat": Vector2(48, 16),
		"barge": Vector2(44, 14), "fighter": Vector2(23, 17), "gunship": Vector2(25, 24), "gun": Vector2(17, 17), "hud_bomb_empty": Vector2(18, 22)}
	var wrong := []
	for n in sizes:
		if not Sprites.has(n) or Sprites.get_tex(n).get_size() != sizes[n]:
			wrong.append(n)
	f += check(wrong.is_empty(), "vehicles keep their sizes %s" % ("" if wrong.is_empty() else str(wrong)))
	var rich := []
	for n in ["plane", "boat", "gunboat", "boss_gunboat", "barge", "fighter", "gunship", "heli"]:
		var cols := {}
		_bad_pixels(Sprites.get_tex(n).get_image(), cols)
		if cols.size() < 14:
			rich.append("%s %d" % [n, cols.size()])
	f += check(rich.is_empty(), "vehicles are shaded with at least 14 colours each %s" % ("" if rich.is_empty() else str(rich)))
	var shores := 0
	for kind in ["sand", "grass", "rocky", "mud", "reeds"]:
		if Sprites.has("shore_l_" + kind) and Sprites.get_tex("shore_r_" + kind).get_size() == Vector2(16, 32):
			shores += 1
	f += check(shores == 5, "five shoreline variants for both banks")
	var tiles_ok := true
	for n in Sprites.names():
		if String(n).begins_with("t_") and Sprites.get_tex(n).get_size() != Vector2(16, 16):
			tiles_ok = false
	f += check(tiles_ok, "terrain tiles are 16 x 16")
	var frames := 0
	for i in 8:
		if Sprites.has("explosion_small_%d" % i) and Sprites.has("explosion_big_%d" % i):
			frames += 1
	f += check(frames == 8, "two explosion sizes with 8 frames each")
	f += check(Sprites.water.size() == 4 and Sprites.deep.size() == 4, "4-frame water animation (shallow and deep)")

	# Milestone 5 biome packs and enemies.
	var m5 := ["fighter", "fighter_tell", "fighter_shadow", "jet_warn", "gun", "gun_tell", "gun_rubble", "gun_bm", "gun_bm_tell",
		"barge", "barge_hit", "boat_ff", "heli_ff", "floe_0", "floe_1", "floe_2", "t_rg_cliff_0", "t_bm_willow_0",
		"t_ff_snow_0", "t_ih_slab_0", "rg_scrub", "bm_willow", "ff_pine", "ih_crane"]
	var m5_missing := []
	for n in m5:
		if not Sprites.has(n):
			m5_missing.append(n)
	f += check(m5_missing.is_empty(), "biome pack and new enemy sprites present %s" % ("" if m5_missing.is_empty() else str(m5_missing)))
	var new_shores := 0
	for kind in ["redsand", "redrock", "peat", "rushes", "snow", "ice", "palestone", "quay", "riprap", "steel"]:
		if Sprites.has("shore_l_" + kind) and Sprites.get_tex("shore_r_" + kind).get_size() == Vector2(16, 32):
			new_shores += 1
	f += check(new_shores == 10, "ten new shoreline variants (%d)" % new_shores)
	var styles := 0
	for st in ["river", "marsh", "cold", "harbor"]:
		if Sprites.water_sets.has(st) and Sprites.water_sets[st][0].size() == 4 and Sprites.water_sets[st][1].size() == 4:
			styles += 1
			for t in Sprites.water_sets[st][0] + Sprites.water_sets[st][1]:
				bad += _bad_pixels(t.get_image(), used)
	f += check(styles == 4 and bad == 0, "four water styles, 4 frames each, palette colours only")

	# Pixel scaling: whole-number scaling, nearest filtering, pixel snapping.
	f += check(ProjectSettings.get_setting("display/window/stretch/mode") == "viewport", "stretch mode is viewport")
	f += check(ProjectSettings.get_setting("display/window/stretch/scale_mode") == "integer", "scaling is whole numbers only")
	f += check(int(ProjectSettings.get_setting("rendering/textures/canvas_textures/default_texture_filter")) == 0, "textures use nearest filtering")
	f += check(bool(ProjectSettings.get_setting("rendering/2d/snap/snap_2d_transforms_to_pixel")), "2D transforms snap to whole pixels")

	# Audio: every effect, music cue and the engine loads; loops are set.
	var snd = SoundScript.new()
	var missing_audio := []
	for n in SoundScript.SFX:
		snd._load(n, false)
		if not snd.has_sound(n):
			missing_audio.append(n)
	for n in SoundScript.MUSIC:
		var m: Array = SoundScript.MUSIC[n]
		snd._load_music(n, SoundScript.MUSIC_DIR + String(m[0]), bool(m[1]), float(m[2]))
		if not snd.has_sound(n):
			missing_audio.append(n)
	snd._load("engine", true)
	f += check(missing_audio.is_empty() and snd.has_sound("engine"), "all %d sounds load %s" % [
		SoundScript.SFX.size() + SoundScript.MUSIC.size() + 1, "" if missing_audio.is_empty() else str(missing_audio)])
	if missing_audio.is_empty():
		# 0.17.0: the OGG tracks. Only the river track loops; the rest play once.
		var assault: AudioStreamOggVorbis = snd._streams["assault"]
		f += check(assault.loop and assault.get_length() > 60.0, "River Assault loops (%.1f s)" % assault.get_length())
		var once := 0
		for n in ["march", "briefing", "completed", "failed", "high_scores"]:
			if not (snd._streams[n] as AudioStreamOggVorbis).loop:
				once += 1
		f += check(once == 5, "title, briefing, completed, failed and high-score music play once (%d of 5)" % once)
		var march_len: float = snd._streams["march"].get_length()
		f += check(march_len > 30.0, "Opening March is long enough to hold the title screen (%.1f s)" % march_len)
		# 0.5.9: a long, full player explosion, and the player's guns and
		# crash sit above every other effect.
		f += check(snd._streams["crash"].get_length() > 2.0, "player explosion rolls on for over 2 s (%.1f s)" % snd._streams["crash"].get_length())
		var loudest_other := -100.0
		for n in SoundScript.SFX:
			if n != "shot" and n != "crash":
				loudest_other = maxf(loudest_other, float(SoundScript.SFX[n]))
		f += check(float(SoundScript.SFX["crash"]) > loudest_other, "player crash is the loudest effect")
		f += check(SoundScript.ENGINE_DB >= -12.0, "player engine turned up 2 dB (%.1f dB)" % SoundScript.ENGINE_DB)
		f += check(float(SoundScript.SFX["shot"]) >= -5.0, "player guns turned up 2 dB (%.1f dB)" % float(SoundScript.SFX["shot"]))
	snd.free()
	return f
