extends Node2D
## Controller test (Milestone 0): shows every connected gamepad separately,
## its P1/P2 assignment, live sticks, triggers and buttons, and the last
## event with its device id, so independent registration is easy to verify.

const BUTTONS := [
	[JOY_BUTTON_A, "A"], [JOY_BUTTON_B, "B"], [JOY_BUTTON_X, "X"], [JOY_BUTTON_Y, "Y"],
	[JOY_BUTTON_LEFT_SHOULDER, "LB"], [JOY_BUTTON_RIGHT_SHOULDER, "RB"],
	[JOY_BUTTON_BACK, "BK"], [JOY_BUTTON_START, "ST"], [JOY_BUTTON_GUIDE, "GD"],
	[JOY_BUTTON_LEFT_STICK, "LS"], [JOY_BUTTON_RIGHT_STICK, "RS"],
	[JOY_BUTTON_DPAD_UP, "UP"], [JOY_BUTTON_DPAD_DOWN, "DN"],
	[JOY_BUTTON_DPAD_LEFT, "LT"], [JOY_BUTTON_DPAD_RIGHT, "RT"],
]
const CARD_W := 150.0

var last_event := "PRESS ANYTHING ON A PAD"
var start_hold := 0.0


func _ready() -> void:
	InputSetup.set_solo(false)
	InputSetup.devices_changed.connect(queue_redraw)


func _exit_tree() -> void:
	InputSetup.set_solo(true)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton and event.pressed:
		last_event = "PAD %d (%s) BUTTON %d" % [event.device, InputSetup.role_for_device(event.device), event.button_index]
	elif event is InputEventJoypadMotion and absf(event.axis_value) > 0.6:
		last_event = "PAD %d (%s) AXIS %d %+.2f" % [event.device, InputSetup.role_for_device(event.device), event.axis, event.axis_value]
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		App.goto(App.OPTIONS_SCENE)


func _process(delta: float) -> void:
	var holding := false
	for d in Input.get_connected_joypads():
		# Hold, not press, so every button can still be tried on this screen.
		if Input.is_joy_button_pressed(d, JOY_BUTTON_START) or Input.is_joy_button_pressed(d, JOY_BUTTON_B):
			holding = true
	start_hold = start_hold + delta if holding else 0.0
	if start_hold > 2.0:
		App.goto(App.OPTIONS_SCENE)
	queue_redraw()


func _draw() -> void:
	var q := Palette.color("q")
	var dim := Palette.color("J")
	PixelFont.draw_text_centered(self, "CONTROLLER TEST", 320, 10, Palette.color("r"), 2)
	PixelFont.draw_text_centered(self, "HOLD START OR B 2 SEC (OR PRESS ESC) TO RETURN", 320, 30, dim)
	var pads := Input.get_connected_joypads()
	PixelFont.draw_text(self, "CONNECTED: %d" % pads.size(), Vector2(16, 46), q)
	PixelFont.draw_text(self, "LAST: %s" % last_event, Vector2(140, 46), Palette.color("y"))
	if pads.is_empty():
		PixelFont.draw_text_centered(self, "NO GAMEPADS FOUND - PLUG ONE IN", 320, 170, Palette.color("x"))
		return
	for i in mini(4, pads.size()):
		_draw_card(pads[i], Vector2(10 + i * (CARD_W + 7), 62))


func _draw_card(d: int, at: Vector2) -> void:
	var r := Rect2(at, Vector2(CARD_W, 284))
	draw_rect(r, Palette.color("D"))
	var role := InputSetup.role_for_device(d)
	var role_col := Palette.color("r") if role == "P1" else (Palette.color("t") if role == "P2" else Palette.color("J"))
	PixelFont.draw_text(self, role, at + Vector2(6, 6), role_col, 2)
	PixelFont.draw_text(self, "DEVICE %d" % d, at + Vector2(40, 6), Palette.color("q"))
	var pad_name := Input.get_joy_name(d).to_upper()
	PixelFont.draw_text(self, pad_name.substr(0, 23), at + Vector2(40, 16), Palette.color("J"))
	PixelFont.draw_text(self, Input.get_joy_guid(d).substr(0, 23), at + Vector2(6, 28), Palette.color("E"))

	# Sticks.
	_stick(at + Vector2(10, 44), Input.get_joy_axis(d, JOY_AXIS_LEFT_X), Input.get_joy_axis(d, JOY_AXIS_LEFT_Y), "L")
	_stick(at + Vector2(80, 44), Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y), "R")
	# Triggers.
	_bar(at + Vector2(10, 116), "LT", Input.get_joy_axis(d, JOY_AXIS_TRIGGER_LEFT))
	_bar(at + Vector2(10, 128), "RT", Input.get_joy_axis(d, JOY_AXIS_TRIGGER_RIGHT))
	# Buttons grid.
	for i in BUTTONS.size():
		var b: Array = BUTTONS[i]
		var pressed := Input.is_joy_button_pressed(d, b[0])
		var cell := Rect2(at + Vector2(8 + (i % 5) * 27, 146 + (i / 5) * 20), Vector2(24, 16))
		draw_rect(cell, Palette.color("y") if pressed else Palette.color("C"))
		PixelFont.draw_text_centered(self, b[1], cell.get_center().x, cell.position.y + 5, Palette.color("m") if pressed else Palette.color("J"))
	# What the game sees for this player.
	var y := at.y + 212
	if role == "--":
		PixelFont.draw_text(self, "NOT ASSIGNED", Vector2(at.x + 8, y), Palette.color("J"))
		return
	var p := 1 if role == "P1" else 2
	var inp := InputSetup.read_flight(p)
	PixelFont.draw_text(self, "GAME INPUT (%s)" % role, Vector2(at.x + 8, y), Palette.color("J"))
	PixelFont.draw_text(self, "STEER %+.2f" % inp["steer"], Vector2(at.x + 8, y + 12), Palette.color("q"))
	PixelFont.draw_text(self, "THROTTLE %+.2f" % inp["throttle"], Vector2(at.x + 8, y + 24), Palette.color("q"))
	PixelFont.draw_text(self, "FIRE %s" % ("YES" if inp["fire"] else "NO"), Vector2(at.x + 8, y + 36), Palette.color("q"))
	if p == 1:
		PixelFont.draw_text(self, "(P1 ALSO USES KEYBOARD)", Vector2(at.x + 8, y + 52), Palette.color("E"))


func _stick(at: Vector2, x: float, y: float, label: String) -> void:
	var box := Rect2(at, Vector2(60, 60))
	draw_rect(box, Palette.color("C"))
	draw_rect(Rect2(box.get_center().x, box.position.y, 1, 60), Palette.color("E"))
	draw_rect(Rect2(box.position.x, box.get_center().y, 60, 1), Palette.color("E"))
	var dot := box.get_center() + Vector2(x, y) * 27.0
	draw_rect(Rect2(dot.round() - Vector2(2, 2), Vector2(5, 5)), Palette.color("r"))
	PixelFont.draw_text(self, "%s %+.1f %+.1f" % [label, x, y], at + Vector2(0, 64), Palette.color("J"))


func _bar(at: Vector2, label: String, v: float) -> void:
	PixelFont.draw_text(self, label, at, Palette.color("J"))
	var r := Rect2(at + Vector2(16, 0), Vector2(110, 7))
	draw_rect(r, Palette.color("C"))
	draw_rect(Rect2(r.position, Vector2(roundf(r.size.x * clampf(v, 0.0, 1.0)), r.size.y)), Palette.color("t"))
