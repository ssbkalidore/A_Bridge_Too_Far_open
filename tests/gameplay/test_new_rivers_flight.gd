extends RefCounted
## Milestone 5 exit check: every new river can be flown to the final bridge
## and won by the autopilot at medium and full throttle, with crashes,
## fuel and enemy fire switched on; plus the new enemies and obstacles
## behave as designed.

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const Shuffler = preload("res://scripts/generation/encounter_shuffler.gd")

const COURSES := ["redstone_gorge", "blackwater_marsh", "frostfall_river", "iron_harbor", "ember_basin", "emerald_delta", "cascade_pass"]


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	var tuning = load("res://data/balance/flight_tuning.tres")
	for id in COURSES:
		var course = load("res://data/courses/%s.tres" % id)
		var geo = CourseGenerator.generate(course)
		for thr in [0.5, 1.0]:
			var w := _fly(course, geo, tuning, thr)
			var st: RunState = w.state
			print("    %s at throttle %.1f: %s, time %s, score %d, kills %d, lives lost %d, fuel %.0f%%" % [
				id, thr, RunState.status_name(st.status), RunState.format_time(st.total_time_ms()), st.score,
				st.enemies_destroyed, st.lives_lost, st.fuel])
			f += check(st.status == RunState.Status.COMPLETE, "%s: autopilot wins at %s throttle" % [id, "medium" if thr < 1.0 else "full"])
			if thr < 1.0:
				var mins := st.elapsed_ms / 60000.0
				f += check(mins > 5.0 and mins < 7.0, "%s: about 6 minutes at medium throttle (%.1f)" % [id, mins])
			w.free()
	f += _mechanics(tuning)
	f += _guns_fire_twice(tuning)
	f += _random_layouts(tuning)
	return f


## 0.6.0: a random layout of every river flies end to end (invulnerable
## plane, full throttle) with every enemy, boat and barge spawning and
## the plane shooting plenty of them.
static func _random_layouts(tuning) -> int:
	var f := 0
	var ids := ["green_valley"] + COURSES
	for i in ids.size():
		var base = load("res://data/courses/%s.tres" % ids[i])
		var geo = CourseGenerator.generate(base)
		var course = Shuffler.shuffled(base, geo, 600 + i)
		var w := RunWorld.new()
		w.setup(course, geo, tuning, 1)
		w.debug_draw = false
		w.sound_enabled = false
		w.god_mode = true
		w.hold_throttle = 1.0
		w._ready()
		var movers := 0
		for e in course.encounters:
			if String(e["type"]) in Shuffler.MOVABLE:
				movers += 1
		var t := 0.0
		while not w.state.is_finished() and t < 900.0:
			t += 1.0 / 60.0
			w.step(1.0 / 60.0, w.autopilot_input(t))
		f += check(w.state.status == RunState.Status.COMPLETE and w.state.enemies_destroyed >= movers / 3,
			"%s random layout %d flies end to end (%d of %d shot)" % [ids[i], 600 + i, w.state.enemies_destroyed, movers])
		w.free()
	return f


## In real flight (not a parked plane) every shore gun gets both shots of
## its pair off, gun_second_shot apart at medium throttle (0.5.5), and the
## second one leads the plane (0.5.6).
static func _guns_fire_twice(tuning) -> int:
	var course = load("res://data/courses/redstone_gorge.tres")
	var w := RunWorld.new()
	w.setup(course, CourseGenerator.generate(course), tuning, 1)
	w.debug_draw = false
	w.sound_enabled = false
	w.god_mode = true
	w.hold_throttle = 0.5
	w._ready()
	var t := 0.0
	var shots := {}
	var gaps := []
	var led := 0
	var last := {}
	while not w.state.is_finished() and t < 900.0:
		t += 1.0 / 60.0
		var was := {}
		for b in w.enemy_bullets:
			if b.active:
				was[b] = true
		w.step(1.0 / 60.0, w.autopilot_input(t))
		for b in w.enemy_bullets:
			if b.active and not was.has(b) and b.look == "shell":
				var g = null
				var gd := INF
				for e in w.enemies:
					if (e.kind == "gun" or e.kind == "gunboat" or e.kind == "boss") and e.pos.distance_to(b.pos) < gd:
						gd = e.pos.distance_to(b.pos)
						g = e
				if g.kind == "gunboat" or g.kind == "boss":
					continue  # 0.9.0: gunboat shells are checked elsewhere (0.10.0: and the bridge gunboat's)
				shots[g.id] = int(shots.get(g.id, 0)) + 1
				if last.has(g.id):
					gaps.append(t - float(last[g.id]))
					# Aimed further up the river than the plane is now?
					var direct: Vector2 = (w.player_pos() - b.pos).normalized()
					led += 1 if b.vel.normalized().y < direct.y - 0.01 else 0
				last[g.id] = t
	var twice := 0
	for k in shots:
		twice += 1 if int(shots[k]) >= 2 else 0
	var gap_ok := not gaps.is_empty()
	for gp in gaps:
		gap_ok = gap_ok and absf(float(gp) - tuning.gun_second_shot) < 0.1
	w.free()
	var f := check(shots.size() >= 8 and twice == shots.size() and gap_ok,
		"in flight at medium throttle every shore gun fires twice, %.1f s apart (%d of %d guns)" % [tuning.gun_second_shot, twice, shots.size()])
	f += check(led == gaps.size() and led > 0, "the second shell leads the plane (%d of %d)" % [led, gaps.size()])
	return f


