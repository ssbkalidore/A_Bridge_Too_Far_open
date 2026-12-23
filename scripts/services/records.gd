extends Node
## Personal bests and the high-score tables saved on this machine
## (autoload "Records").
##
## Everything lives in user://records.cfg (on the Pi:
## ~/.local/share/godot/app_userdata/A Bridge Too Far- River Assault/),
## written through SaveFile so a crash or power cut can't corrupt it.
##
## Personal bests: one section per course and course version. The course
## hash (river shape, not the enemy layout) is stored with the records; if
## the river changes without a version bump, the old records are cleared
## rather than compared with a different course (GDD section 9). Only
## completed solo runs can set a best time, fewest lives lost or best
## completed score. Any finished solo run counts as an attempt and can set
## the highest any-run score and most kills.
##
## High scores (0.7.0): a top ten per river, arcade style, each with three
## initials. Solo flights, both pilots in a race and championship rounds can
## all enter it. Since 0.6.0 every game has a fresh random enemy layout, but
## the river itself, the number of each enemy and the fairness rules are the
## same every time, so one table per river is a fair comparison; the layout
## number is stored with each entry anyway. Equal scores keep the older
## entry above the newer one.
##
## 0.10.0 difficulty levels: Easy and Hard keep their own personal bests and
## tables, in sections with "|easy" or "|hard" on the end. Normal uses the
## same sections as before, so the records and scores saved before 0.10.0
## count as Normal. No change to the save format.
##
## Save format: [meta] format. Older saves are upgraded on load (see
## _migrate) and the original is kept as records.cfg.v<N>.bak.

const RunState = preload("res://scripts/gameplay/run_state.gd")
const SaveFile = preload("res://scripts/services/save_file.gd")
const SAVE_PATH := "user://records.cfg"
const FORMAT := 2
const TABLE_SIZE := 10
## Initials are drawn from these characters (space allowed for short names).
const INITIAL_CHARS := "ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789 .-!?"
## Board id of the championship table: total score over all five rivers,
## one- and two-player championships alike.
const CHAMPIONSHIP_BOARD := "championship"

var path := SAVE_PATH
var _cfg := ConfigFile.new()
## How the last load went: "ok", "new", "migrated", "recovered" or "reset".
var load_status := "new"


func _ready() -> void:
	load_from(SAVE_PATH)


func load_from(p_path: String) -> void:
	path = p_path
	_cfg = SaveFile.load_cfg(path)
	load_status = SaveFile.last_status
	# A file with no [meta] is a format 1 save (0.1.0 to 0.6.0). 0.27.0: only
	# a file that was actually read counts; after a "reset" (main file and
	# backup both damaged) the empty table is a new save, not an old one, so
	# the title screen's "STARTED A NEW ONE" note is no longer replaced by
	# "migrated".
	var read_ok := load_status == "ok" or load_status == "recovered"
	var fmt := int(_cfg.get_value("meta", "format", 1 if read_ok else FORMAT))
	if fmt < FORMAT:
		_migrate(fmt)
	elif fmt > FORMAT:
		push_warning("[records] %s was written by a newer version (format %d); reading what this version understands" % [path, fmt])
	print("[records] %s: %s, format %d" % [path, load_status, FORMAT])


## Upgrades an older save in place, keeping the original file as a backup.
## Format 1 (0.1.0 to 0.6.0): personal bests only, no [meta] section.
## Format 2 (0.7.0): adds [meta] and the high-score tables. Each river's
## best scores from format 1 are carried over with "???" initials, so
## nobody's earlier achievements disappear.
func _migrate(from_format: int) -> void:
	if FileAccess.file_exists(path):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(path),
			ProjectSettings.globalize_path("%s.v%d.bak" % [path, from_format]))
	if from_format <= 1:
		for sec in _cfg.get_sections():
			if not sec.contains("|v") or sec.begins_with("hiscore|"):
				continue
			var parts := sec.split("|v")
			var board := board_for(parts[0], int(parts[1]))
			var entries := []
			var best_any := int(_cfg.get_value(sec, "best_any_score", 0))
			var best_done := int(_cfg.get_value(sec, "best_score", -1))
			if best_done > 0:
				entries.append(_entry("???", best_done, int(_cfg.get_value(sec, "best_time_ms", -1)), true, "SOLO", -1))
			if best_any > 0 and best_any > best_done:
				entries.append(_entry("???", best_any, -1, false, "SOLO", -1))
			entries.sort_custom(func(a, b): return int(a["score"]) > int(b["score"]))
			if not entries.is_empty():
				_set_board(board, entries, String(_cfg.get_value(sec, "course_hash", "")))
	_cfg.set_value("meta", "format", FORMAT)
	load_status = "migrated"
	print("[records] upgraded %s from format %d to %d" % [path, from_format, FORMAT])
	_save()


