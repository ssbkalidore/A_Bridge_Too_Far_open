extends RefCounted
## Milestone 5 course rules for the four new rivers (GDD sections 5, 6, 7,
## 15 and 17): locked layouts, fair geometry, fuel, each river's enemy mix
## and signature features, and a challenge budget matching Green Valley.

const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const Championship = preload("res://scripts/gameplay/championship.gd")
const RiverGeometry = preload("res://scripts/generation/river_geometry.gd")
const TUNING_PATH := "res://data/balance/flight_tuning.tres"
## Locked river layouts. If one changes on purpose, bump that course's
## version in tools/layout_courses.gd so old records stay separate.
const EXPECTED := {
	"redstone_gorge": "6e77d37f5ff8",
	"blackwater_marsh": "7c3bae88f1c9",
	"frostfall_river": "f04152b4472e",
	"iron_harbor": "280c88c44bf3",
	"ember_basin": "de5f4531c43a",
	"emerald_delta": "a0ba92118244",
	"cascade_pass": "9d849c665073",
}
## Danger weights, as in tools/layout_courses.gd.
const DANGER := {"boat": 1.0, "heli": 2.0, "fighter": 2.0, "gun": 2.0, "barge": 1.5, "floe": 0.25, "pier": 0.3, "vent": 0.3, "sandbar": 0.25, "rapids": 0.5}
const POINTS := {"boat": 100, "heli": 150, "fighter": 200, "gun": 125, "barge": 175}


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	var tuning = load(TUNING_PATH)
	var gv = load("res://data/courses/green_valley.tres")
	var gv_danger := _danger(gv.encounters)
	var gv_points := _points(gv.encounters)
	print("    Green Valley budget: danger %.1f, points %d" % [gv_danger, gv_points])

	# Every river is on the course select screen, no locks.
	var listed := 0
	var all_ids := ["green_valley"] + EXPECTED.keys()
	for id in all_ids:
		if App.COURSES.has("res://data/courses/%s.tres" % id):
			listed += 1
	f += check(listed == all_ids.size(), "all %d rivers are selectable (%d)" % [all_ids.size(), listed])
	f += check(App.COURSES.size() == all_ids.size() and not App.COURSES.has(App.TEST_COURSE) and ResourceLoader.exists(App.TEST_COURSE),
		"the short test river is off the course select screen but still there for the tests")
	f += check(Championship.COURSES == App.COURSES, "the Championship flies every river, in the course select order")

	var hashes := {}
	var biomes := {}
	for id in EXPECTED:
		print("  -- %s" % id)
		var course = load("res://data/courses/%s.tres" % id)
		var geo = CourseGenerator.generate(course)
		hashes[geo.course_hash()] = true
		biomes[course.biome_id] = true
		f += _course_rules(course, geo, tuning, gv_danger, gv_points)
		f += check(geo.course_hash() == EXPECTED[id], "river layout is the locked one (%s)" % geo.course_hash())
	f += check(hashes.size() == EXPECTED.size() and not hashes.has(CourseGenerator.generate(gv).course_hash()), "%d different river layouts" % (EXPECTED.size() + 1))
	f += check(biomes.size() == EXPECTED.size() and not biomes.has("green_valley"), "each new river has its own biome pack")

	f += _signatures(tuning)
	return f


