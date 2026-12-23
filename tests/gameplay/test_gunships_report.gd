extends RefCounted
## 0.13.0: helicopter gunships at the lesser bridges (three hits, per
## difficulty), the river report (medals and stats), the pause menu's
## options page and the FPS counter setting, and the load screen.

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const Difficulty = preload("res://scripts/gameplay/difficulty.gd")
const RiverReport = preload("res://scripts/ui/river_report.gd")
const PauseOptions = preload("res://scripts/ui/pause_options.gd")
const LoadScreen = preload("res://scripts/ui/load_screen.gd")

const DT := 1.0 / 60.0
const TEST_PATH := "user://test_settings_013.cfg"


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	var base = load("res://data/balance/flight_tuning.tres")
	var course = load("res://data/courses/green_valley.tres")
	var geo = CourseGenerator.generate(course)
	var n_bridges: int = course.bridge_sites().size()

	# Gunships per level: at the lesser bridges only, never the final bridge.
	var counts := []
	var near_final := false
	var hp_ok := true
	for lvl in [Difficulty.EASY, Difficulty.NORMAL, Difficulty.HARD]:
		var w := _world(course, geo, Difficulty.tuning_for(base, lvl), lvl)
		var n := 0
		for e in w.enemies:
			if e.kind == "gunship":
				n += 1
				hp_ok = hp_ok and e.hp == 3
				near_final = near_final or e.bridge_p > course.final_bridge_progress - 1000.0
		counts.append(n)
		w.free()
	f += check(n_bridges == 2 and counts == [2, 2, 4], "gunships on Green Valley's 2 lesser bridges: Easy 2, Normal 2, Hard 4 (%s)" % [counts])
	# 0.26.0: on Hard the two at a bridge are 0.3 nm apart, the first one
	# met further down the river; the second is off screen when it appears.
	var hw := _world(course, geo, Difficulty.tuning_for(base, Difficulty.HARD), Difficulty.HARD)
	var pairs := {}
	for e in hw.enemies:
		if e.kind == "gunship":
			if not pairs.has(e.bridge_p):
				pairs[e.bridge_p] = []
			pairs[e.bridge_p].append(e)
	var staggered := pairs.size() == 2
	for bp in pairs:
		var pr: Array = pairs[bp]
		if pr.size() != 2:
			staggered = false
			continue
		var gap_spawn := absf(pr[1].spawn_progress - pr[0].spawn_progress)
		var gap_hold := absf(pr[1].hold_p - pr[0].hold_p)
		staggered = staggered and absf(base.nm(gap_spawn) - 0.3) < 0.001 and absf(base.nm(gap_hold) - 0.3) < 0.001 \
			and gap_spawn > RunWorld.VIEW_H and maxf(pr[0].hold_p, pr[1].hold_p) == bp - base.gunship_hold_gap
	hw.free()
	f += check(staggered, "Hard: the two gunships at each bridge wait and hold 0.3 nm apart, the nearer one at the bridge")
	f += check(not near_final, "no gunship at the final bridge (its gunboat guards it)")
	f += check(hp_ok, "every gunship takes 3 hits on every level")
	var proto = load("res://data/courses/green_valley_proto.tres")
	var pw := _world(proto, CourseGenerator.generate(proto), base, Difficulty.NORMAL)
	var any_proto := false
	for e in pw.enemies:
		any_proto = any_proto or e.kind == "gunship"
	f += check(not any_proto, "a river with no lesser bridges has no gunships")
	pw.free()
	var te = Difficulty.tuning_for(base, Difficulty.EASY)
	var th = Difficulty.tuning_for(base, Difficulty.HARD)
	f += check(te.gunship_rounds == 3 and base.gunship_rounds == 4 and th.gunship_rounds == 5, "rounds per pass: Easy 3, Normal 4, Hard 5")
	f += check(absf(base.gunship_move_speed - 101.25) < 0.01 and absf(base.gunship_rake_speed - 70.875) < 0.01,
		"0.14.3: gunships slide 101.25 px/s and rake 70.875 px/s (10% slower than 0.13.1)")
	f += check(te.gunship_pause > base.gunship_pause and base.gunship_pause > th.gunship_pause, "passes come further apart on Easy, closer on Hard")

	# Three hits bring one down, for gunship_score points.
	var w1 := _world(course, geo, base, Difficulty.NORMAL)
	var g = _first_gunship(w1)
	g.active = true
	var s0: int = w1.state.score
	w1._damage_enemy(g, 1, g.pos)
	w1._damage_enemy(g, 1, g.pos)
	var alive_after_two: bool = g.alive and g.flash > 0.0
	w1._damage_enemy(g, 1, g.pos)
	f += check(alive_after_two and not g.alive, "a gunship survives two hits (flashing) and goes down on the third")
	f += check(w1.state.score - s0 == base.gunship_score and int(w1.state.kills.get("gunship", 0)) == 1 \
		and int(w1.state.kill_points.get("gunship", 0)) == base.gunship_score, "it scores %d and the report counts it" % base.gunship_score)
	w1.free()

	# It backs off ahead of the plane, holds short of its bridge, strafes.
	for lvl in [Difficulty.EASY, Difficulty.NORMAL, Difficulty.HARD]:
		var t = Difficulty.tuning_for(base, lvl)
		var w := _world(course, geo, t, lvl)
		w.sfx_log = []
		var gs = _first_gunship(w)
		w.jump_to(gs.spawn_progress - 370.0)
		w.god_mode = true
		var past_hold := false
		var max_ahead_seen := -INF
		var rounds_first_pass := -1
		var straight := true
		var saw_pass := false
		for i in 60 * 12:
			w.step(DT, {"throttle": 0.0, "steer": 0.0})
			w.state.lateral_x = w.geo.center_at(w.state.world_progress)
			w.state.fuel = 100.0
			if not gs.alive:
				break
			past_hold = past_hold or -gs.pos.y > gs.hold_p + 0.5
			if gs.active and -gs.pos.y > gs.spawn_progress + 1.0:
				max_ahead_seen = maxf(max_ahead_seen, -gs.pos.y - w.state.world_progress)
			if gs.mode == 2:
				saw_pass = true
			if saw_pass and gs.mode == 0 and rounds_first_pass < 0:
				rounds_first_pass = w.sfx_log.count("gunship_gun")
			for b in w.enemy_bullets:
				if b.active and b.look == "bullet_enemy" and absf(b.vel.x) > 0.01:
					straight = false
			if w.state.world_progress > gs.bridge_p + 40.0:
				break
		var nm: String = Difficulty.name_of(lvl)
		f += check(not past_hold, "%s: the gunship never goes past its hold point in front of the bridge" % nm)
		f += check(rounds_first_pass >= t.gunship_rounds, "%s: a strafing pass fires %d rounds (%d counted)" % [nm, t.gunship_rounds, rounds_first_pass])
		f += check(straight, "%s: its rounds fly straight down the river (dodge sideways)" % nm)
		f += check(max_ahead_seen <= t.gunship_lead + 4.0, "%s: it keeps within %d px ahead of the plane while backing off" % [nm, int(t.gunship_lead)])
		w.free()

	# Run state bookkeeping for the report.
	var st := RunState.new()
	st.record_kill("boat", 100)
	st.record_kill("boat", 100)
	st.add_score(200)
	st.apply_crash(10000, 500)
	f += check(st.kills["boat"] == 2 and st.kill_points["boat"] == 200 and st.crash_points_lost == 200 and st.score == 0,
		"kills, points per kind, and points lost to a crash (only what the score had) are kept")

	# Medals.
	var m := RunState.new()
	m.status = RunState.Status.COMPLETE
	m.shots_fired = 40
	m.shots_hit = 20
	m.kills = {"bridge": 2, "gunship": 2, "boss": 1}
	var all6 := RiverReport.medals_for(m, {"bridge": 2, "gunship": 2})
	f += check(all6.size() == 6, "a flawless run wins all 6 medals (%s)" % [all6.keys()])
	m.lives_lost = 1
	m.shots_hit = 10
	m.kills = {"bridge": 1, "gunship": 2}
	var some := RiverReport.medals_for(m, {"bridge": 2, "gunship": 2})
	f += check(some.has("cleared") and some.has("gunships") and not some.has("untouchable") and not some.has("sharpshooter") \
		and not some.has("bridges") and not some.has("big_game"), "medals follow their rules (%s)" % [some.keys()])
	var failed := RunState.new()
	failed.status = RunState.Status.FAILED
	f += check(not RiverReport.medals_for(failed, {"gunship": 0}).has("gunships"), "no Gunship Ace on a river without gunships")

	# A report built from a finished world, and how A works on it.
	var w2 := _world(course, geo, base, Difficulty.NORMAL)
	w2.state.status = RunState.Status.COMPLETE
	w2.state.record_kill("gunship", 400)
	w2.chaff = 3
	w2.bombs = 1
	var rep := RiverReport.new(w2)
	var kinds := []
	for row in rep.rows:
		kinds.append(row[0])
	var gun_row: Array = rep.rows[kinds.find("gunship")] if kinds.has("gunship") else []
	f += check(kinds.has("boat") and kinds.has("final_bridge") and gun_row.size() == 4 and gun_row[1] == 1 and gun_row[2] == 2 and gun_row[3] == 400,
		"the report lists each kind as destroyed / in the river / points (gunships %s)" % [gun_row])
	f += check(rep.chaff_left == 3 and rep.bombs_left == 1, "it shows the chaff and bombs left over")

	# 0.15.0 leftover bonus: paid when the final bridge goes down.
	f += check(RunWorld.leftover_chaff_value(base, Difficulty.EASY) == 50 and RunWorld.leftover_chaff_value(base, Difficulty.NORMAL) == 100 \
		and RunWorld.leftover_chaff_value(base, Difficulty.HARD) == 200, "one chaff left is worth 50 Easy, 100 Normal, 200 Hard (a full load is 400 on every level)")
	var w3 := _world(course, geo, base, Difficulty.NORMAL)
	w3.state.status = RunState.Status.ACTIVE
	w3.chaff = 3
	w3.bombs = 2
	w3.bridge_hp = 1
	var before: int = w3.state.score
	w3._hit_bridge(Vector2(160, w3.bridge_y()))
	var expect_bonus: int = 3 * 100 + 2 * base.bomb_bonus
	f += check(w3.chaff_bonus_awarded == 300 and w3.bomb_bonus_awarded == 2 * base.bomb_bonus \
		and w3.state.score == before + base.final_bridge_score + w3.completion_bonus_awarded + expect_bonus,
		"clearing the river pays %d for 3 chaff and 2 bombs left, on top of the completion bonus" % expect_bonus)
	var rep3 := RiverReport.new(w3)
	f += check(rep3.chaff_bonus == 300 and rep3.bomb_bonus == expect_bonus - 300 and rep3.chaff_each == 100 and rep3.bomb_each == base.bomb_bonus \
		and rep3._left_text(3, 100) == "3 X 100", "the report lists the chaff and bombs left as line items with their points")
	w3.free()
	var w4 := _world(course, geo, base, Difficulty.NORMAL)
	w4.state.status = RunState.Status.FAILED
	w4.chaff = 4
	w4.bombs = 3
	var rep4 := RiverReport.new(w4)
	f += check(rep4.chaff_bonus == 0 and rep4.bomb_bonus == 0 and rep4._left_text(4, 100) == "4", "no leftover bonus when the river isn't cleared")
	w4.free()
	rep.press()
	var shown_all := rep.revealed() and not rep.closed
	rep.press()
	f += check(shown_all and rep.closed, "A shows the whole report at once, then A again closes it")
	w2.free()

	# Pause menu options and the FPS counter setting.
	var real_path: String = Settings.path
	var real_fps: bool = Settings.show_fps
	Settings.path = TEST_PATH
	var po := PauseOptions.new()
	Settings.show_fps = false
	po.activate("show_fps")
	var on: bool = Settings.show_fps
	Settings.load_from(TEST_PATH)
	f += check(on and Settings.show_fps, "SHOW FPS in the pause options turns the counter on and is saved")
	po.activate("controls")
	var on_controls := po.page == "controls"
	po.activate("back")
	f += check(on_controls and po.closed, "the pause options open a controls page and BACK closes them")
	f += check(PauseOptions.ITEMS.has("music") and PauseOptions.ITEMS.has("effects"), "the pause options have music and effects volume")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Settings.path = real_path
	Settings.load_from(real_path)
	Settings.show_fps = real_fps
	var SoloFlight = load("res://scripts/gameplay/solo_flight.gd")
	var RiverRace = load("res://scripts/gameplay/river_race.gd")
	f += check(SoloFlight.new().PAUSE_ITEMS.has("OPTIONS") and RiverRace.new().PAUSE_ITEMS.has("OPTIONS"), "OPTIONS is on the solo and race pause menus")

	# Load screen.
	f += check(ProjectSettings.get_setting("application/run/main_scene") == "res://scenes/menus/load_screen.tscn", "the game starts on the load screen")
	f += check(LoadScreen.SHOW_TIME == 7.0, "it shows for 7 seconds unless a key or button is pressed")
	var pic: Texture2D = LoadScreen.load_picture()
	f += check(pic != null and pic.get_size() == Vector2(1920, 1080), "the placeholder picture loads straight from the file (1920 x 1080)")

	# Art and sound.
	var need := ["gunship", "gunship_tell", "gunship_hit", "gunship_shadow", "gunship_rotor_0", "gunship_rotor_3"]
	var missing := []
	for n in need:
		if Sprites.get_tex(n) == null:
			missing.append(n)
	f += check(missing.is_empty(), "gunship sprites are in the atlas %s" % ("" if missing.is_empty() else str(missing)))
	f += check(Sound.SFX.has("gunship_gun") and Sound.SFX.has("medal") and Sound.SFX.has("tally") \
		and FileAccess.file_exists("res://assets/audio/gunship_gun.pcm") and FileAccess.file_exists("res://assets/audio/medal.pcm"),
		"the gunship gun, medal chime and tally tick sounds are there")
	return f


static func _first_gunship(w: RunWorld):
	for e in w.enemies:
		if e.kind == "gunship":
			return e
	return null


static func _world(course, geo, tuning, level: int) -> RunWorld:
	var w := RunWorld.new()
	w.setup(course, geo, tuning, 1, level)
	w.debug_draw = false
	w.sound_enabled = false
	w._ready()
	w.state.status = RunState.Status.ACTIVE
	return w
