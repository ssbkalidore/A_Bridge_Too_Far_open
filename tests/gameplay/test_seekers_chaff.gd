extends RefCounted
## 0.11.0: crossing jets fire a heat seeker from behind the plane once they
## are past it. It flies 1.25x the plane's speed, capped at 1.25x the speed
## at 25% throttle, so flying faster than that outruns it. Chaff (X on the
## pad; 8 / 4 / 2 per river on Easy / Normal / Hard) decoys it and it blows
## up 2 s later.

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const Difficulty = preload("res://scripts/gameplay/difficulty.gd")

const DT := 1.0 / 60.0


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	var tuning = load("res://data/balance/flight_tuning.tres")
	var cap: float = tuning.seeker_max_speed()
	var ref: float = tuning.min_speed + 0.25 * (tuning.max_speed - tuning.min_speed)
	f += check(absf(cap - 1.25 * ref) < 0.001, "seeker top speed is 1.25x the speed at 25%% throttle (%.1f px/s)" % cap)
	f += check(absf(tuning.seeker_speed(tuning.min_speed) - 1.25 * tuning.min_speed) < 0.001, "below that it flies 1.25x the plane's speed")
	f += check(tuning.seeker_speed(tuning.max_speed) == cap and tuning.max_speed > cap, "full throttle is faster than its top speed")
	var th = Difficulty.tuning_for(tuning, Difficulty.HARD)
	f += check(th.seeker_max_speed() == cap, "Hard does not speed up the seeker (the cap stays as set)")

	# Chaff per river by level.
	var course = load("res://data/courses/green_valley_proto.tres")
	var geo = CourseGenerator.generate(course)
	var counts := []
	for lvl in [Difficulty.EASY, Difficulty.NORMAL, Difficulty.HARD]:
		var w := _world(course, geo, Difficulty.tuning_for(tuning, lvl), lvl)
		counts.append(w.chaff)
		w.free()
	f += check(counts == [8, 4, 2], "chaff per river: Easy 8, Normal 4, Hard 2 (%s)" % [counts])

	# Slow plane: the seeker catches it.
	f += check(_chase(course, geo, tuning, 0.0, false) == "hit", "at low throttle a seeker catches the plane")
	# Fast plane: it falls behind and is given up.
	f += check(_chase(course, geo, tuning, 1.0, false) == "outrun", "at full throttle the plane outruns it")
	var r60 := _chase(course, geo, tuning, 0.6, false)
	f += check(r60 == "outrun" or r60 == "fuel", "at 60%% throttle (%.0f px/s) it never catches the plane (%s)" % [tuning.speed_for(0.6), r60])
	# Chaff: the seeker is fooled and blows up 2 s later.
	var rc := _chase(course, geo, tuning, 0.0, true)
	f += check(rc == "decoyed", "chaff fools it and it blows up 2 s later (%s)" % rc)

	# Pressing chaff uses one; none left does nothing.
	var w2 := _world(course, geo, tuning, Difficulty.HARD)
	w2.jump_to(600.0)
	for i in 3:
		w2.step(DT, {"chaff": true})
		w2.step(DT, {})
	f += check(w2.chaff == 0, "each press drops one chaff, down to none (Hard: 2)")
	w2.free()

	# Smart bomb and shield still deal with seekers.
	var w3 := _world(course, geo, tuning, Difficulty.NORMAL)
	w3.jump_to(600.0)
	w3._launch_seeker(w3.player_pos() + Vector2(0, 60))
	w3._smart_bomb()
	var any := false
	for b in w3.enemy_bullets:
		any = any or b.active
	f += check(not any, "a smart bomb clears a heat seeker")
	w3.free()

	# 0.12.0: an extra life every 10,000 points, each threshold once.
	f += check(absf(tuning.seeker_launch_delay - 2.1) < 0.001, "0.12.1: crossing jets fire 2.1 s after they appear")
	var w4 := _world(course, geo, tuning, Difficulty.NORMAL)
	w4.sfx_log = []
	var l0: int = w4.state.lives
	w4.state.add_score(9990)
	w4.step(DT, {})
	var before_life: int = w4.state.lives
	w4.state.add_score(20)
	w4.step(DT, {})
	var one: int = w4.state.lives
	w4.state.add_score(-500)  # a crash penalty takes it back under 10,000...
	w4.step(DT, {})
	w4.state.add_score(500)   # ...and passing it again gives nothing more
	w4.step(DT, {})
	var again: int = w4.state.lives
	w4.state.add_score(25000)  # two thresholds at once: two lives
	w4.step(DT, {})
	f += check(before_life == l0 and one == l0 + 1 and again == l0 + 1 and w4.state.lives == l0 + 3 and w4.sfx_log.count("extra_life") == 3,
		"an extra life at 10,000, 20,000 and 30,000 points, each once (%d %d %d %d from %d)" % [before_life, one, again, w4.state.lives, l0])
	w4.free()
	return f


static func _world(course, geo, tuning, level: int) -> RunWorld:
	var w := RunWorld.new()
	w.setup(course, geo, tuning, 1, level)
	w.debug_draw = false
	w.sound_enabled = false
	w._ready()
	w.state.status = RunState.Status.ACTIVE
	return w


## Launches a seeker 60 px behind and to the side of a plane holding
## `throttle`, then flies straight. "hit", "outrun", "decoyed" or "none".
static func _chase(course, geo, tuning, throttle: float, use_chaff: bool) -> String:
	var w := _world(course, geo, tuning, Difficulty.NORMAL)
	w.jump_to(600.0)
	w.state.throttle = throttle
	w.scroll_progress = w.state.world_progress - (RunWorld.VIEW_H - w.current_anchor())
	w._update_camera()
	w.invuln = 0.0
	for e in w.enemies:
		e.alive = false  # only the seeker can hit the plane here
	w._launch_seeker(w.player_pos() + Vector2(-40, 60))
	var seeker = null
	for b in w.enemy_bullets:
		if b.active and b.homing:
			seeker = b
	var lives: int = w.state.lives
	var out := "none"
	var t := 0.0
	var dropped_t := -1.0
	while t < 12.0:
		var inp := {"throttle": 0.0, "steer": 0.0}
		if use_chaff and dropped_t < 0.0 and seeker.pos.distance_to(w.player_pos()) < 30.0:
			inp["chaff"] = true
			dropped_t = t
		w.god_mode = false
		w.step(DT, inp)
		w.state.throttle = throttle
		w.state.fuel = 100.0
		w.state.lateral_x = w.geo.center_at(w.state.world_progress)  # stay off the banks
		t += DT
		if w.state.lives < lives:
			out = "hit"
			break
		if not seeker.active:
			if dropped_t >= 0.0:
				out = "decoyed" if absf(t - dropped_t - tuning.chaff_decoy_time) < 0.05 else "early %.2f" % (t - dropped_t)
			else:
				out = "outrun" if seeker.life < tuning.seeker_life - 0.1 else "fuel"
			break
	w.free()
	return out
