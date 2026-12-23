extends RefCounted
## Milestone 5 art: the four new biome packs (Redstone Gorge, Blackwater
## Marsh, Frostfall River, Iron Harbor) and the new enemy types (fighter,
## shore gun, cargo barge) with their biome variants. All original, built
## the same way as the Green Valley set (scripts/art/green_valley_art.gd):
## authored text grids shaded by PixelArt.shade() plus seeded generated
## tiles. Sprites.gd packs these into the same atlas.
##
## Name prefixes: rg_ Redstone Gorge, bm_ Blackwater Marsh, ff_ Frostfall
## River, ih_ Iron Harbor. Terrain tiles start with t_ and are 16 x 16.

const PixelArt = preload("res://scripts/art/pixel_art.gd")
const GreenValleyArt = preload("res://scripts/art/green_valley_art.gd")

const M_HULL := ["3", "4", "5", "p"]
const M_DARK := ["m", "n", "o", "p"]
const M_RED := ["2", "v", "u", "1"]
const M_RED_DECK := ["v", "u", "1", "1"]
const M_CABIN := ["o", "p", "q", "q"]
const M_DARK_GLASS := ["L", "a", "M", "N"]
const M_TELL := ["s", "x", "G", "F"]
const M_CONCRETE := [":", ";", "=", "q"]
const M_SNOW := ["!", "#", "$", "q"]
const M_OLIVE := ["_", "~", "|", "T"]
const M_TIMBER_TOP := ["i", "j", "S", "k"]
const M_TIMBER_LOW := ["R", "i", "j", "j"]
const M_ADOBE_TOP := [")", "[", "]", "{"]
const M_ADOBE_LOW := ["(", ")", "[", "["]
const M_RUST := ["(", ")", "[", "]"]
const M_BLUE := ["L", "a", "b", "M"]
const M_YELLOW := ["U", "V", "r", "0"]

# Enemy fighter, left half incl. centre column (odd mirror), nose DOWN:
# it dives toward the player. H wing, h wing panel line, R red markings,
# F fuselage, K spine, G canopy, E exhaust nozzle at the tail (top).
# 0.24.0: lit by PixelArt.form() (see fighter()).
const FIGHTER_HALF := [
	"........EEE",
	"........FFK",
	"R......HFFK",
	"RHHHHHHhFFK",
	".HHHRRHHFFK",
	"..HHRRHhFFF",
	"...HHHHHFFF",
	"....HHHhFFF",
	".....HHHFFG",
	"......HHFGG",
	".......HFGG",
	"........FFG",
	".........FF",
	".........FF",
	"..........F",
]

# Shore gun: a round concrete bunker with a turret whose barrel points
# down the river at the player. C ring, w firing slit, T turret, R hatch,
# raw n barrel.
const BUNKER := [
	"....CCCCCCC....",
	"..CCCCCCCCCCC..",
	".CCCwwwwwwwCCC.",
	".CCwwTTTTTwwCC.",
	"CCwwTTTTTTTwwCC",
	"CCwTTTRRRTTTwCC",
	"CCwTTRRRRRTTwCC",
	"CCwTTRRRRRTTwCC",
	"CCwTTTRnRTTTwCC",
	"CCwwTTTnTTTwwCC",
	".CCwwTTnTTwwCC.",
	".CCCwwwnwwwCCC.",
	"..CCCCCnCCCCC..",
	"....CCCnCCC....",
	".......n.......",
]

# What is left of a bunker: broken ring, scorch and rubble.
const BUNKER_RUBBLE := [
	"....:;.;:......",
	"..:;.....;=:...",
	".;=..&&I...:;..",
	".:..&I%I&...;..",
	";..&II&&I&...:.",
	":..I&%I&&I&..;.",
	"...&I&&I%&I..=.",
	";=.I&&I&I&...:.",
	".:..&I&%I&..;..",
	"..;..&&I&...:..",
	".;:.....&..;=..",
	"..:;=..:;.;:...",
	"....:;..:......",
]

# Cargo barge, top half, bow to the right (mirrored vertically). H hull,
# D deck, C wheelhouse (stern, left) with raw Í windows, B/Y/X cargo
# containers with their ribs in lowercase.
const BARGE_TOP := [
	"...HHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH.....",
	"..HDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDDHH...",
	".HDDCCCCCDDBBBBBBBBDYYYYYYYYDXXXXXXXDDDHH.",
	"HDDDCÍÍÍCDDBbBbBbBBDYyYyYyYYDXxXxXxXDDDDDH",
	"HDDDCCCCCDDBbBbBbBBDYyYyYyYYDXxXxXxXDDDDDH",
	"HDDDCÍÍÍCDDBBBBBBBBDYYYYYYYYDXXXXXXXDDDDDH",
]

# Redstone: flat-roofed adobe hut with a door and a shaded parapet.
const ADOBE := [
	"SSSSSSSSSSSSSS",
	"SZZZZZZZZZZZZS",
	"SZZZZZZZZZZZZS",
	"SZZZZZZZZZZZZS",
	"SZZZZZZZZZZZZS",
	"SSSSSSSSSSSSSS",
	"wwwwwwwwwwwwww",
	"wwaawwiiwwwaaw",
	"wwaawwiiwwwaaw",
]