func _save() -> bool:
	_cfg.set_value("meta", "format", FORMAT)
	return SaveFile.save_cfg(_cfg, path) == OK


static func section_for(course_id: String, version: int, difficulty: int = 1) -> String:
	return "%s|v%d%s" % [course_id, version, level_suffix(difficulty)]


## "" for Normal, "|easy" or "|hard" otherwise.
static func level_suffix(difficulty: int) -> String:
	match difficulty:
		0:
			return "|easy"
		2:
			return "|hard"
	return ""


## The championship table for a difficulty.
static func championship_board(difficulty: int = 1) -> String:
	return CHAMPIONSHIP_BOARD + level_suffix(difficulty)


## Saved records for a course: best_time_ms (-1 if never completed),
## best_score (completed runs), best_any_score, fewest_lives_lost (-1),
## most_kills, completions, attempts.
func get_record(course_id: String, version: int, difficulty: int = 1) -> Dictionary:
	var sec := section_for(course_id, version, difficulty)
	return {
		"best_time_ms": int(_cfg.get_value(sec, "best_time_ms", -1)),
		"best_score": int(_cfg.get_value(sec, "best_score", -1)),
		"best_any_score": int(_cfg.get_value(sec, "best_any_score", 0)),
		"fewest_lives_lost": int(_cfg.get_value(sec, "fewest_lives_lost", -1)),
		"most_kills": int(_cfg.get_value(sec, "most_kills", 0)),
		"completions": int(_cfg.get_value(sec, "completions", 0)),
		"attempts": int(_cfg.get_value(sec, "attempts", 0)),
		"course_hash": String(_cfg.get_value(sec, "course_hash", "")),
	}


## Records one finished solo run and saves. Returns what improved:
## {"new_time": bool, "new_score": bool, "new_kills": bool, "previous": {...},
##  "record": {...}, "saved": bool}
func submit(st: RunState) -> Dictionary:
	var sec := section_for(st.course_id, st.course_version, st.difficulty)
	var stored_hash := String(_cfg.get_value(sec, "course_hash", ""))
	if stored_hash != "" and stored_hash != st.course_hash:
		push_warning("[records] %s layout changed (%s -> %s); old records cleared" % [sec, stored_hash, st.course_hash])
		_cfg.erase_section(sec)
	var prev := get_record(st.course_id, st.course_version, st.difficulty)
	var completed := st.status == RunState.Status.COMPLETE
	var result := {"new_time": false, "new_score": false, "new_kills": false, "previous": prev}

	_cfg.set_value(sec, "course_hash", st.course_hash)
	_cfg.set_value(sec, "attempts", prev["attempts"] + 1)
	_cfg.set_value(sec, "best_any_score", maxi(prev["best_any_score"], st.score))
	if st.enemies_destroyed > prev["most_kills"]:
		_cfg.set_value(sec, "most_kills", st.enemies_destroyed)
		result["new_kills"] = true
	if completed:
		_cfg.set_value(sec, "completions", prev["completions"] + 1)
		var t := st.total_time_ms()
		if prev["best_time_ms"] < 0 or t < prev["best_time_ms"]:
			_cfg.set_value(sec, "best_time_ms", t)
			result["new_time"] = true
		if st.score > prev["best_score"]:
			_cfg.set_value(sec, "best_score", st.score)
			result["new_score"] = true
		if prev["fewest_lives_lost"] < 0 or st.lives_lost < prev["fewest_lives_lost"]:
			_cfg.set_value(sec, "fewest_lives_lost", st.lives_lost)
	result["saved"] = _save()
	result["record"] = get_record(st.course_id, st.course_version, st.difficulty)
	return result


# ---------------------------------------------------------------- high scores

