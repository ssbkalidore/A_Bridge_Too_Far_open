extends RefCounted
## 0.10.0 difficulty levels (scripts/gameplay/difficulty.gd): enemy counts,
## fuel burn, enemy shot speed, records kept per level, and the setting.

const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const Shuffler = preload("res://scripts/generation/encounter_shuffler.gd")
const Difficulty = preload("res://scripts/gameplay/difficulty.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const Championship = preload("res://scripts/gameplay/championship.gd")

const COURSES := ["green_valley", "redstone_gorge", "blackwater_marsh", "frostfall_river", "iron_harbor", "ember_basin", "emerald_delta", "cascade_pass"]


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func _counts(enc: Array) -> Dictionary:
	var out := {}
	for e in enc:
		var k := "cross" if Difficulty.is_crossing(e) else String(e.get("type", "boat"))
		out[k] = int(out.get(k, 0)) + 1
	return out


## Gunboats, helicopters, jets (diving and crossing) and shore guns.
static func _shooter_total(c: Dictionary) -> int:
	var n := 0
	for k in Difficulty.SHOOTER_KINDS:
		n += int(c.get(k, 0))
	return n + int(c.get("cross", 0))


static func _enemy_total(c: Dictionary) -> int:
	var n := 0
	for k in Difficulty.ENEMY_KINDS:
		n += int(c.get(k, 0))
	return n


static func run() -> int:
	var f := 0
	var tuning = load("res://data/balance/flight_tuning.tres")
	for id in COURSES:
		var course = load("res://data/courses/%s.tres" % id)
		var geo = CourseGenerator.generate(course)
		var base := _counts(course.encounters)
		var easy = Difficulty.adjusted(course, geo, Difficulty.EASY)
		var hard = Difficulty.adjusted(course, geo, Difficulty.HARD)
		var normal = Difficulty.adjusted(course, geo, Difficulty.NORMAL)
		var cn := _counts(normal.encounters)
		var base_nc := base.duplicate()
		base_nc.erase("cross")
		var cn_nc := cn.duplicate()
		cn_nc.erase("cross")
		f += check(cn_nc == base_nc, "%s: Normal is the river as authored, apart from crossing jets" % id)
		var ce := _counts(easy.encounters)
		var ch := _counts(hard.encounters)
		f += check(int(ce.get("cross", 0)) == 4 and int(cn.get("cross", 0)) == 5 and int(ch.get("cross", 0)) == 5,
			"%s: crossing jets: 4 on Easy, 5 on Normal and Hard (authored %d)" % [id, int(base.get("cross", 0))])
		var exact := true
		for k in base:
			if k == "cross":
				continue
			var want_e: int = Difficulty.scaled_count(int(base[k]), Difficulty.EASY) if k in Difficulty.ENEMY_KINDS else int(base[k])
			var want_h: int = int(base[k])
			if k in Difficulty.SHOOTER_KINDS:
				want_h = roundi(int(base[k]) * 1.15)
			if int(ce.get(k, 0)) != want_e or int(ch.get(k, 0)) != want_h:
				exact = false
				print("    %s %s: easy %d (want %d), hard %d (want %d)" % [id, k, int(ce.get(k, 0)), want_e, int(ch.get(k, 0)), want_h])
		f += check(exact, "%s: every enemy type x0.85 on Easy; shooters x1.15 on Hard, boats and barges as Normal; floes, piers, power-ups unchanged" % id)
		var nb := _enemy_total(base)
		var pe := 100.0 * (_enemy_total(ce) - nb) / nb
		var ph := 100.0 * (_enemy_total(ch) - nb) / nb
		print("    %s enemies: easy %d, normal %d, hard %d (%.0f%%, +%.0f%%)" % [id, _enemy_total(ce), nb, _enemy_total(ch), pe, ph])
		var ns := _shooter_total(base)
		var hs := _shooter_total(ch)
		var psh := 100.0 * (hs - ns) / ns
		print("    %s shooters: normal %d, hard %d (+%.0f%%)" % [id, ns, hs, psh])
		f += check(pe <= -13.0 and pe >= -17.0, "%s: about 15%% fewer enemies on Easy" % id)
		f += check(psh >= 12.0 and psh <= 18.0, "%s: about 15%% more shooters on Hard" % id)
		# Added enemies keep the fairness rules: not in the launch stretch,
		# final approach, on bridges, islands or fuel pads.
		var zones: Array = Shuffler._zones(course, geo, [])
		var bad := 0
		var orig := {}
		for e in course.encounters:
			orig["%s@%.1f" % [e["type"], float(e["progress"])]] = true
		for e in hard.encounters:
			if orig.has("%s@%.1f" % [e["type"], float(e["progress"])]):
				continue
			var p := float(e["progress"])
			if Shuffler._in_zones(p, zones) or p < course.launch_length_px + 600.0:
				bad += 1
		f += check(bad == 0, "%s: added Hard enemies sit in open river (%d misplaced)" % [id, bad])
		# Random layouts spread the new set as usual and keep the counts.
		var sh: Array = Shuffler.shuffle_encounters(hard, geo, 77)
		f += check(_counts(sh) == ch, "%s: a random Hard layout keeps the Hard counts" % id)
		var se: Array = Shuffler.shuffle_encounters(easy, geo, 77)
		f += check(_counts(se) == ce, "%s: a random Easy layout keeps the Easy counts" % id)
		# The world builds every encounter.
		var w := RunWorld.new()
		w.setup(hard, geo, Difficulty.tuning_for(tuning, Difficulty.HARD), 1, Difficulty.HARD)
		w._build_entities()
		var built := 0
		for e in w.enemies:
			if e.kind in Difficulty.ENEMY_KINDS:
				built += 1
		f += check(built == _enemy_total(ch) + 5, "%s: the Hard world builds all %d enemies" % [id, _enemy_total(ch) + 5])
		w.free()

	# Tuning per level.
	var te = Difficulty.tuning_for(tuning, Difficulty.EASY)
	var th = Difficulty.tuning_for(tuning, Difficulty.HARD)
	f += check(Difficulty.tuning_for(tuning, Difficulty.NORMAL) == tuning, "Normal uses the shared tuning")
	f += check(absf(te.fuel_drain_min - tuning.fuel_drain_min * 0.9) < 0.001 and absf(te.fuel_drain_max - tuning.fuel_drain_max * 0.9) < 0.001,
		"Easy burns 10%% less fuel (%.1f-%.1f %%/min)" % [te.fuel_drain_min, te.fuel_drain_max])
	f += check(te.enemy_bullet_speed == tuning.enemy_bullet_speed, "Easy enemy shots at normal speed")
	f += check(absf(th.enemy_bullet_speed - tuning.enemy_bullet_speed * 1.2) < 0.001, "Hard enemy shots 20%% faster (base %.0f px/s)" % th.enemy_bullet_speed)
	f += check(th.fuel_drain_max == tuning.fuel_drain_max, "Hard burns fuel at the normal rate")
	f += check(tuning.enemy_bullet_speed == 75.0 and tuning.fuel_drain_max == 52.8, "the shared tuning is untouched")

	# Every kind of enemy shot is 20% faster on Hard.
	var course = load("res://data/courses/green_valley_proto.tres")
	var geo = CourseGenerator.generate(course)
	for look in ["missile_heli", "missile_jet", "shell", "flak"]:
		var speeds := []
		for t in [tuning, th]:
			var w := RunWorld.new()
			w.setup(course, geo, t, 1)
			w.sound_enabled = false
			w._ready()
			w._fire_enemy(Vector2(160, -400), Vector2(160, -200), look, "missile")
			for b in w.enemy_bullets:
				if b.active:
					speeds.append(b.vel.length())
			w.free()
		f += check(speeds.size() == 2 and absf(speeds[1] / speeds[0] - 1.2) < 0.001, "Hard: %s flies 20%% faster (%.1f -> %.1f px/s)" % [look, speeds[0], speeds[1]])

	# Records and tables per level; Normal keeps the old section names.
	var Records = load("res://scripts/services/records.gd")
	f += check(Records.board_for("green_valley", 3) == "green_valley|v3" and Records.board_for("green_valley", 3, 1) == "green_valley|v3",
		"Normal tables keep their pre-0.10 names (old scores count as Normal)")
	f += check(Records.board_for("green_valley", 3, 0) == "green_valley|v3|easy" and Records.board_for("green_valley", 3, 2) == "green_valley|v3|hard",
		"Easy and Hard have their own tables")
	f += check(Records.championship_board(1) == "championship" and Records.championship_board(2) == "championship|hard", "championship tables per level")
	var rec = Records.new()
	var path := "user://test_difficulty_records.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	rec.load_from(path)
	var st := RunState.new()
	st.course_id = "test_course"
	st.course_version = 1
	st.course_hash = "h"
	st.difficulty = Difficulty.HARD
	st.status = RunState.Status.COMPLETE
	st.score = 5000
	st.elapsed_ms = 60000
	rec.submit(st)
	f += check(rec.get_record("test_course", 1, 2)["best_score"] == 5000 and rec.get_record("test_course", 1)["best_score"] == -1,
		"a Hard run sets Hard bests only")
	rec.add_hiscore(Records.board_for("test_course", 1, 2), "HRD", 5000)
	f += check(rec.hiscores(Records.board_for("test_course", 1, 2)).size() == 1 and rec.hiscores(Records.board_for("test_course", 1)).is_empty(),
		"a Hard score goes in the Hard table only")
	rec.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))

	# Championships remember their level.
	var c = Championship.new(1, Difficulty.HARD)
	var c2 = Championship.from_dict(c.to_dict())
	f += check(c2.difficulty == Difficulty.HARD, "a saved championship keeps its difficulty")
	f += check(Championship.from_dict({"players": 1, "rounds": []}).difficulty == Difficulty.NORMAL, "a championship saved before 0.10 is Normal")
	f += check(Difficulty.from_key("hard") == 2 and Difficulty.from_key("Easy") == 0 and Difficulty.from_key("x") == -1, "--difficulty names")
	return f