# Marsh: hut on stilts over the bog.
const STILT_HUT := [
	"..SSSSSSSSSSSS..",
	".SSSSSSSSSSSSSS.",
	"SSSSSSSSSSSSSSSS",
	"6666666666666666",
	"ZZZZZZZZZZZZZZZZ",
	"ZZZZZZZZZZZZZZZZ",
	".wwwwwwwwwwwwww.",
	".wwaawwiiwwaaww.",
	".R....R..R....R.",
	".R....R..R....R.",
]

# Frost: log cabin with snow on the roof.
const CABIN := [
	"..SSSSSSSSSSSSSS..",
	".SSSSSSSSSSSSSSSS.",
	"SSSSSSSSSSSSSSSSSS",
	"SSSSSSSSSSSSSSSSSS",
	"666666666666666666",
	"ZZZZZZZZZZZZZZZZZZ",
	"ZZZZZZZZZZZZZZZZZZ",
	".wwwwwwwwwwwwwwww.",
	".wiwiaawiiwaawiwi.",
	".wiwiaawiiwaawiwi.",
]

# Harbor: warehouse with a corrugated roof and a loading door.
const WAREHOUSE := [
	"SSSSSSSSSSSSSSSSSSSSSSSS",
	"ZZZZZZZZZZZZZZZZZZZZZZZZ",
	"SSSSSSSSSSSSSSSSSSSSSSSS",
	"ZZZZZZZZZZZZZZZZZZZZZZZZ",
	"SSSSSSSSSSSSSSSSSSSSSSSS",
	"ZZZZZZZZZZZZZZZZZZZZZZZZ",
	"rmrmrmrmrmrmrmrmrmrmrmrm",
	"wwwwwwwwRRRRRRRRwwwwwwww",
	"wwwwwwwwRmRmRmRmwwwwwwww",
	"wwaawwwwRRRRRRRRwwwwaaww",
]

# Harbor: shipping container from above (ribbed roof).
const CONTAINER := [
	"CCCCCCCCCCCCCCCC",
	"CcCcCcCcCcCcCcCC",
	"CcCcCcCcCcCcCcCC",
	"CcCcCcCcCcCcCcCC",
	"CcCcCcCcCcCcCcCC",
	"CCCCCCCCCCCCCCCC",
]

# Harbor: dockside gantry crane from above, yellow beams, cab and rails.
const CRANE := [
	"YYYYYYYYYYYYYYYYYYYYYYYYYYYY",
	"Y..........................Y",
	"Y..........................Y",
	"YYYYYYYYYYYYYYYYYYYYYYYYYYYY",
	"Y.........CCCCC............Y",
	"Y.........CaaaC............Y",
	"Y.........CCCCC............Y",
	"YYYYYYYYYYYYYYYYYYYYYYYYYYYY",
	"Y..........................Y",
	"Y..........................Y",
	"YYYYYYYYYYYYYYYYYYYYYYYYYYYY",
]

# Marsh: a dead tree, bare branches seen from above.
const SNAG := [
	"..n.....n..",
	"...n...n...",
	"n...n.n...n",
	".n..nnn..n.",
	"..nnnonnn..",
	"....non....",
	"..nnnonnn..",
	".n..nnn..n.",
	"n...n.n....",
	"...n...n...",
]

# Marsh: a clump of rushes.
const RUSHES := [
	".|..|..|.",
	"|~.|~.|~.",
	"~_|~_|~_|",
	"_~~_~~_~~",
	".__.__.__",
]

# Redstone: dry thorn bush.
const THORN := [
	"..i...i..",
	"i..j.j..i",
	".j.iji.j.",
	"..jiSij..",
	".j.iji.j.",
	"i..j.j..i",
	"..i...i..",
]

# Marsh: a dark peat pool with a reedy rim.
const BOG_POOL := [
	"...~|~~|~...",
	".~|<<<<<<|~.",
	"~<<<<<<<<<<~",
	"|<<<<>><<<<|",
	"~<<<<<<<<<<~",
	".~|<<<<<<|~.",
	"...~~|~~~...",
]

# Harbor: round oil tank seen from above, with a walkway ring.
const TANK_SIZE := 18


## `gv` is the Green Valley set (some sprites are recoloured from it).
static func build(gv: Dictionary) -> Dictionary:
	var out := {}
	var PA = PixelArt
	_enemies(out)
	_redstone(out)
	_marsh(out)
	_frost(out)
	_harbor(out)
	_m7(out)
	_m13(out)
	# Water-side details recoloured for the murky marsh water.
	var marsh_water := {"N": "^", "c": "^", "a": "<"}
	out["ripple_bm_a"] = PA.recolor(gv["ripple_a"], marsh_water)
	out["ripple_bm_b"] = PA.recolor(gv["ripple_b"], marsh_water)
	out["deep_edge_bm_l"] = PA.recolor(gv["deep_edge_l"], marsh_water)
	out["deep_edge_bm_r"] = PA.recolor(gv["deep_edge_r"], marsh_water)
	var cold_water := {"a": "-"}
	out["deep_edge_ff_l"] = PA.recolor(gv["deep_edge_l"], cold_water)
	out["deep_edge_ff_r"] = PA.recolor(gv["deep_edge_r"], cold_water)
	var harbor_water := {"a": "L"}
	out["deep_edge_ih_l"] = PA.recolor(gv["deep_edge_l"], harbor_water)
	out["deep_edge_ih_r"] = PA.recolor(gv["deep_edge_r"], harbor_water)
	return out


