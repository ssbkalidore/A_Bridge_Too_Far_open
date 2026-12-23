extends "res://scripts/gameplay/flight_screen.gd"
## Two-Player River Race coordinator (GDD 8.3, 10, Milestone 3).
##
## Builds the chosen course once, then gives each player their own RunWorld
## (own RunState, enemies, bullets, pickups, bridges, camera) inside their own
## 320x256 SubViewport, side by side on the 640x360 canvas with a 104 px HUD
## strip underneath. Both worlds are stepped from this one fixed-timestep
## loop, so the countdown ends and GO! happens on the same frame for both.
## Nothing one player does reaches the other world.
##
## When both players have finished or failed it decides Fastest Pilot and
## Top Ace (RaceAwards) and shows the race results. Race runs are not saved
## to the solo personal bests. What it shares with the solo game is in
## flight_screen.gd.

const RaceAwards = preload("res://scripts/gameplay/race_awards.gd")
const RaceHUD = preload("res://scripts/ui/race_hud.gd")

const PLAYERS := 2
const VIEW_POS := [Vector2(0, 0), Vector2(320, 0)]
## Seconds after the second player finishes before the race results appear.
const RESULTS_DELAY := 1.5
## Autopilot only: P2's throttle sweep runs half a cycle behind P1's, so on
## the benchmark one plane is fast while the other is slow.
const AUTOPILOT_P2_PHASE := 9.0

var worlds: Array[RunWorld] = []
var viewports: Array[SubViewport] = []
var hud: RaceHUD

## Which player paused (0 = paused by the game, e.g. a pad was unplugged).
var paused_by := 0
## Filled once both players are done (see RaceAwards.decide).
var awards := {}
## 0.7.0: initials entry for each pilot whose score makes the river's top
## ten (index 0 = P1; null = no entry). Both enter at the same time on
## their own controls; the table is written once both are done.
var entries := [null, null]
var hiscore_ranks := [-1, -1]
var _hiscores_checked := false
## Championship points this race earned, per player (championship only).
var championship_points := []
## 0.13.0: each pilot's river report (medals and stats), shown side by side
## once both are done, before the initials entry and the race results.
var reports := []


func _init() -> void:
	PAUSE_ITEMS = ["RESUME", "OPTIONS", "RESTART RACE", "COURSE SELECT", "QUIT TO MENU"]
	RESULT_ITEMS = ["REMATCH", "COURSE SELECT", "HIGH SCORES", "MAIN MENU"]


func all_worlds() -> Array:
	return worlds


func _ready() -> void:
	_use_championship_menus()
	App.two_player = true
	InputSetup.set_solo(false)
	InputSetup.player_pad_lost.connect(_on_player_pad_lost)
	var loaded := _load_course()
	var course = loaded[0]
	var geo = loaded[1]
	var tuning = loaded[2]
	print("[race] %s v%d seed %d hash %s valid=%s, P1 %s, P2 %s" % [
		course.id, course.version, course.course_seed, geo.course_hash(), course_report["ok"],
		InputSetup.controls_label(1), InputSetup.controls_label(2)])

	autopilot = App.autopilot
	for p in PLAYERS:
		var vp := _add_view(VIEW_POS[p])
		viewports.append(vp)
		worlds.append(_add_world(vp, course, geo, tuning, p + 1))

	hud = RaceHUD.new()
	hud.coordinator = self
	add_child(hud)
	# 0.17.0: one river track for every river. The menu music fades during
	# the countdown and the River Assault loop starts at GO (_update_sound).
	Sound.fade_out_music()


func _exit_tree() -> void:
	Sound.stop_engines()
	if InputSetup.player_pad_lost.is_connected(_on_player_pad_lost):
		InputSetup.player_pad_lost.disconnect(_on_player_pad_lost)


func states() -> Array:
	var out := []
	for w in worlds:
		out.append(w.state)
	return out


func race_over() -> bool:
	return RaceAwards.all_finished(states())


## Seconds since the last player finished (0 while anyone is still flying).
func time_since_race_over() -> float:
	if not race_over():
		return 0.0
	var t := INF
	for w in worlds:
		t = minf(t, w.finished_time)
	return t


func showing_results() -> bool:
	return race_over() and time_since_race_over() > RESULTS_DELAY


func _physics_process(delta: float) -> void:
	if paused:
		return
	step_race(delta)


