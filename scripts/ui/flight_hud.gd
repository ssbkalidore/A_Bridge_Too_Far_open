extends Node2D
## HUD for a solo flight, drawn on the 640x360 canvas around the
## 320x256 world view: instruments on the right, debug readout and controls
## on the left, progress and alerts underneath, overlays on top of the view.

const Difficulty = preload("res://scripts/gameplay/difficulty.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const HudKit = preload("res://scripts/ui/hud_kit.gd")
const InitialsEntry = preload("res://scripts/ui/initials_entry.gd")

const VIEW := Rect2(160, 8, 320, 256)
const RIGHT_X := 492.0
const LEFT_X := 8.0

var coordinator: Node  # solo_flight.gd
var _record := {}        # saved bests for this course, read once


func _c(key: String) -> Color:
	return Palette.color(key)


func _text(t: String, pos: Vector2, key: String = "q", scale: int = 1) -> void:
	PixelFont.draw_text(self, t, pos, _c(key), scale)


func _draw() -> void:
	var world = coordinator.world
	if world == null:
		return
	var st: RunState = world.state
	_draw_frame()
	_draw_instruments(world, st)
	_draw_left_panel(world, st)
	_draw_bottom(world, st)
	_draw_overlays(world, st)
	if Settings.show_fps:
		# 0.13.0: frame-rate counter (Options or the pause menu).
		var fps := "%d FPS" % Engine.get_frames_per_second()
		HudKit.well(self, Rect2(VIEW.position.x + 3, VIEW.position.y + 3, PixelFont.text_width(fps) + 6, 11))
		_text(fps, Vector2(VIEW.position.x + 6, VIEW.position.y + 5), "y" if Engine.get_frames_per_second() >= 58 else "x")


func _draw_frame() -> void:
	# Panels around the view. The HUD draws above the SubViewport, so only
	# the border strips are drawn here (the clear colour is the background).
	var outer := Rect2(VIEW.position - Vector2(3, 3), VIEW.size + Vector2(6, 6))
	_border(outer, _c("E"))
	_border(outer.grow(-1), _c("m"))
	_border(outer.grow(-2), _c("m"))
	HudKit.panel(self, Rect2(484, 4, 152, 352))
	HudKit.panel(self, Rect2(4, 4, 152, 352))
	HudKit.panel(self, Rect2(160, 270, 320, 86))


func _draw_instruments(world, st: RunState) -> void:
	_text("SCORE", Vector2(RIGHT_X, 12), "J")
	HudKit.well(self, Rect2(RIGHT_X - 2, 20, 136, 18))
	_text("%06d" % st.score, Vector2(RIGHT_X + 1, 22), "r", 2)

	_text("TIME", Vector2(RIGHT_X, 46), "J")
	HudKit.well(self, Rect2(RIGHT_X - 2, 54, 136, 18))
	_text(RunState.format_time(st.total_time_ms()), Vector2(RIGHT_X + 1, 56), "q", 2)
	if st.time_penalty_ms > 0:
		_text("PENALTY +%ds" % (st.time_penalty_ms / 1000), Vector2(RIGHT_X, 74), "s")

	_text("LIVES", Vector2(RIGHT_X, 88), "J")
	var icon = Sprites.get_tex("life_icon")
	if st.lives <= 6:
		for i in maxi(0, st.lives):
			draw_texture(icon, Vector2(RIGHT_X + i * 13, 98))
	else:
		# 0.12.0: extra lives can stack up; show "X7" after one icon.
		draw_texture(icon, Vector2(RIGHT_X, 98))
		_text("X%d" % st.lives, Vector2(RIGHT_X + 14, 100), "q")

	# Fuel gauge with E and F marks; colour plus label so it never relies on colour alone.
	_text("FUEL", Vector2(RIGHT_X, 114), "J")
	draw_texture(Sprites.get_tex("fuel_icon"), Vector2(RIGHT_X, 124))
	var gauge := Rect2(RIGHT_X + 11, 124, 124, 10)
	var fuel_key := "y"
	var fuel_lit := "Q"
	if st.fuel <= world.tuning.critical_fuel_warn:
		fuel_key = "u"
		fuel_lit = "1"
	elif st.fuel <= world.tuning.low_fuel_warn:
		fuel_key = "x"
		fuel_lit = "0"
	var flash_on := Settings.reduce_flashing or int(world.anim_time * 4.0) % 2 == 0
	HudKit.gauge(self, gauge, 0.0 if (fuel_key == "u" and not flash_on) else st.fuel / 100.0, fuel_key, fuel_lit)
	_text("E", Vector2(RIGHT_X + 11, 137), "J")
	_text("F", Vector2(RIGHT_X + 131, 137), "J")
	_text("%d%%" % int(ceil(st.fuel)), Vector2(RIGHT_X + 56, 137), "q")

	# Throttle bar and forward speed.
	_text("THROTTLE", Vector2(RIGHT_X, 154), "J")
	HudKit.gauge(self, Rect2(RIGHT_X, 164, 136, 7), st.throttle, "t", "q", 3)
	_text("SPEED %d KTS" % world.tuning.shown_speed(st.throttle), Vector2(RIGHT_X, 174), "q")

	_text("BRIDGE", Vector2(RIGHT_X, 192), "J")
	if st.final_bridge_destroyed:
		_text("DESTROYED", Vector2(RIGHT_X, 202), "y")
	else:
		for i in world.tuning.final_bridge_hp:
			var filled: bool = i < world.bridge_hp
			draw_rect(Rect2(RIGHT_X + i * 12, 202, 10, 7), _c("s") if filled else _c("E"))

	_text("KILLS %d" % st.enemies_destroyed, Vector2(RIGHT_X, 220), "q")
	_text("HITS %d%%" % st.accuracy_pct(), Vector2(RIGHT_X, 230), "q")

	# 0.15.1: smart bombs and chaff carried, moved here off the river view.
	# Bombs: one slot per bomb the plane can hold, faded when empty (the
	# carried ones glint like the old in-view icon). Chaff: a pip each,
	# with the count in the label, red when none is left.
	_text("SMART BOMBS", Vector2(RIGHT_X, 246), "J")
	var glint := int(world.anim_time * 6.0) % 2 == 1 and not Settings.reduce_flashing
	var btex = Sprites.get_tex("hud_bomb_b" if glint else "hud_bomb")
	# 0.24.0: the empty slot is its own dim palette sprite, not the bomb
	# drawn see-through (that blended colours outside the palette).
	var bempty = Sprites.get_tex("hud_bomb_empty")
	for i in world.tuning.smart_bomb_max:
		var bp := Vector2(RIGHT_X + i * 22, 256)
		draw_texture(btex if i < world.bombs else bempty, bp)
	_text("CHAFF %d" % world.chaff, Vector2(RIGHT_X, 284), "J" if world.chaff > 0 else "u")
	for i in Difficulty.chaff_for(st.difficulty):
		draw_rect(Rect2(RIGHT_X + i * 12, 294, 10, 7), _c("q") if i < world.chaff else _c("E"))

	if world.conditions != 0:
		_text(["", "NIGHT FLIGHT", "FLYING IN FOG"][world.conditions], Vector2(RIGHT_X, 312), ["r", "t", "p"][world.conditions])
	_text("%s LEVEL" % Difficulty.name_of(st.difficulty), Vector2(RIGHT_X, 324), ["y", "J", "1"][st.difficulty])
	_text(world.course.display_name.substr(0, 23), Vector2(RIGHT_X, 336), "J")


func _draw_left_panel(world, st: RunState) -> void:
	if _record.is_empty():
		_record = Records.get_record(world.course.id, world.course.version, world.state.difficulty)
	_text(world.course.display_name.substr(0, 24), Vector2(LEFT_X + 4, 12), "r")
	if not App.debug_overlay:
		_text(world.section_name, Vector2(LEFT_X + 4, 24), "q")
		_text("YOUR BEST", Vector2(LEFT_X + 4, 46), "J")
		var bt: int = _record["best_time_ms"]
		_text("TIME  %s" % (RunState.format_time(bt) if bt >= 0 else "--:--.--"), Vector2(LEFT_X + 4, 58), "q")
		_text("SCORE %s" % (str(_record["best_score"]) if _record["best_score"] >= 0 else "-"), Vector2(LEFT_X + 4, 70), "q")
		_text("FINISHED %d OF %d" % [_record["completions"], _record["attempts"]], Vector2(LEFT_X + 4, 82), "q")
		_text("TO THE BRIDGE", Vector2(LEFT_X + 4, 104), "J")
		_text(world.tuning.nm_text(world.distance_to_bridge()), Vector2(LEFT_X + 4, 116), "q")  # 0.16.0: NM, was px
		_text("SHOOT THE FINAL", Vector2(LEFT_X + 4, 140), "J")
		_text("BRIDGE %d TIMES" % world.tuning.final_bridge_hp, Vector2(LEFT_X + 4, 150), "J")
		_text("BEFORE YOU PASS IT", Vector2(LEFT_X + 4, 160), "J")
		_text("FLY OVER GREEN FUEL", Vector2(LEFT_X + 4, 176), "J")
		_text("PADS, DON'T SHOOT THEM", Vector2(LEFT_X + 4, 186), "J")
		_text("FLY INTO POWER-UP PODS:", Vector2(LEFT_X + 4, 202), "J")
		_text("SPREAD, SHIELD, BOMB", Vector2(LEFT_X + 4, 212), "J")
		_text("SAVE BOMBS: PRESS %s" % InputSetup.code_name("pad", InputSetup.bound("pad", "bomb")).substr(0, 6), Vector2(LEFT_X + 4, 222), "J")
		_text("HEAT SEEKER BEHIND YOU?", Vector2(LEFT_X + 4, 238), "J")
		_text("OUTRUN IT OR PRESS %s" % InputSetup.code_name("pad", InputSetup.bound("pad", "chaff")).substr(0, 6), Vector2(LEFT_X + 4, 248), "J")
		_text("FOR CHAFF", Vector2(LEFT_X + 4, 258), "J")
	else:
		var lines := [
			"FPS %d" % Engine.get_frames_per_second(),
			"FRAME %.1f MS" % (Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0),
			"STATE %s" % RunState.status_name(st.status),
			"PROG %d / %d" % [int(st.world_progress), int(world.course.final_bridge_progress)],
			"X %.1f  VX %d" % [st.lateral_x, int(world.lateral_vel)],
			"THR %.2f" % st.throttle,
			"SPD %d PX/S" % int(world.current_speed()),
			"ANCHOR Y %d" % int(roundf(world.current_anchor())),
			"LOOKAHEAD %d" % int(roundf(world.current_anchor()) - world.tuning.player_hitbox_half.y),
			"RIVER W %d" % int(world.geo.half_width_at(st.world_progress) * 2.0),
			"CHECKPT %d" % int(st.checkpoint_progress),
			"SEED %d" % world.course.course_seed,
			"HASH %s" % st.course_hash,
			"WINDOW %dX%d" % [DisplayServer.window_get_size().x, DisplayServer.window_get_size().y],
			"SCALE X%d" % App.integer_scale(),
			"PADS %d" % Input.get_connected_joypads().size(),
			"GPU %s" % App.gpu_name().substr(0, 19),
		]
		if world.god_mode:
			lines.append("GOD MODE (BENCH)")
		if coordinator.autopilot:
			lines.append("AUTOPILOT")
		for i in lines.size():
			_text(lines[i], Vector2(LEFT_X + 4, 26 + i * 10), "p")
	var help := _controls_help()
	_text("CONTROLS", Vector2(LEFT_X + 4, 280), "J")
	for i in help.size():
		_text(help[i], Vector2(LEFT_X + 4, 292 + i * 9), "p")


## The controls box shows the current keys and buttons (remappable in
## Options), built once.
var _help := []


func _controls_help() -> Array:
	if _help.is_empty():
		var k := func(a: String) -> String: return InputSetup.code_name("kb1", InputSetup.bound("kb1", a)).substr(0, 6)
		var b := func(a: String) -> String: return InputSetup.code_name("pad", InputSetup.bound("pad", a)).substr(0, 6)
		_help = [
			"STEER   %s/%s STICK" % [k.call("left").substr(0, 1), k.call("right").substr(0, 1)],
			"THROTTLE %s/%s RT/LT" % [k.call("throttle_up").substr(0, 1), k.call("throttle_down").substr(0, 1)],
			"FIRE    %s  %s" % [k.call("fire"), b.call("fire")],
			"BOMB    %s  %s" % [k.call("bomb"), b.call("bomb")],
			"CHAFF   %s  %s" % [k.call("chaff"), b.call("chaff")],
			"PAUSE   %s  %s" % [k.call("pause"), b.call("pause")],
			"F3 DEBUG  F11 FULLSCR",
		]
	return _help


func _draw_bottom(world, st: RunState) -> void:
	# Distance-to-bridge progress bar.
	var bar := Rect2(176, 280, 288, 4)
	HudKit.well(self, bar)
	draw_rect(bar, _c("b"))
	var total: float = world.course.final_bridge_progress
	var frac := clampf(st.world_progress / total, 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * frac), bar.size.y)), _c("c"))
	var spacing: float = world.course.checkpoint_spacing
	if spacing > 0.0:
		var cp := spacing
		while cp < total - 400.0:
			draw_rect(Rect2(bar.position.x + roundf(bar.size.x * cp / total), bar.position.y - 2, 1, 2), _c("x"))
			cp += spacing
	for wb in world.bridges:
		var wx: float = bar.position.x + roundf(bar.size.x * wb.spawn_progress / total)
		draw_rect(Rect2(wx, bar.position.y - 3, 2, 3), _c("j") if wb.alive else _c("E"))
	for g in world.fuel_gates:
		var gx: float = bar.position.x + roundf(bar.size.x * g.spawn_progress / total)
		draw_rect(Rect2(gx, bar.position.y + 5, 2, 2), _c("y") if g.alive and not g.used else _c("E"))
	draw_rect(Rect2(bar.end.x - 1, bar.position.y - 3, 3, 10), _c("s"))
	draw_texture(Sprites.get_tex("life_icon"), Vector2(roundf(bar.position.x + bar.size.x * frac) - 5, bar.position.y + 6))
	_text("START", Vector2(176, 296), "J")
	_text("BRIDGE", Vector2(464 - PixelFont.text_width("BRIDGE"), 296), "J")

	# Alerts: final bridge first, then fuel, then transient messages.
	var flash := Settings.reduce_flashing or int(world.anim_time * 3.0) % 2 == 0
	var y := 312.0
	if world.final_alert_active() and flash:
		PixelFont.draw_text_centered(self, "FINAL BRIDGE AHEAD", 320, y, _c("s"), 2)
		y += 18.0
	if not st.is_finished() and st.fuel <= world.tuning.low_fuel_warn and st.status == RunState.Status.ACTIVE:
		var critical: bool = st.fuel <= world.tuning.critical_fuel_warn
		if flash or not critical:
			PixelFont.draw_text_centered(self, "FUEL CRITICAL" if critical else "LOW FUEL", 320, y, _c("u") if critical else _c("x"))
		y += 12.0
	if world.message_t > 0.0 and y < 350.0:
		PixelFont.draw_text_centered(self, world.message, 320, y, _c("q"))


