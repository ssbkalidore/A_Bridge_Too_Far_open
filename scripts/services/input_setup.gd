extends Node
## Input actions for keyboard and gamepads (autoload "InputSetup").
##
## Actions are created in code so per-player device assignment can change at
## runtime when controllers are plugged in or removed.
##
##   p1_* actions: keyboard (arrows, Space/Z, Esc/P, F3) plus gamepad P1.
##   p2_* actions: keyboard (W A S D, F to fire, T to pause) plus gamepad P2. Sharing one
##                 keyboard is optional per the GDD; it is there so a race can
##                 be tried with one gamepad or none.
##
## In solo mode P1 listens to every connected gamepad, so whichever pad the
## player picks up just works. In two-player mode each player is bound to
## one device id: pads fill P1 then P2 in the order they were connected, and
## a player keeps their pad for as long as it stays plugged in. If a pad is
## unplugged its slot stays empty (the other player is not moved) and the
## next pad plugged in fills it.

signal devices_changed
## Two-player mode only: a pad that belonged to a player was unplugged.
signal player_pad_lost(player: int)

const ACTIONS := ["left", "right", "throttle_up", "throttle_down", "fire", "bomb", "chaff", "pause", "debug", "back"]

var solo := true
var p1_device := -1
var p2_device := -1


func _ready() -> void:
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	Settings.changed.connect(refresh)
	_add_menu_extras()
	refresh()


func set_solo(value: bool) -> void:
	solo = value
	refresh()


## Re-reads connected pads, assigns P1/P2, rebuilds actions.
func refresh() -> void:
	var pads := Input.get_connected_joypads()
	if solo:
		p1_device = pads[0] if pads.size() > 0 else -1
		p2_device = pads[1] if pads.size() > 1 else -1
	else:
		# Keep each player on their own pad; only fill slots that are empty.
		if not pads.has(p1_device):
			p1_device = -1
		if not pads.has(p2_device):
			p2_device = -1
		for d in pads:
			if d == p1_device or d == p2_device:
				continue
			if p1_device < 0:
				p1_device = d
			elif p2_device < 0:
				p2_device = d
	_build_player(1)
	_build_player(2)
	devices_changed.emit()


func role_for_device(device: int) -> String:
	if device == p1_device:
		return "P1"
	if device == p2_device:
		return "P2"
	return "--"


## Human-readable description of what controls a player in two-player mode.
func controls_label(player: int) -> String:
	var device := p1_device if player == 1 else p2_device
	var keys := "ARROWS" if player == 1 else "WASD"
	if device < 0:
		return "KEYBOARD %s" % keys
	return "PAD %d + %s" % [device, keys]


func _on_joy_connection_changed(device: int, connected: bool) -> void:
	print("[input] gamepad %d %s: %s" % [device, "connected" if connected else "disconnected", Input.get_joy_name(device)])
	var lost := 0
	if not connected and not solo:
		if device == p1_device:
			lost = 1
		elif device == p2_device:
			lost = 2
	refresh()
	if lost > 0:
		player_pad_lost.emit(lost)


## Remappable actions and their defaults (Milestone 6). Options > Controls
## changes them; Settings saves the changes. "kb1" is the P1 keyboard,
## "kb2" the P2 keyboard, "pad" every gamepad (both players use the same
## button layout on their own pad).
const REMAP_ACTIONS := {
	"kb1": ["left", "right", "throttle_up", "throttle_down", "fire", "bomb", "chaff", "pause"],
	"kb2": ["left", "right", "throttle_up", "throttle_down", "fire", "bomb", "chaff", "pause"],
	"pad": ["fire", "bomb", "chaff", "throttle_up", "throttle_down", "pause"],
}
const DEFAULTS := {
	"kb1": {"left": KEY_LEFT, "right": KEY_RIGHT, "throttle_up": KEY_UP, "throttle_down": KEY_DOWN, "fire": KEY_SPACE, "bomb": KEY_X, "chaff": KEY_C, "pause": KEY_ESCAPE},
	"kb2": {"left": KEY_A, "right": KEY_D, "throttle_up": KEY_W, "throttle_down": KEY_S, "fire": KEY_F, "bomb": KEY_E, "chaff": KEY_R, "pause": KEY_T},
	"pad": {"fire": JOY_BUTTON_A, "bomb": JOY_BUTTON_B, "chaff": JOY_BUTTON_X, "throttle_up": JOY_BUTTON_RIGHT_SHOULDER, "throttle_down": JOY_BUTTON_LEFT_SHOULDER, "pause": JOY_BUTTON_START},
}
## Fixed spares, added only while no remapped action uses the same key or
## button: [action, key or button]. 0.11.0: pad X drops chaff now, so it is
## only a spare Fire button for someone who has remapped chaff elsewhere.
const SPARES := {
	"kb1": [["fire", KEY_Z], ["pause", KEY_P], ["debug", KEY_F3], ["back", KEY_BACKSPACE]],
	"kb2": [["fire", KEY_G], ["back", KEY_Q]],
	"pad": [["fire", JOY_BUTTON_X], ["throttle_up", JOY_BUTTON_DPAD_UP], ["throttle_down", JOY_BUTTON_DPAD_DOWN],
		["debug", JOY_BUTTON_BACK], ["back", JOY_BUTTON_B]],
}


