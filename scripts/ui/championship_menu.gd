extends Node2D
## Championship screen (GDD 8.4, Milestone 6): choose one or two players,
## see the standings after every round, and the final result. A saved,
## unfinished championship can be continued from here.

const Championship = preload("res://scripts/gameplay/championship.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const HudKit = preload("res://scripts/ui/hud_kit.gd")
const InitialsEntry = preload("res://scripts/ui/initials_entry.gd")
const Difficulty = preload("res://scripts/gameplay/difficulty.gd")
const Conditions = preload("res://scripts/gameplay/conditions.gd")
const LEVEL_COLOURS := ["y", "q", "1"]

const PANEL := Rect2(16, 44, 608, 236)
## 0.27.0: the setup page's panel is shorter (its text ends well above the
## bottom), so its six menu rows (with CONTINUE) fit above the help line.
const SETUP_PANEL := Rect2(16, 44, 608, 204)
const PLAYER_COL := ["r", "t"]

var names := []       # river display names, in championship order
var items := []
var index := 0
var confirm_new := 0  # players of a new championship waiting for a second A press
var saved = null      # unfinished championship on disk (setup screen only)
var entries := [null, null]
var board_ranks := [-1, -1]
var _final_checked := false
var t := 0.0


func _ready() -> void:
	Sound.stop_engines()
	InputSetup.set_solo(true)
	for p in Championship.COURSES:
		names.append(load(p).display_name)
	if App.championship == null:
		saved = Championship.load_saved()
		Sound.play_music("briefing")
	elif App.championship.is_over():
		Sound.play_music("completed")
	else:
		Sound.play_music("briefing")
	_build_items()


func _mode() -> String:
	if App.championship == null:
		return "setup"
	return "final" if App.championship.is_over() else "standings"


func _build_items() -> void:
	match _mode():
		"setup":
			items = []
			if saved != null:
				items.append("continue")
			# 0.10.0: the difficulty for a new championship (left/right).
			# 0.27.0: and day, night or fog, which every round is flown in.
			items.append_array(["level", "conditions", "new1", "new2", "back"])
		"standings":
			items = ["next", "quit"]
		"final":
			items = ["hiscores", "menu"]
	index = 0
	if _mode() == "setup" and saved == null:
		index = items.find("new1")  # start on 1 PLAYER; level and conditions are above


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if _mode() == "final" and not _final_checked:
		_check_final_hiscores()
	if entries[0] != null or entries[1] != null:
		_update_entries(delta)
		return
	var on_choice: bool = items[index] == "level" or items[index] == "conditions"
	if on_choice and (Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("ui_right")):
		var step := -1 if Input.is_action_just_pressed("ui_left") else 1
		if items[index] == "level":
			_set_level(Settings.difficulty + step)
		else:
			_set_conditions(Settings.conditions + step)
	elif Input.is_action_just_pressed("ui_up") or Input.is_action_just_pressed("ui_left"):
		index = (index + items.size() - 1) % items.size()
		confirm_new = 0
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_down") or Input.is_action_just_pressed("ui_right"):
		index = (index + 1) % items.size()
		confirm_new = 0
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_accept"):
		_activate(items[index])
	elif Input.is_action_just_pressed("ui_cancel"):
		Sound.play("back")
		if _mode() == "setup":
			App.goto(App.MENU_SCENE)
		elif _mode() == "final":
			_activate("menu")
		else:
			index = items.find("quit")


func _set_level(level: int) -> void:
	Settings.difficulty = clampi(level, Difficulty.EASY, Difficulty.HARD)
	Settings.save()
	confirm_new = 0
	Sound.play("move")


## 0.27.0: day, night or fog for a new championship (the same saved choice
## as the river select screen).
func _set_conditions(mode: int) -> void:
	Settings.conditions = clampi(mode, Conditions.DAY, Conditions.FOG)
	Settings.save()
	confirm_new = 0
	Sound.play("move")


func _activate(item: String) -> void:
	if item == "level":
		_set_level((Settings.difficulty + 1) % 3)  # A cycles through the levels
		return
	if item == "conditions":
		_set_conditions((Settings.conditions + 1) % 3)
		return
	Sound.play("select")
	match item:
		"continue":
			App.championship = saved
			App.start_championship_round()
		"new1", "new2":
			var n := 1 if item == "new1" else 2
			if saved != null and confirm_new != n:
				confirm_new = n  # starting again replaces the saved one
				Sound.play("warn")
				return
			App.forget_saved_championship()
			App.championship = Championship.new(n, Settings.difficulty, Settings.conditions)
			App.start_championship_round()
		"back":
			App.goto(App.MENU_SCENE)
		"next":
			App.start_championship_round()
		"quit":
			App.end_championship()
			App.goto(App.MENU_SCENE)
		"hiscores":
			App.show_high_scores(Records.championship_board(App.championship.difficulty), board_ranks.max(), App.CHAMPIONSHIP_SCENE)
		"menu":
			App.end_championship()
			App.goto(App.MENU_SCENE)


# ---------------------------------------------------------------- final

func _check_final_hiscores() -> void:
	_final_checked = true
	var c = App.championship
	# 0.27.0: only once per championship. Coming back here from HIGH SCORES
	# opened a new copy of this screen, which offered the same totals again
	# (and added them again).
	if c.final_scores_entered:
		return
	c.final_scores_entered = true
	var scores := []
	for tot in c.totals():
		scores.append(int(tot["score"]))
	var ranks: Array = Records.hiscore_ranks(Records.championship_board(App.championship.difficulty), scores)
	for p in c.players:
		if int(ranks[p]) >= 0:
			entries[p] = InitialsEntry.new(p + 1, int(ranks[p]), scores[p], Records.last_initials(p + 1))
			entries[p].use_ui_actions = c.players == 1
	if c.players == 2:
		InputSetup.set_solo(false)


func _update_entries(delta: float) -> void:
	var all_done := true
	for e in entries:
		if e != null:
			e.update(delta)
			all_done = all_done and e.done
			e.waiting_note = e.done
	if not all_done:
		return
	var c = App.championship
	var tots: Array = c.totals()
	var order := range(c.players)
	order.sort_custom(func(a, b): return int(tots[a]["score"]) > int(tots[b]["score"]) or (int(tots[a]["score"]) == int(tots[b]["score"]) and a < b))
	for p in order:
		var e = entries[p]
		if e == null:
			continue
		var all5: bool = int(tots[p]["completed"]) == Championship.COURSES.size()
		Records.set_last_initials(p + 1, e.initials())
		board_ranks[p] = Records.add_hiscore(Records.championship_board(App.championship.difficulty), e.initials(), int(tots[p]["score"]),
			int(tots[p]["time_ms"]) if all5 else -1, all5, "CHAMP %dP" % c.players)
	entries = [null, null]
	InputSetup.set_solo(true)


# ---------------------------------------------------------------- drawing

func _draw() -> void:
	PixelFont.draw_banded_centered(self, "CHAMPIONSHIP", 320, 8, 3, HudKit.BANDS_GOLD, "v")
	HudKit.panel(self, _panel(), "D")
	match _mode():
		"setup":
			_draw_setup()
		_:
			_draw_table()
	_draw_items()
	if entries[0] != null or entries[1] != null:
		var c = App.championship
		for p in 2:
			var e = entries[p]
			if e == null:
				continue
			var cx := 320.0 if c.players == 1 else 160.0 + 320.0 * p
			e.draw(self, cx, 110, PLAYER_COL[p], "CHAMPIONSHIP HIGH SCORE!" if c.players == 1 else "P%d CHAMPIONSHIP HIGH!" % (p + 1))


func _panel() -> Rect2:
	return SETUP_PANEL if _mode() == "setup" else PANEL


func _text(s: String, x: float, y: float, key: String = "q", scale: int = 1) -> void:
	PixelFont.draw_text(self, s, Vector2(x, y), Palette.color(key), scale)


func _text_r(s: String, right: float, y: float, key: String = "q") -> void:
	PixelFont.draw_text(self, s, Vector2(right - PixelFont.text_width(s), y), Palette.color(key))


## "NORMAL", or "HARD, FOG" when not flown by day (0.27.0).
static func _level_and_conditions(c) -> String:
	var s := Difficulty.name_of(c.difficulty)
	if int(c.conditions) != Conditions.DAY:
		s += ", " + Conditions.name_of(c.conditions)
	return s


## 0.18.0: "FIVE", "SIX"... for the number of rivers in the Championship.
const NUMBER_WORDS := ["NO", "ONE", "TWO", "THREE", "FOUR", "FIVE", "SIX", "SEVEN", "EIGHT", "NINE", "TEN"]


static func count_word(n: int) -> String:
	return NUMBER_WORDS[n] if n < NUMBER_WORDS.size() else str(n)


func _draw_setup() -> void:
	var x := PANEL.position.x + 20
	var y := PANEL.position.y + 12
	var n := names.size()
	_text("ALL %s RIVERS, ONE AFTER ANOTHER:" % count_word(n), x, y, "r")
	# 0.18.0: more than five rivers go in two columns.
	var per_col := n if n <= 5 else ceili(n / 2.0)
	for i in n:
		_text("%d. %s" % [i + 1, names[i]], x + 12 + (i / per_col) * 290, y + 14 + (i % per_col) * 11, "q")
	y += 76
	_text("TWO PLAYERS, ON EACH RIVER:", x, y, "r")
	_text("3 POINTS  FASTEST FINISH (A FINISHED RUN ONLY)", x + 12, y + 13, "J")
	_text("2 POINTS  HIGHEST SCORE", x + 12, y + 24, "J")
	_text("1 POINT   DESTROYING THE FINAL BRIDGE", x + 12, y + 35, "J")
	_text("TIES: BOTH PLAYERS GET THE POINTS. MOST POINTS WINS. IF LEVEL: MORE RIVERS", x, y + 50, "E")
	_text("COMPLETED, THEN LOWER TOTAL TIME, THEN HIGHER TOTAL SCORE.", x, y + 61, "E")
	_text("ONE PLAYER: YOUR TOTAL SCORE OVER ALL %s RIVERS. EACH RIVER IS FLOWN ONCE;" % count_word(n), x, y + 78, "E")
	_text("PROGRESS IS SAVED AFTER EVERY RIVER.", x, y + 89, "E")


func _draw_table() -> void:
	var c = App.championship
	var x := PANEL.position.x + 14.0
	var y := PANEL.position.y + 10.0
	var over: bool = c.is_over()
	var n: int = Championship.COURSES.size()
	# 0.18.0: rows close up a little when there are more than five rivers.
	var step := 14.0 if n <= 5 else 12.0
	var head := "FINAL STANDINGS" if over else "STANDINGS AFTER ROUND %d OF %d" % [c.round_index(), n]
	head += " (%s)" % _level_and_conditions(c)
	PixelFont.draw_text_centered(self, head, 320, y, Palette.color("r"))
	y += 16
	if c.players == 1:
		var cols := [x, x + 220, x + 330, x + 440, x + 520]
		for k in 5:
			_text(["RIVER", "STATUS", "TIME", "SCORE", "KILLS"][k], cols[k], y, "J")
		HudKit.groove(self, x, y + 10, PANEL.size.x - 28)
		for i in n:
			var ry := y + 16 + i * step
			var played: bool = i < c.rounds.size()
			_text(names[i], cols[0], ry, "q" if played else ("r" if i == c.rounds.size() else "E"))
			if not played:
				_text("NEXT" if i == c.rounds.size() else "-", cols[1], ry, "r" if i == c.rounds.size() else "E")
				continue
			var r: Dictionary = c.rounds[i][0]
			_text("COMPLETE" if r["completed"] else "FAILED", cols[1], ry, "y" if r["completed"] else "u")
			_text(RunState.format_time(int(r["time_ms"])) if r["completed"] else "NO TIME", cols[2], ry)
			_text(str(int(r["score"])), cols[3], ry)
			_text(str(int(r["kills"])), cols[4], ry)
		var tot: Dictionary = c.totals()[0]
		var ty := y + 16 + n * step + 6
		HudKit.groove(self, x, ty - 4, PANEL.size.x - 28)
		_text("TOTAL", cols[0], ty, "r")
		_text("%d OF %d" % [tot["completed"], n], cols[1], ty)
		_text(RunState.format_time(int(tot["time_ms"])), cols[2], ty)
		_text(str(int(tot["score"])), cols[3], ty, "r")
		_text(str(int(tot["kills"])), cols[4], ty)
		if over:
			var msg := "ALL %s RIVERS COMPLETED!" % count_word(n) if tot["completed"] == n else "CHAMPIONSHIP OVER: %d OF %d RIVERS COMPLETED" % [tot["completed"], n]
			PixelFont.draw_text_centered(self, msg, 320, ty + 22, Palette.color("y" if tot["completed"] == n else "q"), 1)
			PixelFont.draw_text_centered(self, "TOTAL SCORE %d" % tot["score"], 320, ty + 36, Palette.color("r"), 2)
		return
	# Two players: per river, each player's time, score and points.
	var c1 := x + 200.0
	var c2 := x + 400.0
	PixelFont.draw_text_centered(self, "P1", c1 + 80, y, Palette.color("r"))
	PixelFont.draw_text_centered(self, "P2", c2 + 80, y, Palette.color("t"))
	y += 11
	_text("RIVER", x, y, "J")
	for cx in [c1, c2]:
		_text("TIME", cx, y, "J")
		_text("SCORE", cx + 64, y, "J")
		_text_r("PTS", cx + 172, y, "J")
	HudKit.groove(self, x, y + 10, PANEL.size.x - 28)
	var step2 := 13.0 if n <= 5 else 11.0
	for i in n:
		var ry := y + 15 + i * step2
		var played: bool = i < c.rounds.size()
		_text(names[i], x, ry, "q" if played else ("r" if i == c.rounds.size() else "E"))
		if not played:
			if i == c.rounds.size():
				_text("NEXT", c1, ry, "r")
			continue
		var pts: Array = Championship.round_points(c.rounds[i])
		for p in 2:
			var r: Dictionary = c.rounds[i][p]
			var cx: float = [c1, c2][p]
			_text(RunState.format_time(int(r["time_ms"])) if r["completed"] else "FAILED", cx, ry, "q" if r["completed"] else "u")
			_text(str(int(r["score"])), cx + 64, ry)
			_text_r("+%d" % pts[p], cx + 172, ry, "y" if pts[p] > 0 else "E")
	var tots: Array = c.totals()
	var ty := y + 15 + n * step2 + 5
	HudKit.groove(self, x, ty - 4, PANEL.size.x - 28)
	_text("TOTAL", x, ty, "r")
	for p in 2:
		var cx: float = [c1, c2][p]
		_text(RunState.format_time(int(tots[p]["time_ms"])), cx, ty, "J")
		_text(str(int(tots[p]["score"])), cx + 64, ty, "J")
		_text("%d/%d" % [tots[p]["completed"], n], cx + 112, ty, "J")
		_text_r(str(int(tots[p]["points"])), cx + 172, ty, "r")
	var st: Array = c.standings()
	var sy := ty + 18
	if over:
		var w: Array = c.winners()
		var blink := int(t * 3.0) % 2 == 0
		var title := "P%d IS THE CHAMPION!" % w[0] if w.size() == 1 else "SHARED CHAMPIONSHIP!"
		PixelFont.draw_banded_centered(self, title, 320, sy, 2, HudKit.BANDS_GOLD if blink else HudKit.BANDS_STEEL)
		sy += 22
	var line := ""
	for k in st.size():
		var s: Dictionary = st[k]
		line += "%s P%d %d PTS" % [InitialsEntry.ordinal(s["place"]), s["player"], s["points"]]
		if k < st.size() - 1:
			line += "   "
	PixelFont.draw_text_centered(self, line, 320, sy, Palette.color("q"))
	if st.size() > 1 and st[1]["decided_by"] != "":
		var why: String = st[1]["decided_by"]
		var note := "LEVEL ON EVERYTHING" if why == "TIED" else "DECIDED BY " + why
		PixelFont.draw_text_centered(self, note, 320, sy + 12, Palette.color("E"))


func _item_label(item: String) -> String:
	match item:
		"continue":
			return "CONTINUE: ROUND %d OF %d, %d PLAYER%s, %s" % [saved.round_index() + 1, Championship.COURSES.size(), saved.players, "S" if saved.players == 2 else "", _level_and_conditions(saved)]
		"level":
			var lvl: int = Settings.difficulty
			if items[index] != "level":
				return "DIFFICULTY: %s" % Difficulty.name_of(lvl)
			return "DIFFICULTY: %s%s%s" % ["< " if lvl > 0 else "  ", Difficulty.name_of(lvl), " >" if lvl < 2 else "  "]
		"conditions":
			var cond: int = Settings.conditions
			if items[index] != "conditions":
				return "FLYING IN: %s" % Conditions.name_of(cond)
			return "FLYING IN: %s%s%s" % ["< " if cond > 0 else "  ", Conditions.name_of(cond), " >" if cond < 2 else "  "]
		"new1":
			return "PRESS A AGAIN TO START OVER" if confirm_new == 1 else ("NEW: 1 PLAYER" if saved != null else "1 PLAYER")
		"new2":
			return "PRESS A AGAIN TO START OVER" if confirm_new == 2 else ("NEW: 2 PLAYERS" if saved != null else "2 PLAYERS")
		"back":
			return "BACK"
		"next":
			return "NEXT: %s" % names[App.championship.round_index()]
		"quit":
			return "QUIT TO MENU (PROGRESS SAVED)"
		"hiscores":
			return "HIGH SCORES"
		"menu":
			return "MAIN MENU"
	return item


func _draw_items() -> void:
	var y0 := _panel().end.y + 10.0
	var step := 12.0
	for i in items.size():
		var sel := i == index
		var label := _item_label(items[i])
		var y := y0 + i * step
		var key := "q" if sel else "J"
		if label.begins_with("PRESS A AGAIN"):
			key = "x"
		elif items[i] == "level":
			key = LEVEL_COLOURS[Settings.difficulty]
		elif items[i] == "conditions":
			key = Conditions.COLOURS[Settings.conditions]
		if sel and items[i] != "level" and items[i] != "conditions":  # these rows have their own arrows
			label = "> %s <" % label
		PixelFont.draw_text_centered(self, label, 320, y, Palette.color(key))
	var help := "UP/DOWN CHOOSE   LEFT/RIGHT CHANGE   A SELECT   B BACK" if _mode() == "setup" else "UP/DOWN CHOOSE   A SELECT   B BACK"
	PixelFont.draw_text_centered(self, help, 320, 348, Palette.color("E"))