static func _shores(out: Dictionary, kinds: Array, shallows: Array = ["N", "c"]) -> void:
	for kind in kinds:
		var strip: Image = PixelArt.shore_strip(kind, String(kind).length() * 13 + 5, shallows)
		out["shore_l_" + kind] = strip
		out["shore_r_" + kind] = PixelArt.flip_x(strip)


# ---------------------------------------------------------------- enemies

static func _enemies(out: Dictionary) -> void:
	var PA = PixelArt
	# Fighter: hull grey-blue with red markings; tell frame lights the
	# afterburner and the wingtips amber.
	out["fighter"] = fighter(Palette.RAMPS["navy"], false)
	out["fighter_tell"] = fighter(Palette.RAMPS["navy"], true)
	out["fighter_shadow"] = PA.dither_shadow(out["fighter"])
	out["fighter_ff"] = fighter(["!", "#", "$", "q"], false)
	out["fighter_ff_tell"] = fighter(["!", "#", "$", "q"], true)
	# Warning chevron shown at the edge of the view before a jet arrives.
	out["jet_warn"] = PA.raw([
		"x.....x",
		"xx...xx",
		".xx.xx.",
		"..xxx..",
		"...x...",
	])

	# Shore gun bunker, its firing tell, the reed-camouflaged marsh version
	# and the rubble left behind.
	var bunker := {"C": M_CONCRETE, "w": ["/", "/", ":", ":"], "T": M_HULL, "R": M_RED}
	out["gun"] = bunker_form(bunker)
	var tell := bunker.duplicate()
	tell["R"] = M_TELL
	out["gun_tell"] = bunker_form(tell)
	var red_rock := {"C": M_RUST, "w": ["(", "(", ")", ")"], "T": M_HULL, "R": M_RED}
	out["gun_rg"] = bunker_form(red_rock)
	var red_rock_tell := red_rock.duplicate()
	red_rock_tell["R"] = M_TELL
	out["gun_rg_tell"] = bunker_form(red_rock_tell)
	var hidden := {"C": M_OLIVE, "w": ["_", "_", "~", "~"], "T": ["_", "~", "~", "|"], "R": ["R", "i", "_", "~"]}
	out["gun_bm"] = _reed_cover(bunker_form(hidden))
	var hidden_tell := hidden.duplicate()
	hidden_tell["R"] = M_TELL
	hidden_tell["T"] = M_HULL
	out["gun_bm_tell"] = _reed_cover(bunker_form(hidden_tell))
	var snowy := {"C": M_SNOW, "w": ["!", "!", "#", "#"], "T": M_HULL, "R": M_RED}
	out["gun_ff"] = bunker_form(snowy)
	var snowy_tell := snowy.duplicate()
	snowy_tell["R"] = M_TELL
	out["gun_ff_tell"] = bunker_form(snowy_tell)
	out["gun_rubble"] = PA.raw(BUNKER_RUBBLE)

	# Cargo barge: dark hull, hostile red deck, cargo, white wheelhouse.
	var navy: Array = Palette.RAMPS["navy"]
	out["barge"] = PA.form(PA.mirror_v(BARGE_TOP), {
		"H": PA.mat(navy, "cyl_h", "boat", 0),
		"D": PA.mat(Palette.RAMPS["red7"], "cyl_h", "boat", 0, 1),
		"C": PA.mat(navy, "dome", "house", 3, 3),
		"B": PA.mat(["Ì", "L", "a", "b", "M", "c"], "plate", "cargo_b", 2),
		"b": PA.mat(["Ì", "L", "a", "b", "M", "c"], "plate", "cargo_b", 2, -2),
		"Y": PA.mat(Palette.RAMPS["trim"], "plate", "cargo_y", 2),
		"y": PA.mat(Palette.RAMPS["trim"], "plate", "cargo_y", 2, -2),
		"X": PA.mat(PA.EXTRA_LONG["canyon6"], "plate", "cargo_x", 2),
		"x": PA.mat(PA.EXTRA_LONG["canyon6"], "plate", "cargo_x", 2, -2),
	})
	out["barge_hit"] = PA.flash(out["barge"])

	# Patrol boat and helicopter variants for the new biomes. The deck stays
	# hostile red everywhere so boats always read as enemies.
	out["boat_ff"] = GreenValleyArt.boat(["Þ", "!", "#", "$", "q"])
	out["boat_bm"] = GreenValleyArt.boat(Palette.RAMPS["drab"])
	out["boat_ih"] = GreenValleyArt.boat(Palette.RAMPS["navy"])
	out["heli_ff"] = GreenValleyArt.heli(["2", "v", "Þ", "!", "#", "$", "q"])
	out["heli_ff_tell"] = GreenValleyArt.heli(Palette.RAMPS["tell"])

	# Ice floes in three sizes.
	out["floe_0"] = PA.floe(14, 10, 3)
	out["floe_1"] = PA.floe(22, 14, 8)
	out["floe_2"] = PA.floe(30, 18, 13)