static func _crossing_jet(tuning) -> int:
	var w := _world("redstone_gorge", tuning)
	w.god_mode = true
	w.hold_throttle = 0.5
	var jet = null
	for e in w.enemies:
		if e.kind == "fighter" and e.dir != 0.0:
			jet = e
			break
	w.jump_to(jet.spawn_progress - 200.0)
	var entry := Vector2(-999, -999)
	var appear_t := -1.0
	var shots_in_view := 0
	var seeker = null
	var launch_row := 0.0
	var launch_t := -1.0
	var launch_plane_row := 0.0
	var cross_sy := -1.0
	var t := 0.0
	var player_sy := 0.0
	while t < 8.0 and not jet.gone:
		w.step(1.0 / 60.0, {"throttle": 0.0, "steer": 0.0, "fire": false})
		t += 1.0 / 60.0
		player_sy = w.player_pos().y - w.cam_top
		if jet.active and jet.warn <= 0.0 and appear_t < 0.0:
			appear_t = t
			entry = Vector2(jet.pos.x, jet.pos.y - w.cam_top)
		for b in w.enemy_bullets:
			if not b.active:
				continue
			if b.homing and seeker == null:
				seeker = b
				launch_row = b.pos.y - w.cam_top
				launch_t = t - appear_t
				launch_plane_row = player_sy
			elif not b.homing and b.look == "missile_jet" and jet.active and b.pos.distance_to(jet.pos) < 14.0:
				shots_in_view += 1  # a missile just launched from the jet
		if jet.active and cross_sy < 0.0 and absf(jet.pos.x - w.geo.center_at(-jet.pos.y)) < 6.0:
			cross_sy = jet.pos.y - w.cam_top
	var exited_far: bool = jet.gone and (jet.pos.x < -20.0 if jet.dir < 0.0 else jet.pos.x > RunWorld.VIEW_W + 20.0)
	var f := check(appear_t >= 0.0 and entry.y < 16.0 and (entry.x > RunWorld.VIEW_W - 4.0 if jet.dir < 0.0 else entry.x < 4.0),
		"a crossing jet appears at a top corner (%d, %d)" % [int(entry.x), int(entry.y)])
	f += check(shots_in_view == 0, "0.11.0: it fires no plain missiles")
	f += check(seeker != null and absf(launch_t - tuning.seeker_launch_delay) < 0.05,
		"it fires a heat seeker %.2f s after it appears (%.2f s, row %d, plane %d)" % [tuning.seeker_launch_delay, launch_t, int(launch_row), int(launch_plane_row)])
	f += check(cross_sy > 0.0 and cross_sy < player_sy - 40.0, "it crosses the river above the plane, in reach of its guns (row %d, plane %d)" % [int(cross_sy), int(player_sy)])
	f += check(exited_far, "it leaves past the far side of the view")
	w.free()
	return f


static func _fly(course, geo, tuning, throttle: float) -> RunWorld:
	var w := RunWorld.new()
	w.setup(course, geo, tuning, 1)
	w.debug_draw = false
	w.sound_enabled = false
	w.hold_throttle = throttle
	w._ready()
	var t := 0.0
	var dt := 1.0 / 60.0
	while not w.state.is_finished() and t < 900.0:
		t += dt
		w.step(dt, w.autopilot_input(t))
	return w


