extends RefCounted
## 0.14.0: day, night and fog flights. The conditions change only the
## picture: the same flight plays out the same in all three.

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const Conditions = preload("res://scripts/gameplay/conditions.gd")
const ConditionsFX = preload("res://scripts/gameplay/conditions_fx.gd")

const DT := 1.0 / 60.0
const TEST_PATH := "user://test_settings_014.cfg"


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	f += check(Conditions.from_key("night") == Conditions.NIGHT and Conditions.from_key("FOG") == Conditions.FOG \
		and Conditions.from_key("day") == Conditions.DAY and Conditions.from_key("rain") == -1, "--conditions=day / night / fog")

	var tuning = load("res://data/balance/flight_tuning.tres")
	var course = load("res://data/courses/green_valley.tres")
	var geo = CourseGenerator.generate(course)
	var results := []
	for mode in [Conditions.DAY, Conditions.NIGHT, Conditions.FOG]:
		var w := _world(course, geo, tuning, mode)
		var nm: String = Conditions.name_of(mode)
		if mode == Conditions.DAY:
			f += check(w.conditions_fx == null, "DAY: nothing is added to the picture")
		elif mode == Conditions.NIGHT:
			var fx = w.conditions_fx
			f += check(fx != null and fx.overlay != null and fx.overlay.texture.get_size() == Vector2(320, 320),
				"NIGHT: a darkness overlay with the headlight, following the plane")
			f += check(fx.glows.size() == w.enemy_bullets.size() + w.bullets.size() + w.explosions.size() + w.fuel_gates.size() + w.powerups.size() + 1,
				"NIGHT: every shot, explosion, fuel pad, pod and the muzzle flash glows (%d glows)" % fx.glows.size())
		else:
			var fx2 = w.conditions_fx
			f += check(fx2 != null and fx2.overlay != null and fx2.banks != null, "FOG: a haze overlay and drifting fog banks")
		# Fly the same stretch on autopilot.
		w.jump_to(11000.0)
		var t := 0.0
		for i in 60 * 8:
			w.step(DT, w.autopilot_input(t))
			t += DT
		results.append([int(w.state.world_progress), w.state.score, w.state.lives, w.state.shots_fired])
		if mode == Conditions.NIGHT:
			var o: Sprite2D = w.conditions_fx.overlay
			f += check(o.position.distance_to(w.player_sprite.position + Vector2(0, -6)) < 1.0, "NIGHT: the headlight stays on the plane")
		if mode == Conditions.FOG:
			var h: Sprite2D = w.conditions_fx.overlay
			f += check(absf(h.position.y + ConditionsFX.HAZE_H - w.player_sprite.position.y) < 1.0, "FOG: the haze stays clear round the plane at any throttle")
		w.free()
	f += check(results[0] == results[1] and results[0] == results[2], "the same flight plays out the same by day, night and in fog %s" % [results])

	# The haze is clear close ahead of the plane and thick far ahead.
	var haze: Image = ConditionsFX.haze_texture().get_image()
	var near := haze.get_pixel(40, ConditionsFX.HAZE_H / 2 - 4).a
	var far := haze.get_pixel(40, ConditionsFX.HAZE_H / 2 - 110).a
	f += check(near < 0.15 and far > 0.8, "fog: clear just ahead (%.2f), thick 220 px ahead (%.2f)" % [near, far])

	# The choice is saved; the benchmark and the demo fly by day.
	var real_path: String = Settings.path
	var real_cond: int = Settings.conditions
	Settings.path = TEST_PATH
	Settings.conditions = Conditions.FOG
	Settings.save()
	Settings.conditions = 0
	Settings.load_from(TEST_PATH)
	f += check(Settings.conditions == Conditions.FOG, "the day / night / fog choice is saved")
	var was_bench: bool = App.bench
	var was_over: int = App.conditions_override
	App.conditions_override = -1
	App.bench = false
	var chosen: int = App.conditions()
	App.bench = true
	var bench_mode: int = App.conditions()
	App.bench = was_bench
	App.conditions_override = was_over
	f += check(chosen == Conditions.FOG and bench_mode == Conditions.DAY, "games fly in the chosen conditions; the benchmark by day")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH))
	Settings.path = real_path
	Settings.load_from(real_path)
	Settings.conditions = real_cond
	return f


static func _world(course, geo, tuning, mode: int) -> RunWorld:
	var w := RunWorld.new()
	w.setup(course, geo, tuning, 1, 1)
	w.conditions = mode
	w.debug_draw = false
	w.sound_enabled = false
	w.god_mode = true
	w._ready()
	w.state.status = RunState.Status.ACTIVE
	return w