## 0.24.0: an enemy jet with the given wing ramp; `tell` lights the
## nozzle and the red markings amber before it fires.
static func fighter(wing: Array, tell: bool) -> Image:
	var PA = PixelArt
	var w: Array = PA.extend_ramp(wing)
	var navy: Array = Palette.RAMPS["navy"]
	var red: Array = Palette.RAMPS["tell"] if tell else Palette.RAMPS["red7"]
	return PA.form(PA.mirror_h(FIGHTER_HALF, true), {
		"H": PA.mat(w, "plate", "wing", 1),
		"h": PA.mat(w, "plate", "wing", 1, -2),
		"R": PA.mat(red, "plate", "wing", 1),
		"F": PA.mat(navy, "cyl_v", "fus", 2, 1),
		"K": PA.mat(navy, "cyl_v", "fus", 2, 2),
		"G": PA.mat(Palette.RAMPS["glass"], "cyl_v", "fus", 2),
		"E": PA.mat(Palette.RAMPS["tell"] if tell else navy, "dome", "nozzle", 1, 0 if tell else -2),
	})


## 0.24.0: a shore-gun bunker from an old 4-step legend ({C ring, w slit,
## T turret, R hatch}): the ring is lit as a low concrete dome, the turret
## as a dome standing in it.
static func bunker_form(legend: Dictionary) -> Image:
	return PixelArt.form(BUNKER, PixelArt.lift(legend, {
		"C": ["dome", "bunker", 0, 0],
		"w": ["dome", "bunker", 0, -2],
		"T": ["dome", "turret", 1, 0],
		"R": ["dome", "turret", 1, 0],
	}))


## Reeds drawn over a sprite (only where it is opaque) to camouflage it.
static func _reed_cover(img: Image) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	for i in 26:
		var x := rng.randi_range(0, img.get_width() - 1)
		var y := rng.randi_range(0, img.get_height() - 3)
		for k in 3:
			if PixelArt.opaque(img, x, y + k) and not (x >= 5 and x <= 9 and y + k >= 4 and y + k <= 12):
				PixelArt.px(img, x, y + k, "|" if k == 0 else "~")
	return img


# ---------------------------------------------------------------- Redstone Gorge

static func _redstone(out: Dictionary) -> void:
	var PA = PixelArt
	var canyon: Array = Palette.RAMPS["canyon"]
	for i in 3:
		out["t_rg_sand_%d" % i] = PA.scatter(PA.speckle_tile(900 + i * 13, "]", [["[", 0.0, 0.16], ["{", 0.94, 1.0]]), 950 + i, 3, ")", "{", "(")
		out["t_rg_cliff_%d" % i] = PA.canopy_tile(1000 + i * 37, canyon)
		out["t_rg_strata_%d" % i] = PA.strata_tile(1100 + i * 7, canyon)
	out["t_rg_crack"] = PA.cracked_tile(1201, "[", "]", ")")
	out["t_rg_crack_b"] = PA.cracked_tile(1213, "]", "[", ")")
	out["t_rg_gravel"] = PA.scatter(PA.speckle_tile(1221, "[", [[")", 0.0, 0.2], ["]", 0.6, 0.8]]), 1222, 7, "]", "{", "(")
	out["t_rg_scrub"] = PA.scatter(PA.speckle_tile(1231, "]", [["}", 0.0, 0.12], ["[", 0.12, 0.25]]), 1232, 4, "}", "Z", "_")

	var sage := ["_", "}", "}", "Z", "Z"]
	out["rg_scrub"] = PA.tree(8, 61, sage, 2, "(")
	out["rg_scrub_b"] = PA.tree(6, 67, sage, 1, "(")
	out["rg_juniper"] = PA.tree(11, 71, ["W", "_", "}", "}", "Z"], 3, "(")
	out["rg_boulder"] = PA.rock(9, 7, 21, "(", canyon, "(")
	out["rg_boulder_b"] = PA.rock(6, 5, 27, "(", canyon, "(")
	out["rg_pillar"] = PA.rock(10, 12, 31, "(", canyon, "(")
	out["rg_thorn"] = PA.raw(THORN)
	out["rg_adobe"] = PA.with_shadow(PA.shade(ADOBE, {"S": M_ADOBE_TOP, "Z": M_ADOBE_LOW, "w": M_ADOBE_LOW}), 3, 2, "(")
	_shores(out, ["redsand", "redrock"])


# ---------------------------------------------------------------- Blackwater Marsh

static func _marsh(out: Dictionary) -> void:
	var PA = PixelArt
	for i in 3:
		out["t_bm_grass_%d" % i] = PA.speckle_tile(1300 + i * 17, "~", [["_", 0.0, 0.22], ["|", 0.95, 1.0], ["R", 0.22, 0.25]])
		out["t_bm_willow_%d" % i] = PA.canopy_tile(1400 + i * 31, ["O", "_", "~", "f", "|"])
		out["t_bm_swamp_%d" % i] = PA.canopy_tile(1500 + i * 23, ["O", "K", "_", "e", "~"])
	out["t_bm_reeds"] = PA.reed_tile(1601)
	out["t_bm_reeds_b"] = PA.reed_tile(1609)
	out["t_bm_mud"] = PA.scatter(PA.speckle_tile(1611, "i", [["R", 0.0, 0.25], ["_", 0.85, 1.0]]), 1612, 3, "j", "S", "R")
	out["t_bm_peat"] = PA.speckle_tile(1621, "R", [["i", 0.0, 0.2], ["_", 0.7, 0.85], ["<", 0.97, 1.0]])

	out["bm_willow"] = PA.tree(16, 81, ["O", "_", "~", "f", "|"], 5, "O")
	out["bm_willow_b"] = PA.tree(12, 87, ["O", "_", "~", "|"], 3, "O")
	out["bm_bush"] = PA.tree(8, 91, ["K", "_", "~", "|"], 2, "O")
	out["bm_snag"] = PA.raw(SNAG)
	out["bm_rushes"] = PA.raw(RUSHES)
	out["bm_pool"] = PA.raw(BOG_POOL)
	out["bm_hut"] = PA.with_shadow(PA.shade(STILT_HUT, {"S": GreenValleyArt.M_THATCH_TOP, "Z": GreenValleyArt.M_THATCH_LOW, "w": M_TIMBER_LOW}), 3, 2, "O")
	out["bm_stump"] = PA.rock(6, 6, 41, "O", ["R", "i", "j", "S"], "R")
	_shores(out, ["peat", "rushes"], ["^", "^"])