static func _world(id: String, tuning) -> RunWorld:
	var course = load("res://data/courses/%s.tres" % id)
	var w := RunWorld.new()
	w.setup(course, CourseGenerator.generate(course), tuning, 1)
	w.debug_draw = false
	w.sound_enabled = false
	w._ready()
	w.state.status = RunState.Status.ACTIVE
	return w


static func _first(w: RunWorld, kind: String):
	for e in w.enemies + w.solids:
		if e.kind == kind:
			return e
	return null


static func _mechanics(tuning) -> int:
	var f := 0
	# Islands are solid land.
	var w := _world("blackwater_marsh", tuning)
	var isl: Dictionary = w.geo.islands[0]
	var mid := (float(isl["p0"]) + float(isl["p1"])) * 0.5
	w.jump_to(mid)
	w.state.lateral_x = float(isl["x"])
	w.step(1.0 / 60.0, {})
	f += check(w.state.lives == tuning.start_lives - 1 and w.message == "HIT AN ISLAND", "flying into an island crashes")
	w.free()

	# Barges: three hits on the hull, or one on the wheelhouse.
	w = _world("iron_harbor", tuning)
	# A barge cruising side to side (0.25.0: the first one may travel end-on).
	var barge = null
	for e in w.enemies:
		if e.kind == "barge" and e.vmove0 == 0.0:
			barge = e
			break
	barge.active = true
	barge.pos = Vector2(160, -5000)
	barge.vel = Vector2(tuning.barge_speed, 0)
	var shot := RunWorld.Bullet.new()
	shot.pos = Vector2(barge.pos.x + 12.0, barge.pos.y)
	w._bullet_hits(shot)
	w._bullet_hits(shot)
	f += check(barge.alive and barge.hp == 1, "a barge survives two hull hits")
	w._bullet_hits(shot)
	f += check(not barge.alive and w.state.score == tuning.barge_score, "the third hull hit sinks it for %d points" % tuning.barge_score)
	var barge2 = null
	for e in w.enemies:
		if e.kind == "barge" and e.alive and e.vmove0 == 0.0:
			barge2 = e
			break
	barge2.active = true
	barge2.pos = Vector2(160, -9000)
	barge2.vel = Vector2(tuning.barge_speed, 0)
	shot.pos = Vector2(barge2.pos.x - barge2.half.x + 4.0, barge2.pos.y)
	w._bullet_hits(shot)
	f += check(not barge2.alive, "one hit on the wheelhouse sinks a barge")

	# River traffic (0.5.2): boats heading downriver come down the screen,
	# upriver ones go up it, both end-on and inside the banks; when they
	# have gone their distance they turn and cruise side to side.
	var trw := _world("frostfall_river", tuning)
	for mv in [-1.0, 1.0]:
		var tr = null
		for e in trw.enemies:
			if e.kind == "boat" and e.vmove0 == mv:
				tr = e
				break
		var y0: float = tr.pos.y
		var inside := true
		var end_on: bool = tr.half.y > tr.half.x
		tr.active = true
		var steps := 0
		while tr.vmove != 0.0 and steps < 3000:
			trw.enemy_ai._step_traveller(tr, 1.0 / 60.0)
			var prog: float = -tr.pos.y
			inside = inside and tr.pos.x - tr.half.x >= trw.geo.left_bank(prog) and tr.pos.x + tr.half.x <= trw.geo.right_bank(prog)
			steps += 1
		var went: float = (y0 - tr.pos.y) * mv
		f += check(end_on and inside and absf(went - tr.travel0) < 2.0,
			"a boat heading %s travels %d px end-on inside the banks" % ["upriver" if mv > 0.0 else "downriver", int(went)])
		f += check(tr.vmove == 0.0 and tr.half.x > tr.half.y and absf(tr.vel.x) > 0.0, "then turns to cruise side to side")
	trw.free()

	# Shore guns: shoot back with a tell, die to one hit and leave rubble.
	var gun = _first(w, "gun")
	w.jump_to(gun.spawn_progress - 150.0)
	gun.active = true
	var fired := false
	var told := false
	for i in 240:
		w.enemy_ai._step_gun(gun, 1.0 / 60.0)
		told = told or gun.telling
		for b in w.enemy_bullets:
			fired = fired or b.active
	f += check(told and fired, "a shore gun flashes, then fires at the player")
	# 0.5.4: shots come in pairs, the second gun_second_shot s after the
	# first, and shells fly 15% faster than missiles.
	w._clear_bullets()
	w._reset_entity(gun)
	gun.active = true
	var shot_times := []
	var t := 0.0
	var shell_speed := 0.0
	for i in 300:
		var before_n := 0
		for b in w.enemy_bullets:
			before_n += 1 if b.active else 0
		w.enemy_ai._step_gun(gun, 1.0 / 60.0)
		t += 1.0 / 60.0
		var after_n := 0
		for b in w.enemy_bullets:
			if b.active:
				after_n += 1
				shell_speed = b.vel.length()
		if after_n > before_n:
			shot_times.append(t)
	f += check(shot_times.size() >= 2 and absf(float(shot_times[1]) - float(shot_times[0]) - tuning.gun_second_shot) < 0.05,
		"a shore gun fires a second shot %.1f s after the first" % tuning.gun_second_shot)
	f += check(absf(shell_speed - tuning.enemy_bullet_speed * 1.15) < 0.01, "cannon shells fly 15%% faster (%.1f px/s)" % shell_speed)
	# 0.5.6: jet and helicopter missiles fly 20% faster.
	w._clear_bullets()
	w._fire_enemy(gun.pos, gun.pos + Vector2(0, 100), "missile_jet")
	var ms := 0.0
	for b in w.enemy_bullets:
		if b.active:
			ms = b.vel.length()
	f += check(absf(ms - tuning.enemy_bullet_speed * 1.2) < 0.01, "missiles fly 20%% faster (%.1f px/s)" % ms)
	w._clear_bullets()
	shot.pos = gun.pos
	var before := w.state.score
	w._bullet_hits(shot)
	f += check(not gun.alive and w.state.score - before == tuning.gun_score and gun.sprite.visible, "one hit destroys a shore gun (%d points), rubble stays" % tuning.gun_score)
	w.free()

	# Fighters: a warning first, then a fast pass that can be shot down.
	w = _world("redstone_gorge", tuning)
	var jet = _first(w, "fighter")
	w.jump_to(jet.spawn_progress - 160.0)
	var warned := false
	var flew := false
	for i in 120:
		w.step(1.0 / 60.0, {})
		warned = warned or w.fighter_warning(jet)
		flew = flew or (jet.active and jet.warn <= 0.0)
		if flew:
			break
	f += check(warned and flew, "a fighter is announced at the edge of the view, then flies in")
	shot.pos = jet.pos
	before = w.state.score
	w._bullet_hits(shot)
	f += check(not jet.alive and w.state.score - before == tuning.fighter_score, "a fighter can be shot down (%d points)" % tuning.fighter_score)
	w.free()

	# 0.16.0: the HUD shows knots (1,500 px per NM); flight speed unchanged.
	f += check(tuning.shown_speed(0.0) == 154 and tuning.shown_speed(1.0) == 360 and tuning.shown_speed(0.5) == 257
		and tuning.speed_for(0.0) == 64.0 and tuning.speed_for(1.0) == 150.0,
		"HUD airspeed reads 154 to 360 kts while the plane still flies 64 to 150 px/s")
	f += check(tuning.nm_text(36000.0) == "24.0 NM" and tuning.nm_text(6301.0) == "4.3 NM"
		and tuning.nm_text(10.0) == "0.1 NM" and tuning.nm_text(0.0) == "0.0 NM" and tuning.nm_text(-50.0) == "0.0 NM",
		"distance to the bridge reads in tenths of a nautical mile, rounded up, never negative")

	# 0.9.1: the final bridge takes six hits (0.8.1: four).
	w = _world("redstone_gorge", tuning)
	for i in 5:
		w._hit_bridge(Vector2(160, 0))
	var standing := not w.state.final_bridge_destroyed
	w._hit_bridge(Vector2(160, 0))
	f += check(tuning.final_bridge_hp == 6 and standing and w.state.final_bridge_destroyed, "the final bridge stands after five hits and falls to the sixth")
	w.free()

	# 0.8.1: a crossing jet comes in at a top corner, fires a lead missile
	# early, crosses the river above the plane and leaves past the far side.
	f += _crossing_jet(tuning)

	# Floes, piers and broken bridges are solid.
	for pair in [["frostfall_river", "floe", "HIT THE ICE"], ["iron_harbor", "pier", "HIT THE PIER"], ["frostfall_river", "ruin", "HIT THE BROKEN BRIDGE"], ["emerald_delta", "sandbar", "RAN AGROUND"]]:
		w = _world(pair[0], tuning)
		var so = _first(w, pair[1])
		var tw: Rect2 = so.towers[0]
		var prog := -tw.get_center().y
		w.jump_to(prog)
		# The end of the obstacle that stands out in the water.
		var river_mid := w.geo.center_at(prog)
		w.state.lateral_x = tw.end.x - 5.0 if tw.get_center().x < river_mid else tw.position.x + 5.0
		w.step(1.0 / 60.0, {})
		f += check(w.message == pair[2], "%s: %s crashes the plane (%s)" % [pair[0], pair[1], w.message])
		w.free()
	f += _steam_vents(tuning)
	f += _rapids(tuning)
	return f


