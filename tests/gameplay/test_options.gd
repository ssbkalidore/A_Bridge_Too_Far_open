extends RefCounted
## Options (Milestone 6): remapping with swaps, defaults, dead zone,
## autofire, older settings files, and the high-contrast shot sprites.

const SaveFile = preload("res://scripts/services/save_file.gd")
const TEST_PATH := "user://test_settings.cfg"


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func _has_key(action: String, code: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey and ev.physical_keycode == code:
			return true
	return false


static func _has_button(action: String, b: int) -> bool:
	for ev in InputMap.action_get_events(action):
		if ev is InputEventJoypadButton and ev.button_index == b:
			return true
	return false


static func run() -> int:
	var f := 0
	var real_path: String = Settings.path
	var saved := {
		"bindings": Settings.bindings.duplicate(true), "deadzone": Settings.deadzone,
		"autofire": Settings.autofire, "hc": Settings.high_contrast,
	}
	SaveFile.remove(TEST_PATH)
	Settings.load_from(TEST_PATH)
	InputSetup.set_solo(true)

	f += check(_has_key("p1_fire", KEY_SPACE) and _has_key("p1_fire", KEY_Z), "default P1 keys: Space and the Z spare fire")
	f += check(_has_button("p1_fire", JOY_BUTTON_A) and _has_button("p1_back", JOY_BUTTON_B), "default pad: A fires, B goes back")
	f += check(_has_key("p2_pause", KEY_T), "P2 can pause from the keyboard (T)")

	InputSetup.remap("kb1", "fire", KEY_X)
	f += check(_has_key("p1_fire", KEY_X) and not _has_key("p1_fire", KEY_SPACE), "remapped fire key replaces the old one")
	InputSetup.remap("kb1", "left", KEY_X)
	f += check(_has_key("p1_left", KEY_X) and _has_key("p1_fire", KEY_LEFT), "taking another action's key swaps the two")
	InputSetup.remap("kb1", "pause", KEY_Z)
	f += check(_has_key("p1_pause", KEY_Z) and not _has_key("p1_fire", KEY_Z), "a spare key is dropped when an action is remapped onto it")
	InputSetup.remap("pad", "fire", JOY_BUTTON_Y)
	f += check(_has_button("p1_fire", JOY_BUTTON_Y) and not _has_button("p1_fire", JOY_BUTTON_A), "pad fire button remaps")
	InputSetup.remap("pad", "pause", JOY_BUTTON_X)
	f += check(_has_button("p1_pause", JOY_BUTTON_X) and not _has_button("p1_fire", JOY_BUTTON_X), "the pad's spare fire button gives way too")
	f += check(InputSetup.code_name("pad", JOY_BUTTON_RIGHT_SHOULDER) == "RB" and InputSetup.code_name("kb1", KEY_SPACE) == "SPACE", "binding names for the screen")

	Settings.deadzone = 0.45
	Settings.autofire = false
	Settings.high_contrast = true
	Settings.save()
	InputSetup.refresh()  # in the game Settings.changed does this; autoloads aren't ready under the test runner
	f += check(is_equal_approx(InputMap.action_get_deadzone("p1_left"), 0.45), "dead zone applies to the actions")
	Settings.load_from(TEST_PATH)
	f += check(InputSetup.bound("kb1", "left") == KEY_X and InputSetup.bound("pad", "fire") == JOY_BUTTON_Y, "remaps survive a restart")
	f += check(is_equal_approx(Settings.deadzone, 0.45) and not Settings.autofire and Settings.high_contrast, "options survive a restart")

	InputSetup.reset_set("kb1")
	f += check(_has_key("p1_fire", KEY_SPACE) and _has_key("p1_left", KEY_LEFT) and InputSetup.bound("pad", "fire") == JOY_BUTTON_Y, "reset one page leaves the others")

	# A 0.7 settings file (volumes only) loads with defaults for the rest.
	SaveFile.remove(TEST_PATH)
	var old := ConfigFile.new()
	old.set_value("audio", "music", 3)
	old.set_value("audio", "sfx", 9)
	old.save(TEST_PATH)
	Settings.load_from(TEST_PATH)
	f += check(Settings.music_volume == 3 and Settings.sfx_volume == 9 and Settings.autofire and is_equal_approx(Settings.deadzone, 0.3), "older settings keep their volumes, the rest default")

	f += check(Sprites.get_tex("missile_heli_hc") != null and Sprites.get_tex("shell_hc").get_size() == Sprites.get_tex("shell").get_size() + Vector2(4, 4), "high-contrast shots have a 2 px outline")

	# Restore the real settings.
	SaveFile.remove(TEST_PATH)
	Settings.path = real_path
	Settings.bindings = saved["bindings"]
	Settings.deadzone = saved["deadzone"]
	Settings.autofire = saved["autofire"]
	Settings.high_contrast = saved["hc"]
	InputSetup.refresh()
	return f
