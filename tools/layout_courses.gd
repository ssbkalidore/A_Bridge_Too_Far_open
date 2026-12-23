extends SceneTree
## Writes the four Milestone 5 courses and the rivers added since 0.18.0:
## data/courses/<id>.tres.
##
##   godot --headless --path . -s res://tools/layout_courses.gd
##   godot --headless --path . -s res://tools/layout_courses.gd -- --only=ember_basin
##
## --only=<id>[,<id>...] writes just those rivers and leaves every other
## file (and Green Valley) as it is.
##
## 0.26.1: the one-off steps that ran after this script (gunboats and pods
## in 0.9.0 and 0.16.0, the 0.25.0 enemy counts) and the Green Valley
## script (tools/layout_green_valley.py) have been removed.
## The stored river files hold all of their changes, so
## re-running this script now would write older layouts without them.
##
## Each course's river shape comes from its curated seed and authored sites
## (scripts/generation/course_generator.gd). This script then places the
## encounters and fuel pads with its own fixed random seed, using the real
## geometry so shore guns, barges, piers and floes only go where the river
## is wide enough, keeps them clear of bridges, islands and each other, and
## writes the resource. Re-running it gives the same files. Changing
## anything here changes a course: bump its "version" so old records stay
## separate. Green Valley had its own script (tools/layout_green_valley.py).
##
## Challenge budget (GDD 7.2 "spawn budget"): each course aims for the same
## danger total as Green Valley, weighting threats by how much they demand
## of the pilot (see DANGER, mirrored in tests/course_generation/
## test_new_rivers.gd), and a similar total of points on offer.

const CourseDefinition = preload("res://scripts/gameplay/course_definition.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")

const DANGER := {"boat": 1.0, "heli": 2.0, "fighter": 2.0, "gun": 2.0, "barge": 1.5, "floe": 0.25, "pier": 0.3, "vent": 0.3, "sandbar": 0.25, "rapids": 0.5}
const POINTS := {"boat": 100, "heli": 150, "fighter": 200, "gun": 125, "barge": 175}
## Enemy density relative to the 0.5.0 courses (0.5.1: half as many again;
## 0.5.4: 15% more again).
const DENSITY := 1.725
## Green Valley Run: 65 boats and 23 helicopters (was 44 and 15 at density 1).
const TARGET_DANGER := 127.0  # 0.5.4: Green Valley about 75 boats, 26 helicopters
## 0.5.2 river traffic: extra boats and barges on top of the budget above,
## the same danger on every river (Green Valley gets 30 boats). A third head
## upriver, a third downriver and a third cruise side to side.
const TRAFFIC_DANGER := 30.0
const TRAFFIC_MIX := {"boat": 0.68, "barge": 0.32}
## 0.5.3: then 24 more boats on every river (Green Valley's 95 boats + 25%),
## travelling in the same up / down / across thirds.
const BOAT_BOOST := 24.0
## 0.5.4: traffic +15% (54 -> 62 danger), boats and barges again.
const TRAFFIC_EXTRA := 8.0

## 0.5.8: the per-river counts, placed after everything above with
## their own random seed so the rest of each layout is unchanged. Green
## Valley's are applied to the file tools/layout_green_valley.py writes.
const GREEN_VALLEY_EXTRA := {"gun": 3, "fighter": 3, "barge": 2}
const GREEN_VALLEY_REMOVE_BOATS := 8
const GREEN_VALLEY_VERSION := 7  # 0.6.0: random layouts, records start fresh
## Redstone Gorge uses extra_seed 581: with the default (580) the test
## autopilot was shot down at a gun beside a travelling boat near 28,500 px.

const LENGTH := 36800.0
## 0.20.0: steepest bank slope (px across per px along) allowed in rapids.
const MAX_RAPIDS_SLOPE := 0.15
const FINAL_BRIDGE := 36000.0
const FINAL_APPROACH := 1000.0
const LAUNCH := 1200.0

