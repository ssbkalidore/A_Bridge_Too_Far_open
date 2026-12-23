extends Node2D
## Course select: one card per course with a map of the river, its length
## and the personal bests saved on this machine. No locks, no difficulty
## ratings on the rivers (GDD section 13). 0.10.0: left/right picks the
## difficulty (Easy, Normal, Hard) for every river; the records shown are
## that level's.

const RunState = preload("res://scripts/gameplay/run_state.gd")
const CourseGenerator = preload("res://scripts/generation/course_generator.gd")
const HudKit = preload("res://scripts/ui/hud_kit.gd")

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const Difficulty = preload("res://scripts/gameplay/difficulty.gd")
const Conditions = preload("res://scripts/gameplay/conditions.gd")
## One line on what each level changes.
const LEVEL_NOTES := [
	"15% FEWER ENEMIES, 10% LESS FUEL BURNED",
	"THE STANDARD GAME",
	"15% MORE SHOOTERS, 2 GUNSHIPS A BRIDGE, SHOTS 20% FASTER",
]
## Colour of each level's name: green, white, red.
const LEVEL_COLOURS := ["y", "q", "1"]

## Left: one row per river with a small map. Right: the chosen river's
## details, a bigger map and the records. Every map, big or small, uses the
## same scale (the longest course fills its box), so bends look as sharp on
## the card as they fly.
## 0.16.0: world px per nautical mile, read from the flight tuning.
var _px_per_nm: float = load("res://data/balance/flight_tuning.tres").px_per_nm
## 0.17.3: the river list now lines up with the details panel: the first
## row's frame starts on the panel's top edge, the last row's frame ends on
## its bottom edge, and the rows share out the space between them evenly
## (with six rivers the gaps close up to 2 px). ROW_OUTER is a row's full
## framed height, selection ring included.
const LIST_X := 17.0
const LIST_W := 246.0
const ROW_OUTER := 38.0
## 0.18.0: at most this many rivers show at once; with more, the list
## scrolls to keep the chosen river in view, with arrows and a slim scroll
## bar in the gutter left of the list.
const VISIBLE_ROWS := 6
const MINI_MAP := Vector2(224, 12)
const PANEL := Rect2(272, 50, 348, 238)
const BIG_MAP := Vector2(320, 40)

var courses := []   # CourseDefinition
var geos := []      # RiverGeometry
var biomes := []    # BiomeDefinition
var index := 0
## 0.18.0: the first river shown when the list scrolls.
var first := 0


func _ready() -> void:
	Sound.play_music("briefing")  # 0.17.0: carries on from the title menu
	InputSetup.set_solo(not App.two_player)
	InputSetup.devices_changed.connect(queue_redraw)
	for path in App.COURSES:
		var c = load(path)
		courses.append(c)
		geos.append(CourseGenerator.generate(c))
		biomes.append(RunWorld.load_biome(c.biome_id))
		if path == App.course_path:
			index = courses.size() - 1
	_scroll_to(index)


func _process(_delta: float) -> void:
	if Input.is_action_just_pressed("ui_up"):
		index = (index + courses.size() - 1) % courses.size()
		_scroll_to(index)
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_down"):
		index = (index + 1) % courses.size()
		_scroll_to(index)
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_left") or Input.is_action_just_pressed("ui_right"):
		var step := -1 if Input.is_action_just_pressed("ui_left") else 1
		Settings.difficulty = clampi(Settings.difficulty + step, Difficulty.EASY, Difficulty.HARD)
		Settings.save()
		Sound.play("move")
	elif Input.is_action_just_pressed("p1_chaff") or Input.is_action_just_pressed("p2_chaff"):
		# 0.14.0: X on the pad (C on the keyboard) cycles day, night, fog.
		Settings.conditions = (Settings.conditions + 1) % 3
		Settings.save()
		Sound.play("move")
	elif Input.is_action_just_pressed("ui_accept") or Input.is_action_just_pressed("p1_fire"):
		Sound.play("select")
		App.course_path = App.COURSES[index]
		App.goto(App.RACE_SCENE if App.two_player else App.FLIGHT_SCENE)
	elif Input.is_action_just_pressed("ui_cancel"):
		Sound.play("back")
		App.goto(App.MENU_SCENE)
	queue_redraw()


