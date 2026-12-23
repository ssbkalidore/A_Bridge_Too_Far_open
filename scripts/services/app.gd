extends Node
## Application services (autoload "App"): scene changes, fullscreen toggle,
## command-line options and a startup report for hardware testing.
##
## User options go after "--" on the Godot command line, for example:
##   godot --path . -- --bench --bench-seconds=60
##
##   --bench              Fly the course on autopilot (invulnerable) and print
##                        frame-rate statistics, then quit.
##   --bench-seconds=N    Length of the benchmark (default 60).
##   --autopilot          Start a flight on autopilot (no quit).
##   --race               With --bench or --autopilot: run a Two-Player River
##                        Race instead, both planes on autopilot at different
##                        speeds (the two-player frame-rate check).
##   --course=NAME        Course for --bench/--autopilot: green_valley (default),
##                        redstone_gorge, blackwater_marsh, frostfall_river,
##                        iron_harbor, ember_basin or green_valley_proto (short test river,
##                        not on the course select screen since 0.15.0).
##   --fixed-layout       Fly the course's authored enemy layout instead of a
##                        fresh random one (--bench always does).
##   --layout-seed=N      Use random layout N (the same N gives the same layout).
##   --difficulty=LEVEL   easy, normal or hard for this session (0.10.0;
##                        --bench and the attract demo otherwise fly Normal).
##   --conditions=MODE    day, night or fog for this session (0.14.0;
##                        --bench and the attract demo otherwise fly by day).
##   --debug              Start with the debug overlay on (F3 toggles it).
##   --start-at=PX        Testing aid: start the flight PX into the course.
##                        Runs started this way are never saved as records.
##   --screenshot=PATH    Save the 640x360 canvas to PATH after a delay.
##   --screenshot-at=SEC  Delay before the screenshot (default 5), then quit.
##   --licenses           Print the Godot licence and third-party notices, then quit.

const EncounterShuffler = preload("res://scripts/generation/encounter_shuffler.gd")
const Championship = preload("res://scripts/gameplay/championship.gd")
const Difficulty = preload("res://scripts/gameplay/difficulty.gd")
const Conditions = preload("res://scripts/gameplay/conditions.gd")

const MENU_SCENE := "res://scenes/main.tscn"
const FLIGHT_SCENE := "res://scenes/world/solo_flight.tscn"
const CONTROLLER_TEST_SCENE := "res://scenes/menus/controller_test.tscn"
const COURSE_SELECT_SCENE := "res://scenes/menus/course_select.tscn"
const RACE_SCENE := "res://scenes/world/river_race.tscn"
const HIGH_SCORES_SCENE := "res://scenes/menus/high_scores.tscn"
const OPTIONS_SCENE := "res://scenes/menus/options.tscn"
const CHAMPIONSHIP_SCENE := "res://scenes/menus/championship.tscn"

## Courses on the course select screen, in order.
const COURSES := [
	"res://data/courses/green_valley.tres",
	"res://data/courses/redstone_gorge.tres",
	"res://data/courses/blackwater_marsh.tres",
	"res://data/courses/frostfall_river.tres",
	"res://data/courses/iron_harbor.tres",
	"res://data/courses/ember_basin.tres",
	"res://data/courses/emerald_delta.tres",
	"res://data/courses/cascade_pass.tres",
]
## 0.15.0: the short test river is no longer on the course select screen.
## The automated tests still fly it, and --course=green_valley_proto still
## starts it from the command line for quick checks of the finish.
const TEST_COURSE := "res://data/courses/green_valley_proto.tres"