const COURSES := [
	{
		"id": "redstone_gorge", "name": "REDSTONE GORGE", "biome": "redstone_gorge", "seed": 7301, "version": 7,
		"description": "OCHRE CANYONS, LONG STRAIGHTS, SHORE GUNS",
		"layout_seed": 41, "extra": {"boat": 15}, "extra_seed": 581, "spacing": [640.0, 860.0],
		"mix": {"boat": 0.32, "gun": 0.30, "fighter": 0.25, "heli": 0.13},
		"sections": [
			{"from": 0.0, "name": "SUNBAKED FLATS", "scenery": "badlands", "weights": {"long_straight": 3, "sharp_bend": 2, "straight": 1}},
			{"from": 9000.0, "name": "OCHRE GORGE", "scenery": "canyon", "weights": {"long_straight": 2, "sharp_bend": 3, "s_curve": 1}},
			{"from": 18000.0, "name": "MESA COUNTRY", "scenery": "badlands", "weights": {"long_straight": 3, "sharp_bend": 2, "meander": 1}},
			{"from": 27000.0, "name": "RED CANYON", "scenery": "canyon", "weights": {"long_straight": 2, "sharp_bend": 3}},
			{"from": 35000.0, "name": "FINAL APPROACH", "scenery": "badlands", "weights": {"straight": 1}},
		],
		"sites": [
			{"type": "bridge", "progress": 12500.0, "half_width": 96.0},
			{"type": "island", "progress": 20400.0, "length": 200.0, "half_width": 112.0, "island_hw": 14.0, "offset": -12.0},
			{"type": "bridge", "progress": 25500.0, "half_width": 96.0},
			{"type": "island", "progress": 31600.0, "length": 180.0, "half_width": 112.0, "island_hw": 14.0, "offset": 12.0},
		],
		"fuel": [6000.0, 11400.0, 18300.0, 24200.0, 30400.0],
	},
	{
		"id": "blackwater_marsh", "name": "BLACKWATER MARSH", "biome": "blackwater_marsh", "seed": 3907, "version": 8,
		"description": "DARK WETLANDS, ISLANDS AND SPLIT CHANNELS",
		"layout_seed": 42, "extra": {"fighter": 5}, "spacing": [560.0, 780.0],
		"mix": {"boat": 0.58, "heli": 0.27, "gun": 0.15},
		"sections": [
			{"from": 0.0, "name": "REED BEDS", "scenery": "marsh", "weights": {"wide": 2, "meander": 3, "s_curve": 1}},
			{"from": 9000.0, "name": "DROWNED WOODS", "scenery": "swamp", "weights": {"meander": 3, "s_curve": 2, "straight": 1}},
			{"from": 18000.0, "name": "THE SPLITS", "scenery": "marsh", "weights": {"wide": 2, "meander": 2, "straight": 1}},
			{"from": 26500.0, "name": "BOG HOLLOW", "scenery": "swamp", "weights": {"meander": 2, "s_curve": 2, "wide": 1}},
			{"from": 35000.0, "name": "FINAL APPROACH", "scenery": "marsh", "weights": {"straight": 1}},
		],
		"sites": [
			{"type": "island", "progress": 6400.0, "length": 1000.0, "half_width": 140.0, "island_hw": 46.0, "offset": -10.0},
			{"type": "bridge", "progress": 10500.0, "half_width": 96.0},
			{"type": "island", "progress": 11600.0, "length": 170.0, "half_width": 112.0, "island_hw": 14.0, "offset": 12.0},
			{"type": "island", "progress": 16200.0, "length": 1100.0, "half_width": 140.0, "island_hw": 50.0, "offset": 6.0},
			{"type": "bridge", "progress": 21000.0, "half_width": 96.0},
			{"type": "island", "progress": 24400.0, "length": 160.0, "half_width": 112.0, "island_hw": 14.0, "offset": -12.0},
			{"type": "island", "progress": 28200.0, "length": 900.0, "half_width": 138.0, "island_hw": 44.0, "offset": 0.0},
			{"type": "island", "progress": 32600.0, "length": 180.0, "half_width": 112.0, "island_hw": 14.0, "offset": 12.0},
		],
		# Pads in BOTH channels of each big split, so neither branch can
		# strand the pilot (GDD 7.1), plus pads on the open river.
		"fuel": [6900.0, 12300.0, 16800.0, 22800.0, 28700.0, 33600.0],
	},
	{
		"id": "frostfall_river", "name": "FROSTFALL RIVER", "biome": "frostfall_river", "seed": 6210, "version": 7,
		"description": "SNOW, PINES, ICE FLOES AND WINTER BRIDGES",
		"layout_seed": 43, "extra": {"gun": 5, "boat": 10}, "spacing": [640.0, 840.0],
		"mix": {"boat": 0.5, "heli": 0.4, "fighter": 0.1},
		"floes": 24,
		"sections": [
			{"from": 0.0, "name": "SNOWFIELDS", "scenery": "snowfield", "weights": {"straight": 2, "meander": 3, "s_curve": 1, "wide": 1}},
			{"from": 9000.0, "name": "PINE RIDGE", "scenery": "taiga", "weights": {"meander": 2, "s_curve": 2, "straight": 1}},
			{"from": 17500.0, "name": "FROZEN LAKE", "scenery": "snowfield", "weights": {"wide": 3, "straight": 1}},
			{"from": 26500.0, "name": "WHITE PINES", "scenery": "taiga", "weights": {"meander": 3, "s_curve": 2, "wide": 1}},
			{"from": 35000.0, "name": "FINAL APPROACH", "scenery": "snowfield", "weights": {"straight": 1}},
		],
		"sites": [
			{"type": "island", "progress": 8000.0, "length": 160.0, "half_width": 112.0, "island_hw": 14.0, "offset": 12.0},
			{"type": "bridge", "progress": 11500.0, "half_width": 96.0},
			{"type": "ruin", "progress": 15800.0, "half_width": 100.0, "gap": 0.45, "gap_w": 70.0},
			{"type": "reach", "progress": 19200.0, "length": 1800.0, "half_width": 130.0},
			{"type": "bridge", "progress": 25000.0, "half_width": 96.0},
			{"type": "ruin", "progress": 30600.0, "half_width": 100.0, "gap": -0.5, "gap_w": 70.0},
		],
		"fuel": [6000.0, 11000.0, 18400.0, 24300.0, 31300.0],
	},
	{
		"id": "iron_harbor", "name": "IRON HARBOR", "biome": "iron_harbor", "seed": 8844, "version": 7,
		"description": "DOCKS, CANALS, BARGES AND A STEEL SPAN",
		"layout_seed": 44, "extra": {"heli": 8, "boat": 10}, "spacing": [640.0, 860.0],
		"mix": {"boat": 0.38, "barge": 0.2, "gun": 0.2, "fighter": 0.22},
		"piers": 14,
		"sections": [
			{"from": 0.0, "name": "OUTER DOCKS", "scenery": "docks", "weights": {"straight": 2, "meander": 2, "s_curve": 1}},
			{"from": 9000.0, "name": "CANAL DISTRICT", "scenery": "works", "weights": {"straight": 2, "s_curve": 1}},
			{"from": 17000.0, "name": "SHIPYARDS", "scenery": "docks", "weights": {"meander": 2, "straight": 2}},
			{"from": 26500.0, "name": "STEELWORKS", "scenery": "works", "weights": {"straight": 2, "meander": 1, "s_curve": 2}},
			{"from": 35000.0, "name": "FINAL APPROACH", "scenery": "docks", "weights": {"straight": 1}},
		],
		"sites": [
			{"type": "reach", "progress": 10200.0, "length": 1200.0, "half_width": 54.0},
			{"type": "bridge", "progress": 14600.0, "half_width": 96.0},
			{"type": "reach", "progress": 21800.0, "length": 1000.0, "half_width": 52.0},
			{"type": "bridge", "progress": 27400.0, "half_width": 96.0},
		],
		"fuel": [6000.0, 11000.0, 18400.0, 24200.0, 31000.0],
	},
	# 0.18.0: black basalt, ash and lava, steam vents in the river that
	# blow on a timer, and a basalt arch for the final bridge.
	{
		"id": "ember_basin", "name": "EMBER BASIN", "biome": "ember_basin", "seed": 5521, "version": 1,
		"description": "ASH, LAVA FIELDS AND STEAM VENTS",
		# layout_seed 47: with 45 the test autopilot was shot down three times
		# by a gunboat near 19,300 px at medium throttle.
		"layout_seed": 47, "extra": {"boat": 10, "gun": 2}, "spacing": [640.0, 860.0],
		"mix": {"boat": 0.42, "heli": 0.28, "gun": 0.15, "fighter": 0.15},
		"vents": 22,
		"sections": [
			{"from": 0.0, "name": "ASH FLATS", "scenery": "ashland", "weights": {"straight": 2, "meander": 3, "wide": 1}},
			{"from": 9000.0, "name": "LAVA FIELDS", "scenery": "lavafield", "weights": {"meander": 2, "s_curve": 2, "wide": 2}},
			{"from": 18000.0, "name": "CINDER CONES", "scenery": "ashland", "weights": {"wide": 2, "meander": 2, "straight": 1}},
			{"from": 26500.0, "name": "OBSIDIAN RUN", "scenery": "lavafield", "weights": {"meander": 2, "s_curve": 2, "wide": 1}},
			{"from": 35000.0, "name": "FINAL APPROACH", "scenery": "ashland", "weights": {"straight": 1}},
		],
		"sites": [
			{"type": "bridge", "progress": 12200.0, "half_width": 96.0},
			{"type": "island", "progress": 16400.0, "length": 180.0, "half_width": 112.0, "island_hw": 14.0, "offset": -12.0},
			{"type": "reach", "progress": 20200.0, "length": 1400.0, "half_width": 128.0},
			{"type": "bridge", "progress": 26000.0, "half_width": 96.0},
			{"type": "island", "progress": 31000.0, "length": 170.0, "half_width": 112.0, "island_hw": 14.0, "offset": 12.0},
		],
		"fuel": [6000.0, 11200.0, 18500.0, 24300.0, 30400.0],
	},
	# 0.19.0: a wide jungle river mouth braided round islands, with low
	# sandbars in the open water, rope bridges and a timber trestle.
	{
		"id": "emerald_delta", "name": "EMERALD DELTA", "biome": "emerald_delta", "seed": 4417, "version": 1,
		"description": "JUNGLE, MUDDY CHANNELS AND SANDBARS",
		"layout_seed": 48, "extra": {"fighter": 4, "gun": 2}, "spacing": [600.0, 820.0],
		"mix": {"boat": 0.5, "heli": 0.3, "gun": 0.1, "fighter": 0.1},
		"sandbars": 22,
		"sections": [
			{"from": 0.0, "name": "MANGROVE MOUTH", "scenery": "jungle", "weights": {"wide": 3, "meander": 2, "straight": 1}},
			{"from": 9000.0, "name": "STILT VILLAGES", "scenery": "village", "weights": {"wide": 2, "meander": 2, "s_curve": 1}},
			{"from": 17500.0, "name": "THE BRAIDS", "scenery": "jungle", "weights": {"wide": 3, "meander": 1, "straight": 1}},
			{"from": 26500.0, "name": "PADDY COUNTRY", "scenery": "village", "weights": {"wide": 2, "meander": 2, "s_curve": 1}},
			{"from": 35000.0, "name": "FINAL APPROACH", "scenery": "jungle", "weights": {"straight": 1}},
		],
		"sites": [
			{"type": "island", "progress": 5600.0, "length": 900.0, "half_width": 140.0, "island_hw": 44.0, "offset": 8.0},
			{"type": "bridge", "progress": 10800.0, "half_width": 96.0},
			{"type": "island", "progress": 14200.0, "length": 170.0, "half_width": 112.0, "island_hw": 14.0, "offset": -12.0},
			{"type": "island", "progress": 18600.0, "length": 1100.0, "half_width": 142.0, "island_hw": 48.0, "offset": -6.0},
			{"type": "island", "progress": 22600.0, "length": 160.0, "half_width": 112.0, "island_hw": 14.0, "offset": 12.0},
			{"type": "bridge", "progress": 25600.0, "half_width": 96.0},
			{"type": "island", "progress": 29400.0, "length": 900.0, "half_width": 138.0, "island_hw": 42.0, "offset": 4.0},
		],
		# Pads in BOTH channels of each big split (GDD 7.1), plus pads on the
		# open river.
		"fuel": [6100.0, 11600.0, 19200.0, 24200.0, 29900.0, 33800.0],
	},
	# 0.20.0: a narrow summer mountain river through granite and pines,
	# with white-water rapids that push the plane sideways, two stone
	# bridges and a stone viaduct.
	{
		"id": "cascade_pass", "name": "CASCADE PASS", "biome": "cascade_pass", "seed": 6633, "version": 1,
		"description": "GRANITE, PINES AND WHITE-WATER RAPIDS",
		"layout_seed": 49, "extra": {"boat": 8, "fighter": 3}, "spacing": [640.0, 860.0],
		"mix": {"boat": 0.45, "heli": 0.3, "gun": 0.1, "fighter": 0.15},
		"rapids": 10,
		"sections": [
			{"from": 0.0, "name": "ALPINE MEADOWS", "scenery": "alpine", "weights": {"meander": 3, "s_curve": 2, "straight": 2}},
			{"from": 9000.0, "name": "GRANITE GORGE", "scenery": "gorge", "weights": {"s_curve": 3, "meander": 1, "straight": 2}},
			{"from": 18000.0, "name": "LARCH WOODS", "scenery": "alpine", "weights": {"meander": 3, "s_curve": 2, "straight": 2}},
			{"from": 26500.0, "name": "THE CASCADES", "scenery": "gorge", "weights": {"s_curve": 3, "meander": 1, "straight": 2}},
			{"from": 35000.0, "name": "FINAL APPROACH", "scenery": "alpine", "weights": {"straight": 1}},
		],
		"sites": [
			{"type": "bridge", "progress": 11800.0, "half_width": 96.0},
			{"type": "narrows", "progress": 15600.0, "length": 500.0, "half_width": 48.0},
			{"type": "island", "progress": 20600.0, "length": 170.0, "half_width": 112.0, "island_hw": 14.0, "offset": 12.0},
			{"type": "bridge", "progress": 24800.0, "half_width": 96.0},
			{"type": "narrows", "progress": 29800.0, "length": 600.0, "half_width": 46.0},
		],
		"fuel": [6000.0, 11200.0, 18400.0, 24200.0, 31200.0],
	},
]


