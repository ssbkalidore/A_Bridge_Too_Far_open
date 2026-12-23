extends RefCounted
## The river must scroll faster whenever throttle goes up and slower when it
## goes down, including while the throttle is moving (the plane, not the
## river, absorbs the change in screen position).

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")


static func check(cond: bool, label: String) -> int:
	print("  [%s] %s" % ["ok" if cond else "FAIL", label])
	return 0 if cond else 1


static func run(tree: SceneTree) -> int:
	var f := 0
	var tuning = load("res://data/balance/flight_tuning.tres")
	var course = load("res://data/courses/green_valley_proto.tres")
	var world := RunWorld.new()
	world.setup(course, CourseGenerator.generate(course), tuning, 1)
	world.god_mode = true
	world._ready()  # built off-tree; the test drives it directly
	world.state.status = RunState.Status.ACTIVE
	var dt := 1.0 / 60.0
	var steady := _scroll(world, dt, 0.0, 30)
	var rising := _scroll(world, dt, 1.0, 20)
	var high := _scroll(world, dt, 0.0, 30)
	var falling := _scroll(world, dt, -1.0, 20)
	var low := _scroll(world, dt, 0.0, 30)
	print("    scroll px/s: steady %.0f, throttling up %.0f, high %.0f, throttling down %.0f, low %.0f" % [steady, rising, high, falling, low])
	f += check(rising > steady, "river scrolls faster while throttling up")
	f += check(high > rising, "river keeps speeding up to the new throttle")
	f += check(falling < high, "river scrolls slower while throttling down")
	f += check(low < falling, "river settles slower at low throttle")
	var screen_y := world.player_sprite.position.y - world.cam_top
	f += check(absf(screen_y - roundf(world.current_anchor())) < 0.5, "plane sits on the throttle anchor row")
	world.free()
	return f


static func _scroll(world, dt: float, thr: float, frames: int) -> float:
	var start: float = world.cam_top
	for i in frames:
		world.step(dt, {"steer": 0.0, "throttle": thr, "fire": false})
	return (start - world.cam_top) / (dt * frames)
