extends RefCounted
## Two-Player River Race (GDD Milestone 3): two worlds built from the same
## course run side by side at different speeds without touching each other,
## start on the same frame, and the Fastest Pilot / Top Ace awards follow
## the rules in GDD 8.3.

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const RaceAwards = preload("res://scripts/gameplay/race_awards.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")

const DT := 1.0 / 60.0


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run(tree: SceneTree) -> int:
	var f := 0
	f += _independent_worlds()
	f += _awards()
	f += _race_scene(tree)
	return f


static func _independent_worlds() -> int:
	var f := 0
	var tuning = load("res://data/balance/flight_tuning.tres")
	var course = load("res://data/courses/green_valley.tres")
	var geo = CourseGenerator.generate(course)
	var a := RunWorld.new()
	var b := RunWorld.new()
	a.setup(course, geo, tuning, 1)
	b.setup(course, geo, tuning, 2)
	for w in [a, b]:
		w.debug_draw = false
		w.god_mode = true  # no crashes, so only shots change the worlds
		w._ready()  # built off-tree; the test drives them directly
	f += check(a.state != b.state, "each player has their own run state")
	f += check(a.state.course_hash == b.state.course_hash, "both players fly the same river (hash %s)" % a.state.course_hash)
	f += check(a.enemies.size() == b.enemies.size() and a.enemies[0] != b.enemies[0], "each player has their own enemies")

	# Synchronized countdown: stepped together, both go on the same frame.
	var go_a := -1
	var go_b := -1
	var frame := 0
	while (go_a < 0 or go_b < 0) and frame < 600:
		frame += 1
		a.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false})
		b.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false})
		if go_a < 0 and a.state.status == RunState.Status.ACTIVE:
			go_a = frame
		if go_b < 0 and b.state.status == RunState.Status.ACTIVE:
			go_b = frame
	f += check(go_a == go_b and go_a > 0, "countdown ends on the same frame for both (frame %d)" % go_a)

	# P1 at full throttle shooting everything, P2 crawling and never firing.
	var t := 0.0
	a.hold_throttle = 1.0
	b.hold_throttle = 0.0
	for i in 60 * 40:
		t += DT
		a.step(DT, a.autopilot_input(t))
		var ib := b.autopilot_input(t)
		ib["fire"] = false
		b.step(DT, ib)
	print("    after 40 s: P1 %d px, score %d, kills %d | P2 %d px, score %d, kills %d" % [
		int(a.state.world_progress), a.state.score, a.state.enemies_destroyed,
		int(b.state.world_progress), b.state.score, b.state.enemies_destroyed])
	f += check(a.state.world_progress > b.state.world_progress + 1500.0, "the faster player is well ahead of the slower one")
	f += check(a.cam_top < b.cam_top - 1500.0, "each view scrolls on its own")
	f += check(a.state.enemies_destroyed > 0, "P1 shot enemies")
	f += check(b.state.destroyed_ids.is_empty() and b.state.score == 0, "P1's kills did not touch P2's enemies or score")
	var alive_in_b := 0
	for id in a.state.destroyed_ids:
		for e in b.enemies:
			if e.id == id and e.alive:
				alive_in_b += 1
	f += check(alive_in_b == a.state.destroyed_ids.size(), "every enemy P1 destroyed is still alive for P2")

	# A crash in one world leaves the other alone.
	var b_lives := b.state.lives
	var b_prog := b.state.world_progress
	a._crash("TEST")
	f += check(a.state.lives_lost >= 1 and b.state.lives == b_lives and b.state.time_penalty_ms == 0, "a crash costs only that player a life")
	b.step(DT, {"steer": 0.0, "throttle": 0.0, "fire": false})
	f += check(b.state.world_progress > b_prog, "the other player keeps flying")
	a.free()
	b.free()
	return f


static func _state(id: int, status: RunState.Status, time_ms: int, score: int) -> RunState:
	var st := RunState.new()
	st.player_id = id
	st.status = status
	st.elapsed_ms = time_ms
	st.score = score
	if status == RunState.Status.FAILED:
		st.fail_reason = "OUT OF LIVES"
	return st


