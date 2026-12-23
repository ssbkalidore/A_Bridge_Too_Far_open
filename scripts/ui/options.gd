extends Node2D
## Options (Milestone 6): sound, display, controls and accessibility, plus
## the control remapping pages. Everything is saved straight away by the
## Settings autoload.
##
## Works fully with a controller: up/down choose, left/right change a value,
## A selects, B goes back. To remap, pick an action and press the new key
## (keyboard pages) or button (gamepad page); Esc or waiting 5 seconds
## cancels. Giving an action a key another action already has swaps them.

const HudKit = preload("res://scripts/ui/hud_kit.gd")

const PANEL := Rect2(96, 44, 448, 268)
const CAPTURE_TIMEOUT := 5.0

const MAIN_ITEMS := [
	"music", "effects", "fullscreen", "show_fps", "deadzone", "autofire", "high_contrast", "reduce_flashing",
	"kb1", "kb2", "pad", "controller_test", "reset", "back",
]
const ACTION_NAMES := {
	"left": "STEER LEFT", "right": "STEER RIGHT", "throttle_up": "THROTTLE UP",
	"throttle_down": "THROTTLE DOWN", "fire": "FIRE", "bomb": "SMART BOMB", "chaff": "CHAFF", "pause": "PAUSE",
}
const PAGE_TITLES := {"kb1": "P1 KEYBOARD", "kb2": "P2 KEYBOARD", "pad": "GAMEPADS (BOTH PLAYERS)"}

## "main" or a binding set ("kb1", "kb2", "pad").
var page := "main"
var index := 0
var capturing := ""       # action waiting for a key / button
var capture_t := 0.0
var _capture_armed := false
var confirm_reset := false
var t := 0.0
## The frame a capture finished: that key press must not also work the menu.
var _captured_frame := -1


func _ready() -> void:
	Sound.stop_engines()
	Sound.play_music("briefing")
	InputSetup.set_solo(true)


func _items() -> Array:
	if page == "main":
		return MAIN_ITEMS
	var out: Array = InputSetup.REMAP_ACTIONS[page].duplicate()
	out.append_array(["reset_page", "back"])
	return out


func _process(delta: float) -> void:
	t += delta
	queue_redraw()
	if capturing != "":
		capture_t += delta
		_capture_armed = true
		if capture_t > CAPTURE_TIMEOUT:
			capturing = ""
			Sound.play("back")
		return
	if _captured_frame == Engine.get_process_frames():
		return
	var items := _items()
	if Input.is_action_just_pressed("ui_up"):
		index = (index + items.size() - 1) % items.size()
		confirm_reset = false
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_down"):
		index = (index + 1) % items.size()
		confirm_reset = false
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_left"):
		_adjust(items[index], -1)
	elif Input.is_action_just_pressed("ui_right"):
		_adjust(items[index], 1)
	elif Input.is_action_just_pressed("ui_accept"):
		_activate(items[index])
	elif Input.is_action_just_pressed("ui_cancel"):
		Sound.play("back")
		_back()


func _back() -> void:
	confirm_reset = false
	if page == "main":
		App.goto(App.MENU_SCENE)
	else:
		var from := page
		page = "main"
		index = MAIN_ITEMS.find(from)


func _adjust(item: String, step: int) -> void:
	match item:
		"music":
			Sound.set_music_volume(Sound.music_volume + step)
		"effects":
			Sound.set_sfx_volume(Sound.sfx_volume + step)
		"deadzone":
			Settings.deadzone = clampf(snappedf(Settings.deadzone + 0.05 * step, 0.05), Settings.DEADZONE_MIN, Settings.DEADZONE_MAX)
			Settings.save()
		"autofire", "high_contrast", "reduce_flashing", "fullscreen", "show_fps":
			_activate(item)
			return
		_:
			return
	Sound.play("move")


func _activate(item: String) -> void:
	match item:
		"music", "effects", "deadzone":
			_adjust(item, 1)
			return
		"fullscreen":
			App.toggle_fullscreen()
		"autofire":
			Settings.autofire = not Settings.autofire
			Settings.save()
		"high_contrast":
			Settings.high_contrast = not Settings.high_contrast
			Settings.save()
		"reduce_flashing":
			Settings.reduce_flashing = not Settings.reduce_flashing
			Settings.save()
		"show_fps":
			Settings.show_fps = not Settings.show_fps
			Settings.save()
		"kb1", "kb2", "pad":
			page = item
			index = 0
		"controller_test":
			App.goto(App.CONTROLLER_TEST_SCENE)
		"reset":
			if not confirm_reset:
				confirm_reset = true
				Sound.play("warn")
				return
			confirm_reset = false
			Settings.reset_all()
			Sound.set_music_volume(Settings.music_volume)
			Sound.set_sfx_volume(Settings.sfx_volume)
			InputSetup.refresh()
		"reset_page":
			InputSetup.reset_set(page)
		"back":
			Sound.play("back")
			_back()
			return
		_:
			# An action on a binding page: wait for the new key or button.
			capturing = item
			capture_t = 0.0
			_capture_armed = false
	Sound.play("select")