static func _course_rules(course, geo, tuning, gv_danger: float, gv_points: int) -> int:
	var f := 0
	var rep: Dictionary = geo.validate(course.max_bank_slope, course.min_half_width, course.bank_margin)
	print("    %s" % rep)
	f += check(rep["ok"], "geometry passes validation (islands leave channels %d px wide)" % int(minf(rep["narrowest_channel"], 999.0)))
	f += check(rep["worst_bank_slope"] <= tuning.lateral_speed / tuning.max_speed, "every bend can be flown at top speed")
	var bp: float = course.final_bridge_progress
	f += check(bp >= 34000.0 and bp <= 38000.0, "about 36,000 px long like Green Valley (%d)" % int(bp))
	f += check(course.launch_length_px >= 10.0 * tuning.speed_for(0.5), "launch stretch lasts 10 s at medium speed")
	f += check(course.sections.size() >= 3, "%d scenic sections" % course.sections.size())

	var biome = load("res://data/biomes/%s.tres" % course.biome_id)
	f += check(biome != null, "biome pack %s loads" % course.biome_id)
	if biome:
		var scen_ok := true
		var tiles_ok := true
		for sec in course.sections:
			if not biome.sceneries.has(sec["scenery"]):
				scen_ok = false
		for sname in biome.sceneries:
			var rule: Dictionary = biome.sceneries[sname]
			for key in ["near", "rare", "far", "far_b", "props"]:
				for t in rule.get(key, []):
					if not Sprites.has(t):
						tiles_ok = false
			for kind in rule.get("shores", []):
				if not Sprites.has("shore_l_" + kind):
					tiles_ok = false
		for k in biome.skins:
			if not Sprites.has(biome.skins[k]):
				tiles_ok = false
		f += check(scen_ok, "every section's scenery is in the biome pack")
		f += check(tiles_ok, "every tile, prop, shore and skin the pack names exists")
		# 0.17.0: every river plays the same looping River Assault track.
		f += check(bool(Sound.MUSIC["assault"][1]) and FileAccess.file_exists(Sound.MUSIC_DIR + String(Sound.MUSIC["assault"][0])), "river music is the looping River Assault track")

	var bridges: Array = course.bridge_sites()
	f += check(bridges.size() >= 1 and bridges.size() <= 2, "one or two optional bridges (%d)" % bridges.size())
	for site in bridges:
		var p: float = site["progress"]
		var gap := (roundf(geo.right_bank(p)) - roundf(geo.left_bank(p))) / 3.0 - 8.0
		f += check(gap >= 3.0 * tuning.player_hitbox_half.x * 2.0, "bridge at %d leaves %d px gaps" % [int(p), int(gap)])

	# Spawns: after the launch, before the final approach, not on a bridge,
	# not on an island.
	var bad := 0
	for e in course.encounters + course.fuel_gates:
		var p: float = e["progress"]
		if p <= course.launch_length_px or p >= bp - course.final_approach_px:
			bad += 1
		for site in bridges:
			if absf(p - float(site["progress"])) < 150.0:
				bad += 1
		if e.has("x") and geo.hits_island(p, float(e["x"]) - 8.0, float(e["x"]) + 8.0):
			bad += 1
	f += check(bad == 0, "no spawn in the launch, the final approach, on a bridge or on an island (%d bad)" % bad)
	var gun_bad := 0
	for e in course.encounters:
		if e["type"] == "gun" and geo.half_width_at(e["progress"]) < 55.0:
			gun_bad += 1
		if e["type"] == "pier" and 2.0 * geo.half_width_at(e["progress"]) - float(e["length"]) < 90.0:
			gun_bad += 1
	f += check(gun_bad == 0, "shore guns and piers leave plenty of river to fly through")

	# Fuel (GDD 6), counting the pads either side of an island as one stop.
	var stops := {}
	for g in course.fuel_gates:
		stops[float(g["progress"])] = true
	var gates: Array = stops.keys()
	gates.sort()
	f += check(gates.size() >= 2, "at least two fuel stops (%d)" % gates.size())
	f += check(_fuel_left(tuning, bp, gates, -1, 0.0) < 0.0, "skipping every fuel pad runs dry at minimum throttle")
	var worst := 100.0
	for skip in gates.size():
		worst = minf(worst, _fuel_left(tuning, bp, gates, skip, 0.0))
	f += check(worst > 0.0, "missing any one fuel stop still reaches the bridge (worst %.0f%% left)" % worst)
	var both := true
	for isl in geo.islands:
		var mid := (float(isl["p0"]) + float(isl["p1"])) * 0.5
		if float(isl["hw"]) < 30.0:
			continue
		for g in course.fuel_gates:
			if float(g["progress"]) > float(isl["p0"]) and float(g["progress"]) < float(isl["p1"]):
				var per_channel := 0
				for g2 in course.fuel_gates:
					if float(g2["progress"]) == float(g["progress"]):
						per_channel += 1
				both = both and per_channel == geo.water_spans(mid).size()
	f += check(both, "a fuel pad beside an island is in both channels")

	# Challenge budget (GDD 7.2): about the same danger as Green Valley,
	# similar points. 0.5.8: the per-river counts let the later rivers
	# run up to 15% harder than Green Valley, but never easier. 0.25.0:
	# The balance pass sets every river's counts by hand, so the later
	# rivers may run up to 30% harder.
	var d := _danger(course.encounters)
	var pts := _points(course.encounters)
	print("    budget: danger %.1f, points %d" % [d, pts])
	f += check(d >= gv_danger * 0.95 and d <= gv_danger * 1.3, "danger budget from 5%% under to 30%% over Green Valley (%.1f vs %.1f)" % [d, gv_danger])
	f += check(absf(pts - gv_points) <= gv_points * 0.15, "points on offer within 15%% of Green Valley (%d vs %d)" % [pts, gv_points])
	return f