static func _awards() -> int:
	var f := 0
	var C := RunState.Status.COMPLETE
	var F := RunState.Status.FAILED
	var r := RaceAwards.decide([_state(1, C, 300000, 9000), _state(2, C, 280000, 12000)])
	f += check(r["fastest"] == [2] and r["top_ace"] == [2], "faster finisher with more points wins both awards")
	r = RaceAwards.decide([_state(1, C, 250000, 5000), _state(2, C, 280000, 12000)])
	f += check(r["fastest"] == [1] and r["top_ace"] == [2], "awards can be split between the players")
	var p1 := _state(1, C, 250000, 5000)
	p1.time_penalty_ms = 40000
	r = RaceAwards.decide([p1, _state(2, C, 280000, 4000)])
	f += check(r["fastest"] == [2] and r["fastest_ms"] == 280000, "crash penalties count toward the race time")
	r = RaceAwards.decide([_state(1, F, 100000, 20000), _state(2, C, 400000, 3000)])
	f += check(r["fastest"] == [2] and r["top_ace"] == [1], "a failed player can't be Fastest Pilot but can be Top Ace")
	r = RaceAwards.decide([_state(1, F, 100000, 2000), _state(2, F, 120000, 1000)])
	f += check(r["fastest"].is_empty() and r["top_ace"] == [1], "nobody is Fastest Pilot if nobody finished")
	r = RaceAwards.decide([_state(1, C, 300000, 7000), _state(2, C, 300000, 7000)])
	f += check(r["fastest"] == [1, 2] and r["top_ace"] == [1, 2], "ties give both players the award")
	f += check(RaceAwards.winners_label([1, 2]) == "P1 AND P2 (TIE)" and RaceAwards.winners_label([]) == "NO FINISHER", "award labels")
	f += check(not RaceAwards.all_finished([_state(1, C, 1, 1), _state(2, RunState.Status.ACTIVE, 1, 1)]), "results wait for the second player")
	return f


## Builds the real race scene and runs it headless with scripted inputs.
static func _race_scene(_tree: SceneTree) -> int:
	var f := 0
	var prev_course: String = App.course_path
	var prev_fixed: bool = App.fixed_layout
	App.course_path = "res://data/courses/green_valley_proto.tres"
	# Since 0.6.0 each game gets a random enemy layout, and the autopilot
	# sometimes crashed into one, which made this test flaky. The awards and
	# finish logic don't depend on the layout (test_random_layout.gd checks
	# the layouts themselves), so fly the authored one for a repeatable run.
	App.fixed_layout = true
	var race = load("res://scenes/world/river_race.tscn").instantiate()
	# Built off-tree like the other world tests; ready it by hand.
	race._ready()
	for w in race.worlds:
		w._ready()
	f += check(race.worlds.size() == 2 and race.viewports.size() == 2, "race scene builds two worlds in two views")
	f += check(race.worlds[0].get_parent() == race.viewports[0] and race.worlds[1].get_parent() == race.viewports[1], "each world lives in its own viewport")
	f += check(race.viewports[0].size == Vector2i(320, 256) and race.viewports[1].get_parent().position == Vector2(320, 0), "views are 320x256, side by side")
	f += check(not InputSetup.solo, "input is in two-player mode")
	# Fly both planes on autopilot, P2 half a throttle cycle behind, to the end.
	race.worlds[0].hold_throttle = 1.0
	race.worlds[1].hold_throttle = 0.2
	var t := 0.0
	while not race.race_over() and t < 600.0:
		t += DT
		race.step_race(DT, [race.worlds[0].autopilot_input(t), race.worlds[1].autopilot_input(t)])
	var s1: RunState = race.worlds[0].state
	var s2: RunState = race.worlds[1].state
	print("    race: P1 %s %s score %d | P2 %s %s score %d" % [
		RunState.status_name(s1.status), RunState.format_time(s1.total_time_ms()), s1.score,
		RunState.status_name(s2.status), RunState.format_time(s2.total_time_ms()), s2.score])
	f += check(race.race_over() and not race.awards.is_empty(), "awards are decided once both players are done")
	f += check(s1.status == RunState.Status.COMPLETE and s2.status == RunState.Status.COMPLETE, "both players can finish the course")
	f += check(s1.total_time_ms() < s2.total_time_ms() and race.awards["fastest"] == [1], "the full-throttle player is Fastest Pilot")
	race._exit_tree()
	race.free()
	InputSetup.set_solo(true)
	App.course_path = prev_course
	App.fixed_layout = prev_fixed
	App.two_player = false
	return f
