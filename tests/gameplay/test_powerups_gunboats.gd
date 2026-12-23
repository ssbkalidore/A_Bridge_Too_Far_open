extends RefCounted
## 0.9.0: power-up pods, armed gunboats, AA guns at the wooden bridges and
## the attract mode. 0.9.1: the smart bomb is kept and set off with B (five
## hits on everything on screen), gunboats take five hits, head upriver and
## fire three shells 1.3 s apart, and every bridge takes six hits.

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const Shuffler = preload("res://scripts/generation/encounter_shuffler.gd")
const InputSetupScript = preload("res://scripts/services/input_setup.gd")

const COURSES := ["green_valley", "redstone_gorge", "blackwater_marsh", "frostfall_river", "iron_harbor", "ember_basin", "emerald_delta", "cascade_pass"]
const DT := 1.0 / 60.0


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	var tuning = load("res://data/balance/flight_tuning.tres")
	f += _layouts()
	f += _gunboat(tuning)
	f += _aa(tuning)
	f += _spread(tuning)
	f += _shield(tuning)
	f += _bomb(tuning)
	f += _bomb_carry(tuning)
	f += _attract()
	return f


static func _layouts() -> int:
	var f := 0
	for id in COURSES:
		var course = load("res://data/courses/%s.tres" % id)
		var geo = CourseGenerator.generate(course)
		var layouts := [course.encounters]
		for sd in [3, 4, 5]:
			layouts.append(Shuffler.shuffle_encounters(course, geo, sd))
		var ok := true
		var near := 0
		var gb_total := 0
		var gb_n := 0
		for enc in layouts:
			var gb := []
			var hard := []
			var kinds := []
			for e in enc:
				match String(e["type"]):
					"gunboat":
						gb.append(float(e["progress"]))
						ok = ok and geo.half_width_at(float(e["progress"])) >= Shuffler.DODGE_MIN_HW
					"powerup":
						kinds.append(String(e["kind"]))
					"heli", "fighter", "gun":
						hard.append(float(e["progress"]))
			kinds.sort()
			ok = ok and gb.size() == (12 if id == "cascade_pass" else 10) and kinds == ["bomb", "bomb", "shield", "shield", "spread"]
			gb_n = gb.size()
			for p in gb:
				gb_total += 1
				for h in hard + gb:
					if h != p and absf(h - p) < 150.0:
						near += 1
						break
		f += check(ok, "%s: %d gunboats on wide water and two bomb, two shield and one spread pod, in every layout" % [id, gb_n])
		f += check(near <= gb_total / 5, "%s: gunboats keep clear of other shooters (%d of %d within 150 px)" % [id, near, gb_total])
	return f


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
	for e in w.enemies:
		if e.kind == kind:
			return e
	return null


## Flies straight at `throttle` until `until` is true or `secs` pass,
## recording every new enemy shot as [look, distance ahead of the plane].
static func _fly(w: RunWorld, secs: float, throttle: float, shots: Array, fire: bool = false) -> void:
	var t := 0.0
	while t < secs:
		var was := {}
		for b in w.enemy_bullets:
			if b.active:
				was[b] = true
		w.step(DT, {"steer": 0.0, "throttle": throttle, "fire": fire})
		t += DT
		for b in w.enemy_bullets:
			if b.active and not was.has(b):
				shots.append([b.look, -b.pos.y - w.state.world_progress, b.vel])


static func _gunboat(tuning) -> int:
	var f := 0
	var w := _world("iron_harbor", tuning)
	w.god_mode = true
	var gb = _first(w, "gunboat")
	f += check(gb != null and gb.turret != null and gb.hp == tuning.gunboat_hp, "gunboats are built with a turret and %d hit points" % tuning.gunboat_hp)
	w.jump_to(gb.spawn_progress - 320.0)
	var shots := []
	_fly(w, 4.0, -1.0, shots)
	var shells := 0
	var closest := INF
	for s in shots:
		if s[0] == "shell":
			shells += 1
			if float(s[1]) >= 0.0:
				closest = minf(closest, float(s[1]))  # 0.9.4: shots at the tail don't count
	f += check(shells >= 1 and closest >= tuning.gunboat_min_range - 12.0,
		"a gunboat fires yellow-orange shells, never point blank (%d shells, closest ahead %d px)" % [shells, int(closest)])
	# Five hits sink it.
	var hits := 0
	gb.active = true
	var standing := true
	for k in tuning.gunboat_hp:
		standing = standing and gb.alive
		var b = w.bullets[0]
		b.active = true
		b.pos = gb.pos
		if w._bullet_hits(b):
			hits += 1
	f += check(tuning.gunboat_hp == 5 and hits == 5 and standing and not gb.alive, "a gunboat takes four hits and sinks on its fifth")
	w.free()
	f += _gunboat_moves_and_fires(tuning)
	return f