func _draw_overlays(world, st: RunState) -> void:
	var cx := VIEW.get_center().x
	if st.status == RunState.Status.READY:
		var n := int(ceil(world.state_timer))
		_panel(Rect2(cx - 70, 58, 140, 60))
		PixelFont.draw_banded_centered(self, "GET READY", cx, 68, 2, HudKit.BANDS_GOLD)
		PixelFont.draw_banded_centered(self, str(n), cx, 90, 2, HudKit.BANDS_STEEL)
	elif world.message_t > 0.0 and world.message == "GO!":
		PixelFont.draw_banded_centered(self, "GO!", cx, 70, 4, HudKit.BANDS_GOLD)

	if App.attract:
		# 0.9.0 attract demo banner.
		_panel(Rect2(cx - 90, 20, 180, 44))
		PixelFont.draw_banded_centered(self, "DEMO", cx, 26, 2, HudKit.BANDS_GOLD)
		if int(world.anim_time * 2.0) % 2 == 0 or Settings.reduce_flashing:
			PixelFont.draw_text_centered(self, "PRESS ANY BUTTON TO PLAY", cx, 48, _c("q"))

	if coordinator.paused and coordinator.pause_options != null:
		coordinator.pause_options.draw(self, cx, 60)
	elif coordinator.paused:
		_panel(Rect2(cx - 80, 70, 160, 126))
		PixelFont.draw_banded_centered(self, "PAUSED", cx, 80, 2, HudKit.BANDS_GOLD)
		if coordinator.pause_note != "":
			PixelFont.draw_text_centered(self, coordinator.pause_note, cx, 98, _c("x"))
		for i in coordinator.PAUSE_ITEMS.size():
			var sel: bool = i == coordinator.pause_index
			var label: String = coordinator.PAUSE_ITEMS[i]
			PixelFont.draw_text_centered(self, ("> %s <" % label) if sel else label, cx, 110 + i * 14, _c("q") if sel else _c("J"))
		PixelFont.draw_text_centered(self, "A SELECT  B RESUME", cx, 184, _c("E"))

	if st.is_finished() and world.finished_time > coordinator.RESULTS_DELAY:
		if coordinator.report_open():
			coordinator.report.draw(self, Vector2(cx - 152, 10), int(world.anim_time * 3.0) % 2 == 0)
		elif coordinator.entry != null:
			coordinator.entry.draw(self, cx, 70)
		else:
			_draw_results(world, st, cx)