## The course the next flight uses (set by the course select screen).
var course_path: String = COURSES[0]
## True while the player is choosing or flying a Two-Player River Race, so the
## course select screen knows which scene to start.
var two_player := false
var bench := false
var bench_seconds := 60.0
var start_at := 0.0
var autopilot := false
var debug_overlay := false
## 0.6.0: every game gets a fresh random enemy layout unless this is set.
var fixed_layout := false
## Fixed seed for the random layout (-1: pick a new one every game).
var layout_seed := -1
## The seed the current game's layout was made from (-1: authored layout).
var last_layout_seed := -1
var screenshot_path := ""
## 0.10.0: --difficulty on the command line (-1: none given).
var difficulty_override := -1
## 0.14.0: --conditions on the command line (-1: none given).
var conditions_override := -1
## High-score screen: which table to open on and which row to highlight
## (the one just entered; -1 for none), and where Back returns to.
var hiscore_board := ""
var hiscore_highlight := -1
var hiscore_return := MENU_SCENE
## The championship being played (null outside one). See championship.gd.
var championship = null
var _saved_round_cache := -2
var screenshot_at := 5.0
## 0.9.0 attract mode: left idle on the title screen, the game flies a demo
## on autopilot, then cycles the high-score tables, then returns to the
## title. Any key or button ends it.
var attract := false
const ATTRACT_IDLE := 20.0      ## s idle on the title screen before the demo
const ATTRACT_DEMO := 40.0      ## s of demo flight
const ATTRACT_TABLE := 5.0      ## s per high-score table


## Written at start-up and removed on a normal exit. Finding it at start-up
## means the last session crashed or lost power.
const SESSION_LOCK := "user://session.lock"
## One line for the title screen after a crash or a repaired save ("" if none).
var recovery_note := ""
var last_session_crashed := false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_parse_args()
	_print_startup_report()
	_check_last_session()
	_apply_saved_window_mode()
	if screenshot_path != "":
		_take_screenshot_later()


## Fullscreen or a window at start-up. 0.27.0: the player's own choice
## (F11 or Options) wins over the installed launcher's --fullscreen, which
## used to force fullscreen every time. With no choice yet, the game stays
## as it was started. After a crash it opens in a window either way.
func _apply_saved_window_mode() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if not Settings.fullscreen_chosen:
		Settings.fullscreen = is_fullscreen()
	var want: bool = Settings.fullscreen and not last_session_crashed
	if want and not is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	elif not want and is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)


func _parse_args() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg == "--bench":
			bench = true
			autopilot = true
		elif arg.begins_with("--bench-seconds="):
			bench_seconds = maxf(5.0, arg.get_slice("=", 1).to_float())
		elif arg == "--autopilot":
			autopilot = true
		elif arg == "--race":
			two_player = true
		elif arg.begins_with("--start-at="):
			start_at = maxf(0.0, arg.get_slice("=", 1).to_float())
		elif arg == "--fixed-layout":
			fixed_layout = true
		elif arg.begins_with("--layout-seed="):
			layout_seed = arg.get_slice("=", 1).to_int()
		elif arg.begins_with("--difficulty="):
			difficulty_override = Difficulty.from_key(arg.get_slice("=", 1))
		elif arg.begins_with("--conditions="):
			conditions_override = Conditions.from_key(arg.get_slice("=", 1))
		elif arg == "--debug":
			debug_overlay = true
		elif arg.begins_with("--course="):
			course_path = "res://data/courses/%s.tres" % arg.get_slice("=", 1)
		elif arg.begins_with("--screenshot="):
			screenshot_path = arg.get_slice("=", 1)
		elif arg == "--licenses":
			_print_licenses()
		elif arg.begins_with("--screenshot-at="):
			screenshot_at = arg.get_slice("=", 1).to_float()


## The course to fly this game: a copy with a fresh random enemy layout
## (same counts of everything, new spots), or the authored layout with
## --fixed-layout or --bench. Two-player races call this once and give the
## same result to both screens.
func layout_for(course, geo):
	course = Difficulty.adjusted(course, geo, difficulty())
	if fixed_layout or bench:
		last_layout_seed = -1
		return course
	last_layout_seed = layout_seed if layout_seed >= 0 else randi() % 1000000
	print("[layout] %s random layout %d" % [course.id, last_layout_seed])
	return EncounterShuffler.shuffled(course, geo, last_layout_seed)


## 0.10.0: the difficulty of the game about to be flown: --difficulty if
## given; Normal for the benchmark and the attract demo; the championship's
## own level during one; otherwise the level last chosen (Settings).
func difficulty() -> int:
	if difficulty_override >= 0:
		return difficulty_override
	if bench or attract:
		return Difficulty.NORMAL
	if championship != null:
		return int(championship.difficulty)
	return Settings.difficulty


