extends RefCounted
## Championship over every river (GDD 8.4, Milestone 6; five rivers until
## 0.18.0 added Ember Basin as round six).
##
## Every river in a fixed order (the course select order). After each round the result of every
## player is stored and the standings are shown.
##
## Two players, per river and per player (GDD 8.4 proposed points):
##   3 points  fastest valid finish (only a completed run can win it)
##   2 points  highest score on that river (a failed run can win it, as with
##             Top Ace; nobody gets it for a zero score)
##   1 point   completing the river (destroying the final bridge)
## Ties: every tied player gets the full award (no splitting), so a dead
## heat on a river gives both pilots the same points.
##
## Overall order, deterministic and shown on screen:
##   1. more championship points
##   2. more rivers completed
##   3. lower total time over the completed rivers
##   4. higher total score
##   5. still equal: a shared championship.
## (The GDD's tie-breaks are total completed-course times, then total
## scores. Rule 2 is added first because comparing total times is only
## fair between pilots who finished the same number of rivers.)
##
## One player: no points; the record is the cumulative score and the number
## of rivers completed (GDD 8.4), and the final cumulative score can enter
## the championship high-score table.
##
## Progress is saved after every round (user://championship.cfg), so a
## crash, a power cut or QUIT TO MENU only loses the round being flown.