## 0.20.0: rapids carry the plane sideways the way their push points, the
## push eases in and out at the ends, and nothing pushes outside them.
static func _rapids(tuning) -> int:
	var f := 0
	var w := _world("cascade_pass", tuning)
	var rz: Dictionary = w.rapids[0]
	var mid: float = (float(rz["p0"]) + float(rz["p1"])) * 0.5
	f += check(w.rapids_push(mid) == float(rz["push"]), "Cascade Pass: full push in the middle of the rapids (%.0f px/s)" % w.rapids_push(mid))
	f += check(absf(w.rapids_push(float(rz["p0"]) + 10.0)) < absf(float(rz["push"])) * 0.5, "Cascade Pass: the push builds up at the start")
	f += check(w.rapids_push(float(rz["p0"]) - 50.0) == 0.0 and w.rapids_push(float(rz["p1"]) + 50.0) == 0.0, "Cascade Pass: no push outside the rapids")
	w.jump_to(mid - 40.0)
	w.god_mode = true
	var x0: float = w.state.lateral_x
	for i in 30:
		w.step(1.0 / 60.0, {"steer": 0.0})
	var moved: float = w.state.lateral_x - x0
	f += check(signf(moved) == signf(float(rz["push"])) and absf(moved) > 10.0,
		"Cascade Pass: hands off, the current carries the plane %+.0f px in half a second" % moved)
	w.free()
	return f


