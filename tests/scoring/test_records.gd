extends RefCounted
## Saved personal bests: only finished runs set times, records survive a
## reload from disk, and a changed river layout does not inherit old records.

const RunState = preload("res://scripts/gameplay/run_state.gd")
const Records = preload("res://scripts/services/records.gd")
const SaveFile = preload("res://scripts/services/save_file.gd")
const TEST_PATH := "user://test_records.cfg"


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func _run(status: RunState.Status, ms: int, score: int, kills: int, hash: String = "abc") -> RunState:
	var s := RunState.new()
	s.course_id = "test_course"
	s.course_version = 1
	s.course_hash = hash
	s.status = status
	s.elapsed_ms = ms
	s.score = score
	s.enemies_destroyed = kills
	return s


static func run() -> int:
	var f := 0
	SaveFile.remove(TEST_PATH)
	var rec = Records.new()
	rec.load_from(TEST_PATH)

	var r: Dictionary = rec.submit(_run(RunState.Status.FAILED, 50000, 4000, 9))
	f += check(not r["new_time"] and r["record"]["best_time_ms"] == -1, "a failed run cannot set a best time")
	f += check(r["record"]["best_score"] == -1 and r["record"]["best_any_score"] == 4000, "a failed run only counts toward any-run score")
	f += check(r["new_kills"] and r["record"]["attempts"] == 1, "a failed run counts as an attempt and can set most kills")

	r = rec.submit(_run(RunState.Status.COMPLETE, 360000, 7000, 5))
	f += check(r["new_time"] and r["new_score"], "first finish sets best time and best score")
	r = rec.submit(_run(RunState.Status.COMPLETE, 300000, 6000, 5))
	f += check(r["new_time"] and not r["new_score"], "faster finish with a lower score sets only the time")
	f += check(r["record"]["best_time_ms"] == 300000 and r["record"]["best_score"] == 7000, "bests keep the better of each")
	f += check(r["record"]["completions"] == 2 and r["record"]["attempts"] == 3, "counts finishes and attempts")
	f += check(r["saved"], "saved to disk")

	var again = Records.new()
	again.load_from(TEST_PATH)
	var g: Dictionary = again.get_record("test_course", 1)
	f += check(g["best_time_ms"] == 300000 and g["best_score"] == 7000 and g["completions"] == 2, "records survive a restart")
	f += check(again.get_record("test_course", 2)["attempts"] == 0, "a new course version starts with no records")

	r = again.submit(_run(RunState.Status.COMPLETE, 400000, 100, 0, "different"))
	f += check(r["record"]["best_time_ms"] == 400000 and r["record"]["attempts"] == 1, "a changed river layout does not inherit old records")

	rec.free()
	again.free()
	SaveFile.remove(TEST_PATH)
	return f