func _draw() -> void:
	var title := "TWO-PLAYER RIVER RACE" if App.two_player else "SOLO FLIGHT"
	PixelFont.draw_banded_centered(self, title, 320, 12, 2, HudKit.BANDS_GOLD)
	_draw_difficulty(34)
	var shown := mini(courses.size(), VISIBLE_ROWS)
	for k in shown:
		_draw_row(first + k, row_rect(k, shown))
	_draw_scroll_bar()
	_draw_details(index)
	if App.two_player:
		PixelFont.draw_text(self, "P1: %s" % InputSetup.controls_label(1), Vector2(LIST_X, 308), Palette.color("r"))
		var p2 := "P2: %s" % InputSetup.controls_label(2)
		PixelFont.draw_text(self, p2, Vector2(PANEL.end.x - PixelFont.text_width(p2), 308), Palette.color("t"))
		PixelFont.draw_text_centered(self, "SAME RIVER, SEPARATE PLANES. RACE RESULTS DON'T CHANGE SOLO RECORDS", 320, 322, Palette.color("E"))
	PixelFont.draw_text_centered(self, LEVEL_NOTES[Settings.difficulty], 320, 294, Palette.color(LEVEL_COLOURS[Settings.difficulty]))
	var cond: int = Settings.conditions
	if not App.two_player:
		PixelFont.draw_text_centered(self, "%s: %s" % [Conditions.name_of(cond), Conditions.NOTES[cond]], 320, 308, Palette.color(Conditions.COLOURS[cond]))
	PixelFont.draw_text_centered(self, "UP/DOWN RIVER   LEFT/RIGHT DIFFICULTY   %s DAY/NIGHT/FOG   A FLY   B BACK" % _chaff_key(), 320, 340, Palette.color("J"))


## "X/C": the pad button and P1 key that cycle the flying conditions.
func _chaff_key() -> String:
	var pad := InputSetup.code_name("pad", InputSetup.bound("pad", "chaff")).substr(0, 6)
	var kb := InputSetup.code_name("kb1", InputSetup.bound("kb1", "chaff")).substr(0, 6)
	return "%s/%s" % [pad, kb]


## "CHOOSE A RIVER   DIFFICULTY < NORMAL >", arrows only where there is
## another level that way.
func _draw_difficulty(y: float) -> void:
	var lvl: int = Settings.difficulty
	var left := "CHOOSE A RIVER     DIFFICULTY "
	var name := Difficulty.name_of(lvl)
	var cond: int = Settings.conditions
	var right := "     FLYING IN "
	var w := PixelFont.text_width(left) + PixelFont.text_width("< NORMAL >") + PixelFont.text_width(right + "NIGHT") + 0.0
	var x := roundf(320.0 - w * 0.5)
	PixelFont.draw_text(self, left, Vector2(x, y), Palette.color("J"))
	x += PixelFont.text_width(left)
	var arrow_w := PixelFont.text_width("< ")
	if lvl > Difficulty.EASY:
		PixelFont.draw_text(self, "<", Vector2(x, y), Palette.color("r"))
	PixelFont.draw_text(self, name, Vector2(x + arrow_w, y), Palette.color(LEVEL_COLOURS[lvl]))
	if lvl < Difficulty.HARD:
		PixelFont.draw_text(self, ">", Vector2(x + arrow_w + PixelFont.text_width(name + " "), y), Palette.color("r"))
	x += PixelFont.text_width("< NORMAL >")
	PixelFont.draw_text(self, right, Vector2(x, y), Palette.color("J"))
	PixelFont.draw_text(self, Conditions.name_of(cond), Vector2(x + PixelFont.text_width(right), y), Palette.color(Conditions.COLOURS[cond]))