# ---------------------------------------------------------------- Frostfall River

static func _frost(out: Dictionary) -> void:
	var PA = PixelArt
	for i in 3:
		out["t_ff_snow_%d" % i] = PA.speckle_tile(1700 + i * 19, "$", [["#", 0.0, 0.14], ["q", 0.95, 1.0]])
		out["t_ff_pines_%d" % i] = PA.canopy_tile(1800 + i * 29, ["O", "W", "X", "#", "$"])
		out["t_ff_snowpine_%d" % i] = PA.canopy_tile(1900 + i * 41, ["W", "!", "#", "$", "q"])
	out["t_ff_drift"] = PA.strata_tile(2001, ["!", "#", "$", "$", "q"])
	out["t_ff_stone"] = PA.scatter(PA.speckle_tile(2011, "#", [["A", 0.0, 0.2], ["6", 0.2, 0.35], ["$", 0.8, 1.0]]), 2012, 4, "A", "$", "B")
	out["t_ff_tracks"] = _tracks(PA.speckle_tile(2021, "$", [["#", 0.0, 0.1], ["q", 0.96, 1.0]]))

	var snowy_pine := ["W", "X", "#", "$", "q"]
	out["ff_pine"] = PA.pine(12, 5, snowy_pine, "!")
	out["ff_pine_b"] = PA.pine(10, 9, snowy_pine, "!")
	out["ff_pine_big"] = PA.pine(15, 15, ["O", "W", "X", "#", "$"], "!")
	out["ff_rock"] = PA.paint(PA.rock(8, 6, 51, "!", ["7", "B", "A", "$"], "7"), _snow_cap(8))
	out["ff_rock_b"] = PA.rock(6, 5, 57, "!", ["B", "A", "#", "$"], "7")
	out["ff_bush"] = PA.tree(8, 97, ["!", "#", "$", "q"], 2, "!")
	out["ff_cabin"] = PA.with_shadow(PA.shade(CABIN, {"S": M_SNOW, "Z": ["!", "#", "#", "$"], "w": M_TIMBER_TOP}), 3, 2, "!")
	_shores(out, ["snow", "ice", "palestone"], ["b", "M"])


static func _snow_cap(w: int) -> Dictionary:
	var cap := {}
	for x in range(1, w + 2):
		cap[Vector2i(x, 1)] = "$"
		if x % 2 == 0:
			cap[Vector2i(x, 2)] = "q"
	return cap


## Footprints across snow.
static func _tracks(img: Image) -> Image:
	for k in 4:
		var y := 2 + k * 4
		var x := 4 + (k % 2) * 6
		PixelArt.px(img, x, y, "!")
		PixelArt.px(img, x + 1, y, "#")
	return img


# ---------------------------------------------------------------- Iron Harbor

static func _harbor(out: Dictionary) -> void:
	var PA = PixelArt
	for i in 3:
		out["t_ih_slab_%d" % i] = PA.slab_tile(2100 + i * 11, ";", ":", ":")
	out["t_ih_asphalt"] = PA.speckle_tile(2131, "/", [[":", 0.0, 0.08], ["m", 0.9, 1.0]])
	out["t_ih_asphalt_b"] = PA.speckle_tile(2137, "/", [[":", 0.0, 0.06], ["n", 0.94, 1.0]])
	out["t_ih_oil"] = PA.slab_tile(2141, ";", ":", "/")
	out["t_ih_roof_0"] = PA.roof_tile(2201, [":", ";", "=", ";"])
	out["t_ih_roof_1"] = PA.roof_tile(2211, ["(", ")", "[", ")"])
	out["t_ih_roof_2"] = PA.roof_tile(2221, ["3", "4", "5", "4"])
	out["t_ih_cont_0"] = PA.container_tile(2301)
	out["t_ih_cont_1"] = PA.container_tile(2311)
	out["t_ih_cont_2"] = PA.container_tile(2321)

	out["ih_container_r"] = PA.with_shadow(PA.shade(CONTAINER, {"C": M_RED, "c": ["2", "2", "v", "v"]}), 2, 2, "/")
	out["ih_container_b"] = PA.with_shadow(PA.shade(CONTAINER, {"C": M_BLUE, "c": ["L", "L", "a", "a"]}), 2, 2, "/")
	out["ih_container_y"] = PA.with_shadow(PA.shade(CONTAINER, {"C": M_YELLOW, "c": ["i", "i", "U", "U"]}), 2, 2, "/")
	out["ih_container_g"] = PA.with_shadow(PA.shade(CONTAINER, {"C": ["W", "X", "Y", "g"], "c": ["O", "O", "W", "W"]}), 2, 2, "/")
	out["ih_crane"] = PA.with_shadow(PA.shade(CRANE, {"Y": ["U", "r", "r", "0"], "C": M_CABIN}, "m"), 3, 4, "/")
	out["ih_tank"] = _tank()
	out["ih_warehouse"] = PA.with_shadow(PA.shade(WAREHOUSE, {"S": [":", ";", "=", "q"], "Z": ["/", ":", ";", ";"], "w": M_CONCRETE}), 3, 2, "/")
	out["ih_crates"] = PA.with_shadow(PA.shade(["SSS.SSS", "SSS.SSS", "SSS.SSS", ".......", "SSSSSS.", "SSSSSS.", "SSSSSS."], {"S": M_TIMBER_TOP}), 1, 1, "/")
	out["ih_bollards"] = PA.raw(["mn..mn..mn", "nm..nm..nm"])
	_shores(out, ["quay", "riprap", "steel"], ["b", "M"])