func _initialize() -> void:
	var only := []
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--only="):
			only = arg.get_slice("=", 1).split(",")
	for spec in COURSES:
		if only.is_empty() or only.has(spec["id"]):
			_build(spec)
	if only.is_empty():
		_adjust_green_valley()
	quit()


func _build(spec: Dictionary) -> void:
	var def := CourseDefinition.new()
	def.id = spec["id"]
	def.display_name = spec["name"]
	def.description = spec["description"]
	def.biome_id = spec["biome"]
	def.version = spec["version"]
	def.course_seed = spec["seed"]
	def.length_px = LENGTH
	def.launch_length_px = LAUNCH
	def.launch_half_width = 100.0
	def.final_bridge_progress = FINAL_BRIDGE
	def.final_approach_px = FINAL_APPROACH
	def.approach_half_width = 90.0
	def.max_bank_slope = 0.5
	def.min_half_width = 40.0
	def.bank_margin = 16.0
	def.checkpoint_spacing = 2000.0
	def.segment_weights = {"straight": 2, "meander": 3, "s_curve": 2}
	def.sections = spec["sections"]
	def.sites = spec["sites"]
	var geo = CourseGenerator.generate(def)
	var rng := RandomNumberGenerator.new()
	rng.seed = spec["layout_seed"]

	var zones := [Vector2(0.0, LAUNCH + 500.0), Vector2(FINAL_BRIDGE - FINAL_APPROACH - 400.0, LENGTH)]
	for s in def.sites:
		var p := float(s["progress"])
		match String(s["type"]):
			"bridge":
				zones.append(Vector2(p - 280.0, p + 200.0))
			"ruin":
				zones.append(Vector2(p - 260.0, p + 200.0))
			"island":
				zones.append(Vector2(p - 160.0, p + float(s["length"]) + 160.0))
			"narrows":
				zones.append(Vector2(p - 150.0, p + float(s["length"]) + 320.0))
	var fuel := []
	var encounters := []
	# Fuel pads. Inside an island split there is one pad in each channel.
	for fp in spec["fuel"]:
		var isl := _island_at(geo, fp)
		if isl.is_empty():
			fuel.append({"progress": fp, "lane": snappedf(rng.randf_range(-0.35, 0.35), 0.05)})
		else:
			for sp in geo.water_spans(fp):
				fuel.append({"progress": fp, "lane": 0.0, "x": snappedf((sp.x + sp.y) * 0.5, 0.5)})
		zones.append(Vector2(fp - 140.0, fp + 140.0))

	# Big island splits: one channel busier (more points), the other quieter.
	for isl in geo.islands:
		if float(isl["hw"]) < 30.0:
			continue
		var spans: Array = geo.water_spans((float(isl["p0"]) + float(isl["p1"])) * 0.5)
		var busy := rng.randi_range(0, spans.size() - 1)
		for k in spans.size():
			var sp: Vector2 = spans[k]
			var n := 3 if k == busy else 1
			for j in n:
				var p := float(isl["p0"]) + float(isl["taper"]) + 80.0 + j * 230.0 + rng.randf_range(0.0, 60.0)
				if _blocked(p, [Vector2(p, p)], fuel):
					p += 160.0
				var csp := geo.span_at(p, (sp.x + sp.y) * 0.5)
				encounters.append({"type": "boat", "progress": snappedf(p, 0.1), "lane": 0.0,
					"x": snappedf((csp.x + csp.y) * 0.5 + rng.randf_range(-8.0, 8.0), 0.5),
					"dir": -1 if rng.randf() < 0.5 else 1, "speed": [0.8, 1.0, 1.0][rng.randi_range(0, 2)]})

	# Static obstacles: floes and piers, spread through the course.
	for i in int(spec.get("floes", 0)):
		var tries := 0
		while tries < 60:
			tries += 1
			var p := rng.randf_range(LAUNCH + 900.0, FINAL_BRIDGE - FINAL_APPROACH - 600.0)
			if _in_zones(p, zones) or geo.half_width_at(p) < 80.0 or _near(p, encounters, 160.0, ["floe"]):
				continue
			var lane := rng.randf_range(0.35, 0.85) * (-1.0 if rng.randf() < 0.5 else 1.0)
			encounters.append({"type": "floe", "progress": snappedf(p, 0.1), "lane": snappedf(lane, 0.01), "size": rng.randi_range(0, 2)})
			break
	# 0.18.0 steam vents: anywhere across open water at least 160 px wide,
	# never two close together, each with its own start in the cycle.
	for i in int(spec.get("vents", 0)):
		var tries := 0
		while tries < 80:
			tries += 1
			var p := rng.randf_range(LAUNCH + 900.0, FINAL_BRIDGE - FINAL_APPROACH - 600.0)
			if _in_zones(p, zones) or geo.half_width_at(p) < 80.0 or _near(p, encounters, 220.0, ["vent", "floe"]):
				continue
			var lane := rng.randf_range(-0.7, 0.7)
			encounters.append({"type": "vent", "progress": snappedf(p, 0.1), "lane": snappedf(lane, 0.01),
				"phase": snappedf(rng.randf_range(0.0, 3.2), 0.05)})
			break
	# 0.19.0 sandbars: low banks of sand in open water at least 180 px wide,
	# spread out, towards the banks, in three sizes.
	for i in int(spec.get("sandbars", 0)):
		var tries := 0
		while tries < 80:
			tries += 1
			var p := rng.randf_range(LAUNCH + 900.0, FINAL_BRIDGE - FINAL_APPROACH - 600.0)
			if _in_zones(p, zones) or geo.half_width_at(p) < 90.0 or _near(p, encounters, 200.0, ["sandbar", "vent", "floe"]):
				continue
			# Off to one side, as sandbars build up near the banks, leaving
			# the middle of the river open.
			var lane := rng.randf_range(0.3, 0.8) * (-1.0 if rng.randf() < 0.5 else 1.0)
			encounters.append({"type": "sandbar", "progress": snappedf(p, 0.1), "lane": snappedf(lane, 0.01), "size": rng.randi_range(0, 2)})
			break
	# 0.20.0 rapids: stretches of white water, pushing left and right in
	# turn, spread along the river away from bridges, islands and fuel pads.
	var n_rapids := int(spec.get("rapids", 0))
	var placed_rapids := 0
	for i in n_rapids:
		var tries := 0
		while tries < 600:
			tries += 1
			var want := lerpf(LAUNCH + 1200.0, FINAL_BRIDGE - FINAL_APPROACH - 1200.0, (i + 0.5) / n_rapids)
			var p := want + rng.randf_range(-1100.0, 1100.0)
			var ln := snappedf(rng.randf_range(280.0, 460.0), 10.0)
			var ok := true
			var q := p - 100.0
			while q <= p + ln + 200.0:
				# Only on fairly straight water (and just past it): fighting the
				# push uses up some of the plane's sideways speed, so a sharp
				# bend in the rapids could be impossible at top speed.
				if _in_zones(q, zones) or absf(geo.center_at(q + 20.0) - geo.center_at(q)) > 20.0 * MAX_RAPIDS_SLOPE:
					ok = false
					break
				q += 20.0
			if not ok or _near(p, encounters, 900.0, ["rapids"]):
				continue
			var push := snappedf(rng.randf_range(36.0, 46.0), 1.0) * (1.0 if placed_rapids % 2 == 0 else -1.0)
			placed_rapids += 1
			encounters.append({"type": "rapids", "progress": snappedf(p, 0.1), "length": ln, "push": push})
			break
	for i in int(spec.get("piers", 0)):
		var tries := 0
		while tries < 80:
			tries += 1
			var p := rng.randf_range(LAUNCH + 900.0, FINAL_BRIDGE - FINAL_APPROACH - 600.0)
			var sec := String(def.section_at(p).get("scenery", ""))
			if sec != "docks" or _in_zones(p, zones) or geo.half_width_at(p) < 76.0 or _near(p, encounters, 220.0, ["pier"]):
				continue
			if absf(geo.center_at(p + 40.0) - geo.center_at(p - 40.0)) > 6.0:
				continue  # only on straight-ish water
			encounters.append({"type": "pier", "progress": snappedf(p, 0.1), "side": -1 if rng.randf() < 0.5 else 1,
				"length": snappedf(rng.randf_range(24.0, 40.0), 1.0)})
			break

	# Ordinary encounters, spaced along the river, until the danger budget is spent.
	var mix: Dictionary = spec["mix"]
	var danger := _danger(encounters)
	var p := LAUNCH + 600.0
	var spacing: Array = spec["spacing"]
	while danger < TARGET_DANGER - 0.5:
		p += rng.randf_range(spacing[0], spacing[1]) / DENSITY
		if p > FINAL_BRIDGE - FINAL_APPROACH - 450.0:
			p = LAUNCH + 600.0 + rng.randf_range(0.0, 300.0)  # wrap round: fill gaps
		if _in_zones(p, zones) or _near(p, encounters, 150.0, []):
			continue
		var kind := _pick(rng, mix)
		var hw := geo.half_width_at(p)
		var e := {}
		match kind:
			"boat":
				e = {"type": "boat", "lane": snappedf(rng.randf_range(-0.8, 0.8), 0.01), "dir": -1 if rng.randf() < 0.5 else 1,
					"speed": [0.8, 1.0, 1.0, 1.3][rng.randi_range(0, 3)]}
			"heli":
				e = {"type": "heli", "lane": snappedf(rng.randf_range(-0.55, 0.55), 0.01), "dir": -1 if rng.randf() < 0.5 else 1,
					"sway": [18.0, 26.0, 34.0][rng.randi_range(0, 2)]}
			"fighter":
				var d: int = [-1, 0, 0, 1][rng.randi_range(0, 3)]
				e = {"type": "fighter", "lane": snappedf(rng.randf_range(-0.6, 0.6), 0.01), "dir": d}
			"gun":
				if hw < 56.0 or _near(p, encounters, 500.0, ["gun"]):
					continue
				# On the outside of a bend the bank is easier to see coming.
				var drift := geo.center_at(p + 200.0) - geo.center_at(p)
				var side: int = -1 if drift > 4.0 else (1 if drift < -4.0 else (-1 if rng.randf() < 0.5 else 1))
				e = {"type": "gun", "side": side}
			"barge":
				if hw < 72.0:
					continue
				e = {"type": "barge", "lane": snappedf(rng.randf_range(-0.5, 0.5), 0.01), "dir": -1 if rng.randf() < 0.5 else 1}
		e["progress"] = snappedf(p, 0.1)
		encounters.append(e)
		danger += DANGER[kind]

	# River traffic: more boats and barges to shoot, some travelling.
	var traffic := 0.0
	var tries := 0
	var moves := ["up", "down", "across"]
	var mi := 0
	while traffic < TRAFFIC_DANGER + BOAT_BOOST + TRAFFIC_EXTRA - 0.5 and tries < 10000:
		tries += 1
		var tp := rng.randf_range(LAUNCH + 700.0, FINAL_BRIDGE - FINAL_APPROACH - 500.0)
		var kind := _pick(rng, TRAFFIC_MIX)
		if traffic >= TRAFFIC_DANGER - 0.5 and traffic < TRAFFIC_DANGER + BOAT_BOOST - 0.5:
			kind = "boat"  # the 0.5.3 boost is all boats
		var mv: String = moves[mi % 3]
		var travel := snappedf(rng.randf_range(380.0, 650.0), 10.0) if mv != "across" else 0.0
		var need_hw := 72.0 if kind == "barge" else 48.0
		var lane_max := 0.5 if kind == "barge" else 0.75
		var lane := snappedf(rng.randf_range(-lane_max, lane_max), 0.01)
		var from := tp if mv != "down" else tp - travel
		var to := tp if mv != "up" else tp + travel
		if from < LAUNCH + 600.0 or to > FINAL_BRIDGE - FINAL_APPROACH - 450.0:
			continue
		if _near(tp, encounters, 110.0, []):
			continue
		var ok := true
		var q := from
		while q <= to + 0.1:
			if _in_zones(q, zones) or geo.half_width_at(q) < need_hw or _near(q, encounters, 90.0, ["floe", "pier", "gun", "vent", "sandbar"]):
				ok = false
				break
			q += 40.0
		if not ok:
			continue
		var e := {"type": kind, "progress": snappedf(tp, 0.1), "lane": lane, "dir": -1 if rng.randf() < 0.5 else 1}
		if kind == "boat":
			e["speed"] = [0.8, 1.0, 1.0, 1.3][rng.randi_range(0, 3)]
		if mv != "across":
			e["move"] = mv
			e["travel"] = travel
		encounters.append(e)
		traffic += DANGER[kind]
		mi += 1

	_add_extra(geo, def, zones, encounters, spec.get("extra", {}), int(spec["layout_seed"]) + int(spec.get("extra_seed", 580)))

	encounters.sort_custom(func(a, b): return float(a["progress"]) < float(b["progress"]))
	fuel.sort_custom(func(a, b): return float(a["progress"]) < float(b["progress"]))
	def.encounters = encounters
	def.fuel_gates = fuel
	var path := "res://data/courses/%s.tres" % def.id
	var err := ResourceSaver.save(def, path)
	var counts := {}
	var points := 0
	for e in encounters:
		counts[e["type"]] = int(counts.get(e["type"], 0)) + 1
		points += int(POINTS.get(e["type"], 0))
	print("%s: hash %s, %s, danger %.1f, points %d, valid %s -> %s" % [def.id, geo.course_hash(), counts, _danger(encounters), points,
		geo.validate(def.max_bank_slope, def.min_half_width, def.bank_margin), error_string(err)])