## The flying decision and enemy mix each river is meant to have (GDD 7.1).
static func _signatures(tuning) -> int:
	var f := 0
	var rg = load("res://data/courses/redstone_gorge.tres")
	var rg_geo = CourseGenerator.generate(rg)
	var c := _counts(rg.encounters)
	f += check(c.get("gun", 0) >= 8 and c.get("fighter", 0) >= 8, "Redstone Gorge: shore guns and crossing jets (%d, %d)" % [c.get("gun", 0), c.get("fighter", 0)])
	# Long straights: count straight runs of at least 1000 px.
	var longest := 0.0
	var run := 0.0
	var p: float = rg.launch_length_px
	while p < rg.final_bridge_progress - rg.final_approach_px:
		if absf(rg_geo.center_at(p + 16.0) - rg_geo.center_at(p)) < 0.6:
			run += 16.0
			longest = maxf(longest, run)
		else:
			run = 0.0
		p += 16.0
	f += check(longest >= 900.0, "Redstone Gorge: long straightaways (%d px)" % int(longest))
	f += check(rg_geo.islands.size() >= 1, "Redstone Gorge: an occasional small island (%d)" % rg_geo.islands.size())

	var bm = load("res://data/courses/blackwater_marsh.tres")
	var bm_geo = CourseGenerator.generate(bm)
	var splits := 0
	for isl in bm_geo.islands:
		if float(isl["hw"]) >= 30.0 and float(isl["p1"]) - float(isl["p0"]) >= 600.0:
			splits += 1
	f += check(splits >= 3, "Blackwater Marsh: the river splits round %d big islands" % splits)
	f += check(bm_geo.islands.size() >= 5, "Blackwater Marsh: small islands too (%d islands in all)" % bm_geo.islands.size())
	c = _counts(bm.encounters)
	f += check(c.get("boat", 0) > c.get("heli", 0) and c.get("gun", 0) >= 3, "Blackwater Marsh: patrol boats, helicopters and hidden guns")
	var bm_biome = load("res://data/biomes/blackwater_marsh.tres")
	f += check(bm_biome.skin("gun") == "gun_bm" and Sprites.has("gun_bm_tell"), "Blackwater Marsh: guns hide in the reeds and flash before firing")

	var ff = load("res://data/courses/frostfall_river.tres")
	c = _counts(ff.encounters)
	var ruins := 0
	for s in ff.sites:
		if s["type"] == "ruin":
			ruins += 1
	f += check(c.get("floe", 0) >= 15, "Frostfall River: ice floes in open water (%d)" % c.get("floe", 0))
	f += check(ruins >= 1, "Frostfall River: broken ice bridges (%d)" % ruins)
	var ff_biome = load("res://data/biomes/frostfall_river.tres")
	f += check(ff_biome.skin("boat") == "boat_ff" and ff_biome.skin("heli") == "heli_ff", "Frostfall River: boats and aircraft in winter colours")
	f += check(ff_biome.bridge.has("snow"), "Frostfall River: winter bridges")

	var ih = load("res://data/courses/iron_harbor.tres")
	c = _counts(ih.encounters)
	f += check(c.get("barge", 0) >= 3 and c.get("gun", 0) >= 3 and c.get("fighter", 0) >= 3 and c.get("boat", 0) >= 3,
		"Iron Harbor: barges, shore guns, fighters and patrol boats (%s)" % str(c))
	f += check(c.get("pier", 0) >= 8, "Iron Harbor: piers (%d)" % c.get("pier", 0))
	var canals := 0
	for s in ih.sites:
		if s["type"] == "reach" and float(s["half_width"]) < 60.0:
			canals += 1
	f += check(canals >= 2, "Iron Harbor: canals (%d)" % canals)
	f += check(bool(load("res://data/biomes/iron_harbor.tres").final_bridge.get("fortified", false)), "Iron Harbor: fortified steel final bridge")

	# 0.18.0 Ember Basin: steam vents spread through open water, each
	# starting at its own point in the cycle, and basalt-and-ash colours.
	var eb = load("res://data/courses/ember_basin.tres")
	var eb_geo = CourseGenerator.generate(eb)
	c = _counts(eb.encounters)
	f += check(c.get("vent", 0) >= 15, "Ember Basin: steam vents in the river (%d)" % c.get("vent", 0))
	var vent_ok := true
	var phases := {}
	var last := -INF
	for e in eb.encounters:
		if e["type"] != "vent":
			continue
		var vp := float(e["progress"])
		vent_ok = vent_ok and eb_geo.half_width_at(vp) >= 80.0 and vp - last >= 220.0
		last = vp
		phases[float(e.get("phase", 0.0))] = true
	f += check(vent_ok, "Ember Basin: vents only in water at least 160 px wide, 220 px apart")
	f += check(phases.size() >= c.get("vent", 0) / 2, "Ember Basin: vents blow at different times (%d starts)" % phases.size())
	var eb_biome = load("res://data/biomes/ember_basin.tres")
	f += check(eb_biome.water == "ember" and eb_biome.skin("boat") == "boat_eb" and eb_biome.skin("gun") == "gun_eb", "Ember Basin: teal crater water, basalt boats and bunkers")

	# 0.19.0 Emerald Delta: a braided river with big island splits, low
	# sandbars in open water, muddy water and timber boats.
	var ed = load("res://data/courses/emerald_delta.tres")
	var ed_geo = CourseGenerator.generate(ed)
	c = _counts(ed.encounters)
	var ed_splits := 0
	for isl in ed_geo.islands:
		if float(isl["hw"]) >= 30.0 and float(isl["p1"]) - float(isl["p0"]) >= 600.0:
			ed_splits += 1
	f += check(ed_splits >= 3, "Emerald Delta: the river braids round %d big islands" % ed_splits)
	f += check(c.get("sandbar", 0) >= 15, "Emerald Delta: sandbars in the river (%d)" % c.get("sandbar", 0))
	var bar_ok := true
	for e in ed.encounters:
		if e["type"] == "sandbar":
			bar_ok = bar_ok and ed_geo.half_width_at(float(e["progress"])) >= 90.0
	f += check(bar_ok, "Emerald Delta: sandbars only in water at least 180 px wide")
	var ed_biome = load("res://data/biomes/emerald_delta.tres")
	f += check(ed_biome.water == "delta" and ed_biome.skin("boat") == "boat_ed" and ed_biome.skin("gun") == "gun_ed" and Sprites.has("gun_ed_tell"),
		"Emerald Delta: muddy water, timber boats and bunkers hidden in the jungle")

	# 0.20.0 Cascade Pass: the narrowest river, with narrows and rapids that
	# push left and right in turn, never on a bridge or island.
	var cp = load("res://data/courses/cascade_pass.tres")
	var cp_geo = CourseGenerator.generate(cp)
	var rapids := []
	for e in cp.encounters:
		if e["type"] == "rapids":
			rapids.append(e)
	f += check(rapids.size() >= 8, "Cascade Pass: white-water rapids (%d)" % rapids.size())
	var alt_ok := true
	var push_ok := true
	var clear_ok := true
	for i in rapids.size():
		var push := float(rapids[i]["push"])
		push_ok = push_ok and absf(push) >= 30.0 and absf(push) <= tuning.lateral_speed * 0.45
		if i > 0:
			alt_ok = alt_ok and signf(push) != signf(float(rapids[i - 1]["push"]))
		var qq := float(rapids[i]["progress"]) - 100.0
		while qq <= float(rapids[i]["progress"]) + float(rapids[i]["length"]) + 200.0:
			var drift := absf(cp_geo.center_at(qq + 20.0) - cp_geo.center_at(qq)) / 20.0
			# Pushed sideways, the plane still has to follow the river.
			push_ok = push_ok and drift * tuning.max_speed + absf(push) <= tuning.lateral_speed * 0.85
			qq += 20.0
		for site in cp.sites:
			var sp := float(site["progress"])
			var p0 := float(rapids[i]["progress"])
			if sp > p0 - 300.0 and sp < p0 + float(rapids[i]["length"]) + 200.0:
				clear_ok = false
	f += check(alt_ok, "Cascade Pass: the rapids push left and right in turn")
	f += check(push_ok, "Cascade Pass: rapids only on straight water, so the plane can always beat the push at top speed")
	f += check(clear_ok, "Cascade Pass: no rapids on a bridge, island or narrows")
	var narrows := 0
	for site in cp.sites:
		if site["type"] == "narrows":
			narrows += 1
	f += check(narrows >= 2, "Cascade Pass: tight narrows (%d)" % narrows)
	var widths := {}
	for id in ["green_valley"] + EXPECTED.keys():
		var cc = load("res://data/courses/%s.tres" % id)
		var gg = CourseGenerator.generate(cc)
		var sum := 0.0
		var nn := 0
		var q: float = cc.launch_length_px
		while q < cc.final_bridge_progress - cc.final_approach_px:
			sum += gg.half_width_at(q)
			nn += 1
			q += 100.0
		widths[id] = sum / nn
	var narrowest := true
	for id in widths:
		if id != "cascade_pass" and widths[id] <= widths["cascade_pass"]:
			narrowest = false
	f += check(narrowest, "Cascade Pass: the narrowest river on average (%.0f px half width)" % widths["cascade_pass"])
	return f


static func _counts(encounters: Array) -> Dictionary:
	var c := {}
	for e in encounters:
		c[e["type"]] = int(c.get(e["type"], 0)) + 1
	return c


static func _danger(encounters: Array) -> float:
	var d := 0.0
	for e in encounters:
		d += float(DANGER.get(e["type"], 0.0))
	return d


static func _points(encounters: Array) -> int:
	var p := 0
	for e in encounters:
		p += int(POINTS.get(e["type"], 0))
	return p


static func _fuel_left(tuning, bp: float, gates: Array, skip: int, throttle: float) -> float:
	var per_px: float = lerpf(tuning.fuel_drain_min, tuning.fuel_drain_max, throttle) / 60.0 / tuning.speed_for(throttle)
	var fuel: float = tuning.start_fuel
	var at := 0.0
	var lowest := fuel
	for i in gates.size():
		fuel -= (gates[i] - at) * per_px
		lowest = minf(lowest, fuel)
		at = gates[i]
		if skip >= 0 and i != skip:
			fuel = minf(100.0, fuel + tuning.fuel_gate_amount)
	fuel -= (bp - at) * per_px
	return minf(lowest, fuel)