const SaveFile = preload("res://scripts/services/save_file.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const SAVE_PATH := "user://championship.cfg"
const COURSES := [
	"res://data/courses/green_valley.tres",
	"res://data/courses/redstone_gorge.tres",
	"res://data/courses/blackwater_marsh.tres",
	"res://data/courses/frostfall_river.tres",
	"res://data/courses/iron_harbor.tres",
	"res://data/courses/ember_basin.tres",
	"res://data/courses/emerald_delta.tres",
	"res://data/courses/cascade_pass.tres",
]
const POINTS_FASTEST := 3
const POINTS_TOP_SCORE := 2
const POINTS_COMPLETE := 1

var players := 1
## One entry per finished round: an Array (one per player) of
## {"completed": bool, "time_ms": int, "score": int, "kills": int, "lives_lost": int}.
var rounds := []
var started := ""
## 0.10.0: every round is flown on this difficulty (0 easy, 1 normal, 2 hard);
## the final total goes in that level's championship table.
var difficulty := 1
## 0.27.0: every round is flown in these conditions (0 day, 1 night, 2 fog),
## chosen on the championship screen. Saves from before 0.27.0 fly by day.
var conditions := 0
## 0.27.0: set once the final totals have been offered to the high-score
## table, so coming back from HIGH SCORES doesn't ask for initials again.
## Not saved: the save is cleared when the last round ends.
var final_scores_entered := false


func _init(p_players: int = 1, p_difficulty: int = 1, p_conditions: int = 0) -> void:
	players = clampi(p_players, 1, 2)
	difficulty = clampi(p_difficulty, 0, 2)
	conditions = clampi(p_conditions, 0, 2)
	started = Time.get_datetime_string_from_system()


func round_index() -> int:
	return rounds.size()


func is_over() -> bool:
	return rounds.size() >= COURSES.size()


func next_course_path() -> String:
	return COURSES[mini(rounds.size(), COURSES.size() - 1)]


static func result_from(st) -> Dictionary:
	return {
		"completed": st.status == RunState.Status.COMPLETE,
		"time_ms": st.total_time_ms(),
		"score": st.score,
		"kills": st.enemies_destroyed,
		"lives_lost": st.lives_lost,
	}


## Adds one round (results in player order) and returns its points.
func add_round(results: Array) -> Array:
	rounds.append(results.duplicate(true))
	return round_points(results)


## Championship points for one round, per player (see the rules above).
static func round_points(results: Array) -> Array:
	var pts := []
	pts.resize(results.size())
	pts.fill(0)
	if results.size() < 2:
		return pts
	var best_time := -1
	var best_score := 0
	for r in results:
		if r["completed"] and (best_time < 0 or int(r["time_ms"]) < best_time):
			best_time = int(r["time_ms"])
		best_score = maxi(best_score, int(r["score"]))
	for i in results.size():
		var r: Dictionary = results[i]
		if r["completed"]:
			pts[i] += POINTS_COMPLETE
			if int(r["time_ms"]) == best_time:
				pts[i] += POINTS_FASTEST
		if best_score > 0 and int(r["score"]) == best_score:
			pts[i] += POINTS_TOP_SCORE
	return pts


## Totals for each player: {player, points, completed, time_ms (completed
## rivers only), score, kills}.
func totals() -> Array:
	var out := []
	for p in players:
		out.append({"player": p + 1, "points": 0, "completed": 0, "time_ms": 0, "score": 0, "kills": 0})
	for res in rounds:
		var pts := round_points(res)
		for p in players:
			var r: Dictionary = res[p]
			out[p]["points"] += pts[p]
			out[p]["score"] += int(r["score"])
			out[p]["kills"] += int(r["kills"])
			if r["completed"]:
				out[p]["completed"] += 1
				out[p]["time_ms"] += int(r["time_ms"])
	return out


## -1 if a ranks above b, 1 if below, 0 if level on every rule.
static func compare(a: Dictionary, b: Dictionary) -> int:
	if a["points"] != b["points"]:
		return -1 if a["points"] > b["points"] else 1
	if a["completed"] != b["completed"]:
		return -1 if a["completed"] > b["completed"] else 1
	if a["time_ms"] != b["time_ms"]:
		return -1 if a["time_ms"] < b["time_ms"] else 1
	if a["score"] != b["score"]:
		return -1 if a["score"] > b["score"] else 1
	return 0


## Standings, best first: the totals plus "place" (1-based; equal players
## share a place) and "decided_by" (the rule that separated a player from
## the one above, "" for the leader, "TIED" if nothing did).
func standings() -> Array:
	var t := totals()
	t.sort_custom(func(a, b):
		var c := compare(a, b)
		return c < 0 or (c == 0 and a["player"] < b["player"]))
	for i in t.size():
		if i == 0:
			t[i]["place"] = 1
			t[i]["decided_by"] = ""
			continue
		var c := compare(t[i - 1], t[i])
		t[i]["place"] = t[i - 1]["place"] if c == 0 else i + 1
		t[i]["decided_by"] = _rule(t[i - 1], t[i])
	return t


static func _rule(a: Dictionary, b: Dictionary) -> String:
	if a["points"] != b["points"]:
		return "POINTS"
	if a["completed"] != b["completed"]:
		return "RIVERS COMPLETED"
	if a["time_ms"] != b["time_ms"]:
		return "TOTAL TIME"
	if a["score"] != b["score"]:
		return "TOTAL SCORE"
	return "TIED"


## Winners once it's over: [player numbers] (two if shared).
func winners() -> Array:
	var out := []
	for s in standings():
		if s["place"] == 1:
			out.append(s["player"])
	return out


# ---------------------------------------------------------------- saving

func to_dict() -> Dictionary:
	return {"players": players, "rounds": rounds, "started": started, "difficulty": difficulty, "conditions": conditions}


static func from_dict(d: Dictionary):
	var c = load("res://scripts/gameplay/championship.gd").new(int(d.get("players", 1)), int(d.get("difficulty", 1)), int(d.get("conditions", 0)))
	c.started = String(d.get("started", ""))
	var r = d.get("rounds", [])
	if r is Array:
		for res in r:
			if res is Array and res.size() == c.players:
				c.rounds.append(res)
	return c


func save(path: String = SAVE_PATH) -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "format", 1)
	cfg.set_value("championship", "state", to_dict())
	SaveFile.save_cfg(cfg, path)


## The unfinished championship saved on this machine, or null.
static func load_saved(path: String = SAVE_PATH):
	if not FileAccess.file_exists(path) and not FileAccess.file_exists(path + ".bak"):
		return null
	var cfg := SaveFile.load_cfg(path)
	var d = cfg.get_value("championship", "state", null)
	if not d is Dictionary:
		return null
	var c = from_dict(d)
	return null if c.is_over() else c


static func clear_saved(path: String = SAVE_PATH) -> void:
	SaveFile.remove(path)