## Green Valley's 0.5.8 changes, applied once to the version-5 file that
## tools/layout_green_valley.py writes (run that first if you change it).
func _adjust_green_valley() -> void:
	var path := "res://data/courses/green_valley.tres"
	var def = load(path)
	if def.version != 5:  # already adjusted (python writes version 5)
		print("green_valley_run: already version %d, left as it is" % def.version)
		return
	var geo = CourseGenerator.generate(def)
	var encounters: Array = def.encounters.duplicate(true)
	# Take out evenly spread side-to-side boats.
	var plain := []
	for i in encounters.size():
		if encounters[i]["type"] == "boat" and not encounters[i].has("move"):
			plain.append(i)
	var drop := {}
	for k in GREEN_VALLEY_REMOVE_BOATS:
		drop[plain[int((k + 0.5) * plain.size() / GREEN_VALLEY_REMOVE_BOATS)]] = true
	var kept := []
	for i in encounters.size():
		if not drop.has(i):
			kept.append(encounters[i])
	encounters = kept
	var zones := [Vector2(0.0, LAUNCH + 500.0), Vector2(FINAL_BRIDGE - FINAL_APPROACH - 400.0, LENGTH)]
	for s in def.sites:
		var p := float(s["progress"])
		if s["type"] == "bridge":
			zones.append(Vector2(p - 280.0, p + 200.0))
		elif s["type"] == "narrows":
			zones.append(Vector2(p - 150.0, p + float(s["length"]) + 320.0))
	for g in def.fuel_gates:
		zones.append(Vector2(float(g["progress"]) - 140.0, float(g["progress"]) + 140.0))
	_add_extra(geo, def, zones, encounters, GREEN_VALLEY_EXTRA, int(def.course_seed) + 580)
	encounters.sort_custom(func(a, b): return float(a["progress"]) < float(b["progress"]))
	def.encounters = encounters
	def.version = GREEN_VALLEY_VERSION
	var err := ResourceSaver.save(def, path)
	var counts := {}
	for e in encounters:
		counts[e["type"]] = int(counts.get(e["type"], 0)) + 1
	print("green_valley_run: %s, danger %.1f -> %s" % [counts, _danger(encounters), error_string(err)])


