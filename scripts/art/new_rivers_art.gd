extends RefCounted
## 0.18.0 and later: the biome packs for the rivers added after the
## Milestone 5 set, built the same way (scripts/art/biome_art.gd): authored
## text grids shaded by PixelArt.shade() plus seeded generated tiles, every
## pixel a palette colour. Sprites.gd packs these into the shared atlas.
##
## Name prefixes: eb_ Ember Basin, ed_ Emerald Delta, cp_ Cascade Pass. Terrain tiles start
## with t_ and are 16 x 16.
##
## Ember Basin: black basalt and grey ash, lava glowing in the cracks and in
## pools away from the river, cinder cones and burnt trees. The water is a
## dark mineral teal (water style "ember") so the lava never touches the
## river and bullets, boats and pads stay easy to read. Steam vents in the
## river bubble, glow and then blow a column of steam you can't fly through.

const PixelArt = preload("res://scripts/art/pixel_art.gd")
const GreenValleyArt = preload("res://scripts/art/green_valley_art.gd")
const BiomeArt = preload("res://scripts/art/biome_art.gd")

const M_OBSIDIAN := ["m", "3", "4", "5"]
const ASH_RAMP := ["m", "&", "I", "%"]
const LAVA_RAMP := ["&", "I", "H", "s", "G"]

static func build(gv: Dictionary) -> Dictionary:
	var out := {}
	_ember(out)
	_delta(out)
	_cascade(out)
	# Ripples recoloured for the muddy delta water.
	var mud := {"N": "k", "c": "`"}
	out["ripple_ed_a"] = PixelArt.recolor(gv["ripple_a"], mud)
	out["ripple_ed_b"] = PixelArt.recolor(gv["ripple_b"], mud)
	return out


static func _shores(out: Dictionary, kinds: Array, shallows: Array) -> void:
	for kind in kinds:
		var strip: Image = PixelArt.shore_strip(kind, String(kind).length() * 13 + 5, shallows)
		out["shore_l_" + kind] = strip
		out["shore_r_" + kind] = PixelArt.flip_x(strip)


# ---------------------------------------------------------------- Ember Basin

static func _ember(out: Dictionary) -> void:
	var PA = PixelArt
	for i in 3:
		out["t_eb_ash_%d" % i] = PA.speckle_tile(3100 + i * 17, "n", [["m", 0.0, 0.1], ["&", 0.1, 0.2], ["o", 0.94, 1.0]])
		out["t_eb_lava_%d" % i] = _lava_cracks(3200 + i * 23)
		out["t_eb_flow_%d" % i] = PA.strata_tile(3300 + i * 7, LAVA_RAMP)
		out["t_eb_obsidian_%d" % i] = PA.canopy_tile(3400 + i * 31, ["m", "&", "3", "4", "5"])
	out["t_eb_cinder"] = PA.scatter(PA.speckle_tile(3501, "&", [["I", 0.0, 0.3], ["m", 0.9, 1.0]]), 3502, 6, "I", "%", "m")
	out["t_eb_crust"] = PA.cracked_tile(3511, "I", "&", "m")

	out["eb_cone"] = _cone(14, 3601)
	out["eb_cone_b"] = _cone(10, 3611)
	out["eb_boulder"] = PA.rock(9, 7, 3621, "m", ASH_RAMP, "m")
	out["eb_boulder_b"] = PA.rock(6, 5, 3627, "m", ASH_RAMP, "m")
	out["eb_spire"] = PA.rock(6, 11, 3631, "m", M_OBSIDIAN, "m")
	out["eb_snag"] = PA.recolor(PA.raw(BiomeArt.SNAG), {"n": "&", "o": "%"})
	out["eb_pool"] = PA.recolor(PA.raw(BiomeArt.BOG_POOL), {"<": "H", ">": "G", "~": "&", "|": "I"})
	out["eb_scorch"] = PA.tree(8, 3641, ["m", "&", "&", "I"], 2, "m")

	# Enemies in ash and basalt; decks stay hostile red.
	out["boat_eb"] = GreenValleyArt.boat(["m", "&", "I", "%", "p"])
	var basalt_gun := {"C": ["&", "I", "%", "p"], "w": ["m", "m", "&", "&"], "T": BiomeArt.M_HULL, "R": BiomeArt.M_RED}
	out["gun_eb"] = BiomeArt.bunker_form(basalt_gun)
	var basalt_tell := basalt_gun.duplicate()
	basalt_tell["R"] = BiomeArt.M_TELL
	out["gun_eb_tell"] = BiomeArt.bunker_form(basalt_tell)
	var slate := {"a": "*"}
	out["deep_edge_eb_l"] = PA.recolor(_gv_band(), slate)
	out["deep_edge_eb_r"] = PA.flip_x(out["deep_edge_eb_l"])

	# Steam vents: a ring of basalt rocks round the vent's mouth, so a
	# vent is easy to see even at rest. Two frames each of rest (bubbles
	# in a dark mouth) and warning (the mouth glows), and the steam column.
	for f in 2:
		out["vent_idle_%d" % f] = _vent(f, false)
		out["vent_warn_%d" % f] = _vent(f, true)
	for f in 3:
		out["vent_steam_%d" % f] = _steam(22, 3700 + f * 11, f)

	_shores(out, ["basalt", "cinder"], [",", "+"])