func _input(event: InputEvent) -> void:
	if capturing == "" or not _capture_armed:
		return
	if not event.is_pressed() or event.is_echo():
		return
	_captured_frame = Engine.get_process_frames()
	if event is InputEventKey:
		var code: int = event.physical_keycode if event.physical_keycode != 0 else event.keycode
		if code == KEY_ESCAPE and not (page != "pad" and capturing == "pause"):
			capturing = ""
			Sound.play("back")
		elif page != "pad":
			if code in [KEY_F11, KEY_F3, KEY_ENTER, KEY_KP_ENTER]:
				Sound.play("warn")  # reserved for fullscreen, debug and menus
			else:
				InputSetup.remap(page, capturing, code)
				capturing = ""
				Sound.play("bind")
		get_viewport().set_input_as_handled()
	elif event is InputEventJoypadButton and page == "pad":
		var b: int = event.button_index
		if b in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_GUIDE]:
			Sound.play("warn")  # D-pad left/right always steer
		else:
			InputSetup.remap("pad", capturing, b)
			capturing = ""
			Sound.play("bind")
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- drawing

func _label(item: String) -> Array:
	match item:
		"music":
			return ["MUSIC", "< %s >" % _meter(Sound.music_volume)]
		"effects":
			return ["EFFECTS", "< %s >" % _meter(Sound.sfx_volume)]
		"fullscreen":
			return ["FULLSCREEN", _on(App.is_fullscreen())]
		"show_fps":
			return ["SHOW FPS", _on(Settings.show_fps)]
		"deadzone":
			return ["STICK DEAD ZONE", "< %d%% >" % int(round(Settings.deadzone * 100.0))]
		"autofire":
			return ["AUTOFIRE (HOLD FIRE)", _on(Settings.autofire)]
		"high_contrast":
			return ["HIGH-CONTRAST SHOTS", _on(Settings.high_contrast)]
		"reduce_flashing":
			return ["REDUCE FLASHING", _on(Settings.reduce_flashing)]
		"kb1":
			return ["CONTROLS: P1 KEYBOARD", ">"]
		"kb2":
			return ["CONTROLS: P2 KEYBOARD", ">"]
		"pad":
			return ["CONTROLS: GAMEPADS", ">"]
		"controller_test":
			return ["CONTROLLER TEST", ">"]
		"reset":
			return ["RESET ALL OPTIONS" if not confirm_reset else "PRESS A AGAIN TO RESET", ""]
		"reset_page":
			return ["RESET THIS PAGE", ""]
		"back":
			return ["BACK", ""]
	var name: String = ACTION_NAMES.get(item, item.to_upper())
	if capturing == item:
		var what := "BUTTON" if page == "pad" else "KEY"
		return [name, "PRESS A %s... %d" % [what, int(ceil(CAPTURE_TIMEOUT - capture_t))]]
	return [name, InputSetup.code_name(page, InputSetup.bound(page, item))]


func _draw() -> void:
	var title: String = "OPTIONS" if page == "main" else PAGE_TITLES[page]
	PixelFont.draw_banded_centered(self, "OPTIONS", 320, 10, 3, HudKit.BANDS_GOLD, "v")
	HudKit.panel(self, PANEL, "D")
	if page != "main":
		PixelFont.draw_text_centered(self, title, 320, PANEL.position.y + 10, Palette.color("r"))
	var items := _items()
	var y0 := PANEL.position.y + (14.0 if page == "main" else 32.0)
	var x := PANEL.position.x + 20.0
	for i in items.size():
		var y := y0 + i * 18.0
		var sel := i == index
		var parts := _label(items[i])
		if sel:
			HudKit.well(self, Rect2(x - 8, y - 4, PANEL.size.x - 24, 15))
			PixelFont.draw_text(self, ">", Vector2(x - 4, y), Palette.color("r"))
		var key := "q" if sel else "J"
		if items[i] == "reset" and confirm_reset:
			key = "x"
		PixelFont.draw_text(self, parts[0], Vector2(x + 8, y), Palette.color(key))
		var v: String = parts[1]
		var vkey := "r" if capturing == items[i] else key
		PixelFont.draw_text(self, v, Vector2(PANEL.end.x - 24 - PixelFont.text_width(v), y), Palette.color(vkey))
	_draw_help(items[index])


func _draw_help(item: String) -> void:
	var help := ""
	match item:
		"deadzone":
			help = "HOW FAR THE STICK MOVES BEFORE THE PLANE REACTS"
		"autofire":
			help = "ON: HOLD FIRE TO KEEP SHOOTING. OFF: ONE SHOT PER PRESS"
		"high_contrast":
			help = "ENEMY AND PLAYER SHOTS GET A WHITE AND BLACK OUTLINE"
		"reduce_flashing":
			help = "WARNINGS STAY STEADY, THE PLANE DIMS INSTEAD OF BLINKING"
		"pad":
			help = "STICK AND D-PAD ALWAYS STEER, TRIGGERS ALWAYS WORK THE THROTTLE"
		"kb2":
			help = "SECOND PLAYER ON THE SAME KEYBOARD (RACES)"
		"controller_test":
			help = "CHECK THAT EACH PAD AND BUTTON IS SEEN"
		"show_fps":
			help = "A FRAME-RATE COUNTER IN THE CORNER DURING FLIGHTS"
	if page != "main" and capturing == "":
		help = "A: CHANGE   SAME KEY ON TWO ACTIONS SWAPS THEM"
	elif capturing != "":
		help = "ESC CANCELS (OR WAIT 5 SECONDS)"
	if help != "":
		PixelFont.draw_text_centered(self, help, 320, PANEL.end.y + 10, Palette.color("E"))
	PixelFont.draw_text_centered(self, "UP/DOWN CHOOSE   LEFT/RIGHT CHANGE   A SELECT   B BACK", 320, 340, Palette.color("J"))


static func _on(v: bool) -> String:
	return "ON" if v else "OFF"


static func _meter(v: int) -> String:
	return "#".repeat(v) + "-".repeat(10 - v)
