extends RefCounted
## 0.13.0: the OPTIONS page of the pause menu (solo flights and races).
## Music and effects volume, the frame-rate counter, and a page that shows
## the controls. Changes are saved straight away (Settings), like the
## Options screen on the title menu, where the controls can be remapped.
##
## Up/down choose, left/right change, A selects, B goes back.

const HudKit = preload("res://scripts/ui/hud_kit.gd")

const ITEMS := ["music", "effects", "show_fps", "controls", "back"]
const ACTIONS := ["left", "right", "throttle_up", "throttle_down", "fire", "bomb", "chaff", "pause"]
const ACTION_NAMES := {
	"left": "STEER LEFT", "right": "STEER RIGHT", "throttle_up": "THROTTLE UP",
	"throttle_down": "THROTTLE DOWN", "fire": "FIRE", "bomb": "SMART BOMB", "chaff": "CHAFF", "pause": "PAUSE",
}

## "main" or "controls".
var page := "main"
var index := 0
## Set when the player backs out to the pause menu.
var closed := false


## Reads the menu actions for one frame.
func update() -> void:
	if page == "controls":
		if Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("ui_cancel"):
			page = "main"
			Sound.play("back")
		return
	if Input.is_action_just_pressed("ui_up"):
		index = (index + ITEMS.size() - 1) % ITEMS.size()
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_down"):
		index = (index + 1) % ITEMS.size()
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_left"):
		adjust(ITEMS[index], -1)
	elif Input.is_action_just_pressed("ui_right"):
		adjust(ITEMS[index], 1)
	elif Input.is_action_just_pressed("ui_accept"):
		activate(ITEMS[index])
	elif Input.is_action_just_pressed("ui_cancel"):
		closed = true
		Sound.play("back")


func adjust(item: String, step: int) -> void:
	match item:
		"music":
			Sound.set_music_volume(Sound.music_volume + step)
			Sound.play("move")
		"effects":
			Sound.set_sfx_volume(Sound.sfx_volume + step)
			Sound.play("move")
		"show_fps":
			activate(item)


func activate(item: String) -> void:
	match item:
		"music", "effects":
			adjust(item, 1)
		"show_fps":
			Settings.show_fps = not Settings.show_fps
			Settings.save()
			Sound.play("select")
		"controls":
			page = "controls"
			Sound.play("select")
		"back":
			closed = true
			Sound.play("back")


# ---------------------------------------------------------------- drawing

static func _c(key: String) -> Color:
	return Palette.color(key)


func _label(item: String) -> Array:
	match item:
		"music":
			return ["MUSIC", "< %s >" % _meter(Sound.music_volume)]
		"effects":
			return ["EFFECTS", "< %s >" % _meter(Sound.sfx_volume)]
		"show_fps":
			return ["SHOW FPS", "ON" if Settings.show_fps else "OFF"]
		"controls":
			return ["CONTROLS", ">"]
	return ["BACK", ""]


## Draws the page centred on `cx`, top at `y`.
func draw(ci: CanvasItem, cx: float, y: float) -> void:
	if page == "controls":
		_draw_controls(ci, cx, y)
		return
	var r := Rect2(cx - 120, y, 240, 124)
	HudKit.panel(ci, r.grow(3), "C")
	PixelFont.draw_banded_centered(ci, "OPTIONS", cx, r.position.y + 6, 2, HudKit.BANDS_GOLD)
	for i in ITEMS.size():
		var iy := r.position.y + 30 + i * 15
		var sel := i == index
		var parts := _label(ITEMS[i])
		if sel:
			HudKit.well(ci, Rect2(r.position.x + 8, iy - 4, r.size.x - 16, 15))
			PixelFont.draw_text(ci, ">", Vector2(r.position.x + 12, iy), _c("r"))
		var key := "q" if sel else "J"
		PixelFont.draw_text(ci, parts[0], Vector2(r.position.x + 22, iy), _c(key))
		var v: String = parts[1]
		PixelFont.draw_text(ci, v, Vector2(r.end.x - 14 - PixelFont.text_width(v), iy), _c(key))
	PixelFont.draw_text_centered(ci, "LEFT/RIGHT CHANGE   A SELECT   B BACK", cx, r.end.y - 11, _c("E"))


func _draw_controls(ci: CanvasItem, cx: float, y: float) -> void:
	var r := Rect2(cx - 150, y - 10, 300, 168)
	HudKit.panel(ci, r.grow(3), "C")
	PixelFont.draw_banded_centered(ci, "CONTROLS", cx, r.position.y + 6, 2, HudKit.BANDS_GOLD)
	var c0 := r.position.x + 10
	var c1 := r.position.x + 128
	var c2 := r.position.x + 186
	var c3 := r.position.x + 244
	var hy := r.position.y + 28
	PixelFont.draw_text(ci, "P1 KEYS", Vector2(c1, hy), _c("E"))
	PixelFont.draw_text(ci, "P2 KEYS", Vector2(c2, hy), _c("E"))
	PixelFont.draw_text(ci, "GAMEPAD", Vector2(c3, hy), _c("E"))
	for i in ACTIONS.size():
		var a: String = ACTIONS[i]
		var ry := hy + 12 + i * 11
		PixelFont.draw_text(ci, ACTION_NAMES[a], Vector2(c0, ry), _c("J"))
		PixelFont.draw_text(ci, InputSetup.code_name("kb1", InputSetup.bound("kb1", a)).substr(0, 9), Vector2(c1, ry), _c("q"))
		PixelFont.draw_text(ci, InputSetup.code_name("kb2", InputSetup.bound("kb2", a)).substr(0, 9), Vector2(c2, ry), _c("q"))
		var pad := InputSetup.code_name("pad", InputSetup.bound("pad", a)).substr(0, 9)
		if a == "left" or a == "right":
			pad = "STICK"
		elif a == "throttle_up":
			pad = ("RT/" + pad).substr(0, 9)
		elif a == "throttle_down":
			pad = ("LT/" + pad).substr(0, 9)
		PixelFont.draw_text(ci, pad, Vector2(c3, ry), _c("q"))
	PixelFont.draw_text_centered(ci, "CHANGE THEM IN OPTIONS ON THE TITLE SCREEN", cx, r.end.y - 22, _c("J"))
	PixelFont.draw_text_centered(ci, "A OR B: BACK", cx, r.end.y - 11, _c("E"))


static func _meter(v: int) -> String:
	return "#".repeat(v) + "-".repeat(10 - v)
