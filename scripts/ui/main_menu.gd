extends Node2D
## Title screen with an attract-mode river flying on autopilot behind the menu.

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const HudKit = preload("res://scripts/ui/hud_kit.gd")

const DEMO_RECT := Rect2(24, 72, 320, 256)
const MENU_X := 372.0

## Title menu (GDD 13). Sound, display and controls moved to OPTIONS in
## Milestone 6.
var items := ["SOLO FLIGHT", "TWO-PLAYER RACE", "CHAMPIONSHIP", "HIGH SCORES", "OPTIONS", "QUIT"]
const ITEM_SOLO := 0
const ITEM_RACE := 1
const ITEM_CHAMPIONSHIP := 2
const ITEM_HIGH_SCORES := 3
const ITEM_OPTIONS := 4
const ITEM_QUIT := 5
var index := 0
var demo: RunWorld
var t := 0.0
## 0.9.0: seconds since the last key or button (attract mode starts at
## App.ATTRACT_IDLE).
var idle := 0.0


func _ready() -> void:
	App.attract = false
	if App.bench or App.autopilot:
		App.goto(App.RACE_SCENE if App.two_player else App.FLIGHT_SCENE)
		return
	var tuning = load("res://data/balance/flight_tuning.tres")
	var course = load(App.COURSES[0])
	var geo = CourseGenerator.generate(course)
	var container := SubViewportContainer.new()
	container.stretch = false
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(container)
	container.position = DEMO_RECT.position
	container.size = DEMO_RECT.size
	var vp := SubViewport.new()
	vp.size = Vector2i(DEMO_RECT.size)
	vp.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	vp.snap_2d_transforms_to_pixel = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	container.add_child(vp)
	demo = RunWorld.new()
	demo.setup(course, geo, tuning, 1)
	demo.god_mode = true
	demo.debug_draw = false
	demo.sound_enabled = false
	Sound.stop_engines()
	Sound.play_music("briefing")  # 0.17.1: the March plays on the load screen
	vp.add_child(demo)
	var overlay := Node2D.new()
	add_child(overlay)
	overlay.draw.connect(_draw_overlay.bind(overlay))
	set_meta("overlay", overlay)


func _physics_process(delta: float) -> void:
	if demo == null:
		return
	t += delta
	demo.step(delta, demo.autopilot_input(t))


func _input(event: InputEvent) -> void:
	if App.is_activity(event):
		idle = 0.0


func _process(delta: float) -> void:
	if demo == null:
		return
	idle += delta
	if idle >= App.ATTRACT_IDLE:
		idle = -1000.0  # once
		App.start_attract_demo()
		return
	if Input.is_action_just_pressed("ui_up"):
		index = (index + items.size() - 1) % items.size()
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_down"):
		index = (index + 1) % items.size()
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_accept"):
		_activate(index)
	elif Input.is_action_just_pressed("ui_cancel") and index != ITEM_QUIT:
		# B / Esc jumps to QUIT; a second press of A / Enter then leaves.
		index = ITEM_QUIT
		Sound.play("back")
	(get_meta("overlay") as Node2D).queue_redraw()


func _activate(i: int) -> void:
	Sound.play("select")
	match i:
		ITEM_SOLO:
			App.two_player = false
			App.end_championship()
			App.goto(App.COURSE_SELECT_SCENE)
		ITEM_RACE:
			App.two_player = true
			App.end_championship()
			App.goto(App.COURSE_SELECT_SCENE)
		ITEM_CHAMPIONSHIP:
			App.goto(App.CHAMPIONSHIP_SCENE)
		ITEM_HIGH_SCORES:
			App.show_high_scores()
		ITEM_OPTIONS:
			App.goto(App.OPTIONS_SCENE)
		ITEM_QUIT:
			App.quit()


func _draw_overlay(o: Node2D) -> void:
	var white := Palette.color("q")
	# Demo frame.
	var f := DEMO_RECT.grow(2)
	o.draw_rect(Rect2(f.position.x, f.position.y, f.size.x, 2), Palette.color("E"))
	o.draw_rect(Rect2(f.position.x, f.end.y - 2, f.size.x, 2), Palette.color("E"))
	o.draw_rect(Rect2(f.position.x, f.position.y, 2, f.size.y), Palette.color("E"))
	o.draw_rect(Rect2(f.end.x - 2, f.position.y, 2, f.size.y), Palette.color("E"))

	PixelFont.draw_banded_centered(o, "A BRIDGE TOO FAR", 320, 12, 3, HudKit.BANDS_GOLD, "v")
	PixelFont.draw_banded_centered(o, "RIVER ASSAULT", 320, 44, 2, HudKit.BANDS_STEEL)

	HudKit.panel(o, Rect2(MENU_X - 14, 76, 270, 146))
	for i in items.size():
		var label: String = items[i]
		if i == ITEM_CHAMPIONSHIP:
			var played: int = App.championship.round_index() if App.championship != null and not App.championship.is_over() else App.saved_championship_round()
			if played > 0:
				label = "CHAMPIONSHIP (ROUND %d)" % (played + 1)
		var y := 92.0 + i * 20.0
		var sel := i == index
		if sel:
			HudKit.well(o, Rect2(MENU_X - 6, y - 4, 252, 15))
			PixelFont.draw_text(o, ">", Vector2(MENU_X - 2, y), Palette.color("r"))
		PixelFont.draw_text(o, label, Vector2(MENU_X + 10, y), white if sel else Palette.color("J"))

	PixelFont.draw_text(o, "D-PAD / ARROWS TO CHOOSE", Vector2(MENU_X, 234), Palette.color("J"))
	PixelFont.draw_text(o, "A / ENTER SELECT, B / ESC BACK", Vector2(MENU_X, 246), Palette.color("J"))
	PixelFont.draw_text(o, "F11 FULLSCREEN", Vector2(MENU_X, 258), Palette.color("J"))
	if App.recovery_note != "" and t < 12.0:
		PixelFont.draw_text_centered(o, App.recovery_note, 320, 348, Palette.color("x"))
	var pads := Input.get_connected_joypads().size()
	PixelFont.draw_text(o, "GAMEPADS CONNECTED: %d" % pads, Vector2(MENU_X, 284), Palette.color("y") if pads > 0 else Palette.color("x"))
	PixelFont.draw_text(o, "DISPLAY SCALE X%d" % App.integer_scale(), Vector2(MENU_X, 296), Palette.color("J"))
	PixelFont.draw_text(o, "GPU: %s" % App.gpu_name().substr(0, 37), Vector2(MENU_X, 308), Palette.color("J"))
	PixelFont.draw_text(o, "GODOT %s" % Engine.get_version_info().get("string", "?"), Vector2(MENU_X, 320), Palette.color("J"))
	PixelFont.draw_text(o, "VERSION %s" % ProjectSettings.get_setting("application/config/version", "?"), Vector2(MENU_X, 340), Palette.color("E"))

