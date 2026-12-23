extends RefCounted
## High-score tables (0.7.0), the initials entry, crash-safe saving and the
## upgrade of older save files (Milestone 6).

const Records = preload("res://scripts/services/records.gd")
const SaveFile = preload("res://scripts/services/save_file.gd")
const InitialsEntry = preload("res://scripts/ui/initials_entry.gd")
const HighScores = preload("res://scripts/ui/high_scores.gd")
const AppScript = preload("res://scripts/services/app.gd")
const TEST_PATH := "user://test_hiscores.cfg"


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	f += _tables()
	f += _entry()
	f += _safe_saves()
	f += _migration()
	f += _every_river_listed()
	return f


static func _scores(rec, board: String) -> Array:
	var out := []
	for e in rec.hiscores(board):
		out.append(int(e["score"]))
	return out


static func _tables() -> int:
	var f := 0
	SaveFile.remove(TEST_PATH)
	var rec = Records.new()
	rec.load_from(TEST_PATH)
	var b := Records.board_for("test_river", 1)
	f += check(rec.hiscore_rank(b, 0) == -1, "a zero score never makes the table")
	f += check(rec.hiscore_rank(b, 10) == 0, "any score tops an empty table")
	for i in 10:
		rec.add_hiscore(b, "P%02d" % i, (i + 1) * 1000, -1, false, "SOLO", i, "hashA")
	f += check(_scores(rec, b) == [10000, 9000, 8000, 7000, 6000, 5000, 4000, 3000, 2000, 1000], "table keeps the best first")
	f += check(rec.hiscore_rank(b, 1000, "hashA") == -1, "equal to tenth place doesn't get in")
	f += check(rec.hiscore_rank(b, 1001, "hashA") == 9, "beating tenth place gets tenth")
	var r: int = rec.add_hiscore(b, "abc", 8000, 123456, true, "RACE", 77, "hashA")
	f += check(r == 3, "an equal score goes below the older entry (got %d)" % (r + 1))
	var e: Dictionary = rec.hiscores(b)[3]
	f += check(e["initials"] == "ABC" and e["time_ms"] == 123456 and e["completed"] and e["mode"] == "RACE" and e["layout"] == 77, "entry keeps initials (upper case), time, mode and layout")
	f += check(rec.hiscores(b).size() == 10 and _scores(rec, b)[9] == 2000, "the table stays at ten, the lowest drops off")
	f += check(Records.clean_initials("a") == "A  " and Records.clean_initials("x#yz9") == "X Y", "initials are cleaned to three allowed characters")

	# Two pilots finishing together.
	var ranks: Array = rec.hiscore_ranks(b, [9500, 9500], "hashA")
	f += check(ranks == [1, 2], "two equal race scores: P1 first, P2 just below (%s)" % str(ranks))
	ranks = rec.hiscore_ranks(b, [2500, 2100], "hashA")
	f += check(ranks == [9, -1], "one place left: the first pilot's entry pushes the second out (%s)" % str(ranks))
	ranks = rec.hiscore_ranks(b, [2050, 2100], "hashA")
	f += check(ranks == [-1, 9], "one place left: the higher score gets it, whoever is P1 (%s)" % str(ranks))
	var small := Records.board_for("test_small", 1)
	rec.add_hiscore(small, "AAA", 500)
	ranks = rec.hiscore_ranks(small, [300, 900], "")
	f += check(ranks == [2, 0], "with room, both pilots get in, in score order (%s)" % str(ranks))

	var again = Records.new()
	again.load_from(TEST_PATH)
	f += check(_scores(again, b) == _scores(rec, b), "the table survives a restart")
	again.set_last_initials(2, "zed")
	f += check(again.last_initials(2) == "ZED" and again.last_initials(1) == "AAA", "each player's last initials are remembered")
	f += check(again.hiscore_rank(b, 1500, "hashB") == 0, "a changed river shape starts an empty table")
	rec.free()
	again.free()
	SaveFile.remove(TEST_PATH)
	return f


static func _entry() -> int:
	var f := 0
	var e := InitialsEntry.new(1, 0, 5000, "TDB")
	f += check(e.initials() == "TDB", "entry starts with the last initials used")
	e.change(1)
	f += check(e.initials() == "UDB", "up moves to the next letter")
	e.change(-1)
	e.change(-1)
	f += check(e.initials() == "SDB", "down moves to the previous letter")
	e.confirm()
	e.back()
	f += check(e.cursor == 0 and not e.done, "back returns to the previous letter")
	var z := InitialsEntry.new(1, 0, 1, "AAA")
	z.change(-1)
	f += check(z.initials() == "?AA", "letters wrap around")
	e.type_char("k")
	e.type_char("i")
	f += check(e.cursor == 2 and e.initials() == "KIB", "typing sets letters and moves on")
	e.confirm()
	f += check(e.done and e.initials() == "KIB", "fire on the third letter saves")
	e.change(1)
	f += check(e.initials() == "KIB", "no changes after saving")
	f += check(InitialsEntry.ordinal(1) == "1ST" and InitialsEntry.ordinal(2) == "2ND" and InitialsEntry.ordinal(3) == "3RD" and InitialsEntry.ordinal(10) == "10TH" and InitialsEntry.ordinal(11) == "11TH", "place names")
	return f


