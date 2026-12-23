extends RefCounted
## 0.13.0 river report: the medals and stats page shown when a river ends,
## before the results (and any high-score initials). One per player.
##
## It breaks down what was destroyed (how many of each kind out of how many
## the river had, and the points they earned), the completion bonus and the
## points lost to crashes, the chaff, smart bombs and fuel left over, and
## the medals won. 0.15.0: the chaff and smart bombs left over are line
## items with their own points (the leftover bonus, paid only when the
## river is cleared); the fuel left is shown on the completion bonus line. Rows tick in one after another; A (or Fire) shows the
## rest at once, then A again closes it.

const RunState = preload("res://scripts/gameplay/run_state.gd")
const Difficulty = preload("res://scripts/gameplay/difficulty.gd")
const HudKit = preload("res://scripts/ui/hud_kit.gd")

## Size the report is drawn at (fits one 320 x 256 view).
const SIZE := Vector2(304, 246)
const ROW_TIME := 0.09
const MEDAL_TIME := 0.3

## Kinds in the order they are listed, with their names.
const ORDER := ["boat", "gunboat", "barge", "heli", "gunship", "fighter", "gun", "aa", "bridge", "boss", "final_bridge"]
const NAMES := {
	"boat": "PATROL BOATS", "gunboat": "GUNBOATS", "barge": "CARGO BARGES", "heli": "HELICOPTERS",
	"gunship": "GUNSHIPS", "fighter": "JETS", "gun": "SHORE GUNS", "aa": "BRIDGE AA GUNS",
	"bridge": "BRIDGES", "boss": "BRIDGE GUNBOAT", "final_bridge": "FINAL BRIDGE",
}
## Medals: id, name, how it is won (for the tests and the docs).
const MEDALS := [
	["cleared", "CLEARED", "destroy the final bridge"],
	["untouchable", "NO LOSSES", "clear the river without losing a plane"],
	["sharpshooter", "MARKSMAN", "hit with half your shots (at least 20 fired)"],
	["bridges", "DEMOLITION", "bring down every lesser bridge"],
	["gunships", "GUNSHIP ACE", "shoot down every gunship"],
	["big_game", "BIG GAME", "sink the gunboat at the final bridge"],
]
const SHARPSHOOTER_PCT := 50
const SHARPSHOOTER_SHOTS := 20

var player := 0            ## 0 solo, 1 or 2 in a race (shown in the title)
var player_key := "r"
var course_name := ""
var level := 1
var conditions := 0
var complete := false
var fail_reason := ""
## [kind, destroyed, in the river, points]
var rows := []
var bonus := 0
var penalties := 0
var score := 0
var chaff_left := 0
var bombs_left := 0
var fuel_left := 0
## 0.15.0 leftover bonus: points paid for the chaff and bombs left, and what
## each one was worth.
var chaff_bonus := 0
var bomb_bonus := 0
var chaff_each := 0
var bomb_each := 0
var won := {}              ## medal id -> true
var t := 0.0
var closed := false
var _medals_sounded := 0


func _init(world = null, p_player: int = 0, p_key: String = "r") -> void:
	player = p_player
	player_key = p_key
	if world != null:
		_read(world)


## Takes the numbers from a finished RunWorld.
func _read(world) -> void:
	var st: RunState = world.state
	course_name = world.course.display_name
	level = st.difficulty
	conditions = world.conditions
	complete = st.status == RunState.Status.COMPLETE
	fail_reason = st.fail_reason
	var total := {}
	for e in world.enemies:
		total[e.kind] = int(total.get(e.kind, 0)) + 1
	total["bridge"] = world.bridges.size()
	total["final_bridge"] = 1
	for k in ORDER:
		var n := int(total.get(k, 0))
		var got := int(st.kills.get(k, 0))
		if n > 0 or got > 0:
			rows.append([k, got, maxi(n, got), int(st.kill_points.get(k, 0))])
	bonus = world.completion_bonus_awarded
	penalties = st.crash_points_lost
	score = st.score
	chaff_left = world.chaff
	bombs_left = world.bombs
	fuel_left = int(ceil(st.fuel))
	chaff_bonus = world.chaff_bonus_awarded
	bomb_bonus = world.bomb_bonus_awarded
	chaff_each = world.leftover_chaff_value(world.tuning, st.difficulty)
	bomb_each = world.tuning.bomb_bonus
	won = medals_for(st, total)