## The key or button an action uses in a set (saved remap or default).
func bound(set_name: String, action: String) -> int:
	var code: int = Settings.binding(set_name, action)
	return code if code >= 0 else int(DEFAULTS[set_name].get(action, -1))


## Every remappable action of a set with its current key or button.
func set_codes(set_name: String) -> Dictionary:
	var out := {}
	for a in REMAP_ACTIONS[set_name]:
		out[a] = bound(set_name, a)
	return out


## Remaps an action. If another action in the same set had that key or
## button, the two swap, so nothing is ever left unbound.
func remap(set_name: String, action: String, code: int) -> void:
	var codes := set_codes(set_name)
	var old: int = codes[action]
	for other in codes:
		if other != action and codes[other] == code:
			Settings.bindings[set_name][other] = old
	Settings.set_binding(set_name, action, code)
	refresh()


func reset_set(set_name: String) -> void:
	Settings.clear_bindings(set_name)
	refresh()


## Short on-screen name of a key or button, e.g. "SPACE", "A", "RB".
static func code_name(set_name: String, code: int) -> String:
	if code < 0:
		return "-"
	if set_name == "pad":
		return button_name(code)
	var n := OS.get_keycode_string(code).to_upper()
	return n if n != "" else "KEY %d" % code


static func button_name(b: int) -> String:
	match b:
		JOY_BUTTON_A: return "A"
		JOY_BUTTON_B: return "B"
		JOY_BUTTON_X: return "X"
		JOY_BUTTON_Y: return "Y"
		JOY_BUTTON_BACK: return "SELECT"
		JOY_BUTTON_GUIDE: return "HOME"
		JOY_BUTTON_START: return "START"
		JOY_BUTTON_LEFT_STICK: return "L3"
		JOY_BUTTON_RIGHT_STICK: return "R3"
		JOY_BUTTON_LEFT_SHOULDER: return "LB"
		JOY_BUTTON_RIGHT_SHOULDER: return "RB"
		JOY_BUTTON_DPAD_UP: return "D-UP"
		JOY_BUTTON_DPAD_DOWN: return "D-DOWN"
		JOY_BUTTON_DPAD_LEFT: return "D-LEFT"
		JOY_BUTTON_DPAD_RIGHT: return "D-RIGHT"
	return "BUTTON %d" % b


