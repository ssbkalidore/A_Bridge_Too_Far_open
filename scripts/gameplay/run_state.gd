extends RefCounted
## One player's mutable run: progress, score, lives, fuel, records of what
## was destroyed or used. Each player gets their own instance (GDD 14.3).

enum Status { READY, ACTIVE, RESPAWNING, COMPLETE, FAILED }

var player_id := 1
var course_id := ""
var course_version := 1
var course_hash := ""
## 0.10.0: 0 easy, 1 normal, 2 hard (records are kept per difficulty).
var difficulty := 1

var world_progress := 0.0
var lateral_x := 160.0
var throttle := 0.35

var fuel := 100.0
var lives := 3
var lives_lost := 0
var elapsed_ms := 0.0
var time_penalty_ms := 0
var score := 0

var destroyed_ids := {}
var used_pickup_ids := {}
var checkpoint_progress := 0.0

var shots_fired := 0
var shots_hit := 0
var enemies_destroyed := 0
var final_bridge_destroyed := false
## 0.13.0, for the river report: what was destroyed, by kind ("boat",
## "gunship", "bridge", "final_bridge" ...), and the points each kind earned;
## points lost to crashes.
var kills := {}
var kill_points := {}
var crash_points_lost := 0

var status: Status = Status.READY
var fail_reason := ""


func total_time_ms() -> int:
	return int(elapsed_ms) + time_penalty_ms


func accuracy_pct() -> int:
	if shots_fired <= 0:
		return 0
	return int(round(100.0 * float(shots_hit) / float(shots_fired)))


func add_score(points: int) -> void:
	score = maxi(0, score + points)


## 0.13.0: notes a kill of `kind` worth `points` for the river report
## (the score itself is added separately, with add_score).
func record_kill(kind: String, points: int) -> void:
	kills[kind] = int(kills.get(kind, 0)) + 1
	kill_points[kind] = int(kill_points.get(kind, 0)) + points


## Crash costs a life plus the time and score penalties (score floors at 0).
func apply_crash(time_penalty: int, score_penalty: int) -> void:
	lives -= 1
	lives_lost += 1
	time_penalty_ms += time_penalty
	var before := score
	add_score(-score_penalty)
	crash_points_lost += before - score


func is_finished() -> bool:
	return status == Status.COMPLETE or status == Status.FAILED


static func format_time(ms: int) -> String:
	var total_cs := ms / 10
	var minutes := total_cs / 6000
	var seconds := (total_cs / 100) % 60
	var cs := total_cs % 100
	return "%02d:%02d.%02d" % [minutes, seconds, cs]


static func status_name(s: Status) -> String:
	match s:
		Status.READY:
			return "READY"
		Status.ACTIVE:
			return "ACTIVE"
		Status.RESPAWNING:
			return "RESPAWNING"
		Status.COMPLETE:
			return "COMPLETE"
		Status.FAILED:
			return "FAILED"
	return "?"
