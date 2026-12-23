extends RefCounted
## Five-Course Championship scoring (GDD 8.4, acceptance test 12): points
## per river, ties, the deterministic overall order and saved progress.

const Championship = preload("res://scripts/gameplay/championship.gd")
const TEST_PATH := "user://test_championship.cfg"


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func r(done: bool, ms: int, score: int) -> Dictionary:
	return {"completed": done, "time_ms": ms, "score": score, "kills": 0, "lives_lost": 0}


static func run() -> int:
	var f := 0
	var P := Championship.round_points
	f += check(P.call([r(true, 300000, 9000), r(true, 320000, 8000)]) == [6, 1], "fastest + top score + finish = 6, finish only = 1")
	f += check(P.call([r(true, 300000, 5000), r(true, 320000, 8000)]) == [4, 3], "awards split: fastest 3+1, top score 2+1")
	f += check(P.call([r(false, 100000, 9000), r(true, 400000, 1000)]) == [2, 4], "a failed run can't be fastest but can take top score")
	f += check(P.call([r(false, 1, 0), r(false, 1, 0)]) == [0, 0], "nobody scores points for nothing")
	f += check(P.call([r(true, 300000, 7000), r(true, 300000, 7000)]) == [6, 6], "dead heat: both get every award")
	f += check(P.call([r(true, 300000, 7000)]) == [0], "one player: no points (cumulative score instead)")

	# A full championship.
	var c := Championship.new(2)
	c.add_round([r(true, 300000, 9000), r(true, 320000, 8000)])   # 6 / 1
	c.add_round([r(true, 330000, 5000), r(true, 310000, 9000)])   # 1 / 6
	f += check(not c.is_over() and c.round_index() == 2 and c.next_course_path().ends_with("blackwater_marsh.tres"), "rivers come in the fixed order")
	c.add_round([r(false, 90000, 3000), r(true, 400000, 2000)])   # 2 / 4
	c.add_round([r(true, 300000, 4000), r(false, 80000, 6000)])   # 4 / 2
	c.add_round([r(true, 280000, 7000), r(true, 290000, 7000)])   # 6 / 3
	# 0.18.0 and later: the rivers added since are flown as dead heats here
	# (6 points each), so the totals below stay easy to follow.
	var extra := Championship.COURSES.size() - 5
	f += check(not c.is_over() or extra == 0, "not over before the last river")
	for i in extra:
		c.add_round([r(true, 300000, 1000), r(true, 300000, 1000)])   # 6 / 6
	f += check(c.is_over(), "over after all %d rivers" % Championship.COURSES.size())
	var tot: Array = c.totals()
	f += check(tot[0]["points"] == 19 + 6 * extra and tot[1]["points"] == 16 + 6 * extra, "points add up (%d / %d)" % [tot[0]["points"], tot[1]["points"]])
	f += check(tot[0]["completed"] == 4 + extra and tot[0]["time_ms"] == 1210000 + 300000 * extra and tot[0]["score"] == 28000 + 1000 * extra,
		"totals count completed rivers, their time and all scores")
	f += check(c.winners() == [1], "most points wins")

	# Tie-breaks, in order.
	var a := {"player": 1, "points": 10, "completed": 4, "time_ms": 1000, "score": 5}
	var b := {"player": 2, "points": 10, "completed": 5, "time_ms": 9000, "score": 1}
	f += check(Championship.compare(a, b) == 1, "level on points: more rivers completed wins")
	b["completed"] = 4
	f += check(Championship.compare(a, b) == -1, "then lower total time")
	b["time_ms"] = 1000
	f += check(Championship.compare(a, b) == -1, "then higher total score")
	b["score"] = 5
	f += check(Championship.compare(a, b) == 0, "then a shared championship")

	var tie := Championship.new(2)
	for i in Championship.COURSES.size():
		tie.add_round([r(true, 300000, 7000), r(true, 300000, 7000)])
	var st: Array = tie.standings()
	f += check(tie.winners() == [1, 2] and st[1]["place"] == 1 and st[1]["decided_by"] == "TIED", "identical championships are shared and say so")
	var close := Championship.new(2)
	for i in Championship.COURSES.size():
		close.add_round([r(true, 300000, 7000), r(true, 300000, 7000 if i < Championship.COURSES.size() - 1 else 6999)])
	f += check(close.winners() == [1], "a single point of score decides when all else is level")
	f += check(close.standings()[1]["decided_by"] == "POINTS", "and the standings say which rule did it")

	# Saved progress.
	Championship.clear_saved(TEST_PATH)
	var s := Championship.new(2)
	s.add_round([r(true, 300000, 9000), r(true, 320000, 8000)])
	s.save(TEST_PATH)
	var back = Championship.load_saved(TEST_PATH)
	f += check(back != null and back.players == 2 and back.round_index() == 1 and back.totals()[0]["points"] == 6, "progress survives a restart")
	for i in Championship.COURSES.size() - 1:
		s.add_round([r(true, 300000, 9000), r(true, 320000, 8000)])
	s.save(TEST_PATH)
	f += check(Championship.load_saved(TEST_PATH) == null, "a finished championship is not offered to continue")
	Championship.clear_saved(TEST_PATH)
	f += check(Championship.load_saved(TEST_PATH) == null, "nothing to continue after clearing")
	return f
