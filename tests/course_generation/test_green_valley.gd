extends RefCounted
## Green Valley Run layout rules (GDD sections 6, 7.2 and 15).

const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const COURSE_PATH := "res://data/courses/green_valley.tres"
const TUNING_PATH := "res://data/balance/flight_tuning.tres"
## Locked river layout. If this changes on purpose, bump the course version
## in data/courses/green_valley.tres so old records stay separate.
const EXPECTED_HASH := "481159475aee"


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	var course = load(COURSE_PATH)
	var tuning = load(TUNING_PATH)
	var geo = CourseGenerator.generate(course)
	var rep: Dictionary = geo.validate(course.max_bank_slope, course.min_half_width, course.bank_margin)
	print("    %s" % rep)
	f += check(geo.course_hash() == EXPECTED_HASH, "river layout is the locked one (%s)" % geo.course_hash())
	f += check(rep["ok"], "geometry passes validation")
	f += check(rep["worst_bank_slope"] <= tuning.lateral_speed / tuning.max_speed, "every bend can be flown at top speed")
	var bp: float = course.final_bridge_progress
	f += check(bp >= 34000.0 and bp <= 38000.0, "course is about 36,000 px long (%d)" % int(bp))

	# Timing targets from GDD section 16, flying straight at a fixed throttle.
	var t_min: float = bp / tuning.speed_for(0.0) / 60.0
	var t_mid: float = bp / tuning.speed_for(0.5) / 60.0
	var t_max: float = bp / tuning.speed_for(1.0) / 60.0
	print("    minutes at min / medium / max throttle: %.1f / %.1f / %.1f" % [t_min, t_mid, t_max])
	f += check(t_mid > 5.0 and t_mid < 7.0, "about 6 minutes at medium throttle")
	f += check(t_max > 3.5 and t_max < 4.5, "about 4 minutes at full throttle")
	f += check(t_min > 8.0 and t_min < 10.0, "about 9 minutes at minimum throttle")

	# Safe launch: at least 10 s of wide straight river at medium speed.
	f += check(course.launch_length_px >= 10.0 * tuning.speed_for(0.5), "launch stretch lasts 10 s at medium speed")

	# Sections: two or three scenic sections at least, in order.
	f += check(course.sections.size() >= 3, "course has %d scenic sections" % course.sections.size())

	# Wooden bridges sit on a flat, wide stretch and leave three flyable gaps.
	var bridges: Array = course.bridge_sites()
	f += check(bridges.size() >= 1 and bridges.size() <= 2, "one or two optional bridges (%d)" % bridges.size())
	for site in bridges:
		var p: float = site["progress"]
		var flat := true
		for d in range(-200, 201, 16):
			if absf(geo.center_at(p + d) - geo.center_at(p)) > 0.01 or absf(geo.half_width_at(p + d) - geo.half_width_at(p)) > 0.01:
				flat = false
		f += check(flat, "river is straight for 200 px each side of the bridge at %d" % int(p))
		var l: float = roundf(geo.left_bank(p))
		var r: float = roundf(geo.right_bank(p))
		var gap := (r - l) / 3.0 - 8.0
		f += check(gap >= 3.0 * tuning.player_hitbox_half.x * 2.0, "bridge gaps are %d px, room for the plane" % int(gap))

	# The narrows: one short tight channel, still wider than the plane by plenty.
	var narrows_found := false
	for site in course.sites:
		if site["type"] == "narrows":
			narrows_found = true
			var hw: float = geo.half_width_at(site["progress"] + site["length"] * 0.5)
			f += check(hw * 2.0 >= 5.0 * tuning.player_hitbox_half.x * 2.0, "narrows are %d px wide" % int(hw * 2.0))
	f += check(narrows_found, "course has a narrow channel")

	# Spawns: after the launch, before the final approach, not on a bridge.
	var bad_spawn := 0
	for e in course.encounters + course.fuel_gates:
		var p: float = e["progress"]
		if p <= course.launch_length_px or p >= bp - course.final_approach_px:
			bad_spawn += 1
		for site in bridges:
			if absf(p - float(site["progress"])) < 150.0:
				bad_spawn += 1
	f += check(bad_spawn == 0, "no enemy or fuel pad in the launch, the final approach or on a bridge (%d bad)" % bad_spawn)
	var helis := 0
	for e in course.encounters:
		if e["type"] == "heli":
			helis += 1
	f += check(helis > 0 and helis < course.encounters.size() / 2, "mostly patrol boats, some helicopters (%d of %d)" % [helis, course.encounters.size()])

	# Fuel (GDD 6): ignoring every pad is a real risk, but missing any one
	# pad is survivable even at minimum throttle (worst fuel per distance).
	var gates: Array = []
	for g in course.fuel_gates:
		gates.append(float(g["progress"]))
	gates.sort()
	f += check(gates.size() >= 2, "at least two fuel pads (%d)" % gates.size())
	f += check(_fuel_left(tuning, bp, gates, -1, 0.0) < 0.0, "skipping every fuel pad runs dry at minimum throttle")
	f += check(_fuel_left(tuning, bp, gates, -1, 0.5) < 0.0, "skipping every fuel pad runs dry at medium throttle")
	var worst := 100.0
	for skip in gates.size():
		worst = minf(worst, _fuel_left(tuning, bp, gates, skip, 0.0))
	f += check(worst > 0.0, "missing any one fuel pad still reaches the bridge (worst %.0f%% left)" % worst)
	return f


## Lowest fuel reached flying to the bridge at a fixed throttle, taking every
## pad except index `skip` (-1 skips them all).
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