static func _safe_saves() -> int:
	var f := 0
	SaveFile.remove(TEST_PATH)
	var rec = Records.new()
	rec.load_from(TEST_PATH)
	var b := Records.board_for("test_river", 1)
	rec.add_hiscore(b, "ONE", 1000)
	rec.add_hiscore(b, "TWO", 2000)
	f += check(FileAccess.file_exists(TEST_PATH + ".bak"), "saving keeps a backup of the previous file")
	f += check(not FileAccess.file_exists(TEST_PATH + ".tmp"), "no temporary file is left behind")
	# Simulate a file mangled by a power cut.
	var w := FileAccess.open(TEST_PATH, FileAccess.WRITE)
	w.store_string("[hiscore|test_river|v1]\nentries=[{\"initials\": \"ON")
	w.close()
	var back = Records.new()
	back.load_from(TEST_PATH)
	f += check(back.load_status == "recovered", "a damaged records file is noticed (%s)" % back.load_status)
	f += check(_scores(back, b) == [1000], "records come back from the backup")
	f += check(FileAccess.file_exists(TEST_PATH + ".corrupt"), "the damaged file is kept for bug reports")
	var again = Records.new()
	again.load_from(TEST_PATH)
	f += check(again.load_status == "ok", "the next start is normal again")
	rec.free()
	back.free()
	again.free()
	SaveFile.remove(TEST_PATH)
	return f


static func _migration() -> int:
	var f := 0
	SaveFile.remove(TEST_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH + ".v1.bak"))
	# A 0.6.0 records file: personal bests only, no [meta] section.
	var old := ConfigFile.new()
	old.set_value("green_valley|v7", "course_hash", "h1")
	old.set_value("green_valley|v7", "best_time_ms", 301234)
	old.set_value("green_valley|v7", "best_score", 8000)
	old.set_value("green_valley|v7", "best_any_score", 9500)
	old.set_value("green_valley|v7", "attempts", 4)
	old.set_value("green_valley|v7", "completions", 2)
	old.set_value("redstone_gorge|v7", "best_any_score", 0)
	old.save(TEST_PATH)
	var rec = Records.new()
	rec.load_from(TEST_PATH)
	f += check(rec.load_status == "migrated", "a 0.6.0 save is upgraded (%s)" % rec.load_status)
	var g: Dictionary = rec.get_record("green_valley", 7)
	f += check(g["best_time_ms"] == 301234 and g["attempts"] == 4 and g["completions"] == 2, "personal bests survive the upgrade")
	var t: Array = rec.hiscores(Records.board_for("green_valley", 7))
	f += check(t.size() == 2 and int(t[0]["score"]) == 9500 and int(t[1]["score"]) == 8000 and t[1]["time_ms"] == 301234, "old best scores seed the new table")
	f += check(t[0]["initials"] == "???", "carried-over scores have ??? initials")
	f += check(rec.hiscores(Records.board_for("redstone_gorge", 7)).is_empty(), "rivers with no score get no entry")
	f += check(FileAccess.file_exists(TEST_PATH + ".v1.bak"), "the original 0.6.0 file is kept")
	var again = Records.new()
	again.load_from(TEST_PATH)
	f += check(again.load_status == "ok" and again.hiscores(Records.board_for("green_valley", 7)).size() == 2, "upgrading happens only once")
	rec.free()
	again.free()
	SaveFile.remove(TEST_PATH)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(TEST_PATH + ".v1.bak"))
	return f


## 0.26.8: the HIGH SCORES screen pages through every river on the river
## select screen (it stopped after the first five), then the championship.
static func _every_river_listed() -> int:
	var f := 0
	var tables: Array = HighScores.table_list(AppScript.COURSES)
	f += check(tables.size() == AppScript.COURSES.size() + 1, "one table per river plus the championship (%d)" % tables.size())
	for i in AppScript.COURSES.size():
		var c = load(AppScript.COURSES[i])
		var ok := String(tables[i][1]) == String(c.display_name)
		for lv in 3:
			ok = ok and String(tables[i][0][lv]) == Records.board_for(c.id, c.version, lv)
		f += check(ok, "table %d is %s, with its Easy, Normal and Hard boards" % [i + 1, c.display_name])
	f += check(String(tables[-1][1]) == "CHAMPIONSHIP", "the championship table comes last")
	return f