## 0.14.0: day, night or fog for the game about to be flown: --conditions
## if given; day for the benchmark and the attract demo; the championship's
## own choice during one (0.27.0); otherwise the choice last made on the
## river select screen (Settings).
func conditions() -> int:
	if conditions_override >= 0:
		return conditions_override
	if bench or attract:
		return Conditions.DAY
	if championship != null:
		return int(championship.conditions)
	return Settings.conditions


## The flight tuning for the current difficulty.
func tuning_for_game(base):
	return Difficulty.tuning_for(base, difficulty())


## Licence notices for the engine built into the game (see docs/LICENSES.md).
func _print_licenses() -> void:
	print("A Bridge Too Far: River Assault. Copyright (c) 2026 Upstairs Room Software.")
	print("Code: MIT License (LICENSE.txt). Open creative assets: CC BY 4.0 (LICENSE-ASSETS.txt).")
	print("The name, branding, load screen, icons, music and river names are reserved.")
	print("Details: LICENSING.md. www.upstairsroomsoftware.com\n")
	print("Godot Engine (MIT licence):\n%s\n" % Engine.get_license_text())
	for part in Engine.get_copyright_info():
		print("- %s" % part.get("name", "?"))
		for p in part.get("parts", []):
			print("    files: %s" % ", ".join(p.get("files", [])))
			print("    copyright: %s" % "; ".join(p.get("copyright", [])))
			print("    license: %s" % p.get("license", "?"))
	var licenses := Engine.get_license_info()
	for k in licenses:
		print("\n==== %s ====\n%s" % [k, licenses[k]])
	get_tree().quit.call_deferred()


func _print_startup_report() -> void:
	var v := Engine.get_version_info()
	print("==== A Bridge Too Far: River Assault ====")
	print("[app] version %s" % ProjectSettings.get_setting("application/config/version", "?"))
	print("[app] Godot %s" % v.get("string", "?"))
	print("[app] OS %s %s, CPU %s" % [OS.get_name(), Engine.get_architecture_name(), OS.get_processor_name()])
	print("[app] renderer setting: %s" % ProjectSettings.get_setting("rendering/renderer/rendering_method", "?"))
	print("[app] video adapter: %s / %s" % [RenderingServer.get_video_adapter_vendor(), RenderingServer.get_video_adapter_name()])
	print("[app] screen %s, window %s, scale x%d" % [DisplayServer.screen_get_size(), DisplayServer.window_get_size(), integer_scale()])
	var pads := Input.get_connected_joypads()
	print("[app] gamepads connected: %d" % pads.size())
	for d in pads:
		print("[app]   pad %d: %s (%s)" % [d, Input.get_joy_name(d), Input.get_joy_guid(d)])


## Crash recovery (Milestone 6). Saves are always written safely (see
## SaveFile), so a crash can't lose records; this notices that the last
## session didn't exit normally, logs it, and tells the player their saves
## were checked. Tests and benchmarks run without the lock.
func _check_last_session() -> void:
	if bench:
		return
	if FileAccess.file_exists(SESSION_LOCK):
		last_session_crashed = true
		var f := FileAccess.open(SESSION_LOCK, FileAccess.READ)
		var info := f.get_as_text().strip_edges() if f != null else ""
		push_warning("[app] the last session did not exit normally (%s); saves checked" % info)
		recovery_note = "LAST GAME ENDED UNEXPECTEDLY - SAVES CHECKED, ALL SAFE"
	var status: String = Records.load_status
	if status == "recovered":
		recovery_note = "RECORDS FILE WAS DAMAGED - RESTORED FROM BACKUP"
	elif status == "reset":
		recovery_note = "RECORDS FILE WAS DAMAGED - STARTED A NEW ONE"
	var lock := FileAccess.open(SESSION_LOCK, FileAccess.WRITE)
	if lock != null:
		lock.store_string("started %s, version %s" % [Time.get_datetime_string_from_system(),
			ProjectSettings.get_setting("application/config/version", "?")])
		lock.close()


func _exit_tree() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SESSION_LOCK))


