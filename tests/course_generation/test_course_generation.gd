extends RefCounted

const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const COURSE_PATH := "res://data/courses/green_valley_proto.tres"


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	var course = load(COURSE_PATH)
	var a = CourseGenerator.generate(course)
	var b = CourseGenerator.generate(course)
	f += check(a.course_hash() == b.course_hash(), "same seed gives same course hash (%s)" % a.course_hash())

	var other = course.duplicate()
	other.course_seed = course.course_seed + 1
	var c = CourseGenerator.generate(other)
	f += check(a.course_hash() != c.course_hash(), "different seed gives a different course")

	var rep: Dictionary = a.validate(course.max_bank_slope, course.min_half_width, course.bank_margin)
	print("    %s" % rep)
	f += check(rep["ok"], "geometry passes validation")
	f += check(rep["worst_bank_slope"] <= 120.0 / 150.0, "bank slope within steering capacity at max speed")

	var bp: float = course.final_bridge_progress
	f += check(absf(a.center_at(bp) - 160.0) < 0.5, "final bridge sits in the centred approach channel")
	f += check(a.half_width_at(bp) >= course.min_half_width, "final bridge channel is wide enough")
	f += check(a.half_width_at(0.0) >= 90.0, "launch stretch is wide")

	# Every encounter and fuel gate must sit in water.
	for e in course.encounters + course.fuel_gates:
		var p: float = e["progress"]
		f += check(p > course.launch_length_px and p < bp - 200.0, "spawn at %d is after launch and before the final approach" % int(p))

	# Several other seeds should also validate (generator robustness).
	var bad := 0
	for s in range(1, 41):
		var d = course.duplicate()
		d.course_seed = s
		var g = CourseGenerator.generate(d)
		if not g.validate(course.max_bank_slope, course.min_half_width, course.bank_margin)["ok"]:
			bad += 1
	f += check(bad == 0, "40 other seeds all validate (%d failed)" % bad)
	return f
