extends RefCounted
## 0.10.0: the gunboat that guards every final bridge, and the sound polish
## (a sound of its own for each power-up, the smart bomb and the gunboats'
## guns; cockpit warnings for low fuel and damage).

const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")

const COURSES := ["green_valley", "redstone_gorge", "blackwater_marsh", "frostfall_river", "iron_harbor", "ember_basin", "emerald_delta", "cascade_pass"]
const DT := 1.0 / 60.0


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func _world(id: String, tuning) -> RunWorld:
	var course = load("res://data/courses/%s.tres" % id)
	var w := RunWorld.new()
	w.setup(course, CourseGenerator.generate(course), tuning, 1)
	w.debug_draw = false
	w.sound_enabled = false
	w.sfx_log = []
	w._ready()
	w.state.status = RunState.Status.ACTIVE
	return w


## Clears everything but the bridge gunboat, so a test sees only it.
static func _only_boss(w: RunWorld) -> void:
	for e in w.enemies:
		if e.kind != "boss":
			e.alive = false
			e.sprite.visible = false
	w.powerups.clear()


static func run() -> int:
	var f := 0
	var tuning = load("res://data/balance/flight_tuning.tres")
	for id in COURSES:
		var w := _world(id, tuning)
		var n := 0
		for e in w.enemies:
			n += 1 if e.kind == "boss" else 0
		var b = w.boss()
		f += check(n == 1 and b != null and absf(-b.pos.y - (w.course.final_bridge_progress - tuning.boss_gap)) < 0.5,
			"%s: one gunboat guards the final bridge, %d px in front of it" % [id, int(tuning.boss_gap)])
		# It patrols straight across, bank to bank.
		_only_boss(w)
		w.god_mode = true
		w.jump_to(w.course.final_bridge_progress - 260.0)
		var lo := INF
		var hi := -INF
		var row_ok := true
		for i in 600:
			w.step(DT, {"steer": 0.0, "throttle": -1.0, "fire": false})
			w.scroll_progress -= w.current_speed() * DT  # hold the camera still
			if b.active:
				lo = minf(lo, b.pos.x - b.half.x)
				hi = maxf(hi, b.pos.x + b.half.x)
				row_ok = row_ok and absf(-b.pos.y - (w.course.final_bridge_progress - tuning.boss_gap)) < 0.5
		var p: float = w.course.final_bridge_progress - tuning.boss_gap
		var lb: float = w.geo.left_bank(p)
		var rb: float = w.geo.right_bank(p)
		f += check(row_ok and lo - lb < 8.0 and rb - hi < 8.0, "%s: it sails bank to bank (%.0f-%.0f of %.0f-%.0f), never up or down the river" % [id, lo, hi, lb, rb])
		w.free()

	# Hits, score, blocking shots at the bridge.
	var w := _world("green_valley", tuning)
	_only_boss(w)
	var b = w.boss()
	w.jump_to(w.course.final_bridge_progress - 200.0)
	w.step(DT, {})
	f += check(b.active, "it comes into play as the plane nears the bridge")
	var score0 := w.state.score
	var bhp := w.bridge_hp
	for i in tuning.boss_hp - 1:
		w._damage_enemy(b, 1, b.pos)
	f += check(b.alive and b.hp == 1, "it takes %d hits: still afloat after %d" % [tuning.boss_hp, tuning.boss_hp - 1])
	# A bullet fired straight at it from below stops on it, short of the bridge.
	var bl = w.bullets[0]
	bl.active = true
	bl.pos = Vector2(b.pos.x, b.pos.y + 3.0)
	bl.vel = Vector2(0, -300)
	w._step_bullets(DT)
	f += check(not b.alive and w.bridge_hp == bhp, "the last hit sinks it, and it soaks up a shot meant for the bridge")
	f += check(w.state.score - score0 == tuning.boss_score and w.sfx_log.has("explode_big"), "sinking it scores %d with a big blast" % tuning.boss_score)
	w.free()

	# It fires at the plane as it comes up (gunboat gun sound), not once past.
	w = _world("green_valley", tuning)
	_only_boss(w)
	b = w.boss()
	w.god_mode = true
	w.jump_to(w.course.final_bridge_progress - 400.0)
	var shells := 0
	var shells_past := 0
	for i in 60 * 8:
		var before := 0
		for e in w.enemy_bullets:
			before += 1 if e.active else 0
		w.step(DT, {"steer": 0.0, "throttle": -1.0, "fire": false})
		var after := 0
		for e in w.enemy_bullets:
			after += 1 if e.active else 0
		if after > before:
			if -b.pos.y - w.state.world_progress < tuning.boss_min_range:
				shells_past += 1
			else:
				shells += 1
		if w.state.final_bridge_destroyed or w.state.is_finished():
			break
	f += check(shells >= 2 and shells_past == 0, "it fires shells at the plane coming up to it (%d), none from closer than %d px" % [shells, int(tuning.boss_min_range)])
	f += check(w.sfx_log.has("gunboat_gun") and not w.sfx_log.has("cannon"), "its shells use the gunboat gun sound, not the shore-gun boom")
	w.free()

	# Flying into it costs a life and it sails on; a shield takes the knock.
	w = _world("green_valley", tuning)
	_only_boss(w)
	b = w.boss()
	w.jump_to(w.course.final_bridge_progress - 200.0)
	w.step(DT, {})
	w.invuln = 0.0
	w.state.lateral_x = b.pos.x
	w.state.world_progress = -b.pos.y
	w._check_player()
	f += check(w.state.status == RunState.Status.RESPAWNING and b.alive and w.message == "HIT THE GUNBOAT", "flying into it costs a life (%s); it is not sunk" % w.message)
	w.free()
	w = _world("green_valley", tuning)
	_only_boss(w)
	b = w.boss()
	w.jump_to(w.course.final_bridge_progress - 200.0)
	w.step(DT, {})
	w.invuln = 0.0
	w.shield_t = 10.0
	w.state.lateral_x = b.pos.x
	w.state.world_progress = -b.pos.y
	w._check_player()
	f += check(w.state.status == RunState.Status.ACTIVE and w.shield_t == 0.0 and b.hp == tuning.boss_hp - 1, "with a shield up, the shield pops and the gunboat takes a hit")
	f += check(w.sfx_log.has("shield_hit") and w.sfx_log.has("damage"), "the shield popping sounds the damage warning")
	w.free()

	# Sounds: each power-up its own, the new smart bomb, gunboats' guns.
	w = _world("green_valley", tuning)
	for pu in w.powerups:
		w.sfx_log.clear()
		w._collect_powerup(pu)
		f += check(w.sfx_log == ["pow_" + pu.pkind], "picking up %s plays pow_%s" % [pu.pkind, pu.pkind])
	w.sfx_log.clear()
	w.bombs = 1
	w.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false, "bomb": true})
	f += check(w.sfx_log.has("smart_bomb"), "the smart bomb has its own blast")
	var gb = null
	for e in w.enemies:
		if e.kind == "gunboat":
			gb = e
			break
	w.sfx_log.clear()
	w._fire_enemy(gb.pos, w.player_pos(), "shell", "gunboat_gun", tuning.gunboat_shell_speed)
	f += check(w.sfx_log == ["gunboat_gun"], "gunboat shells have their own gun sound")
	w.free()

	# Low fuel chime, then urgent pips when critical (never the menu beep).
	w = _world("green_valley", tuning)
	_only_boss(w)
	w.god_mode = true
	w.state.fuel = tuning.low_fuel_warn - 1.0
	w.sfx_log.clear()
	for i in 120:
		w.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false})
	var lows: int = w.sfx_log.count("fuel_low")
	w.state.fuel = tuning.critical_fuel_warn - 1.0
	w.sfx_log.clear()
	for i in 120:
		w.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false})
	var crits: int = w.sfx_log.count("fuel_critical")
	f += check(lows >= 1 and crits >= 3 and not w.sfx_log.has("warn"), "low fuel chimes (%d in 2 s), critical fuel pips faster (%d in 2 s)" % [lows, crits])
	w.free()

	# 0.23.0: out of fuel. The engine coughs out, the plane glides down for
	# 2.5 s (shrinking towards its shadow, still in one piece, the river
	# slowing under it), splashes into the water, then blows up; the life is
	# lost at the explosion and the respawn follows, 4 to 5 s in all.
	w = _world("green_valley", tuning)
	_only_boss(w)
	w.jump_to(800.0)
	w.state.status = RunState.Status.ACTIVE
	var lives0: int = w.state.lives
	w.state.fuel = 0.0
	w.sfx_log.clear()
	w.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false})
	var glide_ok: bool = w.ditch_t >= 0.0 and w.player_alive and w.sfx_log.has("sputter") and w.message == "OUT OF FUEL"
	var t := DT
	var sizes := []
	var prog0: float = w.state.world_progress
	var t_splash := -1.0
	var t_boom := -1.0
	var t_back := -1.0
	var lives_at_splash := -1
	var prog_splash := 0.0
	while t < 7.0 and t_back < 0.0:
		w.step(DT, {"steer": 1.0, "throttle": 1.0, "fire": true})
		t += DT
		if w.ditch_t >= 0.0 and not w.ditch_down:
			sizes.append(w.player_sprite.scale.x)
		if t_splash < 0.0 and w.sfx_log.has("splash"):
			t_splash = t
			lives_at_splash = w.state.lives
			prog_splash = w.state.world_progress
		if t_boom < 0.0 and w.sfx_log.has("crash"):
			t_boom = t
		if t_back < 0.0 and w.state.status == RunState.Status.ACTIVE:
			t_back = t
	f += check(glide_ok, "out of fuel: the engine sputters out and the plane starts to glide down")
	f += check(sizes.size() > 0 and sizes[0] >= 0.99 and sizes[-1] < 0.8 and prog_splash > prog0 + 100.0,
		"the plane shrinks as it loses height (%.1f -> %.1f) and drifts on down the river" % [sizes[0] if sizes.size() > 0 else 0.0, sizes[-1] if sizes.size() > 0 else 0.0])
	f += check(absf(t_splash - 2.5) < 0.05 and lives_at_splash == lives0,
		"it hits the water with a splash 2.5 s after the engine dies (%.2f s), the life not lost yet" % t_splash)
	f += check(t_boom > t_splash and t_boom - t_splash < 1.0 and w.state.lives == lives0 - 1,
		"then it blows up (%.2f s) and a life is lost" % t_boom)
	f += check(t_back >= 4.0 and t_back <= 5.0, "the plane is back at its checkpoint %.2f s after running dry" % t_back)
	f += check(w.player_sprite.scale == Vector2.ONE and w.ditch_t < 0.0, "full size again after the respawn")
	# The plane used to stay invisible after an out-of-fuel respawn
	# (ditch_down was never cleared). Fly on past the respawn blink.
	var shown := 0
	var shadow_shown := 0
	for i in int((tuning.invuln_time + 1.0) / DT):
		w.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false})
		if w.player_sprite.visible:
			shown += 1
		if w.player_shadow.visible:
			shadow_shown += 1
	f += check(not w.ditch_down and w.player_sprite.visible and w.player_shadow.visible and shown > 0 and shadow_shown > 0,
		"the plane and its shadow are visible again after the out-of-fuel respawn (%d / %d frames)" % [shown, shadow_shown])
	w.free()

	# Damage warning when you come back on your last plane.
	w = _world("green_valley", tuning)
	w.state.lives = 2
	w._crash("TEST")
	w.sfx_log.clear()
	w._respawn()
	f += check(w.sfx_log.has("damage") and w.message == "LAST PLANE!", "back up on the last plane: damage warning and LAST PLANE!")
	w.free()
	return f