func _draw_results(world, st: RunState, cx: float) -> void:
	var r := Rect2(cx - 140, 10, 280, 236)
	_panel(r)
	var done := st.status == RunState.Status.COMPLETE
	var title := "COURSE COMPLETE" if done else st.fail_reason
	PixelFont.draw_banded_centered(self, title, cx, r.position.y + 8, 2, HudKit.BANDS_GREEN if done else HudKit.BANDS_RED)
	var rec: Dictionary = coordinator.records_result
	var new_time: bool = rec.get("new_time", false)
	var new_score: bool = rec.get("new_score", false)
	var rows := [
		["TIME", RunState.format_time(st.total_time_ms()) if done else "NO TIME", new_time],
		["  PENALTIES", "+%ds" % (st.time_penalty_ms / 1000), false],
		["SCORE", "%d" % st.score, new_score],
		["  COMPLETION BONUS", "%d" % world.completion_bonus_awarded, false],
		["ENEMIES DESTROYED", "%d" % st.enemies_destroyed, false],
		["SHOTS / HIT", "%d / %d%%" % [st.shots_fired, st.accuracy_pct()], false],
		["FUEL LEFT", "%d%%" % int(ceil(st.fuel)), false],
		["LIVES LOST", "%d" % st.lives_lost, false],
	]
	var y := r.position.y + 30
	for row in rows:
		_text(row[0], Vector2(r.position.x + 12, y), "J")
		var v: String = row[1]
		var vx: float = r.end.x - 12 - PixelFont.text_width(v)
		if row[2]:
			_text("NEW BEST!", Vector2(vx - 8 - PixelFont.text_width("NEW BEST!"), y), "r" if int(world.anim_time * 4.0) % 2 == 0 else "s")
		_text(v, Vector2(vx, y), "q")
		y += 12
	# Personal bests after this run (and whether the run could set them).
	y += 4
	draw_rect(Rect2(r.position.x + 10, y - 3, r.size.x - 20, 1), _c("E"))
	var after: Dictionary = rec.get("record", {})
	if not after.is_empty():
		var bt: int = after["best_time_ms"]
		_text("BEST TIME", Vector2(r.position.x + 12, y + 2), "J")
		var btv := RunState.format_time(bt) if bt >= 0 else "--:--.--"
		_text(btv, Vector2(r.end.x - 12 - PixelFont.text_width(btv), y + 2), "q")
		_text("BEST SCORE", Vector2(r.position.x + 12, y + 14), "J")
		var bsv := str(after["best_score"]) if after["best_score"] >= 0 else "-"
		_text(bsv, Vector2(r.end.x - 12 - PixelFont.text_width(bsv), y + 14), "q")
		if coordinator.hiscore_rank >= 0:
			var blink := int(world.anim_time * 4.0) % 2 == 0
			PixelFont.draw_text_centered(self, "HIGH SCORE TABLE: %s PLACE" % InitialsEntry.ordinal(coordinator.hiscore_rank + 1), cx, y + 28, _c("r" if blink else "q"))
		elif App.championship != null:
			PixelFont.draw_text_centered(self, "CHAMPIONSHIP ROUND %d OF 5 DONE" % App.championship.round_index(), cx, y + 28, _c("y"))
		elif not done:
			PixelFont.draw_text_centered(self, "ONLY FINISHED RUNS SET BEST TIMES", cx, y + 28, _c("J"))
	# Menu.
	for i in coordinator.RESULT_ITEMS.size():
		var sel: bool = i == coordinator.result_index
		var label: String = coordinator.RESULT_ITEMS[i]
		PixelFont.draw_text_centered(self, ("> %s <" % label) if sel else label, cx, r.end.y - 54 + i * 12, _c("q") if sel else _c("J"))


## One-pixel outline made of filled rects so it stays pixel exact.
func _border(r: Rect2, col: Color) -> void:
	draw_rect(Rect2(r.position.x, r.position.y, r.size.x, 1), col)
	draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), col)
	draw_rect(Rect2(r.position.x, r.position.y, 1, r.size.y), col)
	draw_rect(Rect2(r.end.x - 1, r.position.y, 1, r.size.y), col)


func _panel(r: Rect2) -> void:
	HudKit.panel(self, r.grow(3), "C")
