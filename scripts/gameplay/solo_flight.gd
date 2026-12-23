extends "res://scripts/gameplay/flight_screen.gd"
## Solo flight coordinator (the one-player game; 0.26.2: was
## flight_prototype.gd).
##
## Builds the chosen course (App.course_path) once from its definition,
## creates one RunWorld inside a 320x256 SubViewport placed on the 640x360
## canvas, and drives it with a fixed timestep. When the run ends it saves
## the result to Records and shows the results menu. The two-player version
## is river_race.gd; what both share is in flight_screen.gd.

const FlightHUD = preload("res://scripts/ui/flight_hud.gd")

const VIEW_POS := Vector2(160, 8)
## Seconds after the run ends before the results panel appears.
const RESULTS_DELAY := 1.2

var world: RunWorld
var hud: FlightHUD
var viewport: SubViewport

## Filled once the finished run has been saved (see Records.submit).
var records_result := {}
## 0.7.0: three-initial entry when the run makes the river's top ten
## (null when it doesn't, or once the initials are saved).
var entry: InitialsEntry = null
## Where the run landed in the high-score table (-1: not in it).
var hiscore_rank := -1
## 0.13.0: the river report (medals and stats), shown first when the run
## ends; null until then, and in the attract demo.
var report: RiverReport = null
## 0.27.0: the gamepad the pilot last used (-1: the keyboard, or nothing
## pressed yet). Only unplugging that pad pauses the flight, so a spare pad
## being switched off doesn't pause someone flying on another one or on the
## keyboard.
var flying_pad := -1


func _init() -> void:
	PAUSE_ITEMS = ["RESUME", "OPTIONS", "RESTART", "COURSE SELECT", "QUIT TO MENU"]
	RESULT_ITEMS = ["RETRY", "COURSE SELECT", "HIGH SCORES", "MAIN MENU"]


func all_worlds() -> Array:
	return [world]


func _ready() -> void:
	_use_championship_menus()
	App.two_player = false
	InputSetup.set_solo(true)
	var loaded := _load_course()
	var course = loaded[0]
	var geo = loaded[1]
	var tuning = loaded[2]
	print("[course] %s v%d seed %d hash %s valid=%s worst_slope=%.2f narrowest=%.0f" % [
		course.id, course.version, course.course_seed, geo.course_hash(), course_report["ok"],
		course_report["worst_bank_slope"], course_report["narrowest_half_width"] * 2.0])

	autopilot = App.autopilot
	viewport = _add_view(VIEW_POS)
	world = _add_world(viewport, course, geo, tuning, 1)
	if App.start_at <= 0.0 and App.attract:
		# 0.9.0 attract demo: silent, from a random checkpoint, no countdown.
		world.sound_enabled = false
		var spacing: float = course.checkpoint_spacing
		var last := maxi(1, int((course.final_bridge_progress - 2000.0) / maxf(1.0, spacing)))
		world.jump_to(spacing * randi_range(1, last))
		world.state_timer = 0.01

	# Crash recovery for the controls: an unplugged pad pauses the flight.
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	hud = FlightHUD.new()
	hud.coordinator = self
	add_child(hud)
	# 0.17.0: one river track for every river. The menu music fades during
	# the countdown and the River Assault loop starts at GO (_update_sound).
	# The attract demo has no countdown, so its music starts straight away.
	if App.attract:
		Sound.play_music("assault")
	else:
		Sound.fade_out_music()


func _exit_tree() -> void:
	Sound.stop_engines()
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if connected or paused or world.state.is_finished() or autopilot:
		return
	if device != flying_pad:
		return
	flying_pad = -1
	paused = true
	pause_index = 0
	pause_note = "CONTROLLER UNPLUGGED"
	Sound.play("pause")


func _input(event: InputEvent) -> void:
	if App.attract and App.is_activity(event):
		get_viewport().set_input_as_handled()
		App.end_attract()
		return
	if App.is_activity(event):
		if event is InputEventJoypadButton or event is InputEventJoypadMotion:
			flying_pad = event.device
		elif event is InputEventKey:
			flying_pad = -1