## The high-score table id for a river (one table per course version and,
## from 0.10.0, per difficulty).
static func board_for(course_id: String, version: int, difficulty: int = 1) -> String:
	return section_for(course_id, version, difficulty)


static func _entry(initials: String, score: int, time_ms: int, completed: bool, mode: String, layout: int) -> Dictionary:
	return {
		"initials": initials,
		"score": score,
		"time_ms": time_ms,
		"completed": completed,
		"mode": mode,
		"layout": layout,
		"date": Time.get_date_string_from_system(),
	}


## The table for a board, best first: an Array of entries
## {initials, score, time_ms (-1 if not finished), completed, mode, layout, date}.
func hiscores(board: String) -> Array:
	var raw = _cfg.get_value("hiscore|" + board, "entries", [])
	var out := []
	if raw is Array:
		for e in raw:
			if e is Dictionary and e.has("score") and e.has("initials"):
				out.append(e)
	return out


func _set_board(board: String, entries: Array, course_hash: String = "") -> void:
	var sec := "hiscore|" + board
	_cfg.set_value(sec, "entries", entries)
	if course_hash != "":
		_cfg.set_value(sec, "course_hash", course_hash)


## Where a score would land in the table (0 = top), or -1 if it doesn't make
## the top ten. Zero scores never qualify. A score equal to an existing one
## goes below it. A different river shape (course_hash) means an empty table.
func hiscore_rank(board: String, score: int, course_hash: String = "") -> int:
	if score <= 0:
		return -1
	var entries := _entries_for(board, course_hash)
	for i in entries.size():
		if score > int(entries[i]["score"]):
			return i
	return entries.size() if entries.size() < TABLE_SIZE else -1


## Ranks several new scores would get if added to a table together, higher
## score first (on a tie, earlier in the list first): one rank per score, in
## the order given, -1 for any that would not make the top ten.
func hiscore_ranks(board: String, scores: Array, course_hash: String = "") -> Array:
	var table := []
	for e in _entries_for(board, course_hash):
		table.append(int(e["score"]))
	var order := range(scores.size())
	order.sort_custom(func(a, b): return int(scores[a]) > int(scores[b]) or (int(scores[a]) == int(scores[b]) and a < b))
	var ranks := []
	ranks.resize(scores.size())
	ranks.fill(-1)
	for i in order:
		var sc := int(scores[i])
		if sc <= 0:
			continue
		var r := table.size()
		for k in table.size():
			if sc > table[k]:
				r = k
				break
		if r < TABLE_SIZE:
			table.insert(r, sc)
			ranks[i] = r
	# Scores go in best first and a lower one always lands below, so these
	# ranks are final.
	return ranks


func _entries_for(board: String, course_hash: String) -> Array:
	var stored := String(_cfg.get_value("hiscore|" + board, "course_hash", ""))
	if course_hash != "" and stored != "" and stored != course_hash:
		return []
	return hiscores(board)


## Adds an entry to a table, keeps the top ten and saves. Returns the rank
## it landed at (0 = top) or -1 if it didn't make it.
func add_hiscore(board: String, initials: String, score: int, time_ms: int = -1,
		completed: bool = false, mode: String = "SOLO", layout: int = -1, course_hash: String = "") -> int:
	var rank := hiscore_rank(board, score, course_hash)
	if rank < 0:
		return -1
	var entries := _entries_for(board, course_hash)
	if entries.is_empty() and not hiscores(board).is_empty():
		push_warning("[records] %s river changed; old high scores cleared" % board)
	entries.insert(rank, _entry(clean_initials(initials), score, time_ms, completed, mode, layout))
	entries.resize(mini(entries.size(), TABLE_SIZE))
	_set_board(board, entries, course_hash)
	_save()
	return rank


## Upper-case, exactly three characters from INITIAL_CHARS.
static func clean_initials(text: String) -> String:
	var out := ""
	for ch in text.to_upper():
		if out.length() >= 3:
			break
		out += ch if INITIAL_CHARS.contains(ch) else " "
	while out.length() < 3:
		out += " "
	return out


## The initials a player entered last time, offered first next time.
func last_initials(player: int) -> String:
	return clean_initials(String(_cfg.get_value("meta", "last_initials_p%d" % player, "AAA")))


func set_last_initials(player: int, initials: String) -> void:
	_cfg.set_value("meta", "last_initials_p%d" % player, clean_initials(initials))
	_save()