## Dark crust with lava glowing along the cracks.
static func _lava_cracks(seed_value: int) -> Image:
	var img: Image = PixelArt.cracked_tile(seed_value, "&", "m", "H")
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 1
	for i in 10:
		var x := rng.randi_range(0, 15)
		var y := rng.randi_range(0, 15)
		if img.get_pixel(x, y) == Palette.color("H"):
			PixelArt.px(img, x, y, "G")
	return img


## A cinder cone from above: ash slopes lit from the top left round a crater
## with lava glowing in it.
static func _cone(size: int, seed_value: int) -> Image:
	var img: Image = PixelArt.blank(size, size)
	var c := (size - 1) / 2.0
	var r := size / 2.0
	for y in size:
		for x in size:
			var dx := float(x) - c
			var dy := float(y) - c
			var d := sqrt(dx * dx + dy * dy)
			var lump := r * (0.9 + 0.1 * sin(atan2(dy, dx) * 5.0 + seed_value))
			if d > lump:
				continue
			var key := ""
			if d < r * 0.22:
				key = "G" if d < r * 0.12 else "H"
			elif d < r * 0.36:
				key = "m"
			else:
				var lvl: float = 0.55 - (dx + dy) / (size * 1.4) + (PixelArt.noise(x, y, seed_value) - 0.5) * 0.25
				key = PixelArt.dither_pick(ASH_RAMP, lvl, x, y)
			PixelArt.px(img, x, y, key)
	PixelArt.add_outline(img, "m")
	return PixelArt.with_shadow(img, 2, 2, "m")


## The Green Valley dithered deep-water band (4 x 32), rebuilt here so it
## can be recoloured without needing the Green Valley set passed in.
static func _gv_band() -> Image:
	var band: Image = PixelArt.blank(4, 32)
	for y in 32:
		for x in 4:
			if (x + y) % 2 == 0 or (x == 1 and y % 4 == 1) or (x == 2 and y % 4 == 3):
				PixelArt.px(band, x, y, "a")
	return band