## Adds `extra` ({kind: count}) encounters in free water, by the same rules
## as the main pass. Extra boats travel up / down / across in thirds.
func _add_extra(geo, def, zones: Array, encounters: Array, extra: Dictionary, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var moves := ["up", "down", "across"]
	var kinds := extra.keys()
	kinds.sort()
	for kind in kinds:
		var placed := 0
		var tries := 0
		while placed < int(extra[kind]) and tries < 20000:
			tries += 1
			var p := rng.randf_range(LAUNCH + 700.0, FINAL_BRIDGE - FINAL_APPROACH - 500.0)
			if _in_zones(p, zones) or _near(p, encounters, 130.0, []):
				continue
			var hw: float = geo.half_width_at(p)
			var e := {}
			match kind:
				"heli":
					e = {"type": "heli", "lane": snappedf(rng.randf_range(-0.55, 0.55), 0.01), "dir": -1 if rng.randf() < 0.5 else 1,
						"sway": [18.0, 26.0, 34.0][rng.randi_range(0, 2)]}
				"fighter":
					var d: int = [-1, 0, 0, 1][rng.randi_range(0, 3)]
					e = {"type": "fighter", "lane": snappedf(rng.randf_range(-0.6, 0.6), 0.01), "dir": d}
				"gun":
					if hw < 56.0 or _near(p, encounters, 500.0, ["gun"]) or not _island_at(geo, p).is_empty():
						continue
					var drift: float = geo.center_at(p + 200.0) - geo.center_at(p)
					var side: int = -1 if drift > 4.0 else (1 if drift < -4.0 else (-1 if rng.randf() < 0.5 else 1))
					e = {"type": "gun", "side": side}
				"boat", "barge":
					var mv: String = moves[placed % 3]
					var travel := snappedf(rng.randf_range(380.0, 650.0), 10.0) if mv != "across" else 0.0
					var need_hw := 72.0 if kind == "barge" else 48.0
					var from := p if mv != "down" else p - travel
					var to := p if mv != "up" else p + travel
					if from < LAUNCH + 600.0 or to > FINAL_BRIDGE - FINAL_APPROACH - 450.0:
						continue
					var ok := true
					var q := from
					while q <= to + 0.1:
						if _in_zones(q, zones) or geo.half_width_at(q) < need_hw or not _island_at(geo, q).is_empty() \
								or _near(q, encounters, 90.0, ["floe", "pier", "gun", "vent", "sandbar"]):
							ok = false
							break
						q += 40.0
					if not ok:
						continue
					var lane_max := 0.5 if kind == "barge" else 0.75
					e = {"type": kind, "lane": snappedf(rng.randf_range(-lane_max, lane_max), 0.01), "dir": -1 if rng.randf() < 0.5 else 1}
					if kind == "boat":
						e["speed"] = [0.8, 1.0, 1.0, 1.3][rng.randi_range(0, 3)]
					if mv != "across":
						e["move"] = mv
						e["travel"] = travel
			e["progress"] = snappedf(p, 0.1)
			encounters.append(e)
			placed += 1
		if placed < int(extra[kind]):
			push_error("%s: only placed %d of %d extra %s" % [def.id, placed, int(extra[kind]), kind])


static func _danger(encounters: Array) -> float:
	var d := 0.0
	for e in encounters:
		d += float(DANGER.get(e["type"], 0.0))
	return d


static func _pick(rng: RandomNumberGenerator, mix: Dictionary) -> String:
	var keys := mix.keys()
	keys.sort()
	var total := 0.0
	for k in keys:
		total += float(mix[k])
	var roll := rng.randf() * total
	for k in keys:
		roll -= float(mix[k])
		if roll <= 0.0:
			return k
	return keys[keys.size() - 1]


static func _in_zones(p: float, zones: Array) -> bool:
	for z in zones:
		if p >= z.x and p <= z.y:
			return true
	return false


static func _blocked(p: float, _unused: Array, fuel: Array) -> bool:
	for g in fuel:
		if absf(float(g["progress"]) - p) < 120.0:
			return true
	return false


## True if another encounter (of one of `kinds`, or any if empty) is within `gap`.
static func _near(p: float, encounters: Array, gap: float, kinds: Array) -> bool:
	for e in encounters:
		if not kinds.is_empty() and not (e["type"] in kinds):
			continue
		if absf(float(e["progress"]) - p) < gap:
			return true
	return false


static func _island_at(geo, p: float) -> Dictionary:
	for isl in geo.islands:
		if p > float(isl["p0"]) + float(isl["taper"]) and p < float(isl["p1"]) - float(isl["taper"]):
			return isl
	return {}
