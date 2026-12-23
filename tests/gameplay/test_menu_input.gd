extends RefCounted
## Gamepads drive every menu: A (south) and Start confirm, B (east) backs
## out, on any connected pad. Godot 4 gives ui_accept / ui_cancel no pad
## buttons by default, so InputSetup has to add them.

const InputSetupScript = preload("res://scripts/services/input_setup.gd")


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func _pad_event(button: JoyButton, device: int) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = device
	ev.button_index = button
	ev.pressed = true
	return ev


static func run() -> int:
	var f := 0
	var setup = InputSetupScript.new()
	setup._add_menu_extras()
	setup._add_menu_extras()  # safe to call twice (no duplicate events)
	for device in [0, 1, 3]:
		f += check(_pad_event(JOY_BUTTON_A, device).is_action("ui_accept"), "pad %d A confirms" % device)
		f += check(_pad_event(JOY_BUTTON_START, device).is_action("ui_accept"), "pad %d Start confirms" % device)
		f += check(_pad_event(JOY_BUTTON_B, device).is_action("ui_cancel"), "pad %d B backs out" % device)
		f += check(not _pad_event(JOY_BUTTON_B, device).is_action("ui_accept"), "pad %d B does not confirm" % device)
		f += check(not _pad_event(JOY_BUTTON_A, device).is_action("ui_cancel"), "pad %d A does not back out" % device)
	var a_events := 0
	for e in InputMap.action_get_events("ui_accept"):
		if e is InputEventJoypadButton and e.button_index == JOY_BUTTON_A:
			a_events += 1
	f += check(a_events == 1, "A added to ui_accept once")
	setup.free()
	return f
