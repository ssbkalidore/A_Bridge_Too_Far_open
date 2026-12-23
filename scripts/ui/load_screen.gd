extends Node2D
## 0.13.0 load screen: the first thing shown at launch. A full-screen
## picture, then the title screen. 0.17.1: it shows while the Opening March
## plays, all the way to its end (about 68 s), or until Space, any other key
## or any controller button is pressed; then the music fades with the
## picture. Without the music it shows for SHOW_TIME seconds, as before.
##
## The picture is assets/load_screen/load_screen.png (a .jpg with the same
## name works too). Make it 1920 x 1080: while it shows, the game draws at
## the screen's own resolution (not the game's 640 x 360 pixel canvas), so
## a 1080p picture stays sharp on the Pi's 1080p screen. Other sizes are
## scaled to fit, keeping their shape (black bars if it isn't 16:9).
## It is read straight from the file, so no Godot import step is needed:
## drop a new picture in and run the game.

const IMAGE_PATHS := ["res://assets/load_screen/load_screen.png", "res://assets/load_screen/load_screen.jpg"]
const SHOW_TIME := 7.0
const FADE_IN := 0.4
const FADE_OUT := 0.3

var t := 0.0
var leaving := -1.0          ## seconds since a skip (or the time ran out)
var tex: Texture2D = null
var _old_scale_mode := Window.CONTENT_SCALE_MODE_VIEWPORT


func _ready() -> void:
	# Straight to the title for the benchmark, autopilot and tests.
	if App.bench or App.autopilot:
		App.goto(App.MENU_SCENE)
		set_process(false)
		return
	tex = load_picture()
	_old_scale_mode = get_tree().root.content_scale_mode
	get_tree().root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	Sound.play_music("march")


func _exit_tree() -> void:
	get_tree().root.content_scale_mode = _old_scale_mode


## The load-screen picture, or null if there is none (or it won't load).
## 0.26.7: an exported game (the release package) holds only Godot's
## imported copy of the picture, not the raw PNG, so when the raw file
## isn't there the imported copy is used instead (as the music does).
static func load_picture() -> Texture2D:
	for path in IMAGE_PATHS:
		if not FileAccess.file_exists(path):
			if ResourceLoader.exists(path):
				var imported := load(path) as Texture2D
				if imported != null:
					print("[load screen] %s, imported copy (%dx%d)" % [path, imported.get_width(), imported.get_height()])
					return imported
			continue
		var bytes := FileAccess.get_file_as_bytes(path)
		var img := Image.new()
		var err := img.load_png_from_buffer(bytes) if path.ends_with(".png") else img.load_jpg_from_buffer(bytes)
		if err == OK and not img.is_empty():
			print("[load screen] %s (%dx%d)" % [path, img.get_width(), img.get_height()])
			return ImageTexture.create_from_image(img)
		push_warning("[load screen] could not read %s (%s)" % [path, error_string(err)])
	return null


func _input(event: InputEvent) -> void:
	if leaving >= 0.0:
		return
	var skip := false
	if event is InputEventKey or event is InputEventJoypadButton or event is InputEventMouseButton:
		skip = event.is_pressed() and not event.is_echo()
	if skip:
		get_viewport().set_input_as_handled()
		leaving = 0.0
		Sound.fade_out_music(FADE_OUT)


func _process(delta: float) -> void:
	t += delta
	var over := t > 1.0 and Sound.current_music() == "" if Sound.has_sound("march") else t >= SHOW_TIME
	if leaving < 0.0 and over:
		leaving = 0.0
		Sound.fade_out_music(FADE_OUT)
	if leaving >= 0.0:
		leaving += delta
		if leaving >= FADE_OUT:
			set_process(false)
			App.goto(App.MENU_SCENE)
	queue_redraw()


func _draw() -> void:
	var size := get_viewport_rect().size
	draw_rect(Rect2(Vector2.ZERO, size), Color.BLACK)
	var a := clampf(t / FADE_IN, 0.0, 1.0)
	if leaving >= 0.0:
		a = minf(a, 1.0 - clampf(leaving / FADE_OUT, 0.0, 1.0))
	var fade := Color(1, 1, 1, a)
	if tex != null:
		var ts := tex.get_size()
		var k := minf(size.x / ts.x, size.y / ts.y)
		var dst := ts * k
		draw_texture_rect(tex, Rect2(((size - dst) / 2.0).floor(), dst.floor()), false, fade)
	else:
		var s := maxi(1, int(size.y / 360.0))
		PixelFont.draw_text_centered(self, "A BRIDGE TOO FAR", size.x / 2.0, size.y * 0.4, Palette.color("r") * fade, s * 3)
	# Prompt along the bottom, in the game's pixel font at a whole-number scale.
	var ps := maxi(1, int(size.y / 360.0))
	if leaving < 0.0 and t > 1.0 and (int(t * 2.0) % 2 == 0 or Settings.reduce_flashing):
		var msg := "PRESS SPACE OR ANY BUTTON"
		var w := PixelFont.text_width(msg, ps)
		var y := size.y - 18.0 * ps
		draw_rect(Rect2(size.x / 2.0 - w / 2.0 - 4 * ps, y - 3 * ps, w + 8 * ps, 13 * ps), Color(0, 0, 0, 0.55 * a))
		# 0.14.5: drop shadow so sparkles on the river art never touch the letters.
		PixelFont.draw_text_shadow(self, msg, Vector2(roundf(size.x / 2.0 - w / 2.0), y), Palette.color("q") * fade, Color(0, 0, 0, a), ps)