## Which medals a run won, given how many of each kind the river had.
static func medals_for(st: RunState, total: Dictionary) -> Dictionary:
	var out := {}
	var done := st.status == RunState.Status.COMPLETE
	if done:
		out["cleared"] = true
		if st.lives_lost == 0:
			out["untouchable"] = true
	if st.shots_fired >= SHARPSHOOTER_SHOTS and st.accuracy_pct() >= SHARPSHOOTER_PCT:
		out["sharpshooter"] = true
	if int(total.get("bridge", 0)) > 0 and int(st.kills.get("bridge", 0)) >= int(total["bridge"]):
		out["bridges"] = true
	if int(total.get("gunship", 0)) > 0 and int(st.kills.get("gunship", 0)) >= int(total["gunship"]):
		out["gunships"] = true
	if int(st.kills.get("boss", 0)) > 0:
		out["big_game"] = true
	return out


func medal_count() -> int:
	return won.size()


## Lines that tick in before the medals: the kinds, then the completion
## bonus, chaff left, bombs left, crashes and the total.
func _lines() -> int:
	return rows.size() + 5


func revealed() -> bool:
	return t >= _lines() * ROW_TIME + MEDALS.size() * MEDAL_TIME


## Advances the tally; plays a tick per row and a chime per medal won.
func update(delta: float, sound: bool = true) -> void:
	var before := int(t / ROW_TIME)
	t += delta
	var now := int(t / ROW_TIME)
	if sound and now != before and now <= _lines():
		Sound.play("tally")
	var shown := _medals_shown()
	while _medals_sounded < shown:
		var m: Array = MEDALS[_medals_sounded]
		_medals_sounded += 1
		if sound and won.has(m[0]):
			Sound.play("medal")


func _medals_shown() -> int:
	return clampi(int((t - _lines() * ROW_TIME) / MEDAL_TIME) + 1, 0, MEDALS.size()) if t >= _lines() * ROW_TIME else 0


## A or Fire: show everything at once, or close once it is all shown.
func press() -> void:
	if revealed():
		closed = true
	else:
		t = _lines() * ROW_TIME + MEDALS.size() * MEDAL_TIME
		_medals_sounded = MEDALS.size()


# ---------------------------------------------------------------- drawing

static func _c(key: String) -> Color:
	return Palette.color(key)


func draw(ci: CanvasItem, at: Vector2, blink: bool) -> void:
	var r := Rect2(at, SIZE)
	HudKit.panel(ci, r.grow(3), "C")
	var cx := r.get_center().x
	var title := "RIVER REPORT" if player == 0 else "P%d RIVER REPORT" % player
	PixelFont.draw_banded_centered(ci, title, cx, r.position.y + 5, 2, HudKit.BANDS_GOLD)
	var sub := "%s - %s" % [course_name.substr(0, 30), Difficulty.name_of(level)]
	if conditions == 1:
		sub += " - NIGHT"
	elif conditions == 2:
		sub += " - FOG"
	PixelFont.draw_text_centered(ci, sub, cx, r.position.y + 24, _c("J"))
	PixelFont.draw_text_centered(ci, "FINAL BRIDGE DESTROYED" if complete else fail_reason, cx, r.position.y + 34, _c("y") if complete else _c("u"))

	var lx := r.position.x + 10
	var nx := r.position.x + 196   # right edge of the "3 OF 5" column
	var px := r.end.x - 10         # right edge of the points column
	var y := r.position.y + 47
	ci.draw_rect(Rect2(lx, y - 3, r.size.x - 20, 1), _c("E"))
	PixelFont.draw_text(ci, "DESTROYED", Vector2(lx, y), _c("E"))
	_right(ci, "HOW MANY", nx, y, "E")
	_right(ci, "POINTS", px, y, "E")
	y += 11
	var shown := int(t / ROW_TIME)
	for i in rows.size():
		if i >= shown:
			_draw_hint(ci, r)
			return
		var row: Array = rows[i]
		var got: int = row[1]
		var all_down: bool = got >= int(row[2]) and got > 0
		PixelFont.draw_text(ci, NAMES.get(row[0], String(row[0]).to_upper()), Vector2(lx, y), _c("q") if got > 0 else _c("J"))
		_right(ci, "%d OF %d" % [got, row[2]], nx, y, "y" if all_down else ("q" if got > 0 else "J"))
		_right(ci, str(row[3]), px, y, "r" if row[3] > 0 else "J")
		y += 8
	y += 2
	ci.draw_rect(Rect2(lx, y - 1, r.size.x - 20, 1), _c("E"))
	y += 2
	# [name, middle column, points, points colour]
	var extra := [
		["COMPLETION BONUS", "FUEL %d%%" % fuel_left, str(bonus), "r" if bonus > 0 else "J"],
		["CHAFF LEFT", _left_text(chaff_left, chaff_each), str(chaff_bonus), "r" if chaff_bonus > 0 else "J"],
		["SMART BOMBS LEFT", _left_text(bombs_left, bomb_each), str(bomb_bonus), "r" if bomb_bonus > 0 else "J"],
		["CRASHES", "", "-%d" % penalties if penalties > 0 else "0", "u" if penalties > 0 else "J"],
	]
	for k in extra.size():
		if rows.size() + k >= shown:
			_draw_hint(ci, r)
			return
		PixelFont.draw_text(ci, extra[k][0], Vector2(lx, y), _c("q"))
		if extra[k][1] != "":
			_right(ci, extra[k][1], nx, y, "q")
		_right(ci, extra[k][2], px, y, extra[k][3])
		y += 8
	y += 1
	if rows.size() + 4 >= shown:
		_draw_hint(ci, r)
		return
	PixelFont.draw_text(ci, "TOTAL SCORE", Vector2(lx, y + 1), _c("r"))
	var sc := str(score)
	PixelFont.draw_text(ci, sc, Vector2(px - PixelFont.text_width(sc, 2), y - 2), _c("r"), 2)
	y += 14
	ci.draw_rect(Rect2(lx, y - 2, r.size.x - 20, 1), _c("E"))
	# Medals, three to a row.
	var n_shown := _medals_shown()
	var col_w := (r.size.x - 20) / 3.0
	for i in MEDALS.size():
		var m: Array = MEDALS[i]
		var mx := lx + (i % 3) * col_w
		var my := y + 1 + (i / 3) * 17
		var visible := i < n_shown
		var got: bool = visible and won.has(m[0])
		_medal(ci, Vector2(mx, my), got)
		var label: String = m[1] if visible else "?"
		PixelFont.draw_text(ci, label, Vector2(mx + 14, my + 5), _c("q") if got else _c("E"))
	_draw_hint(ci, r, blink)