func _build_player(player: int) -> void:
	for a in ACTIONS:
		var action_name := "p%d_%s" % [player, a]
		if InputMap.has_action(action_name):
			InputMap.action_erase_events(action_name)
		else:
			InputMap.add_action(action_name)
		InputMap.action_set_deadzone(action_name, Settings.deadzone)

	var p := "p%d_" % player
	var kb := "kb%d" % player
	var used := {}
	for a in REMAP_ACTIONS[kb]:
		var code := bound(kb, a)
		if used.has(code):
			continue  # 0.9.1: a new default never doubles up an old remap
		used[code] = true
		_key(p + a, code)
	for spare in SPARES[kb]:
		if not used.has(spare[1]):
			_key(p + spare[0], spare[1])

	var device := -1
	if player == 1:
		device = -1 if solo else p1_device
		if not solo and p1_device < 0:
			return
	else:
		if p2_device < 0:
			return
		device = p2_device
	# Steering: left stick or D-pad (fixed).
	_axis(p + "left", device, JOY_AXIS_LEFT_X, -1.0)
	_axis(p + "right", device, JOY_AXIS_LEFT_X, 1.0)
	_button(p + "left", device, JOY_BUTTON_DPAD_LEFT)
	_button(p + "right", device, JOY_BUTTON_DPAD_RIGHT)
	# Throttle: triggers and the right stick always work (pads without
	# analog triggers use the remappable buttons, GDD 11).
	_axis(p + "throttle_up", device, JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_axis(p + "throttle_down", device, JOY_AXIS_TRIGGER_LEFT, 1.0)
	_axis(p + "throttle_up", device, JOY_AXIS_RIGHT_Y, -1.0)
	_axis(p + "throttle_down", device, JOY_AXIS_RIGHT_Y, 1.0)
	# Remappable buttons, then the spares that don't clash with them.
	var pad_used := {JOY_BUTTON_DPAD_LEFT: true, JOY_BUTTON_DPAD_RIGHT: true}
	for a in REMAP_ACTIONS["pad"]:
		var b := bound("pad", a)
		if pad_used.has(b):
			continue  # 0.9.1: a new default never doubles up an old remap
		# Bomb is only read in flight, so it can share B with Back (which
		# only menus and initials entry read).
		if a != "bomb":
			pad_used[b] = true
		_button(p + a, device, b)
	for spare in SPARES["pad"]:
		if not pad_used.has(spare[1]):
			_button(p + spare[0], device, spare[1])



## Menus use Godot's built-in ui_* actions. Out of the box Godot 4 only
## gives them the keyboard plus D-pad / left stick for moving; it has no pad
## button for ui_accept or ui_cancel, so A and B did nothing in menus. Add
## them here, on every pad (device -1), so either player can drive a menu:
##   confirm: A (south face button: A on Xbox / 8BitDo, Cross on PlayStation)
##            and Start
##   back:    B (east face button: B on Xbox / 8BitDo, Circle on PlayStation)
## The names are SDL's positional layout, which Godot uses for every pad it
## has a mapping for, so the bottom button confirms and the right one backs
## out on any brand.
const MENU_ACCEPT_BUTTONS := [JOY_BUTTON_A, JOY_BUTTON_START]
const MENU_CANCEL_BUTTONS := [JOY_BUTTON_B]


func _add_menu_extras() -> void:
	for b in MENU_ACCEPT_BUTTONS:
		_button("ui_accept", -1, b)
	for b in MENU_CANCEL_BUTTONS:
		_button("ui_cancel", -1, b)
	if not InputMap.has_action("toggle_fullscreen"):
		InputMap.add_action("toggle_fullscreen")
		_key("toggle_fullscreen", KEY_F11)
		var alt_enter := InputEventKey.new()
		alt_enter.physical_keycode = KEY_ENTER
		alt_enter.alt_pressed = true
		InputMap.action_add_event("toggle_fullscreen", alt_enter)


func _key(action_name: String, keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	InputMap.action_add_event(action_name, ev)


func _button(action_name: String, device: int, button: int) -> void:
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = button
	if not InputMap.action_has_event(action_name, ev):
		InputMap.action_add_event(action_name, ev)


func _axis(action_name: String, device: int, axis: JoyAxis, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.device = device
	ev.axis = axis
	ev.axis_value = value
	InputMap.action_add_event(action_name, ev)


## Reads one player's flight controls as a plain dictionary so the world
## simulation never touches the Input singleton directly.
func read_flight(player: int) -> Dictionary:
	var p := "p%d_" % player
	return {
		"steer": Input.get_axis(p + "left", p + "right"),
		"throttle": Input.get_action_strength(p + "throttle_up") - Input.get_action_strength(p + "throttle_down"),
		# Autofire off (Options): one shot per press of Fire.
		"fire": Input.is_action_pressed(p + "fire") if Settings.autofire else Input.is_action_just_pressed(p + "fire"),
		# 0.9.1: one smart bomb per press.
		"bomb": Input.is_action_just_pressed(p + "bomb"),
		# 0.11.0: one chaff per press.
		"chaff": Input.is_action_just_pressed(p + "chaff"),
	}