## 0.9.1: every gunboat heads upriver, and fires three shells (0.9.2: 1.2 s apart, 5% faster).
static func _gunboat_moves_and_fires(tuning) -> int:
	var f := 0
	var all_up := true
	var n := 0
	for id in COURSES:
		var w := _world(id, tuning)
		for e in w.enemies:
			if e.kind == "gunboat":
				n += 1
				all_up = all_up and e.vmove == 1.0 and e.vel.y < 0.0 and e.travel > 0.0
		w.free()
	f += check(n > 0 and all_up, "all %d gunboats head upriver" % n)
	var gw := _world("iron_harbor", tuning)
	var g1 = _first(gw, "gunboat")
	var want_up: float = g1.base_speed * RunWorld.TRAVEL_SPEED_BOAT * 1.1
	f += check(tuning.gunboat_upriver_scale == 1.1 and absf(g1.vspeed - want_up) < 0.01,
		"gunboats head upriver 10%% faster (%.1f px/s)" % g1.vspeed)
	gw.free()
	var w := _world("iron_harbor", tuning)
	w.god_mode = true
	var gb = _first(w, "gunboat")
	w.jump_to(gb.spawn_progress - 120.0)
	w.state.status = RunState.Status.ACTIVE
	gb.active = true
	var times := []
	var left: int = gb.shots_left
	for i in 600:
		gb.pos.y = -(w.state.world_progress + 120.0)
		w.enemy_ai._step_gunboat_gun(gb, DT)
		if gb.shots_left != left:
			left = gb.shots_left
			times.append(i * DT)
	var gaps_ok := times.size() == 3
	for k in range(1, times.size()):
		gaps_ok = gaps_ok and absf(times[k] - times[k - 1] - 1.2) < 0.05
	var shell_v := 0.0
	for b in w.enemy_bullets:
		if b.active and b.look == "shell":
			shell_v = b.vel.length()
	var want_v: float = tuning.enemy_bullet_speed * tuning.shell_speed_scale * 1.05
	f += check(absf(shell_v - want_v) < 0.5, "gunboat shells fly 5%% faster than shore-gun shells (%.1f px/s)" % shell_v)
	f += check(gaps_ok and tuning.gunboat_shots == 3, "a gunboat fires three shells 1.2 s apart, then no more (%s)" % str(times))
	# It still heads upriver while it is in view.
	var y0: float = gb.pos.y
	for i in 30:
		w.enemy_ai._step_traveller(gb, DT)
	f += check(gb.pos.y < y0, "a gunboat keeps moving upriver")
	w.free()
	f += _gunboat_bursts_in_flight(tuning)
	return f


## 0.9.4: flying past without shooting, every gunboat gets all three shells
## off up to medium throttle, and at least two at full throttle (the plane
## is past and off screen before a third at 1.2 s spacing).
static func _gunboat_bursts_in_flight(tuning) -> int:
	var f := 0
	for thr in [0.0, 0.5, 1.0]:
		var counts := []
		for id in ["green_valley", "iron_harbor"]:
			var w := _world(id, tuning)
			w.god_mode = true
			w.state.throttle = thr
			w.hold_throttle = thr
			for gb in w.enemies:
				if gb.kind != "gunboat":
					continue
				w.jump_to(gb.spawn_progress - 400.0)
				for e in w.enemies:
					if e.alive:
						w._reset_entity(e)
				w._clear_bullets()
				var t := 0.0
				while t < 12.0 and gb.pos.y < w.cam_top + RunWorld.VIEW_H + 20.0:
					t += DT
					var inp := w.autopilot_input(t)
					inp["fire"] = false
					inp["bomb"] = false
					w.step(DT, inp)
				counts.append(tuning.gunboat_shots - gb.shots_left)
			w.free()
		var want := 3 if thr <= 0.5 else 2
		var ok := true
		for c in counts:
			ok = ok and c >= want
		f += check(ok, "flying past at throttle %.1f, each gunboat fires at least %d shells %s" % [thr, want, str(counts)])
	return f