## 0.18.0: a steam vent is harmless while it rests and glows, and crashes
## the plane while it blows; it goes through rest, glow and blow in turn.
static func _steam_vents(tuning) -> int:
	var f := 0
	var results := []
	for stage_wanted in [0, 1, 2]:
		var w := _world("ember_basin", tuning)
		var so = _first(w, "vent")
		var prog: float = -so.pos.y
		w.jump_to(prog)
		# Find a moment in the cycle with the stage we want, one frame ahead.
		var t := 0.0
		while t < RunWorld.VENT_CYCLE * 2.0:
			w.anim_time = t
			if w.vent_stage(so) == stage_wanted:
				break
			t += 0.02
		w.anim_time = t - 1.0 / 60.0
		w.state.lateral_x = so.pos.x
		w.step(1.0 / 60.0, {})
		results.append(w.message)
		w.free()
	f += check(results[0] != "CAUGHT IN THE STEAM" and results[1] != "CAUGHT IN THE STEAM",
		"Ember Basin: flying over a resting or glowing vent is safe (%s, %s)" % [results[0], results[1]])
	f += check(results[2] == "CAUGHT IN THE STEAM", "Ember Basin: a vent blowing steam crashes the plane (%s)" % results[2])
	var w2 := _world("ember_basin", tuning)
	var v = _first(w2, "vent")
	var seen := []
	var t2 := 0.0
	while t2 < RunWorld.VENT_CYCLE:
		w2.anim_time = t2
		var st: int = w2.vent_stage(v)
		if seen.is_empty() or seen[-1] != st:
			seen.append(st)
		t2 += 0.05
	var cyc := "".join(seen.map(func(x): return str(x)))
	f += check(cyc.contains("012") or cyc.contains("120") or cyc.contains("201"), "Ember Basin: a vent rests, glows, then blows (%s)" % cyc)
	f += check(RunWorld.VENT_WARN >= 0.6 and RunWorld.VENT_BLOW < RunWorld.VENT_CYCLE * 0.35, "Ember Basin: a clear warning before each blow, and it blows for under a third of the cycle")
	w2.free()
	return f