## Scrolls the list just enough to show river i.
func _scroll_to(i: int) -> void:
	var most := maxi(0, courses.size() - VISIBLE_ROWS)
	if i < first:
		first = i
	elif i >= first + VISIBLE_ROWS:
		first = i - VISIBLE_ROWS + 1
	first = clampi(first, 0, most)


## With more rivers than fit: an arrow at the top and bottom of the gutter
## left of the list (lit when there are more rivers that way) and a thumb
## between them showing which part of the list is in view.
func _draw_scroll_bar() -> void:
	var n := courses.size()
	if n <= VISIBLE_ROWS:
		return
	var cx := 8.0
	var top := PANEL.position.y
	var bot := PANEL.end.y
	var up_lit := first > 0
	var down_lit := first + VISIBLE_ROWS < n
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 4, top + 6), Vector2(cx + 5, top + 6), Vector2(cx + 0.5, top + 1)]),
		Palette.color("r" if up_lit else "E"))
	draw_colored_polygon(PackedVector2Array([Vector2(cx - 4, bot - 6), Vector2(cx + 5, bot - 6), Vector2(cx + 0.5, bot - 1)]),
		Palette.color("r" if down_lit else "E"))
	var track := Rect2(cx - 1, top + 10, 3, bot - top - 20)
	draw_rect(track, Palette.color("D"))
	var thumb_h := roundf(track.size.y * VISIBLE_ROWS / n)
	var thumb_y := roundf(track.position.y + (track.size.y - thumb_h) * first / float(n - VISIBLE_ROWS))
	draw_rect(Rect2(track.position.x, thumb_y, 3, thumb_h), Palette.color("J"))


## Row i of n, as its full framed rect: the first row's top is the details
## panel's top, the last row's bottom is the panel's bottom.
static func row_rect(i: int, n: int) -> Rect2:
	var gap := 0.0
	if n > 1:
		gap = floorf((PANEL.size.y - n * ROW_OUTER) / float(n - 1))
	var y := PANEL.position.y + i * (ROW_OUTER + gap)
	if n > 1 and i == n - 1:
		y = PANEL.end.y - ROW_OUTER  # absorbs any rounding left over
	return Rect2(LIST_X, y, LIST_W, ROW_OUTER)


func _draw_row(i: int, outer: Rect2) -> void:
	var c = courses[i]
	var sel := i == index
	# The selection ring sits inside the row's frame so it never pokes past
	# the panel's edges.
	if sel:
		draw_rect(outer, Palette.color("r"))
		HudKit.panel(self, outer.grow(-1), "D")
	else:
		HudKit.panel(self, outer, "C")
	var r := outer.grow(-3)
	PixelFont.draw_text(self, c.display_name, Vector2(r.position.x + 8, r.position.y + 4), Palette.color("q") if sel else Palette.color("J"))
	var w := maxf(16.0, roundf(MINI_MAP.x * c.length_px / _longest_px()))
	_draw_map(i, Rect2(r.position + Vector2(8, 16), Vector2(w, MINI_MAP.y)), false)