## Oil tank: a shaded disc with a walkway ring and a hatch.
static func _tank() -> Image:
	var n := TANK_SIZE
	var img := PixelArt.blank(n, n)
	var r := n / 2.0
	var c := r - 0.5
	var ramp := [":", ";", "=", "q"]
	for y in n:
		for x in n:
			var dx := float(x) - c
			var dy := float(y) - c
			var d := sqrt(dx * dx + dy * dy)
			if d > r - 0.3:
				continue
			var lvl: float = 0.55 - (dx + dy) / (n * 1.3)
			var key: String = PixelArt.dither_pick(ramp, lvl, x, y)
			if absf(d - r * 0.62) < 0.6:
				key = ":"
			px_safe(img, x, y, key)
	PixelArt.px(img, int(c) + 2, int(c) - 3, "m")
	PixelArt.px(img, int(c) + 3, int(c) - 3, "n")
	PixelArt.add_outline(img, "m")
	return PixelArt.with_shadow(img, 3, 3, "/")


static func px_safe(img: Image, x: int, y: int, key: String) -> void:
	PixelArt.px(img, x, y, key)


# ---------------------------------------------------------------- 0.9.0

# Armed gunboat, top half, bow to the right (mirrored vertically). Dark
# hull, grey navy deck with hostile red trim (so it reads as an enemy but
# not as a patrol boat), a wheelhouse aft (C, raw a windows) and a turret
# ring forward (O) where the separate turret sprite sits.
const GUNBOAT_TOP := [
	"...HHHHHHHHHHHHHHHHHHHHHH.....",
	"..HRRRRRRRRRRRRRRRRRRRRRRHH...",
	".HDDCCCCCDDdDDDDDdOOOOODDDDHH.",
	"HDDDCÍÍÍCDDKKDKKdOOOOOOODDdDDH",
	"HDDDCCCCCDDKKDKKdOOOOOOODDdDDH",
]

# 0.10.0 final-bridge gunboat, top half, bow to the right (mirrored
# vertically): a long warship in the same navy grey and red as the gunboats,
# with a turret ring fore and aft (O) and the bridge house between (C, raw
# a windows, K vents). It patrols across the river in front of the final
# bridge, side on, so it is a big target.
const BOSS_TOP := [
	".....HHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH........",
	"...HHRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRRHH......",
	"..HDDOOOOOOODDdCCCCCCCCCCCdDDOOOOOOODDDdDHH...",
	".HDDOOOOOOOOODdCÍÍÍCÍÍÍCÍCdDOOOOOOOOODDdDDDHH.",
	"HDDDOOOOOOOOODdCCCCCCCCCCCdDOOOOOOOOODDdDDDDHH",
	"HDDDOOOOOOOOODdKKDKKDKKDKKdDOOOOOOOOODDdDDDDHH",
	"HdDDOOOOOOOOODdKKDKKDKKDKKdDOOOOOOOOODDdDDDDHH",
]

# Gunboat turret, barrel pointing down (turned to aim at the plane).
# T turret, R hatch (lights amber before it fires), raw n barrel.
const GUNBOAT_TURRET := [
	"..TTT..",
	".TTTTT.",
	"TTRRRTT",
	"TTRRRTT",
	".TTnTT.",
	"...n...",
	"...n...",
	"...n...",
]

# Bridge anti-aircraft gun: a sandbagged ring on top of a bridge tower
# with twin barrels pointing down the river (turned to aim). S sandbags,
# K gun body, R breech (lights amber before it fires), raw n barrels.
const AA_GUN := [
	"..SSsSSS..",
	".SSSSSsSS.",
	"SSKKKKKKSS",
	"sSKRRRRKSs",
	"SSKRRRRKSS",
	"SSKKKKKKSs",
	".SSnSSnSS.",
	"..SnsSnS..",
	"...n..n...",
	"...n..n...",
]

# What is left of an AA gun: scorched sandbags.
const AA_WRECK := [
	"..A.6A....",
	".A..&I.6A.",
	"6.&II&I..A",
	"A.I&%&I&..",
	"..&I&&%I.6",
	"6.I&I&&I.A",
	".A..&I&..6",
	"..6A..A6..",
]

