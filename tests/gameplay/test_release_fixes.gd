extends RefCounted
## 0.27.0 pre-release fixes: the championship's final high score is offered
## only once, the attract demo can fly every river, a championship keeps
## its own day / night / fog, the fullscreen choice is remembered even when
## the launcher starts the game fullscreen, and a records file whose backup
## is damaged too is reported as started afresh.

const Championship = preload("res://scripts/gameplay/championship.gd")
const ChampionshipMenu = preload("res://scripts/ui/championship_menu.gd")
const Conditions = preload("res://scripts/gameplay/conditions.gd")
const RecordsScript = preload("res://scripts/services/records.gd")
const SaveFile = preload("res://scripts/services/save_file.gd")
const REC_PATH := "user://test_release_records.cfg"
const SET_PATH := "user://test_release_settings.cfg"
const BAD_PATH := "user://test_release_bad.cfg"


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	f += _final_high_score_once()
	f += _attract_rivers()
	f += _championship_conditions()
	f += _fullscreen_choice()
	f += _records_reset_notice()
	return f


static func _finished_championship(players: int):
	var c = Championship.new(players)
	for i in Championship.COURSES.size():
		var res := []
		for p in players:
			res.append({"completed": true, "time_ms": 300000, "score": 5000 + 1000 * p, "kills": 10, "lives_lost": 0})
		c.add_round(res)
	return c


static func _final_high_score_once() -> int:
	var f := 0
	var real_rec: String = Records.path
	var real_champ = App.championship
	SaveFile.remove(REC_PATH)
	Records.load_from(REC_PATH)
	for players in [1, 2]:
		App.championship = _finished_championship(players)
		var first = ChampionshipMenu.new()
		first._check_final_hiscores()
		var asked := 0
		for e in first.entries:
			if e != null:
				asked += 1
				e.done = true
		first._update_entries(0.0)
		var board: String = Records.championship_board(1)
		var rows: int = Records.hiscores(board).size()
		# HIGH SCORES, then back: a new copy of the screen opens on the same
		# finished championship.
		var again = ChampionshipMenu.new()
		again._check_final_hiscores()
		var asked_again := 0
		for e in again.entries:
			if e != null:
				asked_again += 1
		f += check(asked == players and asked_again == 0 and Records.hiscores(board).size() == rows,
			"%dP championship: the final score is offered once, not again after HIGH SCORES (%d then %d)" % [players, asked, asked_again])
		first.free()
		again.free()
	App.championship = real_champ
	InputSetup.set_solo(true)
	SaveFile.remove(REC_PATH)
	Records.load_from(real_rec)
	return f


static func _attract_rivers() -> int:
	var seen := {}
	for i in 2000:
		seen[App.attract_course()] = true
	return check(seen.size() == App.COURSES.size(), "the attract demo can fly every river (%d of %d)" % [seen.size(), App.COURSES.size()])


static func _championship_conditions() -> int:
	var f := 0
	var c = Championship.new(2, 2, Conditions.FOG)
	var back = Championship.from_dict(c.to_dict())
	f += check(back.conditions == Conditions.FOG and back.difficulty == 2, "a saved championship keeps its day / night / fog")
	var old = Championship.from_dict({"players": 1, "rounds": [], "difficulty": 1})
	f += check(old.conditions == Conditions.DAY, "a championship saved before 0.27.0 flies by day")
	var real_champ = App.championship
	var real_cond: int = Settings.conditions
	var was_bench: bool = App.bench
	var was_over: int = App.conditions_override
	App.bench = false
	App.conditions_override = -1
	Settings.conditions = Conditions.NIGHT
	App.championship = c
	var in_champ: int = App.conditions()
	App.championship = null
	var solo: int = App.conditions()
	App.championship = real_champ
	App.bench = was_bench
	App.conditions_override = was_over
	Settings.conditions = real_cond
	f += check(in_champ == Conditions.FOG and solo == Conditions.NIGHT,
		"championship rounds fly in the championship's conditions, other games in the river select choice")
	return f


static func _fullscreen_choice() -> int:
	var f := 0
	var real_path: String = Settings.path
	Settings.save()
	var real_fs: bool = Settings.fullscreen
	var real_chosen: bool = Settings.fullscreen_chosen
	# A 0.26 settings file wrote fullscreen=false on every save, chosen or not.
	var old := ConfigFile.new()
	old.set_value("meta", "format", 2)
	old.set_value("display", "fullscreen", false)
	old.save(SET_PATH)
	Settings.load_from(SET_PATH)
	f += check(not Settings.fullscreen_chosen, "an older settings file doesn't count as a fullscreen choice")
	Settings.save()
	var cfg := ConfigFile.new()
	cfg.load(SET_PATH)
	f += check(not cfg.has_section_key("display", "fullscreen"), "saving other options doesn't write a fullscreen choice")
	Settings.fullscreen = false
	Settings.fullscreen_chosen = true
	Settings.save()
	Settings.load_from(SET_PATH)
	f += check(Settings.fullscreen_chosen and not Settings.fullscreen, "choosing a window is remembered")
	SaveFile.remove(SET_PATH)
	Settings.path = real_path
	Settings.load_from(real_path)
	Settings.fullscreen = real_fs
	Settings.fullscreen_chosen = real_chosen
	return f


static func _records_reset_notice() -> int:
	var f := 0
	SaveFile.remove(BAD_PATH)
	for p in [BAD_PATH, BAD_PATH + ".bak"]:
		var w := FileAccess.open(p, FileAccess.WRITE)
		w.store_string("[hiscore|x|v1]\nentries=[{\"initials\": \"ON")
		w.close()
	var rec = RecordsScript.new()
	rec.load_from(BAD_PATH)
	f += check(rec.load_status == "reset", "a records file damaged along with its backup is reported as started afresh (%s)" % rec.load_status)
	f += check(not FileAccess.file_exists(BAD_PATH + ".v1.bak"), "and isn't treated as an old save to upgrade")
	rec.free()
	SaveFile.remove(BAD_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(BAD_PATH + ".v1.bak"))
	return f
