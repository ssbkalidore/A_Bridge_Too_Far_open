extends RefCounted
## 0.6.0 random layouts: every game moves the enemies, boats and barges to
## new spots with the same counts and the same fairness rules as the
## authored layouts (scripts/generation/encounter_shuffler.gd).

const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const Shuffler = preload("res://scripts/generation/encounter_shuffler.gd")

const COURSES := ["green_valley", "redstone_gorge", "blackwater_marsh", "frostfall_river", "iron_harbor", "ember_basin", "emerald_delta", "cascade_pass"]
const SEEDS := [11, 22, 33]
## 0.25.0: the new counts put more helicopters, jets and guns on these rivers
## than fit 300 px apart, so they may sit closer (never three in a row).
const CROWDED := ["blackwater_marsh", "ember_basin", "emerald_delta", "cascade_pass"]


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	for id in COURSES:
		var course = load("res://data/courses/%s.tres" % id)
		var geo = CourseGenerator.generate(course)
		var want := _counts(course.encounters)
		var bad_counts := 0
		var bad_spots := 0
		var bad_guns := 0
		var bad_runs := 0
		var min_gap := 1e9
		var in_grace := 0
		var hard_close := 0
		var hard_total := 0
		var moved := 0
		var total := 0
		for sd in SEEDS:
			var enc := Shuffler.shuffle_encounters(course, geo, sd)
			if _counts(enc) != want:
				bad_counts += 1
			bad_spots += _bad_spots(course, geo, enc)
			bad_guns += _bad_guns(geo, enc)
			bad_runs += _hard_runs(enc)
			min_gap = minf(min_gap, _min_gap(enc))
			var last_hard := -1e9
			for e in enc:
				if not (String(e["type"]) in Shuffler.HARD):
					continue
				var p := float(e["progress"])
				hard_total += 1
				if Shuffler._in_grace(p, course):
					in_grace += 1
				if p - last_hard < Shuffler.HARD_GAP:
					hard_close += 1
				last_hard = p
			var old := {}
			for e in course.encounters:
				old["%s@%d" % [e["type"], int(e["progress"])]] = true
			for e in enc:
				if String(e["type"]) in Shuffler.MOVABLE and not e.has("x"):
					total += 1
					if not old.has("%s@%d" % [e["type"], int(e["progress"])]):
						moved += 1
		f += check(bad_counts == 0, "%s: same number of every enemy, boat and barge in every random layout" % id)
		f += check(moved > total * 0.9, "%s: the layout really changes (%d of %d moved)" % [id, moved, total])
		f += check(bad_spots == 0, "%s: nothing in the launch, approach, bridges, islands or fuel pads (%d bad)" % [id, bad_spots])
		f += check(bad_guns == 0, "%s: shore guns on wide water, 500 px apart (%d bad)" % [id, bad_guns])
		f += check(bad_runs == 0, "%s: never three helicopters / jets / guns in a row (%d)" % [id, bad_runs])
		f += check(in_grace == 0, "%s: no helicopter, jet or gun just after the start or a checkpoint (%d)" % [id, in_grace])
		var close_ok := hard_close <= (hard_total * 2 / 5 if id in CROWDED else hard_total / 20)
		f += check(close_ok, "%s: helicopters, jets and guns 300 px apart%s (%d of %d closer)" % [id, " where they fit" if id in CROWDED else "", hard_close, hard_total])
		f += check(min_gap >= 60.0, "%s: no two spots closer than 60 px (closest %d)" % [id, int(min_gap)])
	# Same seed, same layout (both screens of a race share it); new seed, new layout.
	var gv = load("res://data/courses/green_valley.tres")
	var gv_geo = CourseGenerator.generate(gv)
	var a := Shuffler.shuffle_encounters(gv, gv_geo, 5)
	var b := Shuffler.shuffle_encounters(gv, gv_geo, 5)
	var c := Shuffler.shuffle_encounters(gv, gv_geo, 6)
	f += check(str(a) == str(b), "the same seed gives the same layout")
	f += check(str(a) != str(c), "a different seed gives a different layout")
	var copy = Shuffler.shuffled(gv, gv_geo, 5)
	f += check(copy.id == gv.id and copy.version == gv.version and copy.course_seed == gv.course_seed
		and str(copy.encounters) == str(a) and str(gv.encounters) != str(a), "the shuffled course is a copy; the authored one is untouched")
	return f


static func _counts(enc: Array) -> Dictionary:
	var c := {}
	for e in enc:
		c[e["type"]] = int(c.get(e["type"], 0)) + 1
	return c


static func _bad_spots(course, geo, enc: Array) -> int:
	var bad := 0
	for e in enc:
		if not (String(e["type"]) in Shuffler.MOVABLE) or e.has("x"):
			continue
		var p := float(e["progress"])
		if p < course.launch_length_px + 500.0 or p > course.final_bridge_progress - course.final_approach_px - 400.0:
			bad += 1
			continue
		for s in course.sites:
			var sp := float(s["progress"])
			if s["type"] == "bridge" and p > sp - 280.0 and p < sp + 200.0:
				bad += 1
			elif s["type"] == "narrows" and p > sp - 150.0 and p < sp + float(s["length"]) + 320.0:
				bad += 1
		for isl in geo.islands:
			if p > float(isl["p0"]) - 160.0 and p < float(isl["p1"]) + 160.0:
				bad += 1
		for g in course.fuel_gates:
			if absf(float(g["progress"]) - p) < 140.0:
				bad += 1
	return bad


static func _bad_guns(geo, enc: Array) -> int:
	var bad := 0
	var last := -1e9
	for e in enc:
		if e["type"] != "gun":
			continue
		var p := float(e["progress"])
		if geo.half_width_at(p) < Shuffler.GUN_MIN_HW or p - last < Shuffler.GUN_GAP:
			bad += 1
		last = p
	return bad


static func _hard_runs(enc: Array) -> int:
	var runs := 0
	var run := 0
	for e in enc:
		if not (String(e["type"]) in Shuffler.MOVABLE) or e.has("x"):
			continue
		run = run + 1 if String(e["type"]) in Shuffler.HARD else 0
		if run >= 3:
			runs += 1
	return runs


static func _min_gap(enc: Array) -> float:
	var gap := 1e9
	var prev := -1e9
	for e in enc:
		if not (String(e["type"]) in Shuffler.MOVABLE) or e.has("x"):
			continue
		gap = minf(gap, float(e["progress"]) - prev)
		prev = float(e["progress"])
	return gap