## A steam vent, 15 x 15: basalt rocks in a ring, lit from the top left,
## round a mouth that bubbles at rest and glows orange before it blows.
static func _vent(frame: int, warn: bool) -> Image:
	var n := 15
	var img: Image = PixelArt.blank(n, n)
	var c := (n - 1) / 2.0
	for y in n:
		for x in n:
			var dx := float(x) - c
			var dy := float(y) - c
			var d := sqrt(dx * dx + dy * dy)
			var key := ""
			if d >= 5.6 and d <= 7.4:
				# Rocks, with a gap here and there so it reads as stones.
				if PixelArt.hash2(int(atan2(dy, dx) * 2.6 + 9.0), 0, 41) % 5 == 0 and d > 6.6:
					continue
				var lit := (-dx - dy) / 7.0
				key = "%" if lit > 0.55 else ("I" if lit > -0.2 else "&")
				if d > 7.0:
					key = "m"
			elif d < 5.0:
				if warn:
					key = "F" if d < 1.8 + frame else ("G" if d < 3.4 else "H")
				else:
					key = "*"
					# Bubbles rise in the dark mouth, a different set each frame.
					if PixelArt.hash2(x, y, 7 + frame) % 9 == 0:
						key = "N" if frame == 0 else ","
			elif d < 5.6:
				key = "H" if warn else "m"
			if key != "":
				PixelArt.px(img, x, y, key)
	return img


## A column of steam seen from above: overlapping puffs of white and grey,
## lit from the top left, churning over three frames.
static func _steam(size: int, seed_value: int, frame: int) -> Image:
	var img: Image = PixelArt.blank(size, size)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var c := (size - 1) / 2.0
	var puffs := []
	for i in 7:
		var a := float(i) / 7.0 * TAU + frame * 0.6
		var rr := 3.5 + rng.randf() * 2.5 if i > 0 else 0.0
		puffs.append([Vector2(c + cos(a) * rr, c + sin(a) * rr), 4.0 + rng.randf() * 2.5])
	puffs.append([Vector2(c, c), 6.5])
	var ramp := ["o", "p", "q", "q"]
	for y in size:
		for x in size:
			var best := -1.0
			var lit := 0.0
			for pf in puffs:
				var d: Vector2 = Vector2(x, y) - pf[0]
				var k: float = 1.0 - d.length() / float(pf[1])
				if k > best:
					best = k
					lit = 0.6 + (-d.x - d.y) / (float(pf[1]) * 3.0)
			if best <= 0.0:
				continue
			PixelArt.px(img, x, y, PixelArt.dither_pick(ramp, clampf(lit + best * 0.3, 0.0, 1.0), x, y))
	PixelArt.add_outline(img, "n")
	return img


# ---------------------------------------------------------------- Emerald Delta
##
## 0.19.0 Emerald Delta: a tropical river mouth. Jungle canopy and palms on
## the banks, mangrove roots and mud at the water's edge, stilt villages,
## and wide muddy olive-brown water (water style "delta") braided round
## islands and low sandbars you must not fly into.

const M_THATCH := ["i", "j", "S", "k"]
const M_PALM := ["K", "X", "Y", "g", "h"]