func _take_screenshot_later() -> void:
	await get_tree().create_timer(screenshot_at).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(screenshot_path)
	print("[app] screenshot %s (%dx%d) -> %s" % [screenshot_path, img.get_width(), img.get_height(), error_string(err)])
	# Full-screen capture too, to check the integer scaling of the final output.
	var screen := DisplayServer.screen_get_image(DisplayServer.window_get_current_screen())
	if screen != null and not screen.is_empty():
		var screen_path := screenshot_path.get_basename() + "_screen.png"
		err = screen.save_png(screen_path)
		print("[app] screen capture %s (%dx%d) -> %s" % [screen_path, screen.get_width(), screen.get_height(), error_string(err)])
	quit()


## Graphics adapter as reported by the renderer, for hardware checks.
func gpu_name() -> String:
	var n := RenderingServer.get_video_adapter_name()
	return n if n != "" else "NONE (HEADLESS)"


func _input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		toggle_fullscreen()
		get_viewport().set_input_as_handled()


func is_fullscreen() -> bool:
	var mode := DisplayServer.window_get_mode()
	return mode == DisplayServer.WINDOW_MODE_FULLSCREEN or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func toggle_fullscreen() -> void:
	if is_fullscreen():
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	# Remembered for next time (Options), even when the launcher starts the
	# game with --fullscreen (0.27.0).
	Settings.fullscreen = is_fullscreen()
	Settings.fullscreen_chosen = true
	Settings.save()


## The whole-number scale the 640x360 canvas is drawn at in the current window.
func integer_scale() -> int:
	var size := DisplayServer.window_get_size()
	return maxi(1, mini(size.x / 640, size.y / 360))


# ---------------------------------------------------------------- championship

## Starts the next round of the current championship.
func start_championship_round() -> void:
	course_path = championship.next_course_path()
	two_player = championship.players == 2
	goto(RACE_SCENE if two_player else FLIGHT_SCENE)


## Stores a finished round and saves progress (or clears the save at the end).
func record_championship_round(results: Array) -> Array:
	var pts: Array = championship.add_round(results)
	if championship.is_over():
		Championship.clear_saved()
	else:
		championship.save()
	_saved_round_cache = -2
	print("[championship] round %d: %s, points %s" % [championship.round_index(), str(results), str(pts)])
	return pts


func end_championship() -> void:
	championship = null


## Rounds already played in the championship saved on this machine
## (0 if there is none to continue).
func saved_championship_round() -> int:
	if _saved_round_cache == -2:
		var c = Championship.load_saved()
		_saved_round_cache = c.round_index() if c != null else 0
	return _saved_round_cache


func forget_saved_championship() -> void:
	Championship.clear_saved()
	_saved_round_cache = -2


## Attract mode, step 1: a demo flight on a random river, from a random
## checkpoint so it gets straight to the action. 0.27.0: any of the rivers
## (it only ever picked from the first five).
func start_attract_demo() -> void:
	attract = true
	autopilot = true
	two_player = false
	end_championship()
	course_path = attract_course()
	goto(FLIGHT_SCENE)


## The river for an attract demo: any of them, at random.
static func attract_course() -> String:
	return COURSES[randi() % COURSES.size()]


## Attract mode, step 2: the high-score tables, one after another.
func attract_next() -> void:
	autopilot = false
	show_high_scores("", -1, MENU_SCENE)


## A key or button was pressed during attract mode: back to the title.
func end_attract() -> void:
	attract = false
	autopilot = false
	goto(MENU_SCENE)


## True for a key or button press (or a stick pushed well over), the
## inputs that end attract mode or count as activity on the title screen.
static func is_activity(event: InputEvent) -> bool:
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		return event.is_pressed() and not event.is_echo()
	if event is InputEventJoypadMotion:
		return absf(event.axis_value) > 0.6
	return false


## Opens the high-score tables on a board, highlighting one row.
func show_high_scores(board: String = "", highlight: int = -1, return_to: String = MENU_SCENE) -> void:
	hiscore_board = board
	hiscore_highlight = highlight
	hiscore_return = return_to
	goto(HIGH_SCORES_SCENE)


func goto(scene_path: String) -> void:
	get_tree().call_deferred("change_scene_to_file", scene_path)


func quit() -> void:
	get_tree().quit()