func _physics_process(delta: float) -> void:
	if paused:
		return
	sim_time += delta
	var inp: Dictionary
	if autopilot:
		inp = world.autopilot_input(sim_time)
	else:
		inp = InputSetup.read_flight(1)
	world.step(delta, inp)


func _process(delta: float) -> void:
	if App.bench:
		_bench_tick(delta)
	if App.attract:
		# The demo runs its time (or until the run ends), then the tables.
		if sim_time >= App.ATTRACT_DEMO or (world.state.is_finished() and world.finished_time > 2.5):
			App.attract = true
			App.attract_next()
			set_process(false)
		hud.queue_redraw()
		return

	_update_sound()

	_toggle_debug(["p1_debug"])

	if world.state.is_finished() and records_result.is_empty() and not autopilot and not world.god_mode and App.start_at <= 0.0:
		records_result = Records.submit(world.state)
		print("[records] %s: %s, time %s, score %d, new best time %s, new best score %s" % [
			world.course.id, world.state.fail_reason if world.state.fail_reason != "" else "COMPLETE",
			RunState.format_time(world.state.total_time_ms()), world.state.score,
			records_result["new_time"], records_result["new_score"]])
		if App.championship != null:
			App.record_championship_round([App.Championship.result_from(world.state)])
		var rank := Records.hiscore_rank(_board(), world.state.score, world.state.course_hash)
		if rank >= 0:
			entry = InitialsEntry.new(1, rank, world.state.score, Records.last_initials(1))
			entry.use_ui_actions = true

	if world.state.is_finished() and report == null and not App.attract:
		report = RiverReport.new(world)
	if report_open() and world.finished_time > RESULTS_DELAY:
		report.update(delta)
		if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("p1_fire") or Input.is_action_just_pressed("ui_cancel"):
			report.press()
			Sound.play("select")
		hud.queue_redraw()
		return

	if entry != null and world.finished_time > RESULTS_DELAY:
		if entry.anim == 0.0:
			Sound.fade_out_music()  # 0.17.0: no music while entering initials
		entry.update(delta)
		if entry.done:
			_save_hiscore()
		hud.queue_redraw()
		return

	if world.state.is_finished() and world.finished_time > RESULTS_DELAY:
		_update_result_menu(["ui_up"], ["ui_down"], ["ui_accept", "p1_fire"])
	elif paused:
		_update_pause_menu(["p1_pause"])
	elif Input.is_action_just_pressed("p1_pause") and not world.state.is_finished():
		paused = true
		pause_index = 0
		pause_note = ""
		Sound.play("pause")
	hud.queue_redraw()


## True while the river report is on screen (it comes before the initials
## entry and the results).
func report_open() -> bool:
	return report != null and not report.closed


func _shown_hiscore_rank() -> int:
	return hiscore_rank


func _save_hiscore() -> void:
	var st: RunState = world.state
	var initials := entry.initials()
	Records.set_last_initials(1, initials)
	hiscore_rank = Records.add_hiscore(_board(), initials,
		st.score, st.total_time_ms() if st.status == RunState.Status.COMPLETE else -1,
		st.status == RunState.Status.COMPLETE, "CHAMP" if App.championship != null else "SOLO", App.last_layout_seed, st.course_hash)
	print("[hiscore] %s %s %d -> place %d" % [world.course.id, initials, st.score, hiscore_rank + 1])
	entry = null


## Keyboard: P1 can type initials directly.
func _unhandled_input(event: InputEvent) -> void:
	if entry != null and event is InputEventKey and event.pressed and not event.echo:
		var ch := String.chr(event.unicode) if event.unicode > 0 else ""
		if ch != "" and InitialsEntry.CHARS.contains(ch.to_upper()) and ch != " ":
			entry.type_char(ch)
			get_viewport().set_input_as_handled()


func _bench_progress() -> String:
	return "progress %d px" % int(world.state.world_progress)


func _bench_finished() -> void:
	print("[bench] run status %s, score %d, bridge destroyed %s" % [
		RunState.status_name(world.state.status), world.state.score, world.state.final_bridge_destroyed])