static func _delta(out: Dictionary) -> void:
	var PA = PixelArt
	for i in 3:
		out["t_ed_floor_%d" % i] = PA.speckle_tile(4100 + i * 13, "e", [["K", 0.0, 0.16], ["f", 0.7, 0.9], ["R", 0.97, 1.0]])
		out["t_ed_canopy_%d" % i] = PA.canopy_tile(4200 + i * 29, ["O", "K", "f", "P", "g", "h"])
		out["t_ed_palms_%d" % i] = PA.canopy_tile(4300 + i * 37, ["O", "W", "X", "Y", "g"])
	out["t_ed_mud"] = PA.scatter(PA.speckle_tile(4401, "i", [["R", 0.0, 0.2], ["j", 0.8, 1.0]]), 4402, 4, "j", "S", "R")
	out["t_ed_sand"] = PA.speckle_tile(4411, "k", [["S", 0.0, 0.18], ["l", 0.9, 1.0]])
	out["t_ed_paddy"] = _paddy(4421)

	out["ed_palm"] = _palm(17, 4501)
	out["ed_palm_b"] = _palm(13, 4511)
	out["ed_palm_c"] = _palm(15, 4517)
	out["ed_fern"] = PA.tree(8, 4521, ["K", "e", "f", "P", "g"], 3, "O")
	out["ed_bush"] = PA.tree(11, 4531, ["O", "K", "f", "g", "h"], 4, "O")
	out["ed_bloom"] = PA.paint(PA.tree(9, 4541, ["K", "e", "f", "g"], 3, "O"), {Vector2i(3, 3): "8", Vector2i(6, 2): "8", Vector2i(5, 6): "8", Vector2i(2, 6): "q"})
	out["ed_hut"] = PA.with_shadow(PA.shade(BiomeArt.STILT_HUT, {"S": GreenValleyArt.M_THATCH_TOP, "Z": GreenValleyArt.M_THATCH_LOW, "w": BiomeArt.M_TIMBER_LOW}), 3, 2, "O")
	out["ed_canoe"] = PA.with_shadow(PA.shade(["..SSSSSSSSS..", ".SiiiiiiiiiS.", "SiiRiiiiRiiiS", ".SiiiiiiiiiS.", "..SSSSSSSSS.."], {"S": M_THATCH, "i": ["R", "i", "i", "j"], "R": ["R", "R", "i", "i"]}), 1, 1, "?")

	# Enemies: timber-hulled patrol boats, jungle-camouflaged bunkers.
	out["boat_ed"] = GreenValleyArt.boat(Palette.RAMPS["teak"])
	var jungle := {"C": ["K", "e", "f", "P"], "w": ["O", "O", "K", "K"], "T": ["K", "e", "f", "g"], "R": ["R", "i", "e", "f"]}
	out["gun_ed"] = _leaf_cover(BiomeArt.bunker_form(jungle))
	var jungle_tell := jungle.duplicate()
	jungle_tell["R"] = BiomeArt.M_TELL
	jungle_tell["T"] = BiomeArt.M_HULL
	out["gun_ed_tell"] = _leaf_cover(BiomeArt.bunker_form(jungle_tell))
	out["deep_edge_ed_l"] = PA.recolor(_gv_band(), {"a": "?"})
	out["deep_edge_ed_r"] = PA.flip_x(out["deep_edge_ed_l"])

	# Sandbars in three sizes.
	out["sandbar_0"] = PA.sandbar(16, 8, 5)
	out["sandbar_1"] = PA.sandbar(26, 11, 9)
	out["sandbar_2"] = PA.sandbar(36, 14, 14)

	_shores(out, ["mangrove", "mudbank"], ["`", "'"])


## A palm seen from above: fronds fanning out from the crown, lit from the
## top left, with a dark shadow cast down and to the right.
static func _palm(size: int, seed_value: int) -> Image:
	var img: Image = PixelArt.blank(size, size)
	var c := (size - 1) / 2.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var fronds := 7 + rng.randi_range(0, 2)
	for k in fronds:
		var a := float(k) / fronds * TAU + rng.randf() * 0.4
		var ln := c * (0.8 + rng.randf() * 0.2)
		var steps := int(ln * 2.0)
		for st in steps:
			var t := float(st) / steps
			# Fronds droop: they curve a little as they reach out.
			var aa := a + t * 0.35
			var x := c + cos(aa) * ln * t
			var y := c + sin(aa) * ln * t
			var lit := 0.55 - (cos(aa) + sin(aa)) * 0.25 - t * 0.2
			var key: String = PixelArt.dither_pick(M_PALM, clampf(lit, 0.0, 1.0), int(x), int(y))
			PixelArt.px(img, int(round(x)), int(round(y)), key)
			# Leaflets either side, thinning towards the tip.
			if t > 0.25 and st % 2 == 0:
				var nx := -sin(aa)
				var ny := cos(aa)
				for sgn in [-1.0, 1.0]:
					PixelArt.px(img, int(round(x + nx * sgn)), int(round(y + ny * sgn)), M_PALM[1] if sgn > 0 else M_PALM[2])
	PixelArt.px(img, int(c), int(c), "i")
	PixelArt.px(img, int(c) + 1, int(c), "j")
	PixelArt.add_outline(img, "O")
	return PixelArt.with_shadow(img, 3, 3, "O")


