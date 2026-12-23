extends RefCounted
## Arcade-style three-initial entry for one player (0.7.0).
##
## Controller: up/down (stick, D-pad or throttle) changes the letter,
## A / Fire or right moves to the next letter, B or left goes back one.
## Fire on the third letter saves. Holding up/down scrolls. Keyboard: the
## same with the arrows (P1) or W/S/A/D (P2), Space/F to confirm,
## Backspace to go back, and P1 can simply type letters.
##
## Reads the per-player actions (p1_* / p2_*), so in a race each pilot uses
## only their own pad. The coordinator calls update() every frame and draws
## with draw().

const HudKit = preload("res://scripts/ui/hud_kit.gd")

const CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .-!?"
const REPEAT_DELAY := 0.35
const REPEAT_EVERY := 0.09

var player := 1
var rank := 0
var score := 0
var letters := [0, 0, 0]
var cursor := 0
var done := false
var anim := 0.0
## Race only: show a waiting note once this player is done.
var waiting_note := false
## Solo: Enter / Esc (and any pad's A / B through ui_accept / ui_cancel)
## confirm and go back too. Off in a race, where those reach both players.
var use_ui_actions := false
var _hold_dir := 0
var _typed_frame := -1
var _hold_t := 0.0


func _init(p_player: int = 1, p_rank: int = 0, p_score: int = 0, start: String = "AAA") -> void:
	player = p_player
	rank = p_rank
	score = p_score
	for i in 3:
		var idx := CHARS.find(start.substr(i, 1).to_upper()) if i < start.length() else 0
		letters[i] = maxi(0, idx)


func initials() -> String:
	var s := ""
	for i in letters:
		s += CHARS[i]
	return s


# ---------------------------------------------------------------- actions

func change(dir: int) -> void:
	if done:
		return
	letters[cursor] = (letters[cursor] + dir + CHARS.length()) % CHARS.length()
	Sound.play("letter")


func confirm() -> void:
	if done:
		return
	if cursor < 2:
		cursor += 1
		Sound.play("select")
	else:
		done = true
		Sound.play("go")


func back() -> void:
	if done or cursor == 0:
		return
	cursor -= 1
	Sound.play("back")


## Types a character into the current slot and moves on (keyboard).
func type_char(ch: String) -> void:
	var idx := CHARS.find(ch.to_upper())
	if done or idx < 0:
		return
	_typed_frame = Engine.get_process_frames()
	letters[cursor] = idx
	confirm()


## Reads this player's actions. Call once per frame.
func update(delta: float) -> void:
	anim += delta
	if done:
		return
	var p := "p%d_" % player
	var up := Input.is_action_pressed(p + "throttle_up")
	var down := Input.is_action_pressed(p + "throttle_down")
	var dir := 1 if up and not down else (-1 if down and not up else 0)
	if dir != 0 and dir != _hold_dir:
		change(dir)
		_hold_t = 0.0
	elif dir != 0:
		_hold_t += delta
		if _hold_t >= REPEAT_DELAY:
			_hold_t -= REPEAT_EVERY
			change(dir)
	_hold_dir = dir
	if _typed_frame == Engine.get_process_frames():
		return  # a typed letter (Z is also Fire) already moved on this frame
	var ok := Input.is_action_just_pressed(p + "fire") or Input.is_action_just_pressed(p + "right")
	var cancel := Input.is_action_just_pressed(p + "back") or Input.is_action_just_pressed(p + "left")
	if use_ui_actions:
		ok = ok or Input.is_action_just_pressed("ui_accept")
		cancel = cancel or Input.is_action_just_pressed("ui_cancel")
	if ok:
		confirm()
	elif cancel:
		back()


# ---------------------------------------------------------------- drawing

static func ordinal(n: int) -> String:
	var suffix := "TH"
	if n % 100 < 11 or n % 100 > 13:
		match n % 10:
			1:
				suffix = "ST"
			2:
				suffix = "ND"
			3:
				suffix = "RD"
	return "%d%s" % [n, suffix]


## Draws the entry panel centred on cx, top at y (about 150 x 104 px).
func draw(ci: CanvasItem, cx: float, y: float, colour_key: String = "r", label: String = "") -> void:
	var r := Rect2(cx - 76, y, 152, 108)
	HudKit.panel(ci, r.grow(3), "C")
	var blink := int(anim * 4.0) % 2 == 0
	PixelFont.draw_text_centered(ci, label if label != "" else "NEW HIGH SCORE!", cx, y + 6, Palette.color(colour_key if blink else "q"))
	PixelFont.draw_text_centered(ci, "%s PLACE   %d" % [ordinal(rank + 1), score], cx, y + 18, Palette.color("q"))
	PixelFont.draw_text_centered(ci, "ENTER YOUR INITIALS", cx, y + 32, Palette.color("J"))
	var x0 := cx - 39.0
	for i in 3:
		var bx := x0 + i * 28.0
		var box := Rect2(bx, y + 46, 22, 24)
		HudKit.well(ci, box)
		var ch: String = CHARS[letters[i]]
		var key := "q"
		if not done and i == cursor:
			key = "r" if blink else "q"
			ci.draw_rect(Rect2(bx, y + 72, 22, 2), Palette.color("r"))
		elif done:
			key = "y"
		PixelFont.draw_text_centered(ci, "_" if ch == " " else ch, bx + 11, y + 51, Palette.color(key), 2)
	if done:
		PixelFont.draw_text_centered(ci, "SAVED", cx, y + 82, Palette.color("y"))
		PixelFont.draw_text_centered(ci, "WAITING..." if waiting_note else "", cx, y + 94, Palette.color("E"))
	else:
		PixelFont.draw_text_centered(ci, "UP/DOWN LETTER", cx, y + 82, Palette.color("E"))
		PixelFont.draw_text_centered(ci, "FIRE NEXT   B BACK", cx, y + 94, Palette.color("E"))
