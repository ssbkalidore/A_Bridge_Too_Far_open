extends SceneTree
## Headless test runner:
##   godot --headless --path . -s res://tests/run_tests.gd
## Exits with code 0 when every test passes.

const SUITES := [
	"res://tests/test_scripts_load.gd",
	"res://tests/course_generation/test_course_generation.gd",
	"res://tests/course_generation/test_green_valley.gd",
	"res://tests/course_generation/test_new_rivers.gd",
	"res://tests/course_generation/test_random_layout.gd",
	"res://tests/scoring/test_run_state.gd",
	"res://tests/scoring/test_records.gd",
	"res://tests/scoring/test_hiscores.gd",
	"res://tests/scoring/test_championship.gd",
	"res://tests/gameplay/test_options.gd",
	"res://tests/scoring/test_throttle_camera.gd",
	"res://tests/gameplay/test_full_course.gd",
	"res://tests/gameplay/test_two_player.gd",
	"res://tests/gameplay/test_new_rivers_flight.gd",
	"res://tests/gameplay/test_menu_input.gd",
	"res://tests/gameplay/test_powerups_gunboats.gd",
	"res://tests/gameplay/test_difficulty.gd",
	"res://tests/gameplay/test_bridge_gunboat_sound.gd",
	"res://tests/gameplay/test_seekers_chaff.gd",
	"res://tests/gameplay/test_gunships_report.gd",
	"res://tests/gameplay/test_conditions.gd",
	"res://tests/gameplay/test_release_fixes.gd",
	"res://tests/art/test_art_audio.gd",
]


func _initialize() -> void:
	var failures := 0
	for path in SUITES:
		var suite = load(path)
		print("== %s" % path)
		if path.ends_with("test_throttle_camera.gd") or path.ends_with("test_two_player.gd"):
			failures += int(suite.run(self))
		else:
			failures += int(suite.run())
	print("== %s (%d failure%s)" % ["PASS" if failures == 0 else "FAIL", failures, "" if failures == 1 else "s"])
	quit(0 if failures == 0 else 1)
