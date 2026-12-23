extends Node2D
## What the two flight screens share: solo_flight.gd (one pilot) and
## river_race.gd (two pilots, split screen) both extend this.
##
## It loads the chosen course once, builds a 320x256 SubViewport with its
## own RunWorld for each pilot, and runs the parts of the screen that work
## the same for one or two players: the pause menu (with its OPTIONS page),
## the results menu, engine sounds and music, the debug overlay toggle and
## the benchmark readout. Each screen keeps its own HUD, records, initials
## entry and river reports.

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const InitialsEntry = preload("res://scripts/ui/initials_entry.gd")
const RiverReport = preload("res://scripts/ui/river_report.gd")
const PauseOptions = preload("res://scripts/ui/pause_options.gd")

const TUNING_PATH := "res://data/balance/flight_tuning.tres"
const VIEW_SIZE := Vector2i(320, 256)

## Menus. Each screen fills these in (shorter in a championship: each river
## is flown once, so there is no retry or course select; QUIT TO MENU keeps
## the championship and the river is flown again when it is continued).
var PAUSE_ITEMS := []
var RESULT_ITEMS := []

var course_report := {}

var paused := false
## Why the game paused itself ("" when a player paused).
var pause_note := ""
var pause_index := 0
## 0.13.0: the pause menu's OPTIONS page while it is open (else null).
var pause_options: PauseOptions = null
var result_index := 0
var autopilot := false
var sim_time := 0.0
var _sting_played := false

# Benchmark bookkeeping.
var _bench_elapsed := 0.0
var _bench_frames := 0
var _bench_window_frames := 0
var _bench_window_time := 0.0
var _bench_worst_dt := 0.0
var _bench_window_worst := 0.0


## Every pilot's world, P1 first. Each screen gives its own.
func all_worlds() -> Array:
	return []


## The shorter menus of a championship.
func _use_championship_menus() -> void:
	if App.championship != null:
		PAUSE_ITEMS = ["RESUME", "OPTIONS", "QUIT TO MENU"]
		RESULT_ITEMS = ["CONTINUE", "HIGH SCORES"]


## The flight tuning for this game's level, and the chosen course (the first
## river if it is missing) with its geometry and this game's enemy layout.
## Returns [course, geo, tuning]; course_report holds the course check.
func _load_course() -> Array:
	var tuning = App.tuning_for_game(load(TUNING_PATH))  # 0.10.0: per difficulty
	var course = load(App.course_path)
	if course == null:
		push_warning("[course] %s not found, using %s" % [App.course_path, App.COURSES[0]])
		App.course_path = App.COURSES[0]
		course = load(App.course_path)
	var geo = CourseGenerator.generate(course)
	course = App.layout_for(course, geo)  # 0.6.0: fresh enemy spots every game
	course_report = geo.validate(course.max_bank_slope, course.min_half_width, course.bank_margin)
	return [course, geo, tuning]


## A pixel-snapped 320x256 view at `pos` on the 640x360 canvas.
func _add_view(pos: Vector2) -> SubViewport:
	var container := SubViewportContainer.new()
	container.stretch = false
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	container.position = pos
	container.size = Vector2(VIEW_SIZE)

	var vp := SubViewport.new()
	vp.size = VIEW_SIZE
	vp.snap_2d_transforms_to_pixel = true
	vp.snap_2d_vertices_to_pixel = true
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(vp)
	return vp


## Player `player`'s world inside `vp`. Every pilot gets the same course
## definition and geometry but a separate mutable world.
func _add_world(vp: SubViewport, course, geo, tuning, player: int) -> RunWorld:
	var w := RunWorld.new()
	w.setup(course, geo, tuning, player, App.difficulty())
	w.conditions = App.conditions()  # 0.14.0: day, night or fog
	w.debug_draw = App.debug_overlay
	w.god_mode = App.bench
	vp.add_child(w)
	if App.start_at > 0.0:
		w.jump_to(App.start_at)
	return w


static func _any_pressed(actions: Array) -> bool:
	for a in actions:
		if Input.is_action_just_pressed(a):
			return true
	return false


func _toggle_debug(actions: Array) -> void:
	if _any_pressed(actions):
		App.debug_overlay = not App.debug_overlay
		for w in all_worlds():
			w.debug_draw = App.debug_overlay


