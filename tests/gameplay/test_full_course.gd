extends RefCounted
## Flies the whole Green Valley Run with the built-in autopilot, with
## crashes, fuel and enemy fire all switched on, and checks the course can be
## won and every rule along the way behaves (GDD Milestone 2 exit criteria).

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	var tuning = load("res://data/balance/flight_tuning.tres")
	var course = load("res://data/courses/green_valley.tres")
	var geo = CourseGenerator.generate(course)

	var w := _fly(course, geo, tuning, 0.5)
	var st: RunState = w.state
	print("    medium throttle: %s, time %s, score %d, kills %d, lives lost %d, fuel %.0f%%" % [
		RunState.status_name(st.status), RunState.format_time(st.total_time_ms()), st.score,
		st.enemies_destroyed, st.lives_lost, st.fuel])
	f += check(st.status == RunState.Status.COMPLETE, "autopilot finishes the course at medium throttle")
	f += check(st.final_bridge_destroyed, "final bridge destroyed")
	f += check(st.used_pickup_ids.size() >= 2, "picked up fuel on the way (%d pads)" % st.used_pickup_ids.size())
	var bridges_down := 0
	for wb in w.bridges:
		if not wb.alive:
			bridges_down += 1
	f += check(bridges_down == w.bridges.size(), "shot down the wooden bridges on the way (%d)" % bridges_down)
	var heli_kills := 0
	for id in st.destroyed_ids:
		if String(id).begins_with("heli_"):
			heli_kills += 1
	f += check(heli_kills > 0, "shot down helicopters (%d)" % heli_kills)
	var mins := st.elapsed_ms / 60000.0
	f += check(mins > 5.0 and mins < 7.0, "took about 6 minutes of flying (%.1f)" % mins)
	f += check(w.completion_bonus_awarded >= tuning.completion_bonus, "completion bonus awarded")
	w.free()

	var fast := _fly(course, geo, tuning, 1.0)
	print("    full throttle: %s, time %s" % [RunState.status_name(fast.state.status), RunState.format_time(fast.state.total_time_ms())])
	f += check(fast.state.status == RunState.Status.COMPLETE, "autopilot finishes the course at full throttle")
	fast.free()

	# Not shooting the final bridge fails the run as OBJECTIVE MISSED.
	var miss := RunWorld.new()
	miss.setup(course, geo, tuning, 1)
	miss.god_mode = true
	miss.debug_draw = false
	miss._ready()
	miss.state.status = RunState.Status.ACTIVE
	var t := 0.0
	while not miss.state.is_finished() and t < 600.0:
		t += 1.0 / 60.0
		var inp := miss.autopilot_input(t)
		inp["fire"] = false
		miss.step(1.0 / 60.0, inp)
	f += check(miss.state.fail_reason == "OBJECTIVE MISSED", "flying past the final bridge without shooting fails the run")
	miss.free()
	return f


static func _fly(course, geo, tuning, throttle: float) -> RunWorld:
	var w := RunWorld.new()
	w.setup(course, geo, tuning, 1)
	w.debug_draw = false
	w.hold_throttle = throttle
	w._ready()  # built off-tree; the test drives it directly
	var t := 0.0
	var dt := 1.0 / 60.0
	while not w.state.is_finished() and t < 900.0:
		t += dt
		w.step(dt, w.autopilot_input(t))
	return w