static func _aa(tuning) -> int:
	var f := 0
	var w := _world("green_valley", tuning)
	w.god_mode = true
	var n := 0
	for e in w.enemies:
		if e.kind == "aa":
			n += 1
	f += check(n == 2 * w.bridges.size() and n > 0, "two AA guns on every wooden bridge (%d)" % n)
	var wb = w.bridges[0]
	w.jump_to(wb.spawn_progress - 400.0)
	var shots := []
	_fly(w, 12.0, -1.0, shots)
	var flak := 0
	var past := 0
	for s in shots:
		if s[0] == "flak":
			flak += 1
			if float(s[1]) < 0.0:
				past += 1
	f += check(flak >= 4 and past >= 1,
		"bridge AA fires cyan flak the whole time it is on screen, even once you are past (%d shots, %d at your tail)" % [flak, past])
	# 0.22.0: one burst per gun every aa_fire_interval while it can see you,
	# never from within aa_min_range of the gun.
	var w2 := _world("green_valley", tuning)
	w2.god_mode = true
	var wb2 = w2.bridges[0]
	w2.jump_to(wb2.spawn_progress - 400.0)
	var times := {}
	var point_blank := false
	var t := 0.0
	while t < 12.0:
		var was := {}
		for b in w2.enemy_bullets:
			if b.active:
				was[b] = true
		w2.step(DT, {"steer": 0.0, "throttle": -1.0, "fire": false})
		t += DT
		for b in w2.enemy_bullets:
			if b.active and not was.has(b) and b.look == "flak":
				var src = null
				for e in w2.enemies:
					if e.kind == "aa" and e.pos.distance_to(b.pos) < 12.0:
						src = e
				if src != null:
					if src.pos.distance_to(w2.player_pos()) < tuning.aa_min_range:
						point_blank = true
					if not times.has(src.id):
						times[src.id] = []
					times[src.id].append(t)
	var steady := times.size() >= 2
	for id in times:
		var ts: Array = times[id]
		for i in range(1, ts.size()):
			var gap: float = ts[i] - ts[i - 1]
			if gap < tuning.aa_fire_interval - 0.05:
				steady = false
	f += check(steady and not point_blank and is_equal_approx(tuning.aa_fire_interval, 1.3),
		"each AA gun fires every %.1f s, never point blank %s" % [tuning.aa_fire_interval, str(times)])
	var aa = _first(w, "aa")
	var b = w.bullets[0]
	aa.active = true
	b.active = true
	b.pos = aa.pos
	w._bullet_hits(b)
	f += check(not aa.alive and wb.alive, "an AA gun can be shot off its tower")
	# 0.9.1: six hits bring a wooden bridge down.
	for k in tuning.wood_bridge_hp - 1:
		w._hit_wood_bridge(wb, wb.pos)
	var standing: bool = wb.alive
	w._hit_wood_bridge(wb, wb.pos)
	f += check(tuning.wood_bridge_hp == 6 and standing and not wb.alive, "a wooden bridge stands after five hits and falls to the sixth")
	w.free()
	return f


static func _spread(tuning) -> int:
	var w := _world("green_valley", tuning)
	w.jump_to(3000.0)
	w.spread_t = tuning.spread_time
	w._fire()
	var n := 0
	var sideways := 0
	for b in w.bullets:
		if b.active:
			n += 1
			sideways += 1 if absf(b.vel.x) > 1.0 else 0
	var f := check(n == 3 and sideways == 2, "spread shot fires three bullets, two angled out")
	w.spread_t = 0.0
	w._clear_bullets()
	w._fire()
	n = 0
	for b in w.bullets:
		n += 1 if b.active else 0
	f += check(n == 1, "without it, one bullet straight ahead")
	w.free()
	return f


static func _shield(tuning) -> int:
	var w := _world("green_valley", tuning)
	w.jump_to(3000.0)
	w.invuln = 0.0
	w.shield_t = tuning.shield_time
	var lives := w.state.lives
	var b = w.enemy_bullets[0]
	b.active = true
	b.pos = w.player_pos()
	w._check_player()
	var f := check(w.state.lives == lives and w.player_alive and w.shield_t == 0.0 and w.invuln > 0.0,
		"the shield stops one shot, then pops")
	w.invuln = 0.0
	b.active = true
	b.pos = w.player_pos()
	w._check_player()
	f += check(w.state.lives == lives - 1, "the next shot gets through")
	w.free()
	return f


## 0.16.0: both bomb pods on a river fill the two HUD slots; the plane
## never holds more than two, so the leftover bonus tops out at 2 x 250.
static func _bomb_carry(tuning) -> int:
	var w := _world("green_valley", tuning)
	var pods := []
	for p in w.powerups:
		if p.pkind == "bomb":
			pods.append(p)
	var f := check(tuning.smart_bomb_max == 2 and pods.size() == 2, "two smart bomb pods on a river and two bomb slots")
	for p in pods:
		w._collect_powerup(p)
	f += check(w.bombs == 2, "collecting both bomb pods carries two bombs")
	w._collect_powerup(pods[0])
	f += check(w.bombs == 2, "a plane never carries more than two smart bombs")
	return f


