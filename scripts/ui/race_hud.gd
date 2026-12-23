extends Node2D
## HUD for the Two-Player River Race on the 640x360 canvas: a compact panel
## for each player in the 104 px strip under their view (P1 left, P2 right),
## per-view overlays (countdown, GO!, finished-and-waiting), the shared pause
## panel and the race results with the Fastest Pilot and Top Ace awards.

const Difficulty = preload("res://scripts/gameplay/difficulty.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const RaceAwards = preload("res://scripts/gameplay/race_awards.gd")
const HudKit = preload("res://scripts/ui/hud_kit.gd")
const InitialsEntry = preload("res://scripts/ui/initials_entry.gd")

const VIEW_W := 320.0
const VIEW_H := 256.0
const STRIP_Y := 256.0
## Player identity colours, always shown with the P1/P2 label as well.
const PLAYER_COL := ["r", "t"]

var coordinator: Node  # river_race.gd


func _c(key: String) -> Color:
	return Palette.color(key)


func _text(t: String, pos: Vector2, key: String = "q", scale: int = 1) -> void:
	PixelFont.draw_text(self, t, pos, _c(key), scale)


func _text_right(t: String, right_x: float, y: float, key: String = "q", scale: int = 1) -> void:
	PixelFont.draw_text(self, t, Vector2(right_x - PixelFont.text_width(t, scale), y), _c(key), scale)


func _draw() -> void:
	if coordinator == null or coordinator.worlds.size() < 2:
		return
	# Strip background and the line between the two views.
	HudKit.panel(self, Rect2(0, STRIP_Y, 320, 104))
	HudKit.panel(self, Rect2(320, STRIP_Y, 320, 104))
	draw_rect(Rect2(319, 0, 2, STRIP_Y), _c("m"))
	for p in 2:
		var w = coordinator.worlds[p]
		var rival = coordinator.worlds[1 - p]
		var x0 := VIEW_W * p
		_draw_player_panel(p + 1, w, rival, x0)
		_draw_view_overlay(p + 1, w, x0)

	if Settings.show_fps:
		# 0.13.0: one frame-rate counter for the race, at the top of the divider.
		var fps := "%d FPS" % Engine.get_frames_per_second()
		var fw := PixelFont.text_width(fps) + 6
		HudKit.well(self, Rect2(320 - fw / 2.0, 3, fw, 11))
		PixelFont.draw_text_centered(self, fps, 320, 5, _c("y") if Engine.get_frames_per_second() >= 58 else _c("x"))
	if coordinator.paused and coordinator.pause_options != null:
		coordinator.pause_options.draw(self, 320, 60)
	elif coordinator.paused:
		_draw_pause()
	if coordinator.showing_results():
		if coordinator.report_open():
			var blink := int(coordinator.worlds[0].anim_time * 3.0) % 2 == 0
			for p in 2:
				coordinator.reports[p].draw(self, Vector2(VIEW_W * p + 8, 6), blink)
		elif coordinator.entering_initials():
			for p in 2:
				var e = coordinator.entries[p]
				if e != null:
					e.draw(self, VIEW_W * p + VIEW_W / 2.0, 60, PLAYER_COL[p], "P%d NEW HIGH SCORE!" % (p + 1))
				else:
					_panel(Rect2(VIEW_W * p + 84, 100, 152, 24))
					PixelFont.draw_text_centered(self, "P%d: NO HIGH SCORE" % (p + 1), VIEW_W * p + VIEW_W / 2.0, 108, _c("J"))
		else:
			_draw_results()


# ---------------------------------------------------------------- strip

## 0.16.0: the gap to the rival in nautical miles, short enough for the
## strip: "0.23NM", "1.40NM", "12.1NM".
static func _gap_nm(w, gap_px: int) -> String:
	var n: float = w.tuning.nm(float(gap_px))
	return ("%.1fNM" if n >= 9.995 else "%.2fNM") % n


func _draw_player_panel(player: int, w, rival, x0: float) -> void:
	var st: RunState = w.state
	var col: String = PLAYER_COL[player - 1]
	var right := x0 + VIEW_W - 8.0

	# Row 1: identity, status, score.
	_text("P%d" % player, Vector2(x0 + 8, 261), col, 2)
	var status_key := "J"
	var status := "FLYING"
	match st.status:
		RunState.Status.READY:
			status = "GET READY"
		RunState.Status.RESPAWNING:
			status = "RESPAWNING"
			status_key = "x"
		RunState.Status.COMPLETE:
			status = "FINISHED!"
			status_key = "y"
		RunState.Status.FAILED:
			status = st.fail_reason
			status_key = "u"
	_text(status, Vector2(x0 + 38, 265), status_key)
	_text("%06d" % st.score, Vector2(right - PixelFont.text_width("000000", 2), 261), "q", 2)
	_text_right("SCORE", right - PixelFont.text_width("000000", 2) - 6, 265, "J")

	# Row 2: time, penalties, distance to the final bridge (0.16.0), lives.
	_text(RunState.format_time(st.total_time_ms()), Vector2(x0 + 8, 279), "q", 2)
	if st.time_penalty_ms > 0:
		_text("+%dS" % (st.time_penalty_ms / 1000), Vector2(x0 + 112, 283), "s")
	if not st.final_bridge_destroyed:
		_text("TGT", Vector2(x0 + 148, 283), "J")
		_text(w.tuning.nm_text(w.distance_to_bridge()), Vector2(x0 + 170, 283), "q")
	var icon = Sprites.get_tex("life_icon")
	var shown := maxi(0, st.lives)
	if shown <= 4:
		for i in shown:
			draw_texture(icon, Vector2(right - 11 - i * 13, 281))
		_text_right("LIVES", right - shown * 13 - 4, 283, "J")
	else:
		# 0.12.0: extra lives can stack up; one icon and a count.
		var t := "X%d" % shown
		_text_right(t, right, 283, "q")
		var ix := right - PixelFont.text_width(t) - 13
		draw_texture(icon, Vector2(ix, 281))
		_text_right("LIVES", ix - 4, 283, "J")

	# Row 3: fuel and throttle.
	_text("FUEL", Vector2(x0 + 8, 298), "J")
	var gauge := Rect2(x0 + 36, 298, 110, 7)
	var fuel_key := "y"
	var fuel_lit := "Q"
	if st.fuel <= w.tuning.critical_fuel_warn:
		fuel_key = "u"
		fuel_lit = "1"
	elif st.fuel <= w.tuning.low_fuel_warn:
		fuel_key = "x"
		fuel_lit = "0"
	var flash_on := Settings.reduce_flashing or int(w.anim_time * 4.0) % 2 == 0
	HudKit.gauge(self, gauge, 0.0 if (fuel_key == "u" and not flash_on) else st.fuel / 100.0, fuel_key, fuel_lit, 3)
	_text("%d%%" % int(ceil(st.fuel)), Vector2(x0 + 152, 298), "q")
	_text("THR", Vector2(x0 + 184, 298), "J")
	# 0.16.0: airspeed in knots; the gauge is 10 px shorter to make room.
	HudKit.gauge(self, Rect2(x0 + 206, 298, 60, 7), st.throttle, "t", "q", 3)
	_text_right("%d KTS" % w.tuning.shown_speed(st.throttle), right, 298, "q")

	# Row 4: final bridge hits left, kills, bombs and chaff carried, gap to the rival.
	_text("BRIDGE", Vector2(x0 + 8, 312), "J")
	if st.final_bridge_destroyed:
		_text("DOWN", Vector2(x0 + 50, 312), "y")
	else:
		for i in w.tuning.final_bridge_hp:
			var filled: bool = i < w.bridge_hp
			draw_rect(Rect2(x0 + 50 + i * 7, 312, 5, 7), _c("s") if filled else _c("E"))  # 0.9.1: six fit before KILLS
	_text("KILLS %d" % st.enemies_destroyed, Vector2(x0 + 96, 312), "q")
	# 0.15.1: smart bombs and chaff carried, moved here off the view.
	# 0.16.0: 4-6 px further left, to make room for "BEHIND 0.25NM".
	_text("BOMB", Vector2(x0 + 152, 312), "J")
	_text("%d" % w.bombs, Vector2(x0 + 178, 312), "q" if w.bombs > 0 else "E")
	_text("CHAFF", Vector2(x0 + 190, 312), "J")
	_text("%d" % w.chaff, Vector2(x0 + 222, 312), "q" if w.chaff > 0 else "u")
	if not st.is_finished() and not rival.state.is_finished() and st.status != RunState.Status.READY:
		var gap := int(st.world_progress - rival.state.world_progress)
		if absi(gap) < 8:
			_text_right("LEVEL", right, 312, "J")
		elif gap > 0:
			_text_right("AHEAD %s" % _gap_nm(w, gap), right, 312, "y")
		else:
			_text_right("BEHIND %s" % _gap_nm(w, -gap), right, 312, "x")

	# Row 5: progress to the final bridge, with the rival as a small tick.
	var bar := Rect2(x0 + 8, 328, VIEW_W - 16, 4)
	HudKit.well(self, bar)
	draw_rect(bar, _c("b"))
	var total: float = w.course.final_bridge_progress
	var frac := clampf(st.world_progress / total, 0.0, 1.0)
	draw_rect(Rect2(bar.position, Vector2(roundf(bar.size.x * frac), bar.size.y)), _c("c"))
	for g in w.fuel_gates:
		var gx: float = bar.position.x + roundf(bar.size.x * g.spawn_progress / total)
		draw_rect(Rect2(gx, bar.position.y + 5, 2, 2), _c("y") if g.alive and not g.used else _c("E"))
	draw_rect(Rect2(bar.end.x - 1, bar.position.y - 3, 3, 10), _c("s"))
	var rfrac := clampf(rival.state.world_progress / total, 0.0, 1.0)
	draw_rect(Rect2(roundf(bar.position.x + bar.size.x * rfrac) - 1, bar.position.y - 4, 2, 4), _c(PLAYER_COL[2 - player]))
	draw_rect(Rect2(roundf(bar.position.x + bar.size.x * frac) - 1, bar.position.y - 4, 3, 12), _c(col))

	# Row 6: the most important alert or message for this player.
	var flash := Settings.reduce_flashing or int(w.anim_time * 3.0) % 2 == 0
	var cx := x0 + VIEW_W / 2.0
	var y := 344.0
	if w.final_alert_active():
		if flash:
			PixelFont.draw_text_centered(self, "FINAL BRIDGE AHEAD", cx, y, _c("s"))
	elif not st.is_finished() and st.status == RunState.Status.ACTIVE and st.fuel <= w.tuning.low_fuel_warn:
		var critical: bool = st.fuel <= w.tuning.critical_fuel_warn
		if flash or not critical:
			PixelFont.draw_text_centered(self, "FUEL CRITICAL" if critical else "LOW FUEL", cx, y, _c("u") if critical else _c("x"))
	elif w.message_t > 0.0 and w.message != "GO!":
		PixelFont.draw_text_centered(self, w.message.substr(0, 52), cx, y, _c("q"))


# ---------------------------------------------------------------- views

func _draw_view_overlay(player: int, w, x0: float) -> void:
	var st: RunState = w.state
	var cx := x0 + VIEW_W / 2.0
	if st.status == RunState.Status.READY:
		var n := int(ceil(w.state_timer))
		_panel(Rect2(cx - 70, 58, 140, 60))
		PixelFont.draw_banded_centered(self, "GET READY", cx, 68, 2, HudKit.BANDS_GOLD)
		PixelFont.draw_banded_centered(self, str(n), cx, 90, 2, HudKit.BANDS_STEEL)
	elif w.message_t > 0.0 and w.message == "GO!":
		PixelFont.draw_banded_centered(self, "GO!", cx, 70, 4, HudKit.BANDS_GOLD)

	if st.is_finished() and w.finished_time > 1.0 and not coordinator.race_over():
		var done := st.status == RunState.Status.COMPLETE
		var r := Rect2(cx - 120, 64, 240, 92)
		_panel(r)
		PixelFont.draw_text_centered(self, "COURSE COMPLETE" if done else st.fail_reason, cx, r.position.y + 8, _c("y") if done else _c("u"), 2)
		PixelFont.draw_text_centered(self, "TIME %s" % (RunState.format_time(st.total_time_ms()) if done else "NO TIME"), cx, r.position.y + 32, _c("q"))
		PixelFont.draw_text_centered(self, "SCORE %d" % st.score, cx, r.position.y + 44, _c("q"))
		if int(w.anim_time * 2.0) % 2 == 0:
			PixelFont.draw_text_centered(self, "WAITING FOR P%d TO FINISH" % (3 - player), cx, r.position.y + 68, _c("J"))

	if App.debug_overlay:
		var lines := [
			"FPS %d" % Engine.get_frames_per_second(),
			"PROG %d" % int(st.world_progress),
			"SPD %d" % int(w.current_speed()),
			"HASH %s" % st.course_hash,
		]
		for i in lines.size():
			_text(lines[i], Vector2(x0 + 4, 4 + i * 9), "p")
		if w.god_mode:
			_text("GOD MODE", Vector2(x0 + 4, 4 + lines.size() * 9), "p")


func _draw_pause() -> void:
	var r := Rect2(220, 60, 200, 130)
	_panel(r)
	PixelFont.draw_banded_centered(self, "PAUSED", 320, r.position.y + 8, 2, HudKit.BANDS_GOLD)
	var who: String = coordinator.pause_note if coordinator.paused_by == 0 else "BY P%d" % coordinator.paused_by
	PixelFont.draw_text_centered(self, who, 320, r.position.y + 28, _c("x") if coordinator.paused_by == 0 else _c("J"))
	for i in coordinator.PAUSE_ITEMS.size():
		var sel: bool = i == coordinator.pause_index
		var label: String = coordinator.PAUSE_ITEMS[i]
		PixelFont.draw_text_centered(self, ("> %s <" % label) if sel else label, 320, r.position.y + 48 + i * 14, _c("q") if sel else _c("J"))
	PixelFont.draw_text_centered(self, "A SELECT  B RESUME", 320, r.end.y - 10, _c("E"))


# ---------------------------------------------------------------- results

func _draw_results() -> void:
	var r := Rect2(32, 8, 576, 240)
	_panel(r)
	var w1 = coordinator.worlds[0]
	var w2 = coordinator.worlds[1]
	var s1: RunState = w1.state
	var s2: RunState = w2.state
	var aw: Dictionary = coordinator.awards
	PixelFont.draw_banded_centered(self, "RACE RESULTS", 320, r.position.y + 6, 2, HudKit.BANDS_GOLD)
	PixelFont.draw_text_centered(self, "%s - %s" % [w1.course.display_name, Difficulty.name_of(s1.difficulty)], 320, r.position.y + 24, _c("J"))

	var lx := r.position.x + 16
	var c1 := r.position.x + 330
	var c2 := r.position.x + 470
	PixelFont.draw_text_centered(self, "P1", c1, r.position.y + 38, _c(PLAYER_COL[0]), 2)
	PixelFont.draw_text_centered(self, "P2", c2, r.position.y + 38, _c(PLAYER_COL[1]), 2)
	var rows := [
		["STATUS", _status(s1), _status(s2)],
		["TIME", _time(s1), _time(s2)],
		["  PENALTIES", "+%dS" % (s1.time_penalty_ms / 1000), "+%dS" % (s2.time_penalty_ms / 1000)],
		["SCORE", str(s1.score), str(s2.score)],
		["ENEMIES DESTROYED", str(s1.enemies_destroyed), str(s2.enemies_destroyed)],
		["SHOTS / HIT", "%d / %d%%" % [s1.shots_fired, s1.accuracy_pct()], "%d / %d%%" % [s2.shots_fired, s2.accuracy_pct()]],
		["LIVES LOST", str(s1.lives_lost), str(s2.lives_lost)],
		["FUEL LEFT", "%d%%" % int(ceil(s1.fuel)), "%d%%" % int(ceil(s2.fuel))],
	]
	var y := r.position.y + 58
	for i in rows.size():
		var row: Array = rows[i]
		_text(row[0], Vector2(lx, y), "J")
		var k1 := "q"
		var k2 := "q"
		if i == 0:
			k1 = "y" if s1.status == RunState.Status.COMPLETE else "u"
			k2 = "y" if s2.status == RunState.Status.COMPLETE else "u"
		PixelFont.draw_text_centered(self, row[1], c1, y, _c(k1))
		PixelFont.draw_text_centered(self, row[2], c2, y, _c(k2))
		y += 11
	draw_rect(Rect2(r.position.x + 10, y + 2, r.size.x - 20, 1), _c("E"))

	# Awards.
	var blink := int(w1.anim_time * 3.0) % 2 == 0
	y += 10
	_text("FASTEST PILOT", Vector2(lx, y + 4), "J")
	var fastest: Array = aw.get("fastest", [])
	var ftxt := RaceAwards.winners_label(fastest)
	_text(ftxt, Vector2(lx + 120, y), _winner_key(fastest, blink), 2)
	if not fastest.is_empty():
		_text(RunState.format_time(aw["fastest_ms"]), Vector2(lx + 132 + PixelFont.text_width(ftxt, 2), y + 4), "q")
	else:
		_text("NOBODY DESTROYED THE FINAL BRIDGE", Vector2(lx + 132 + PixelFont.text_width(ftxt, 2), y + 4), "J")
	y += 20
	_text("TOP ACE", Vector2(lx, y + 4), "J")
	var top: Array = aw.get("top_ace", [])
	var ttxt := RaceAwards.winners_label(top, "-")
	_text(ttxt, Vector2(lx + 120, y), _winner_key(top, blink), 2)
	_text("%d POINTS" % aw.get("top_score", 0), Vector2(lx + 132 + PixelFont.text_width(ttxt, 2), y + 4), "q")
	y += 20
	var hs := PackedStringArray()
	for p in 2:
		var hr: int = coordinator.hiscore_ranks[p]
		if hr >= 0:
			hs.append("P%d %s PLACE" % [p + 1, InitialsEntry.ordinal(hr + 1)])
	if not hs.is_empty():
		PixelFont.draw_text_centered(self, "HIGH SCORE TABLE: " + "   ".join(hs), 320, y, _c("r" if blink else "q"))
		y += 12
	var cp: Array = coordinator.championship_points
	if cp.size() == 2:
		PixelFont.draw_text_centered(self, "CHAMPIONSHIP ROUND %d OF 5:   P1 +%d POINTS   P2 +%d POINTS" % [App.championship.round_index(), cp[0], cp[1]], 320, y, _c("y"))
		y += 12
	if (s1.status != RunState.Status.COMPLETE or s2.status != RunState.Status.COMPLETE) and y < 225:
		PixelFont.draw_text_centered(self, "ONLY A FINISHED RUN CAN WIN FASTEST PILOT", 320, y, _c("E"))

	# Menu, as a row.
	var items: Array = coordinator.RESULT_ITEMS
	var labels := PackedStringArray()
	for i in items.size():
		labels.append(("> %s <" % items[i]) if i == coordinator.result_index else String(items[i]))
	var gap := 24.0
	var total := 0.0
	for l in labels:
		total += PixelFont.text_width(l)
	total += gap * (labels.size() - 1)
	var mx := 320.0 - total / 2.0
	for i in labels.size():
		_text(labels[i], Vector2(mx, r.end.y - 14), "q" if i == coordinator.result_index else "J")
		mx += PixelFont.text_width(labels[i]) + gap


func _winner_key(ids: Array, blink: bool) -> String:
	if ids.is_empty():
		return "J"
	if ids.size() > 1:
		return "q"
	return PLAYER_COL[int(ids[0]) - 1] if blink else "q"


static func _status(st: RunState) -> String:
	return "COMPLETE" if st.status == RunState.Status.COMPLETE else st.fail_reason


static func _time(st: RunState) -> String:
	return RunState.format_time(st.total_time_ms()) if st.status == RunState.Status.COMPLETE else "NO TIME"


func _panel(r: Rect2) -> void:
	HudKit.panel(self, r.grow(3), "C")