# Power-up pod: a bevelled capsule floating on the water, its colour and
# icon say what it does. P shell material; icons are raw keys.
const POD := [
	"...PPPPPPP...",
	"..PPPPPPPPP..",
	".PPPPPPPPPPP.",
	"PPPPPPPPPPPPP",
	"PPPPPPPPPPPPP",
	"PPPPPPPPPPPPP",
	"PPPPPPPPPPPPP",
	"PPPPPPPPPPPPP",
	"PPPPPPPPPPPPP",
	"PPPPPPPPPPPPP",
	".PPPPPPPPPPP.",
	"..PPPPPPPPP..",
	"...PPPPPPP...",
]

const POD_ICONS := {
	# Spread shot: three shots fanning out.
	"spread": [
		"q..q..q",
		"q..q..q",
		".q.q.q.",
		".q.q.q.",
		"..qqq..",
		"...q...",
		"...q...",
	],
	# Shield.
	"shield": [
		"qqqqqqq",
		"qqqqqqq",
		"qqqqqqq",
		"qqqqqqq",
		".qqqqq.",
		"..qqq..",
		"...q...",
	],
	# Smart bomb: a WWII aerial bomb, nose down (0.14.4).
	"bomb": [
		".qqqqq.",
		".q.q.q.",
		"..qqq..",
		"..qqq..",
		"..rrr..",
		"..qqq..",
		"...q...",
	],
}

## Pod shell colours: spread orange, shield cyan, smart bomb white.
const POD_RAMPS := {
	"spread": ["H", "s", "G", "F"],
	"shield": ["a", "M", "t", "q"],
	"bomb": ["n", "o", "p", "q"],
}

## Dark well behind each icon (the shell colour shows round it).
const POD_WELL := {"spread": "&", "shield": "L", "bomb": "m"}


static func _m7(out: Dictionary) -> void:
	var PA = PixelArt
	for r in GUNBOAT_TOP:
		assert(String(r).length() == String(GUNBOAT_TOP[0]).length())
	var navy: Array = Palette.RAMPS["navy"]
	var gb := {
		"H": PA.mat(navy, "cyl_h", "boat", 0, -2),
		"R": PA.mat(Palette.RAMPS["red7"], "cyl_h", "boat", 0),
		"D": PA.mat(navy, "cyl_h", "boat", 0, 1),
		"d": PA.mat(navy, "cyl_h", "boat", 0, -1),
		"C": PA.mat(navy, "dome", "house", 3, 3),
		"O": PA.mat(navy, "plate", "ring", 1, -2),
		"K": PA.mat(navy, "flat", "vent", 1, -3),
	}
	out["gunboat"] = PA.form(PA.mirror_v(GUNBOAT_TOP), gb)
	out["gunboat_hit"] = PA.flash(out["gunboat"])
	for r in BOSS_TOP:
		assert(String(r).length() == String(BOSS_TOP[0]).length())
	out["boss_gunboat"] = PA.form(PA.mirror_v(BOSS_TOP), gb)
	out["boss_gunboat_hit"] = PA.flash(out["boss_gunboat"])
	var tur := {"T": PA.mat(navy, "dome", "turret", 1, 1), "R": PA.mat(Palette.RAMPS["red7"], "dome", "turret", 1)}
	out["gunboat_turret"] = PA.form(GUNBOAT_TURRET, tur)
	tur["R"] = PA.mat(Palette.RAMPS["tell"], "dome", "turret", 1)
	out["gunboat_turret_tell"] = PA.form(GUNBOAT_TURRET, tur)
	var aa := {"S": PA.mat(PA.EXTRA_LONG["stone6"], "dome", "bags", 0), "s": PA.mat(PA.EXTRA_LONG["stone6"], "dome", "bags", 0, -2),
		"K": PA.mat(navy, "dome", "gun", 1, 1), "R": PA.mat(Palette.RAMPS["red7"], "dome", "gun", 1)}
	out["aa_gun"] = PA.form(AA_GUN, aa)
	aa["R"] = PA.mat(Palette.RAMPS["tell"], "dome", "gun", 1)
	out["aa_gun_tell"] = PA.form(AA_GUN, aa)
	out["aa_wreck"] = PA.raw(AA_WRECK)
	# AA flak: a cyan and white burst, a colour no other enemy fire uses.
	out["flak"] = PA.raw([
		"..mmm..",
		".mtqtm.",
		"mtqqqtm",
		"mqqqqqm",
		"mtqqqtm",
		".mtqtm.",
		"..mmm..",
	])
	for kind in POD_ICONS:
		var base: Image = PA.shade(POD, {"P": POD_RAMPS[kind]})
		var icon: Array = POD_ICONS[kind]
		for frame in 2:
			var img: Image = base.duplicate()
			for y in 9:
				for x in 9:
					PA.px(img, x + 3, y + 3, POD_WELL[kind])
			for y in icon.size():
				var row: String = icon[y]
				for x in row.length():
					if row[x] != ".":
						# The icon glints yellow on the second frame.
						PA.px(img, x + 4, y + 4, "r" if frame == 1 and row[x] == "q" else row[x])
			out["pow_%s%s" % [kind, "_b" if frame == 1 else ""]] = img
	out["pow_shadow"] = PA.dither_shadow(base_pod_silhouette())
	out["hud_bomb"] = hud_bomb(0)
	out["hud_bomb_b"] = hud_bomb(1)
	# 0.24.0: the empty bomb slot in the HUD, a dim silhouette in the HUD
	# frame colours (it used to be the bomb drawn see-through, which made
	# colours outside the palette).
	var empty: Image = hud_bomb(0)
	for y in empty.get_height():
		for x in empty.get_width():
			var c := empty.get_pixel(x, y)
			if c.a > 0.5:
				PA.px(empty, x, y, "D" if c.get_luminance() < 0.12 else "9")
	out["hud_bomb_empty"] = empty
	# Shield bubble round the plane: a dashed cyan ring in two frames
	# (the dashes walk round).
	for frame in 2:
		var size := 35
		var ring: Image = PA.blank(size, size)
		var c := (size - 1) / 2.0
		for y in size:
			for x in size:
				var d := Vector2(x - c, y - c)
				var r := d.length()
				if absf(r - 16.0) <= 0.7:
					var seg := int(floor((d.angle() + PI) / (TAU / 16.0)) + frame) % 2
					PA.px(ring, x, y, "q" if seg == 0 else "t")
		out["shield_ring_%d" % frame] = ring