static func _bomb(tuning) -> int:
	var w := _world("redstone_gorge", tuning)
	w.god_mode = true
	var target = null
	for e in w.enemies:
		if e.kind == "boat" or e.kind == "heli":
			target = e
			break
	w.jump_to(target.spawn_progress - 150.0)
	w.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false})
	var on_screen := 0
	for e in w.enemies:
		if e.active and e.alive and e.warn <= 0.0 and _in_view(w, e):
			on_screen += 1
	var b = w.enemy_bullets[0]
	b.active = true
	b.pos = w.player_pos() + Vector2(0, -60)
	var score := w.state.score
	var pod = w.powerups[0]
	for p in w.powerups:
		if p.pkind == "bomb":
			pod = p
	w._collect_powerup(pod)
	var left := 0
	for e in w.enemies:
		if e.active and e.alive and e.warn <= 0.0 and _in_view(w, e):
			left += 1
	var f := check(w.bombs == 1 and left == on_screen and b.active, "collecting a smart bomb keeps it for later")
	f += check(pod.used and w.state.used_pickup_ids.has(pod.id), "a pod is used up once collected")
	var fire := {"steer": 0.0, "throttle": 0.0, "fire": false}
	w._crash("TEST")
	f += check(w.bombs == 1, "the smart bomb is kept when the plane goes down")
	w._respawn()
	w.jump_to(target.spawn_progress - 150.0)
	w.step(DT, fire)
	on_screen = 0
	for e in w.enemies:
		if e.active and e.alive and e.warn <= 0.0 and _in_view(w, e):
			on_screen += 1
	b.active = true
	b.pos = w.player_pos() + Vector2(0, -60)
	score = w.state.score
	w.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false, "bomb": true})
	left = 0
	for e in w.enemies:
		if e.active and e.alive and e.warn <= 0.0 and _in_view(w, e):
			left += 1
	f += check(w.bombs == 0 and on_screen > 0 and left == 0 and w.state.score > score and not b.active,
		"pressing Bomb destroys the %d enemies on screen and clears their fire" % on_screen)
	w.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false, "bomb": true})
	f += check(w.bombs == 0, "with no bomb left, Bomb does nothing")
	w.free()
	# Five hits: it sinks a gunboat and a barge, but only dents a bridge.
	w = _world("iron_harbor", tuning)
	w.god_mode = true
	var gb = _first(w, "gunboat")
	w.jump_to(gb.spawn_progress - 120.0)
	w.step(DT, fire)
	gb.pos = Vector2(gb.pos.x, w.cam_top + 60.0)
	gb.active = true
	w.bombs = 1
	w.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false, "bomb": true})
	f += check(not gb.alive, "the smart bomb sinks a gunboat (5 hits)")
	w.free()
	w = _world("green_valley", tuning)
	w.god_mode = true
	var wb = w.bridges[0]
	w.jump_to(wb.spawn_progress - 120.0)
	w.step(DT, fire)
	w.bombs = 1
	w.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false, "bomb": true})
	f += check(wb.alive and wb.hp == tuning.wood_bridge_hp and w.bridge_hp == tuning.final_bridge_hp, "bridges are not hit by the smart bomb")
	w.free()
	# Controls: B on the pad, X (P1) and E (P2) on the keyboards; B still
	# backs out of menus.
	var setup = InputSetupScript.new()
	setup._build_player(1)
	setup._build_player(2)
	var pad_b := InputEventJoypadButton.new()
	pad_b.button_index = JOY_BUTTON_B
	pad_b.device = 0
	pad_b.pressed = true
	var key_x := InputEventKey.new()
	key_x.physical_keycode = KEY_X
	key_x.pressed = true
	var key_e := InputEventKey.new()
	key_e.physical_keycode = KEY_E
	key_e.pressed = true
	f += check(pad_b.is_action("p1_bomb") and key_x.is_action("p1_bomb") and key_e.is_action("p2_bomb"),
		"Bomb is B on the gamepad, X (P1) and E (P2) on the keyboards")
	f += check(pad_b.is_action("p1_back") and not pad_b.is_action("p1_fire"), "B still backs out, and does not fire")
	setup.free()
	return f


static func _in_view(w: RunWorld, e) -> bool:
	return e.pos.y >= w.cam_top and e.pos.y <= w.cam_top + RunWorld.VIEW_H


static func _attract() -> int:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_SPACE
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	var drift := InputEventJoypadMotion.new()
	drift.axis_value = 0.2
	var app = Engine.get_main_loop().root.get_node_or_null("App")
	var f := check(app != null and app.is_activity(key) and app.is_activity(pad) and not app.is_activity(drift),
		"attract mode ends on any key or button, not on stick drift")
	f += check(app != null and app.ATTRACT_IDLE > 0.0 and app.ATTRACT_DEMO > 0.0 and app.ATTRACT_TABLE > 0.0,
		"attract mode: %d s idle, %d s demo, %d s per table" % [app.ATTRACT_IDLE, app.ATTRACT_DEMO, app.ATTRACT_TABLE])
	return f
