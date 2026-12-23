extends Node
## Player options saved on this machine (autoload "Settings", Milestone 6).
##
## user://settings.cfg, written safely through SaveFile:
##   [meta]           format
##   [audio]          music, sfx (0..10; the same keys 0.4 to 0.7 used, so
##                    older volume settings carry straight over)
##   [controls]       deadzone, autofire, and the remapped bindings
##   [accessibility]  high_contrast, reduce_flashing
##   [display]        fullscreen, show_fps (0.13.0). 0.27.0 (format 3):
##                    fullscreen is only written once the player has
##                    switched it (F11 or Options); until then the game
##                    keeps however it was started (the installed launcher
##                    starts it fullscreen). Older files saved it on every
##                    save whether chosen or not, so it is ignored there.
##   [game]           difficulty (0.10.0: 0 easy, 1 normal, 2 hard),
##                    conditions (0.14.0: 0 day, 1 night, 2 fog)
##
## Bindings are per set: "kb1" (P1 keyboard), "kb2" (P2 keyboard) and "pad"
## (every gamepad). Each set maps an action name to a key code or button
## index; anything not listed uses InputSetup's default.

signal changed

const SaveFile = preload("res://scripts/services/save_file.gd")
const PATH := "user://settings.cfg"
const FORMAT := 3

const DEADZONE_MIN := 0.10
const DEADZONE_MAX := 0.60
const DEADZONE_DEFAULT := 0.30

var path := PATH
var music_volume := 6
var sfx_volume := 8
var deadzone := DEADZONE_DEFAULT
## Holding Fire keeps shooting (GDD 11: default on). Off: one shot per press.
var autofire := true
## Brighter, outlined enemy shots and a brighter player bullet.
var high_contrast := false
## Steadier warnings: the low-fuel gauge and alerts stop blinking.
var reduce_flashing := false
var fullscreen := false
## 0.27.0: true once the player has chosen fullscreen or a window.
var fullscreen_chosen := false
## 0.13.0: a frame-rate counter in the corner during flights.
var show_fps := false
## 0.10.0: the difficulty chosen last (0 easy, 1 normal, 2 hard).
var difficulty := 1
## 0.14.0: flying conditions chosen last (0 day, 1 night, 2 fog).
var conditions := 0
## {"kb1": {action: keycode}, "kb2": {...}, "pad": {action: button}}
var bindings := {"kb1": {}, "kb2": {}, "pad": {}}


func _ready() -> void:
	load_from(PATH)


func load_from(p_path: String) -> void:
	path = p_path
	var cfg := SaveFile.load_cfg(path)
	music_volume = clampi(int(cfg.get_value("audio", "music", 6)), 0, 10)
	sfx_volume = clampi(int(cfg.get_value("audio", "sfx", 8)), 0, 10)
	deadzone = clampf(float(cfg.get_value("controls", "deadzone", DEADZONE_DEFAULT)), DEADZONE_MIN, DEADZONE_MAX)
	autofire = bool(cfg.get_value("controls", "autofire", true))
	high_contrast = bool(cfg.get_value("accessibility", "high_contrast", false))
	reduce_flashing = bool(cfg.get_value("accessibility", "reduce_flashing", false))
	var fmt := int(cfg.get_value("meta", "format", 1))
	fullscreen_chosen = fmt >= 3 and cfg.has_section_key("display", "fullscreen")
	fullscreen = bool(cfg.get_value("display", "fullscreen", false)) if fullscreen_chosen else false
	show_fps = bool(cfg.get_value("display", "show_fps", false))
	difficulty = clampi(int(cfg.get_value("game", "difficulty", 1)), 0, 2)
	conditions = clampi(int(cfg.get_value("game", "conditions", 0)), 0, 2)
	bindings = {"kb1": {}, "kb2": {}, "pad": {}}
	for set_name in bindings:
		var raw = cfg.get_value("controls", "bind_" + set_name, {})
		if raw is Dictionary:
			for a in raw:
				bindings[set_name][String(a)] = int(raw[a])


func save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "format", FORMAT)
	cfg.set_value("audio", "music", music_volume)
	cfg.set_value("audio", "sfx", sfx_volume)
	cfg.set_value("controls", "deadzone", snappedf(deadzone, 0.01))
	cfg.set_value("controls", "autofire", autofire)
	for set_name in bindings:
		cfg.set_value("controls", "bind_" + set_name, bindings[set_name])
	cfg.set_value("accessibility", "high_contrast", high_contrast)
	cfg.set_value("accessibility", "reduce_flashing", reduce_flashing)
	if fullscreen_chosen:
		cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("display", "show_fps", show_fps)
	cfg.set_value("game", "difficulty", difficulty)
	cfg.set_value("game", "conditions", conditions)
	SaveFile.save_cfg(cfg, path)
	changed.emit()


## Saved binding for an action in a set, or -1 to use the default.
func binding(set_name: String, action: String) -> int:
	return int(bindings.get(set_name, {}).get(action, -1))


func set_binding(set_name: String, action: String, code: int) -> void:
	bindings[set_name][action] = code
	save()


func clear_bindings(set_name: String) -> void:
	bindings[set_name] = {}
	save()


func reset_all() -> void:
	music_volume = 6
	sfx_volume = 8
	deadzone = DEADZONE_DEFAULT
	autofire = true
	high_contrast = false
	reduce_flashing = false
	show_fps = false
	difficulty = 1
	conditions = 0
	bindings = {"kb1": {}, "kb2": {}, "pad": {}}
	save()
