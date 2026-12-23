extends Node2D
## High-score tables (0.7.0): the top ten for each river, with initials,
## score, finish time, how it was played and the date. Left/right switches
## river; A, B, Enter or Esc goes back. The row just entered blinks.
## 0.10.0: each difficulty has its own tables; up/down switches level.

const RunState = preload("res://scripts/gameplay/run_state.gd")
const HudKit = preload("res://scripts/ui/hud_kit.gd")
const InitialsEntry = preload("res://scripts/ui/initials_entry.gd")
const Difficulty = preload("res://scripts/gameplay/difficulty.gd")
const RecordsScript = preload("res://scripts/services/records.gd")
const LEVEL_COLOURS := ["y", "q", "1"]

const PANEL := Rect2(64, 46, 512, 264)

## [[board id per level (easy, normal, hard)], title] for every table, in order.
var boards := []
var index := 0
var level := 1
var t := 0.0


func _ready() -> void:
	Sound.stop_engines()
	Sound.play_music("high_scores")
	boards = table_list(App.COURSES)
	level = Settings.difficulty
	for i in boards.size():
		var lv: int = boards[i][0].find(App.hiscore_board)
		if lv >= 0:
			index = i
			level = lv
	if App.attract:
		level = Difficulty.NORMAL


## 0.26.8: one table per river on the river select screen (it stopped at
## the first five, so Ember Basin, Emerald Delta and Cascade Pass could not
## be viewed), then the championship. [[board id per level], title] each.
static func table_list(courses: Array) -> Array:
	var out := []
	for path in courses:
		var c = load(path)
		var ids := []
		for lv in 3:
			ids.append(RecordsScript.board_for(c.id, c.version, lv))
		out.append([ids, c.display_name])
	out.append([[RecordsScript.championship_board(0), RecordsScript.championship_board(1), RecordsScript.championship_board(2)], "CHAMPIONSHIP"])
	return out


## The board id on show.
func _board() -> String:
	return boards[index][0][level]


func _input(event: InputEvent) -> void:
	if App.attract and App.is_activity(event):
		get_viewport().set_input_as_handled()
		App.end_attract()


func _process(delta: float) -> void:
	t += delta
	if App.attract:
		# 0.9.0 attract mode: each table in turn, then back to the title.
		var shown := int(t / App.ATTRACT_TABLE)
		if shown >= boards.size():
			App.attract = false
			set_process(false)
			App.goto(App.MENU_SCENE)
			return
		index = shown
		queue_redraw()
		return
	if Input.is_action_just_pressed("ui_left"):
		index = (index + boards.size() - 1) % boards.size()
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_right"):
		index = (index + 1) % boards.size()
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_up"):
		level = (level + 2) % 3
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_down"):
		level = (level + 1) % 3
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_cancel") or Input.is_action_just_pressed("p1_fire"):
		Sound.play("back")
		var back := App.hiscore_return
		App.hiscore_board = ""
		App.hiscore_highlight = -1
		App.goto(back)
	queue_redraw()


func _draw() -> void:
	PixelFont.draw_banded_centered(self, "HIGH SCORES", 320, 10, 3, HudKit.BANDS_GOLD, "v")
	HudKit.panel(self, PANEL, "D")
	var title: String = boards[index][1]
	var blink := int(t * 4.0) % 2 == 0
	PixelFont.draw_text_centered(self, title, 320, PANEL.position.y + 10, Palette.color("q"), 2)
	PixelFont.draw_text(self, "<", Vector2(PANEL.position.x + 16, PANEL.position.y + 10), Palette.color("r"), 2)
	PixelFont.draw_text(self, ">", Vector2(PANEL.end.x - 28, PANEL.position.y + 10), Palette.color("r"), 2)
	var tag := "TABLE %d OF %d   " % [index + 1, boards.size()]
	var lname := Difficulty.name_of(level)
	var tx := roundf(320.0 - (PixelFont.text_width(tag) + PixelFont.text_width(lname)) * 0.5)
	PixelFont.draw_text(self, tag, Vector2(tx, PANEL.position.y + 28), Palette.color("E"))
	PixelFont.draw_text(self, lname, Vector2(tx + PixelFont.text_width(tag), PANEL.position.y + 28), Palette.color(LEVEL_COLOURS[level]))

	var x := PANEL.position.x + 24.0
	var cols := [x, x + 52, x + 120, x + 222, x + 318, x + 394]
	var hy := PANEL.position.y + 46.0
	var heads := ["PLACE", "NAME", "SCORE", "TIME", "MODE", "DATE"]
	for i in heads.size():
		PixelFont.draw_text(self, heads[i], Vector2(cols[i], hy), Palette.color("J"))
	HudKit.groove(self, x, hy + 10, PANEL.size.x - 48)

	var entries: Array = Records.hiscores(_board())
	for i in Records.TABLE_SIZE:
		var y := hy + 16.0 + i * 18.0
		var hl: bool = i == App.hiscore_highlight and _board() == App.hiscore_board
		if hl:
			HudKit.well(self, Rect2(x - 6, y - 4, PANEL.size.x - 36, 15))
		var key := "q" if i < 3 else "p"
		if hl:
			key = "r" if blink else "q"
		PixelFont.draw_text(self, InitialsEntry.ordinal(i + 1), Vector2(cols[0], y), Palette.color("r" if i == 0 else key))
		if i >= entries.size():
			PixelFont.draw_text(self, "---", Vector2(cols[1], y), Palette.color("E"))
			PixelFont.draw_text(self, "-", Vector2(cols[2], y), Palette.color("E"))
			continue
		var e: Dictionary = entries[i]
		PixelFont.draw_text(self, String(e["initials"]), Vector2(cols[1], y), Palette.color(key), 1)
		var sc := str(int(e["score"]))
		PixelFont.draw_text(self, sc, Vector2(cols[2] + 60 - PixelFont.text_width(sc), y), Palette.color(key))
		var tm := int(e.get("time_ms", -1))
		PixelFont.draw_text(self, RunState.format_time(tm) if tm >= 0 else "NOT FINISHED", Vector2(cols[3], y), Palette.color(key if tm >= 0 else "E"))
		PixelFont.draw_text(self, String(e.get("mode", "SOLO")), Vector2(cols[4], y), Palette.color(key))
		var d := String(e.get("date", ""))
		PixelFont.draw_text(self, d, Vector2(cols[5], y), Palette.color("J"))

	PixelFont.draw_text_centered(self, "EVERY GAME HAS A NEW ENEMY LAYOUT, SAME RIVER AND SAME ENEMY COUNTS", 320, 318, Palette.color("E"))
	if App.attract:
		if int(t * 2.0) % 2 == 0 or Settings.reduce_flashing:
			PixelFont.draw_text_centered(self, "PRESS ANY BUTTON TO PLAY", 320, 336, Palette.color("r"))
	else:
		PixelFont.draw_text_centered(self, "LEFT/RIGHT TABLE   UP/DOWN DIFFICULTY   A / B / ENTER / ESC BACK", 320, 336, Palette.color("J"))
