extends Node
## Original 5x7 bitmap font (autoload "PixelFont").
##
## Built into a texture atlas at startup so text stays crisp under integer
## scaling. Upper case only; lower case input is converted.

const GLYPH_W := 5
const GLYPH_H := 7
const CELL_W := 6

const GLYPHS := {
	"A": [".###.", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"B": ["####.", "#...#", "#...#", "####.", "#...#", "#...#", "####."],
	"C": [".###.", "#...#", "#....", "#....", "#....", "#...#", ".###."],
	"D": ["####.", "#...#", "#...#", "#...#", "#...#", "#...#", "####."],
	"E": ["#####", "#....", "#....", "####.", "#....", "#....", "#####"],
	"F": ["#####", "#....", "#....", "####.", "#....", "#....", "#...."],
	"G": [".###.", "#...#", "#....", "#.###", "#...#", "#...#", ".####"],
	"H": ["#...#", "#...#", "#...#", "#####", "#...#", "#...#", "#...#"],
	"I": [".###.", "..#..", "..#..", "..#..", "..#..", "..#..", ".###."],
	"J": ["..###", "...#.", "...#.", "...#.", "#..#.", "#..#.", ".##.."],
	"K": ["#...#", "#..#.", "#.#..", "##...", "#.#..", "#..#.", "#...#"],
	"L": ["#....", "#....", "#....", "#....", "#....", "#....", "#####"],
	"M": ["#...#", "##.##", "#.#.#", "#.#.#", "#...#", "#...#", "#...#"],
	"N": ["#...#", "#...#", "##..#", "#.#.#", "#..##", "#...#", "#...#"],
	"O": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"P": ["####.", "#...#", "#...#", "####.", "#....", "#....", "#...."],
	"Q": [".###.", "#...#", "#...#", "#...#", "#.#.#", "#..#.", ".##.#"],
	"R": ["####.", "#...#", "#...#", "####.", "#.#..", "#..#.", "#...#"],
	"S": [".####", "#....", "#....", ".###.", "....#", "....#", "####."],
	"T": ["#####", "..#..", "..#..", "..#..", "..#..", "..#..", "..#.."],
	"U": ["#...#", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
	"V": ["#...#", "#...#", "#...#", "#...#", "#...#", ".#.#.", "..#.."],
	"W": ["#...#", "#...#", "#...#", "#.#.#", "#.#.#", "#.#.#", ".#.#."],
	"X": ["#...#", "#...#", ".#.#.", "..#..", ".#.#.", "#...#", "#...#"],
	"Y": ["#...#", "#...#", ".#.#.", "..#..", "..#..", "..#..", "..#.."],
	"Z": ["#####", "....#", "...#.", "..#..", ".#...", "#....", "#####"],
	"0": [".###.", "#...#", "#..##", "#.#.#", "##..#", "#...#", ".###."],
	"1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
	"2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
	"3": ["####.", "....#", "....#", ".###.", "....#", "....#", "####."],
	"4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
	"5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
	"6": [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."],
	"7": ["#####", "....#", "...#.", "..#..", ".#...", ".#...", ".#..."],
	"8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
	"9": [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
	".": [".....", ".....", ".....", ".....", ".....", ".##..", ".##.."],
	":": [".....", ".##..", ".##..", ".....", ".##..", ".##..", "....."],
	"-": [".....", ".....", ".....", ".###.", ".....", ".....", "....."],
	"/": ["....#", "....#", "...#.", "..#..", ".#...", "#....", "#...."],
	"%": ["##..#", "##..#", "...#.", "..#..", ".#...", "#..##", "#..##"],
	"!": ["..#..", "..#..", "..#..", "..#..", "..#..", ".....", "..#.."],
	"?": [".###.", "#...#", "....#", "...#.", "..#..", ".....", "..#.."],
	"(": ["...#.", "..#..", ".#...", ".#...", ".#...", "..#..", "...#."],
	")": [".#...", "..#..", "...#.", "...#.", "...#.", "..#..", ".#..."],
	"+": [".....", "..#..", "..#..", "#####", "..#..", "..#..", "....."],
	",": [".....", ".....", ".....", ".....", ".##..", "..#..", ".#..."],
	"'": ["..#..", "..#..", ".#...", ".....", ".....", ".....", "....."],
	">": [".#...", "..#..", "...#.", "....#", "...#.", "..#..", ".#..."],
	"<": ["...#.", "..#..", ".#...", "#....", ".#...", "..#..", "...#."],
	"=": [".....", ".....", "#####", ".....", "#####", ".....", "....."],
	"_": [".....", ".....", ".....", ".....", ".....", ".....", "#####"],
	"*": [".....", "#.#.#", ".###.", "#####", ".###.", "#.#.#", "....."],
	"#": [".#.#.", "#####", ".#.#.", ".#.#.", ".#.#.", "#####", ".#.#."],
}

var texture: ImageTexture
var _index := {}


func _ready() -> void:
	_build()


func _build() -> void:
	var keys := GLYPHS.keys()
	var img := Image.create_empty(keys.size() * CELL_W, GLYPH_H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for gi in keys.size():
		var key: String = keys[gi]
		_index[key] = gi
		var rows: Array = GLYPHS[key]
		for y in GLYPH_H:
			var row: String = rows[y]
			for x in GLYPH_W:
				if row[x] == "#":
					img.set_pixel(gi * CELL_W + x, y, Color.WHITE)
	texture = ImageTexture.create_from_image(img)


func text_width(text: String, scale: int = 1) -> int:
	if text.is_empty():
		return 0
	return (text.length() * CELL_W - 1) * scale


## Draws text with its top-left corner at pos. Must be called from inside the
## canvas item's _draw().
func draw_text(ci: CanvasItem, text: String, pos: Vector2, color: Color, scale: int = 1) -> void:
	if texture == null:
		_build()
	var x := floorf(pos.x)
	var y := floorf(pos.y)
	for ch in text.to_upper():
		if _index.has(ch):
			var gi: int = _index[ch]
			ci.draw_texture_rect_region(texture,
				Rect2(x, y, GLYPH_W * scale, GLYPH_H * scale),
				Rect2(gi * CELL_W, 0, GLYPH_W, GLYPH_H), color)
		x += CELL_W * scale


## Draws text with a one-pixel drop shadow for readability over busy art.
func draw_text_shadow(ci: CanvasItem, text: String, pos: Vector2, color: Color, shadow: Color, scale: int = 1) -> void:
	draw_text(ci, text, pos + Vector2(scale, scale), shadow, scale)
	draw_text(ci, text, pos, color, scale)


func draw_text_centered(ci: CanvasItem, text: String, center_x: float, y: float, color: Color, scale: int = 1) -> void:
	draw_text(ci, text, Vector2(floorf(center_x - text_width(text, scale) / 2.0), y), color, scale)


## Display style for titles: each glyph row takes the next colour from
## `bands` (top to bottom, like the colour-banded logos of Amiga titles),
## with a solid outline and a drop shadow. Palette keys, not colours.
func draw_banded(ci: CanvasItem, text: String, pos: Vector2, scale: int, bands: Array, outline: String = "m", shadow: String = "C") -> void:
	if texture == null:
		_build()
	var o := Palette.color(outline)
	var x0 := floorf(pos.x)
	var y0 := floorf(pos.y)
	# Shadow, then a 1-pixel (scaled) outline in four directions.
	draw_text(ci, text, Vector2(x0 + scale * 2, y0 + scale * 2), Palette.color(shadow), scale)
	for d in [Vector2(-1, 0), Vector2(1, 0), Vector2(0, -1), Vector2(0, 1), Vector2(1, 1)]:
		draw_text(ci, text, Vector2(x0, y0) + d * scale, o, scale)
	var x := x0
	for ch in text.to_upper():
		if _index.has(ch):
			var gi: int = _index[ch]
			for row in GLYPH_H:
				var key: String = bands[mini(row * bands.size() / GLYPH_H, bands.size() - 1)]
				ci.draw_texture_rect_region(texture,
					Rect2(x, y0 + row * scale, GLYPH_W * scale, scale),
					Rect2(gi * CELL_W, row, GLYPH_W, 1), Palette.color(key))
		x += CELL_W * scale


func draw_banded_centered(ci: CanvasItem, text: String, center_x: float, y: float, scale: int, bands: Array, outline: String = "m") -> void:
	draw_banded(ci, text, Vector2(floorf(center_x - text_width(text, scale) / 2.0), y), scale, bands, outline)