## Rice paddies: flooded green rows with mud banks between.
static func _paddy(seed_value: int) -> Image:
	var img: Image = PixelArt.blank(16, 16)
	for y in 16:
		for x in 16:
			var key := "P" if (x + y / 4) % 3 != 0 else "g"
			if y % 8 == 7 or x == 15:
				key = "j"
			elif PixelArt.noise(x, y, seed_value) > 0.9:
				key = "'"
			PixelArt.px(img, x, y, key)
	return img


## Big leaves drawn over a bunker (only where it is opaque), keeping the
## turret's middle clear so its tell can be seen.
static func _leaf_cover(img: Image) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 91
	for i in 22:
		var x := rng.randi_range(0, img.get_width() - 2)
		var y := rng.randi_range(0, img.get_height() - 2)
		if x >= 5 and x <= 9 and y >= 4 and y <= 12:
			continue
		for d in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1)]:
			if PixelArt.opaque(img, x + d.x, y + d.y):
				PixelArt.px(img, x + d.x, y + d.y, "g" if d == Vector2i(0, 0) else "f")
	return img


# ---------------------------------------------------------------- Cascade Pass
##
## 0.20.0 Cascade Pass: a summer mountain river. Alpine meadows dotted with
## flowers, grey granite slabs and scree, dark pines and golden larches,
## a chalet or two, and the narrowest, brightest water of any river (water
## style "alpine"). White-water rapids push the plane sideways; the white
## streaks on the water are drawn in code (run_world.gd).

static func _cascade(out: Dictionary) -> void:
	var PA = PixelArt
	var granite := ["7", "B", "A", "6"]
	for i in 3:
		out["t_cp_meadow_%d" % i] = PA.speckle_tile(5100 + i * 19, "P", [["f", 0.0, 0.2], ["g", 0.75, 0.93], ["8", 0.965, 0.98], ["q", 0.98, 1.0]])
		out["t_cp_granite_%d" % i] = PA.strata_tile(5200 + i * 11, granite)
		out["t_cp_pines_%d" % i] = PA.canopy_tile(5300 + i * 23, ["O", "W", "X", "Y", "g"])
	out["t_cp_scree"] = PA.scatter(PA.speckle_tile(5401, "A", [["B", 0.0, 0.25], ["6", 0.8, 1.0]]), 5402, 6, "A", "6", "7")
	out["t_cp_slab"] = PA.cracked_tile(5411, "A", "6", "B")

	out["cp_pine"] = PA.pine(12, 5501, ["O", "W", "X", "Y", "g"], "O")
	out["cp_pine_b"] = PA.pine(9, 5507, ["O", "W", "X", "Y", "g"], "O")
	out["cp_larch"] = PA.pine(11, 5513, ["i", "U", "V", "r", "0"], "O")
	out["cp_boulder"] = PA.rock(9, 7, 5521, "7", granite, "7")
	out["cp_boulder_b"] = PA.rock(6, 5, 5527, "7", granite, "7")
	out["cp_tor"] = PA.rock(12, 10, 5531, "7", granite, "7")
	out["cp_flowers"] = PA.paint(PA.tree(6, 5541, ["e", "f", "P", "g"], 2, "K"), {Vector2i(2, 2): "8", Vector2i(4, 4): "q", Vector2i(3, 5): "r"})
	out["cp_chalet"] = PA.with_shadow(PA.shade(BiomeArt.CABIN, {"S": ["B", "A", "6", "q"], "Z": ["7", "B", "A", "A"], "w": BiomeArt.M_TIMBER_TOP}), 3, 2, "K")

	var gun := {"C": ["B", "A", "6", "q"], "w": ["7", "7", "B", "B"], "T": BiomeArt.M_HULL, "R": BiomeArt.M_RED}
	out["gun_cp"] = BiomeArt.bunker_form(gun)
	var gun_tell := gun.duplicate()
	gun_tell["R"] = BiomeArt.M_TELL
	out["gun_cp_tell"] = BiomeArt.bunker_form(gun_tell)

	_shores(out, ["granite", "shingle"], ["N", "c"])