func _draw_details(i: int) -> void:
	var c = courses[i]
	HudKit.panel(self, PANEL, "D")
	var x := PANEL.position.x + 14.0
	var y := PANEL.position.y + 10.0
	PixelFont.draw_text(self, c.display_name, Vector2(x, y), Palette.color("q"), 2)
	PixelFont.draw_text(self, c.description, Vector2(x, y + 20), Palette.color("J"))
	var minutes: float = c.final_bridge_progress / lerpf(64.0, 150.0, 0.5) / 60.0
	# 0.16.0: in nautical miles (1,500 px each, as on the HUD), was px.
	PixelFont.draw_text(self, "LENGTH %.1f NM  (ABOUT %d MIN)" % [c.final_bridge_progress / _px_per_nm, int(round(minutes))], Vector2(x, y + 32), Palette.color("J"))
	var w := maxf(24.0, roundf(BIG_MAP.x * c.length_px / _longest_px()))
	_draw_map(i, Rect2(x, y + 50, w, BIG_MAP.y), true)

	var rec: Dictionary = Records.get_record(c.id, c.version, Settings.difficulty)
	var ry0 := y + 110.0
	var rows := [
		["BEST TIME", RunState.format_time(rec["best_time_ms"]) if rec["best_time_ms"] >= 0 else "--:--.--"],
		["BEST SCORE", str(rec["best_score"]) if rec["best_score"] >= 0 else "-"],
		["MOST KILLS", str(rec["most_kills"])],
		["FINISHED", "%d OF %d" % [rec["completions"], rec["attempts"]]],
		["HIGH SCORE", _top_entry(c)],
	]
	PixelFont.draw_text(self, "YOUR RECORDS (%s)" % Difficulty.name_of(Settings.difficulty), Vector2(x, ry0), Palette.color("r"))
	for k in rows.size():
		var ry := ry0 + 16.0 + k * 13.0
		PixelFont.draw_text(self, rows[k][0], Vector2(x, ry), Palette.color("J"))
		var v: String = rows[k][1]
		PixelFont.draw_text(self, v, Vector2(x + 180 - PixelFont.text_width(v), ry), Palette.color("q"))
	PixelFont.draw_text(self, "GREEN: FUEL  ORANGE: FINAL BRIDGE", Vector2(x, PANEL.end.y - 20), Palette.color("E"))


## The river's top high-score entry, e.g. "TDB 41250" (all modes).
func _top_entry(c) -> String:
	var table: Array = Records.hiscores(Records.board_for(c.id, c.version, Settings.difficulty))
	if table.is_empty():
		return "-"
	return "%s %d" % [String(table[0]["initials"]), int(table[0]["score"])]


func _longest_px() -> float:
	var longest := 1.0
	for c in courses:
		longest = maxf(longest, c.length_px)
	return longest


## The whole river laid on its side: launch on the left, final bridge on
## the right, in the biome's land and water colours, islands included.
func _draw_map(i: int, m: Rect2, markers: bool) -> void:
	var geo = geos[i]
	var c = courses[i]
	var b = biomes[i]
	HudKit.well(self, m)
	var land := Palette.color(b.map_land)
	draw_rect(m, land)
	var cols := int(m.size.x)
	var sy := m.size.y / 320.0
	for k in cols:
		var prog: float = c.length_px * float(k) / float(cols)
		var top := roundf(geo.left_bank(prog) * sy)
		var bot := roundf(geo.right_bank(prog) * sy)
		draw_rect(Rect2(m.position.x + k, m.position.y + top, 1, maxf(1.0, bot - top)), Palette.color(b.map_water))
		for isl_span in geo.island_spans(prog):
			var it := roundf(isl_span.x * sy)
			var ib := roundf(isl_span.y * sy)
			draw_rect(Rect2(m.position.x + k, m.position.y + it, 1, maxf(1.0, ib - it)), land)
	for site in c.bridge_sites():
		var bx := roundf(m.size.x * float(site["progress"]) / c.length_px)
		draw_rect(Rect2(m.position.x + bx, m.position.y, 1, m.size.y), Palette.color("j"))
	if markers:
		for g in c.fuel_gates:
			var gx := roundf(m.size.x * float(g["progress"]) / c.length_px)
			draw_rect(Rect2(m.position.x + gx - 1, m.end.y + 2, 3, 2), Palette.color("y"))
	var fx := roundf(m.size.x * c.final_bridge_progress / c.length_px)
	draw_rect(Rect2(m.position.x + fx - 1, m.position.y - 1, 3, m.size.y + 2), Palette.color("s"))