## One fixed step of the whole race. Public so tests can drive it.
func step_race(delta: float, inputs: Array = []) -> void:
	sim_time += delta
	for p in worlds.size():
		var w := worlds[p]
		var inp: Dictionary
		if p < inputs.size():
			inp = inputs[p]
		elif autopilot:
			inp = w.autopilot_input(sim_time + AUTOPILOT_P2_PHASE * p)
		else:
			inp = InputSetup.read_flight(p + 1)
		w.step(delta, inp)
	if awards.is_empty() and race_over():
		awards = RaceAwards.decide(states())
		reports = [RiverReport.new(worlds[0], 1, "r"), RiverReport.new(worlds[1], 2, "t")]
		print("[race] result: P1 %s %s score %d | P2 %s %s score %d | fastest pilot %s | top ace %s" % [
			_status_text(worlds[0].state), RunState.format_time(worlds[0].state.total_time_ms()), worlds[0].state.score,
			_status_text(worlds[1].state), RunState.format_time(worlds[1].state.total_time_ms()), worlds[1].state.score,
			RaceAwards.winners_label(awards["fastest"]), RaceAwards.winners_label(awards["top_ace"], "-")])
		if App.championship != null and not autopilot and not App.bench and App.start_at <= 0.0:
			championship_points = App.record_championship_round([
				App.Championship.result_from(worlds[0].state), App.Championship.result_from(worlds[1].state)])


static func _status_text(st: RunState) -> String:
	return "COMPLETE" if st.status == RunState.Status.COMPLETE else st.fail_reason


func _process(delta: float) -> void:
	if App.bench:
		_bench_tick(delta)

	_update_sound()

	_toggle_debug(["p1_debug", "p2_debug"])

	if showing_results() and report_open():
		for rep in reports:
			rep.update(delta)
		if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("p1_fire") \
				or Input.is_action_just_pressed("p2_fire") or Input.is_action_just_pressed("ui_cancel"):
			var all_shown := true
			for rep in reports:
				all_shown = all_shown and rep.revealed()
			for rep in reports:
				if all_shown:
					rep.closed = true
				else:
					rep.press()
			Sound.play("select")
		hud.queue_redraw()
		return
	if showing_results() and not _hiscores_checked:
		_check_hiscores()
	if entering_initials():
		for e in entries:
			if e != null:
				e.update(delta)
		var all_done := true
		for e in entries:
			if e != null:
				all_done = all_done and e.done
				e.waiting_note = e.done
		if all_done:
			_save_hiscores()
		hud.queue_redraw()
		return
	if showing_results():
		# The results menu is a row, so left/right work as well as up/down.
		_update_result_menu(["ui_up", "ui_left"], ["ui_down", "ui_right"], ["ui_accept", "p1_fire", "p2_fire"])
	elif paused:
		_update_pause_menu(["p1_pause", "p2_pause"])
	elif not race_over():
		if Input.is_action_just_pressed("p1_pause"):
			pause(1)
		elif Input.is_action_just_pressed("p2_pause"):
			pause(2)
	hud.queue_redraw()


func _shown_hiscore_rank() -> int:
	return hiscore_ranks.max()


## Either player can pause; it stops both worlds so nobody gains time.
func pause(by_player: int, note: String = "") -> void:
	if race_over():
		return
	paused = true
	Sound.play("pause")
	paused_by = by_player
	pause_note = note
	pause_index = 0


func _on_player_pad_lost(player: int) -> void:
	pause(0, "P%d CONTROLLER UNPLUGGED" % player)


## True while the river reports are on screen.
func report_open() -> bool:
	return not reports.is_empty() and not reports[0].closed


func entering_initials() -> bool:
	return entries[0] != null or entries[1] != null


func _check_hiscores() -> void:
	_hiscores_checked = true
	if autopilot or App.bench or App.start_at > 0.0:
		return
	var scores := [worlds[0].state.score, worlds[1].state.score]
	var ranks: Array = Records.hiscore_ranks(_board(), scores, worlds[0].state.course_hash)
	for p in PLAYERS:
		if int(ranks[p]) >= 0:
			entries[p] = InitialsEntry.new(p + 1, int(ranks[p]), scores[p], Records.last_initials(p + 1))
	if entering_initials():
		Sound.fade_out_music()  # 0.17.0: no music while entering initials


## Writes both pilots' initials, higher score first so the places shown
## during entry are the places they get.
func _save_hiscores() -> void:
	var order := [0, 1]
	if worlds[1].state.score > worlds[0].state.score:
		order = [1, 0]
	for p in order:
		var e: InitialsEntry = entries[p]
		if e == null:
			continue
		var st: RunState = worlds[p].state
		var done := st.status == RunState.Status.COMPLETE
		Records.set_last_initials(p + 1, e.initials())
		hiscore_ranks[p] = Records.add_hiscore(_board(), e.initials(), st.score,
			st.total_time_ms() if done else -1, done, "CHAMP" if App.championship != null else "RACE", App.last_layout_seed, st.course_hash)
		print("[hiscore] %s P%d %s %d -> place %d" % [worlds[0].course.id, p + 1, e.initials(), st.score, hiscore_ranks[p] + 1])
	entries = [null, null]


func _bench_progress() -> String:
	return "P1 %d px at %d px/s  P2 %d px at %d px/s" % [
		int(worlds[0].state.world_progress), int(worlds[0].current_speed()),
		int(worlds[1].state.world_progress), int(worlds[1].current_speed())]


func _bench_label() -> String:
	return "two-player race, "