## The pause menu, or its OPTIONS page while that is open. `unpause` are
## the actions (besides ui_cancel) that resume the game.
func _update_pause_menu(unpause: Array) -> void:
	if pause_options != null:
		pause_options.update()
		if pause_options.closed:
			pause_options = null
		return
	if Input.is_action_just_pressed("ui_up"):
		pause_index = (pause_index + PAUSE_ITEMS.size() - 1) % PAUSE_ITEMS.size()
	elif Input.is_action_just_pressed("ui_down"):
		pause_index = (pause_index + 1) % PAUSE_ITEMS.size()
	elif _any_pressed(unpause) or Input.is_action_just_pressed("ui_cancel"):
		paused = false
		Sound.play("unpause")
	elif Input.is_action_just_pressed("ui_accept"):
		match PAUSE_ITEMS[pause_index]:
			"RESUME":
				paused = false
				Sound.play("unpause")
			"OPTIONS":
				pause_options = PauseOptions.new()
				Sound.play("select")
			"RESTART", "RESTART RACE":
				restart()
			"COURSE SELECT":
				App.goto(App.COURSE_SELECT_SCENE)
			"QUIT TO MENU":
				App.goto(App.MENU_SCENE)


## The results menu: `prev` and `next` move the selection, `accept` picks
## it, and ui_cancel leaves (back to the championship or the river select).
func _update_result_menu(prev: Array, next: Array, accept: Array) -> void:
	if _any_pressed(prev):
		result_index = (result_index + RESULT_ITEMS.size() - 1) % RESULT_ITEMS.size()
	elif _any_pressed(next):
		result_index = (result_index + 1) % RESULT_ITEMS.size()
	elif _any_pressed(accept):
		_result_action(RESULT_ITEMS[result_index])
	elif Input.is_action_just_pressed("ui_cancel"):
		_result_action("CONTINUE" if App.championship != null else "COURSE SELECT")


func _result_action(item: String) -> void:
	var back := App.CHAMPIONSHIP_SCENE if App.championship != null else App.COURSE_SELECT_SCENE
	match item:
		"RETRY", "REMATCH":
			restart()
		"COURSE SELECT":
			App.goto(App.COURSE_SELECT_SCENE)
		"HIGH SCORES":
			App.show_high_scores(_board(), _shown_hiscore_rank(), back)
		"MAIN MENU":
			App.goto(App.MENU_SCENE)
		"CONTINUE":
			App.goto(App.CHAMPIONSHIP_SCENE)


## This river's high-score table for this game's level.
func _board() -> String:
	var w: RunWorld = all_worlds()[0]
	return Records.board_for(w.course.id, w.course.version, w.state.difficulty)


## The place the HIGH SCORES page highlights (-1: none).
func _shown_hiscore_rank() -> int:
	return -1


## Engine drones while each plane flies; the River Assault loop from GO, and
## once every pilot is done the mission completed sting if anyone finished
## the river, else mission failed.
func _update_sound() -> void:
	var worlds := all_worlds()
	var states := []
	for p in worlds.size():
		var st: RunState = worlds[p].state
		var flying := st.status == RunState.Status.ACTIVE or st.status == RunState.Status.READY
		Sound.set_engine(p + 1, flying and worlds[p].player_alive and not paused, st.throttle)
		states.append(st)
	if states[0].status != RunState.Status.READY and not _sting_played:
		Sound.play_music("assault")
	var all_done := true
	var anyone_finished := false
	for st: RunState in states:
		all_done = all_done and st.is_finished()
		anyone_finished = anyone_finished or st.status == RunState.Status.COMPLETE
	if all_done and not _sting_played:
		_sting_played = true
		Sound.play_music("completed" if anyone_finished else "failed")


func restart() -> void:
	get_tree().call_deferred("reload_current_scene")


## The benchmark's progress readout (every 5 s), after the frame rate.
func _bench_progress() -> String:
	return ""


## What the benchmark's last line calls the run ("" for solo).
func _bench_label() -> String:
	return ""


## Any more lines when the benchmark ends.
func _bench_finished() -> void:
	pass


func _bench_tick(delta: float) -> void:
	_bench_elapsed += delta
	_bench_frames += 1
	_bench_window_frames += 1
	_bench_window_time += delta
	if _bench_elapsed > 1.0:
		_bench_worst_dt = maxf(_bench_worst_dt, delta)
		_bench_window_worst = maxf(_bench_window_worst, delta)
	if _bench_window_time >= 5.0:
		print("[bench] t=%3ds  avg %.1f fps  worst frame %.1f ms  %s" % [
			int(_bench_elapsed), _bench_window_frames / _bench_window_time,
			_bench_window_worst * 1000.0, _bench_progress()])
		print("[bench]        cpu %.1f ms/frame, %d draw calls" % [
			Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
			int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))])
		_bench_window_frames = 0
		_bench_window_time = 0.0
		_bench_window_worst = 0.0
	if _bench_elapsed >= App.bench_seconds:
		print("[bench] DONE %s%.0f s, %d frames, average %.1f fps, worst frame %.1f ms, window %s, scale x%d" % [
			_bench_label(), _bench_elapsed, _bench_frames, _bench_frames / _bench_elapsed, _bench_worst_dt * 1000.0,
			DisplayServer.window_get_size(), App.integer_scale()])
		_bench_finished()
		App.quit()