func _draw_hint(ci: CanvasItem, r: Rect2, blink: bool = true) -> void:
	if revealed():
		var txt := "MEDALS %d OF %d    A: CONTINUE" % [medal_count(), MEDALS.size()]
		PixelFont.draw_text_centered(ci, txt, r.get_center().x, r.end.y - 9, _c("r") if blink else _c("q"))
	else:
		PixelFont.draw_text_centered(ci, "A: SHOW ALL", r.get_center().x, r.end.y - 9, _c("E"))


## "3 X 100" on a cleared river; just the count when no bonus was paid.
func _left_text(n: int, each: int) -> String:
	return "%d X %d" % [n, each] if complete else str(n)


static func _right(ci: CanvasItem, text: String, right_x: float, y: float, key: String) -> void:
	PixelFont.draw_text(ci, text, Vector2(right_x - PixelFont.text_width(text), y), _c(key))


## An 11 x 16 medal: a striped ribbon over a gold disc with a star (won),
## or a dim outline (not won).
static func _medal(ci: CanvasItem, p: Vector2, won_it: bool) -> void:
	p = p.floor()
	if not won_it:
		for x in range(3, 8):
			ci.draw_rect(Rect2(p.x + x, p.y, 1, 5), _c("9"))
		_disc(ci, p + Vector2(0, 5), "9", "D", "D")
		return
	# Ribbon: red, white, blue stripes, narrowing to the disc.
	var stripes := ["u", "u", "q", "b", "b"]
	for x in 5:
		ci.draw_rect(Rect2(p.x + 3 + x, p.y, 1, 5), _c(stripes[x]))
	_disc(ci, p + Vector2(0, 5), "s", "r", "0")
	# Star in the middle.
	var c := p + Vector2(5, 10)
	ci.draw_rect(Rect2(c.x, c.y - 2, 1, 5), _c("s"))
	ci.draw_rect(Rect2(c.x - 2, c.y, 5, 1), _c("s"))
	ci.draw_rect(Rect2(c.x - 1, c.y - 1, 3, 3), _c("s"))


static func _disc(ci: CanvasItem, p: Vector2, rim: String, fill: String, lit: String) -> void:
	# 11 x 11 disc from rows of rects (pixel exact).
	var spans := [[3, 5], [2, 7], [1, 9], [0, 11], [0, 11], [0, 11], [0, 11], [0, 11], [1, 9], [2, 7], [3, 5]]
	for y in spans.size():
		var s: Array = spans[y]
		ci.draw_rect(Rect2(p.x + s[0], p.y + y, s[1], 1), _c(rim))
		if y > 0 and y < spans.size() - 1:
			ci.draw_rect(Rect2(p.x + s[0] + 1, p.y + y, s[1] - 2, 1), _c(fill))
	ci.draw_rect(Rect2(p.x + 3, p.y + 2, 2, 1), _c(lit))
	ci.draw_rect(Rect2(p.x + 2, p.y + 3, 1, 2), _c(lit))