## 0.14.4 HUD: a WWII general-purpose aerial bomb, nose down as if just
## dropped: olive-drab body lit from the left, yellow bands at the nose and
## tail, a pointed fuze and a box tail fin. On the second frame a glint runs
## down the body. 18 x 22.
const HUD_BOMB := [
	"....mmmmmmmmmm....",
	"....mo.mFFm.om....",
	"....mo.mFFm.om....",
	"....mo.mFFm.om....",
	"....mmmmFFmmmm....",
	".......mFFm.......",
	"......mFFFFm......",
	".....mBBBBBBm.....",
	"....mBBBBBBBBm....",
	"....mYYYYYYYYm....",
	"....mBBBBBBBBm....",
	"....mBBBBBBBBm....",
	"....mBBBBBBBBm....",
	"....mBBBBBBBBm....",
	"....mBBBBBBBBm....",
	"....mBBBBBBBBm....",
	"....mYYYYYYYYm....",
	"....mBBBBBBBBm....",
	"....mBBBBBBBBm....",
	".....mBBBBBBm.....",
	"......mNNNNm......",
	".......mmmm.......",
]


static func hud_bomb(frame: int) -> Image:
	var PA = PixelArt
	var img: Image = PA.blank(18, 22)
	for y in HUD_BOMB.size():
		var row: String = HUD_BOMB[y]
		assert(row.length() == 18)
		for x in 18:
			var k := row[x]
			var key := ""
			match k:
				"m", "n", "o", "p":
					key = k
				"F":   # tail cone, lit on the left
					key = "p" if x <= 8 else "o"
				"N":   # fuze
					key = "p" if x <= 8 else "o"
				"B":   # olive drab
					key = "|" if x <= 6 else ("~" if x <= 9 else "_")
					if frame == 1 and x == 6:
						key = "T"
				"Y":   # yellow band
					key = "0" if x <= 6 else ("r" if x <= 9 else "U")
					if frame == 1:
						key = "0" if x <= 9 else "r"
			if key != "":
				PA.px(img, x, y, key)
	return img


static func base_pod_silhouette() -> Image:
	return PixelArt.shade(POD, {"P": ["m", "m", "m", "m"]})


# 0.13.0 helicopter gunship: a heavy olive-drab attack helicopter, nose
# down toward the player, stub wings carrying rocket pods. Left half incl.
# the centre column (odd mirror): 23 x 22 before the outline. O body,
# B tail boom, E engine housing, W stub wing, P rocket
# pod, G canopy; raw u pod tips, raw n chin gun and tail rotor hub.
const GUNSHIP_HALF := [
	"......nBBBBB",
	"...........B",
	"...........B",
	"...........B",
	"...........B",
	"...........B",
	"..........BB",
	"..........BB",
	".........EEE",
	"........EEEE",
	"........OOOO",
	"..PP.WWWOOOO",
	"..PPWWWWOOOO",
	"..PP.WWWOOOO",
	"..PP....OOOO",
	"..uu....OOOO",
	".........OOO",
	".........OGG",
	".........GGG",
	"..........GG",
	"...........n",
	"...........n",
]


static func _m13(out: Dictionary) -> void:
	var PA = PixelArt
	var rows: Array = PA.mirror_h(GUNSHIP_HALF, true)
	var drab: Array = Palette.RAMPS["drab"]
	var navy: Array = Palette.RAMPS["navy"]
	var legend := {
		"O": PA.mat(drab, "dome", "body", 1),
		"B": PA.mat(drab, "cyl_v", "boom", 0),
		"E": PA.mat(navy, "dome", "engine", 2, 1),
		"W": PA.mat(navy, "plate", "wing", 0, -1),
		"P": PA.mat(navy, "cyl_v", "pod", 1, 1),
		"G": PA.mat(Palette.RAMPS["glass"], "dome", "body", 1),
	}
	out["gunship"] = PA.form(rows, legend)
	# Warning flash: the rocket pods and engines glow amber before a pass.
	var tell := legend.duplicate()
	tell["E"] = PA.mat(Palette.RAMPS["tell"], "dome", "engine", 2, 1)
	tell["P"] = PA.mat(Palette.RAMPS["tell"], "cyl_v", "pod", 1, 1)
	out["gunship_tell"] = PA.form(rows, tell)
	# A hit flashes it pale for a moment (it takes three).
	out["gunship_hit"] = PA.flash(out["gunship"])
	out["gunship_shadow"] = PA.dither_shadow(out["gunship"])
	for i in 4:
		out["gunship_rotor_%d" % i] = PA.rotor(10.0 + 45.0 * i, 33)
