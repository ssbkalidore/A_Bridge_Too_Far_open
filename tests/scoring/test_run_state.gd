extends RefCounted

const RunState = preload("res://scripts/gameplay/run_state.gd")


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run() -> int:
	var f := 0
	var s := RunState.new()
	s.score = 300
	s.apply_crash(10000, 500)
	f += check(s.score == 0, "crash score penalty floors at zero")
	f += check(s.lives == 2 and s.lives_lost == 1, "crash costs one life")
	f += check(s.time_penalty_ms == 10000, "crash adds 10 s penalty")
	s.elapsed_ms = 61234.0
	f += check(s.total_time_ms() == 71234, "total time includes penalty")
	f += check(RunState.format_time(71234) == "01:11.23", "time formats as MM:SS.cc")
	s.shots_fired = 8
	s.shots_hit = 3
	f += check(s.accuracy_pct() == 38, "accuracy rounds to nearest percent")
	return f
