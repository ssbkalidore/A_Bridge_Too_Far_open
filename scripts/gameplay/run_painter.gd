extends RefCounted
## Draws a RunWorld (0.26.4: moved out of run_world.gd): the land, fields
## and scenery, the river, rapids, islands, solid obstacles, checkpoints,
## the wooden and final bridges and the jet warnings, plus the effects
## layer (chaff, smart bomb wave, splash, seeker markers, power-up timers)
## and the debug overlay. The world calls draw() from its _draw(), and
## draw_fx() and draw_debug() from its two layers; every draw call goes to
## the world (or its layer), so the picture is exactly what it was.

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RiverGeometry = preload("res://scripts/generation/river_geometry.gd")
const Entity = preload("res://scripts/gameplay/run_entity.gd")

## The world it draws.
var rw: RunWorld
## Land tiles and props per 16 px world row, built when a row first scrolls
## into view (see _land_row) and dropped once it has scrolled past.
var _row_cache := {}


func _init(world: RunWorld) -> void:
	rw = world


const TILE := 16
const COLS := 20  # 320 / 16
## Forest canopy tiles only start this far from the river, so the bank
## stays readable and trees along the edge soften the canopy line.
const CANOPY_CLEAR := 34.0
## Shoreline variants by scenery, chosen per 64 px stretch of each bank.
const SHORES := {
	"meadow": ["sand", "grass", "sand", "reeds", "rocky", "grass"],
	"forest": ["grass", "reeds", "mud", "rocky", "grass", "mud"],
}
## Scenery props by section: meadows get trees, orchards, cottages, barns
## and haystacks; forests line the canopy edge with pines and oaks.
## Placement is a hash of the world row, so it is stable and costs nothing
## to store beyond the rows on screen.
const SCENERY := {
	"meadow": {"tries": 3, "skip": 2, "props": ["tree", "tree_b", "bush", "bush", "flowers", "rock", "cottage",
		"orchard", "orchard", "tree_big", "haystack", "cottage_thatch", "barn", "rock_b", "flowers"]},
	"forest": {"tries": 5, "skip": 1, "props": ["pine", "pine_b", "pine_big", "tree", "tree_big", "pine",
		"bush", "rock", "tree_b", "pine_b"]},
}
const FIELD_KINDS := ["t_wheat", "t_crop", "t_plough"]


func draw() -> void:
	var top := rw.cam_top
	var bottom := rw.cam_top + rw.VIEW_H
	var r0 := int(floor(top / TILE))
	var r1 := int(floor((bottom - 1.0) / TILE))
	_prune_rows(r0 - 3, r1 + 1)
	var atlas: Texture2D = Sprites.atlas

	# Land tiles, then field hedges, then props (top to bottom so nearer
	# props overlap). Props from rows above the view can hang into it.
	for r in range(r0, r1 + 1):
		var regions: Array = _land_row(r)["tiles"]
		var y := float(r * TILE)
		for c in COLS:
			rw.draw_texture_rect_region(atlas, Rect2(c * TILE, y, TILE, TILE), regions[c])
	var hedge_dark := Palette.color("K")
	var hedge := Palette.color("e")
	for r in range(r0, r1 + 1):
		for hr in _land_row(r)["hedges"]:
			rw.draw_rect(hr, hedge_dark)
			rw.draw_rect(Rect2(hr.position, hr.size - Vector2(1, 1)), hedge)
	for r in range(r0 - 2, r1 + 1):
		for p in _land_row(r)["props"]:
			var reg: Rect2 = p[2]
			rw.draw_texture_rect_region(atlas, Rect2(p[0], p[1], reg.size.x, reg.size.y), reg)

	_draw_river(top, bottom)
	_draw_ripples(top, bottom)
	_draw_rapids(top, bottom)
	_draw_islands(top, bottom)
	_draw_solids(top, bottom)
	_draw_checkpoints(top, bottom)
	_draw_wood_bridges(top, bottom)
	_draw_bridge(top, bottom)
	_draw_fighter_warnings()


func _prune_rows(keep_from: int, keep_to: int) -> void:
	if _row_cache.size() < 40:
		return
	for k in _row_cache.keys():
		if k < keep_from or k > keep_to:
			_row_cache.erase(k)


## Distance from the cell [x0, x1) to the river (negative if it overlaps).
static func _clearance(x0: float, x1: float, lb: float, rb: float) -> float:
	if x1 <= lb:
		return lb - x1
	if x0 >= rb:
		return x0 - rb
	return -1.0


## Builds (once) the land tiles, field hedges and props for one 16 px row.
func _land_row(r: int) -> Dictionary:
	if _row_cache.has(r):
		return _row_cache[r]
	var y := float(r * TILE)
	var lb := minf(rw.geo.left_bank(-y), rw.geo.left_bank(-(y + TILE)))
	var rb := maxf(rw.geo.right_bank(-y), rw.geo.right_bank(-(y + TILE)))
	var scenery := String(rw.course.section_at(-y).get("scenery", "meadow"))
	var rule: Dictionary = rw.biome.scenery(scenery)
	var mode := String(rule.get("mode", "generic"))
	if mode != "generic":
		scenery = mode
	var forest := scenery == "forest"
	var generic := mode == "generic"
	var far_clear := float(rule.get("far_clear", CANOPY_CLEAR))
	var tiles := []
	var kinds := []
	var hedges := []
	var my := floori(r / 4.0)
	var ry := posmod(r, 4)
	for c in COLS:
		var x0 := float(c * TILE)
		var d := _clearance(x0, x0 + TILE, lb, rb)
		var h := rw._hash(c * 7349 + r * 91381)
		var tile_name := ""
		if generic:
			if d >= far_clear:
				var clump := rw._hash(floori(c / 4.0) * 131 + floori(r / 5.0) * 977) % 3 != 0
				var far: Array = rule.get("far", []) if clump or not rule.has("far_b") else rule.get("far_b", [])
				# "clump_tiles": one tile per clump, so a block reads as one
				# container stack or roof instead of a patchwork.
				var pick := rw._hash(floori(c / 4.0) * 71 + floori(r / 5.0) * 313) if bool(rule.get("clump_tiles", false)) else h
				tile_name = String(far[pick % far.size()])
			else:
				var near: Array = rule.get("near", ["t_grass_0"])
				var rare: Array = rule.get("rare", [])
				if not rare.is_empty() and (h >> 3) % 16 == 0:
					tile_name = String(rare[(h >> 7) % rare.size()])
				else:
					tile_name = String(near[h % near.size()])
		elif forest:
			if d >= CANOPY_CLEAR:
				var pines := rw._hash(floori(c / 4.0) * 131 + floori(r / 5.0) * 977) % 3 != 0
				tile_name = ("t_pines_%d" if pines else "t_canopy_%d") % (h % 3)
			else:
				tile_name = "t_floor_%d" % (h % 2)
		else:
			var mx := floori(c / 5.0)
			var fh := rw._hash(mx * 4271 + my * 6151 + 17)
			var cx := c % 5
			if fh % 3 == 0 and cx != 4 and ry != 3 and d >= rw.BANK_CLEAR + 6.0:
				tile_name = FIELD_KINDS[(fh >> 4) % 3]
				# Hedgerows on the outer edges of each field.
				if cx == 0:
					hedges.append(Rect2(x0, y, 2, TILE))
				if cx == 3:
					hedges.append(Rect2(x0 + TILE - 2, y, 2, TILE))
				if ry == 0:
					hedges.append(Rect2(x0, y, TILE, 2))
				if ry == 2:
					hedges.append(Rect2(x0, y + TILE - 2, TILE, 2))
			else:
				var v := h % 24
				if v == 0:
					tile_name = "t_flowers"
				elif v == 1:
					tile_name = "t_clover"
				elif v == 2 and h % 48 == 2:
					tile_name = "t_dirt"
				else:
					tile_name = "t_grass_%d" % (h % 4)
		kinds.append(tile_name)
		tiles.append(Sprites.region(tile_name))

	var props := []
	var prule: Dictionary = rule if generic else SCENERY.get(scenery, SCENERY["meadow"])
	var names: Array = prule["props"]
	var band := forest or bool(prule.get("band", false))
	var edge := CANOPY_CLEAR if forest else far_clear
	for k in int(prule["tries"]):
		var ph := rw._hash(r * 7919 + k * 104729)
		if ph % 5 < int(prule["skip"]):
			continue
		var pname: String = names[(ph >> 5) % names.size()]
		var reg := Sprites.region(pname)
		var w := reg.size.x
		var py := y + float((ph >> 9) % 12) - 4.0
		var plb := minf(lb, rw.geo.left_bank(-(py + reg.size.y)))
		var prb := maxf(rb, rw.geo.right_bank(-(py + reg.size.y)))
		var frac := float((ph >> 12) % 1000) / 1000.0
		var x := 0.0
		var lo := -4.0
		var hi := 0.0
		if k % 2 == 0:
			hi = plb - rw.BANK_CLEAR - w
			if band:
				lo = maxf(lo, plb - edge - w * 0.5 - 6.0)
			elif generic:
				lo = maxf(lo, plb - edge)
		else:
			lo = prb + rw.BANK_CLEAR
			hi = rw.VIEW_W + 4.0 - w
			if band:
				hi = minf(hi, prb + edge - w * 0.5 + 6.0)
			elif generic:
				hi = minf(hi, prb + edge - w)
		if hi < lo:
			continue
		x = roundf(lo + frac * (hi - lo))
		# Keep trees and houses off the fields; haystacks belong on wheat.
		var cell := clampi(int((x + w * 0.5) / TILE), 0, COLS - 1)
		var under: String = kinds[cell]
		if under in FIELD_KINDS and not (pname == "haystack" and under == "t_wheat"):
			continue
		# No pile-ups: skip a prop that would overlap one already placed in
		# this row or the row above.
		var box := Rect2(x, py, w, reg.size.y)
		var clash := false
		for other in props + (_row_cache[r - 1]["props"] if _row_cache.has(r - 1) else []):
			var orc: Rect2 = other[2]
			if box.intersects(Rect2(other[0], other[1], orc.size.x, orc.size.y).grow(-minf(2.0, minf(orc.size.x, orc.size.y) * 0.5))):
				clash = true
				break
		if not clash:
			props.append([x, py, reg])

	var row := {"tiles": tiles, "hedges": hedges, "props": props}
	_row_cache[r] = row
	return row


func _draw_river(top: float, bottom: float) -> void:
	var flow := fmod(rw.anim_time * 14.0, 64.0)
	var frame := int(rw.anim_time * 3.0) % 4
	var wset: Array = Sprites.water_sets.get(rw.biome.water, [Sprites.water, Sprites.deep])
	var wtex: Texture2D = wset[0][frame]
	var dtex: Texture2D = wset[1][frame]
	var atlas: Texture2D = Sprites.atlas
	var y0 := floorf(top / 2.0) * 2.0
	var ls := PackedFloat32Array()
	var rs := PackedFloat32Array()
	# Water, scrolling downstream (one texture, so it batches).
	var y := y0
	while y < bottom:
		var prog := -(y + 1.0)
		var l := roundf(rw.geo.left_bank(prog))
		var r := roundf(rw.geo.right_bank(prog))
		ls.append(l)
		rs.append(r)
		rw.draw_texture_rect_region(wtex, Rect2(l, y, r - l, 2.0), Rect2(l, y - flow, r - l, 2.0))
		y += 2.0
	# Deep channel down the middle of wide water.
	for i in ls.size():
		var l := ls[i]
		var r := rs[i]
		if r - l > 48.0:
			var yy := y0 + 2.0 * i
			rw.draw_texture_rect_region(dtex, Rect2(l + 18.0, yy, r - l - 36.0, 2.0), Rect2(l + 18.0, yy - flow, r - l - 36.0, 2.0))
	# Shorelines and the dithered deep-water edge, all from the atlas.
	var edge_l := Sprites.region(rw._skin("deep_edge_l"))
	var edge_r := Sprites.region(rw._skin("deep_edge_r"))
	var seg_cache := {}
	for i in ls.size():
		var l := ls[i]
		var r := rs[i]
		var yy := y0 + 2.0 * i
		var sy := float(posmod(int(yy), 32))
		var seg := floori(yy / 64.0)
		if not seg_cache.has(seg):
			var scen := String(rw.course.section_at(-yy).get("scenery", "meadow"))
			var srule: Dictionary = rw.biome.scenery(scen)
			var kinds: Array = srule.get("shores", []) if not srule.has("mode") else SHORES.get(String(srule["mode"]), SHORES["meadow"])
			seg_cache[seg] = [
				Sprites.region("shore_l_" + String(kinds[rw._hash(seg * 31 + 7) % kinds.size()])),
				Sprites.region("shore_r_" + String(kinds[rw._hash(seg * 57 + 3) % kinds.size()])),
			]
		var regl: Rect2 = seg_cache[seg][0]
		var regr: Rect2 = seg_cache[seg][1]
		rw.draw_texture_rect_region(atlas, Rect2(l - 12.0, yy, 16.0, 2.0), Rect2(regl.position.x, regl.position.y + sy, 16.0, 2.0))
		rw.draw_texture_rect_region(atlas, Rect2(r - 4.0, yy, 16.0, 2.0), Rect2(regr.position.x, regr.position.y + sy, 16.0, 2.0))
		if r - l > 48.0:
			rw.draw_texture_rect_region(atlas, Rect2(l + 14.0, yy, 4.0, 2.0), Rect2(edge_l.position.x, edge_l.position.y + sy, 4.0, 2.0))
			rw.draw_texture_rect_region(atlas, Rect2(r - 18.0, yy, 4.0, 2.0), Rect2(edge_r.position.x, edge_r.position.y + sy, 4.0, 2.0))


## Islands: land tiles clipped to the island's outline, a shoreline strip
## down each side (foam on the lethal edge, as on the banks) and props.
func _draw_islands(top: float, bottom: float) -> void:
	var near := rw.geo.islands_between(-bottom - 2.0, -top + 2.0)
	if near.is_empty():
		return
	var atlas: Texture2D = Sprites.atlas
	var tiles: Array = rw.biome.island.get("tiles", ["t_grass_0"])
	var regs := []
	for t in tiles:
		regs.append(Sprites.region(String(t)))
	var kind := String(rw.biome.island.get("shore", "grass"))
	var sl := Sprites.region("shore_l_" + kind)
	var sr := Sprites.region("shore_r_" + kind)
	var y := floorf(top / 2.0) * 2.0
	while y < bottom:
		var prog := -(y + 1.0)
		var sy := float(posmod(int(y), 32))
		var ty := float(posmod(int(y), 16))
		for isl in near:
			var w := RiverGeometry.island_half_at(isl, prog)
			if w < 1.0:
				continue
			var cx: float = isl["x"]
			var il := roundf(cx - w)
			var ir := roundf(cx + w)
			var mid := roundf(cx)
			# Land fill, one 16 px tile column at a time (stable per world cell).
			var x := floorf(il / TILE) * TILE
			while x < ir:
				var x0 := maxf(x, il)
				var x1 := minf(x + TILE, ir)
				if x1 > x0:
					var reg: Rect2 = regs[rw._hash(int(x) * 31 + floori(y / TILE) * 7177) % regs.size()]
					rw.draw_texture_rect_region(atlas, Rect2(x0, y, x1 - x0, 2.0), Rect2(reg.position.x + (x0 - x), reg.position.y + ty, x1 - x0, 2.0))
				x += TILE
			# Island's left shore faces water on its left, like a right bank.
			var a1 := minf(il + 12.0, mid)
			if a1 > il - 4.0:
				rw.draw_texture_rect_region(atlas, Rect2(il - 4.0, y, a1 - il + 4.0, 2.0), Rect2(sr.position.x, sr.position.y + sy, a1 - il + 4.0, 2.0))
			var b0 := maxf(ir - 12.0, mid)
			if ir + 4.0 > b0:
				var off := b0 - (ir - 12.0)
				rw.draw_texture_rect_region(atlas, Rect2(b0, y, ir + 4.0 - b0, 2.0), Rect2(sl.position.x + off, sl.position.y + sy, ir + 4.0 - b0, 2.0))
		y += 2.0
	for pr in rw.island_props:
		var reg2: Rect2 = pr[2]
		if pr[1] + reg2.size.y < top or pr[1] > bottom:
			continue
		rw.draw_texture_rect_region(atlas, Rect2(pr[0], pr[1], reg2.size.x, reg2.size.y), reg2)


## Structure colour by role from the biome pack (Green Valley default).
func _sk(role: String, fallback: String) -> Color:
	return Palette.color(String(rw.biome.structures.get(role, fallback)))


## 0.21.0 rapids: broken white water instead of rows of chevrons. Short
## slanted foam streaks, white at the head and fading to spray behind it,
## scattered at random and drifting the way the current pushes, with foam
## piling up against the bank the water is pushed towards. The streaks thin
## out over the first and last RAPIDS_FADE px of a stretch, so the rapids
## start and end softly with no line across the river.
const RAPIDS_FADE := 110.0
const RAPIDS_ROW := 7.0
const RAPIDS_GAP := 26.0


func _draw_rapids(top: float, bottom: float) -> void:
	if rw.rapids.is_empty():
		return
	var churn := Palette.color("c")
	var spray := Palette.color("N")
	var foam := Palette.color("d")
	var white := Palette.color("q")
	for rz in rw.rapids:
		var p0: float = rz["p0"]
		var p1: float = rz["p1"]
		if -p0 < top or -p1 > bottom:
			continue
		var push: float = rz["push"]
		var dir := 1.0 if push > 0.0 else -1.0
		var fade := minf(RAPIDS_FADE, (p1 - p0) * 0.5)
		var y := floorf(maxf(-p1, top) / RAPIDS_ROW) * RAPIDS_ROW
		while y < minf(-p0, bottom):
			var prog := -y
			var k := clampf(minf(prog - p0, p1 - prog) / fade, 0.0, 1.0)
			k = k * k * (3.0 - 2.0 * k)
			# Standing waves: the white water bunches into loose bands.
			var band := 0.6 + 0.4 * sin(prog * 0.045 + p0)
			var row := int(y / RAPIDS_ROW)
			var l := roundf(rw.geo.left_bank(prog)) + 4.0
			var r := roundf(rw.geo.right_bank(prog)) - 4.0
			var w := r - l
			if k > 0.0 and w > 16.0:
				var n := int(w / RAPIDS_GAP) + 1
				for i in n:
					var h := rw._hash(row * 7919 + i * 104729 + int(p0))
					if float(h % 1000) * 0.001 >= k * band:
						continue
					var speed := 0.55 + float((h >> 10) % 50) * 0.01
					var x0 := float((h >> 3) % 1009) / 1009.0 * w
					var x := l + fposmod(x0 + rw.anim_time * absf(push) * speed * dir, w)
					var yy := y + float((h >> 20) % 5)
					var segs := 1 + int(float((h >> 14) % 3 + 1) * k)
					# Head: two white pixels leading the way the water goes.
					_rapids_px(x, yy, 2.0, l, r, white)
					# Tail: steps of three trailing behind, one pixel lower each.
					for j in segs:
						var sx := x - dir * (3.0 * float(j) + 3.0) + (0.0 if dir > 0.0 else 1.0)
						_rapids_px(sx, yy + float(j) + 1.0, 3.0, l, r, spray if j == segs - 1 else foam)
					# A fleck of churned water beside some of the streaks.
					if (h >> 24) % 3 == 0:
						_rapids_px(x - dir * 5.0, yy + 3.0 + float((h >> 26) % 2), 2.0, l, r, churn)
				# Foam heaped against the bank the current drives into.
				var hb := rw._hash(row * 31337 + int(p0))
				if float(hb % 1000) * 0.001 < k:
					var fw := 2.0 + float((hb >> 8) % 4) * k
					var fy := y + float((hb >> 12) % 4)
					var fx := (r + 3.0 - fw) if dir > 0.0 else (l - 3.0)
					rw.draw_rect(Rect2(fx, fy, fw, 1), foam)
					if (hb >> 16) % 2 == 0:
						var gx := (fx - 1.0) if dir > 0.0 else (fx + 1.0)
						rw.draw_rect(Rect2(gx, fy + 1.0, fw, 1), spray)
			y += RAPIDS_ROW


## A one-pixel-high run of rapids foam, clipped to the water between l and r.
func _rapids_px(x: float, y: float, wd: float, l: float, r: float, col: Color) -> void:
	var a := maxf(x, l)
	var b := minf(x + wd, r)
	if b > a:
		rw.draw_rect(Rect2(a, y, b - a, 1), col)




## Ice floes, piers, broken bridges, steam vents and sandbars.
func _draw_solids(top: float, bottom: float) -> void:
	var atlas: Texture2D = Sprites.atlas
	for so in rw.solids:
		if so.pos.y < top - 40.0 or so.pos.y > bottom + 40.0:
			continue
		match so.kind:
			"vent":
				var stage := rw.vent_stage(so)
				var f := int(rw.anim_time * 8.0) % 2
				var vreg := Sprites.region(("vent_warn_%d" if stage >= 1 else "vent_idle_%d") % f)
				rw.draw_texture_rect_region(atlas, Rect2((so.pos - vreg.size * 0.5).floor(), vreg.size), vreg)
				if stage == 2:
					var sreg := Sprites.region("vent_steam_%d" % (int(rw.anim_time * 10.0) % 3))
					rw.draw_texture_rect_region(atlas, Rect2((so.pos - sreg.size * 0.5).floor() + Vector2(0, -2), sreg.size), sreg)
			"floe", "sandbar":
				var reg := Sprites.region("%s_%d" % [so.kind, so.size])
				var at := (so.pos - Vector2(reg.size.x - 1.0, reg.size.y - 2.0) * 0.5).floor()
				rw.draw_texture_rect_region(atlas, Rect2(at, reg.size), reg)
			"pier":
				var t: Rect2 = so.towers[0]
				var deck := t.grow_individual(0.0, -1.0, 0.0, -1.0)
				rw.draw_rect(Rect2(t.position + Vector2(2, 3), t.size), Palette.color("a"))  # shadow on the water
				rw.draw_rect(t, _sk("post", "R"))
				rw.draw_rect(deck, _sk("deck", "j"))
				var x := ceilf(t.position.x / 3.0) * 3.0
				while x < t.end.x:
					rw.draw_rect(Rect2(x, deck.position.y, 1.0, deck.size.y), _sk("deck_dark", "i"))
					x += 3.0
				rw.draw_rect(Rect2(deck.position.x, deck.position.y, deck.size.x, 1.0), _sk("lit", "S"))
				# Mooring posts along the end of the pier.
				var tip_x := t.position.x + 1.0 if so.side > 0.0 else t.end.x - 3.0
				for py in [t.position.y, t.end.y - 2.0]:
					rw.draw_rect(Rect2(tip_x, py, 2.0, 2.0), Palette.color("m"))
			"ruin":
				for t in so.towers:
					var r2: Rect2 = t
					rw.draw_rect(Rect2(r2.position + Vector2(2, 3), r2.size), Palette.color("a"))
					rw.draw_rect(r2, _sk("post", "7"))
					rw.draw_rect(r2.grow(-1.0), _sk("deck_dark", "B"))
					rw.draw_rect(Rect2(r2.position.x + 1.0, r2.position.y + 1.0, r2.size.x - 2.0, 2.0), _sk("deck", "A"))
					rw.draw_rect(Rect2(r2.position.x + 1.0, r2.position.y + 1.0, r2.size.x - 2.0, 1.0), _sk("lit", "6"))
					# Broken, jagged end at the gap.
					var gap_x := r2.end.x if r2.position.x < so.pos.x else r2.position.x - 3.0
					for k in 4:
						rw.draw_rect(Rect2(gap_x, r2.position.y + 1.0 + k * 3.0, 3.0 - (k % 2) * 2.0, 2.0), _sk("deck_dark", "B"))
				# Fallen blocks in the water below the gap.
				rw.draw_rect(Rect2(so.deck_l + 6.0, so.pos.y + 9.0, 4.0, 3.0), _sk("deck_dark", "B"))
				rw.draw_rect(Rect2(so.deck_r - 11.0, so.pos.y + 11.0, 3.0, 2.0), _sk("deck", "A"))


## A chevron at the top of the view where a fighter is about to appear.
func _draw_fighter_warnings() -> void:
	var blink := int(rw.anim_time * 10.0) % 2 == 0
	if not blink:
		return
	var reg := Sprites.region("jet_warn")
	for e in rw.enemies:
		if rw.fighter_warning(e):
			var x := clampf(e.spawn_x + e.dir * 14.0 * 2.0, 4.0, rw.VIEW_W - 4.0 - reg.size.x)
			rw.draw_texture_rect_region(Sprites.atlas, Rect2(roundf(x - reg.size.x * 0.5) if e.dir == 0.0 else roundf(x), rw.cam_top + 3.0, reg.size.x, reg.size.y), reg)


func _draw_ripples(top: float, bottom: float) -> void:
	var ra := Sprites.get_tex(rw._skin("ripple_a"))
	var rbt := Sprites.get_tex(rw._skin("ripple_b"))
	var band := 18.0
	# Ripples drift downstream with the water; purely cosmetic.
	var drift := fmod(rw.anim_time * 14.0, band)
	var r0 := int(floor((top - drift) / band)) - 1
	var r1 := int(floor((bottom - drift) / band)) + 1
	for r in range(r0, r1 + 1):
		var y := r * band + drift
		var prog := -y
		var lb := rw.geo.left_bank(prog) + 8.0
		var rb := rw.geo.right_bank(prog) - 13.0
		if rb <= lb:
			continue
		for k in 2:
			var h := rw._hash(r * 31 + k * 977 + 5)
			if h % 3 == 0:
				continue
			var x := lb + float((h >> 4) % 1000) / 1000.0 * (rb - lb)
			var frame := ra if (int(rw.anim_time * 2.0) + r + k) % 2 == 0 else rbt
			rw.draw_texture(frame, Vector2(roundf(x), roundf(y)))


func _draw_checkpoints(top: float, bottom: float) -> void:
	var spacing := rw.course.checkpoint_spacing
	if spacing <= 0.0:
		return
	var c_post := Palette.color("n")
	var c_lamp := Palette.color("x")
	var i0 := maxi(1, int(floor(-bottom / spacing)))
	var i1 := int(ceil(-top / spacing))
	for i in range(i0, i1 + 1):
		var prog := i * spacing
		if prog >= rw.course.final_bridge_progress - 400.0:
			break
		var y := -prog
		var l := roundf(rw.geo.left_bank(prog))
		var r := roundf(rw.geo.right_bank(prog))
		for x in [l - 9.0, r + 6.0]:
			rw.draw_rect(Rect2(x, y - 3.0, 3.0, 6.0), c_post)
			rw.draw_rect(Rect2(x, y - 5.0, 3.0, 2.0), c_lamp)
	# Final approach signs on both banks.
	var sign_tex := Sprites.get_tex("sign_final")
	for d in [700.0, 450.0, 250.0]:
		var prog2: float = rw.course.final_bridge_progress - d
		var y2 := -prog2
		if y2 < top - 16.0 or y2 > bottom + 16.0:
			continue
		var l2 := roundf(rw.geo.left_bank(prog2))
		var r2 := roundf(rw.geo.right_bank(prog2))
		rw.draw_texture(sign_tex, Vector2(l2 - 17.0, y2 - 4.0))
		rw.draw_texture(sign_tex, Vector2(r2 + 7.0, y2 - 4.0))


func _bc(role: String, fallback: String) -> Color:
	return Palette.color(String(rw.biome.bridge.get(role, fallback)))


func _fc(role: String, fallback: String) -> Color:
	return Palette.color(String(rw.biome.final_bridge.get(role, fallback)))


## Patchy snow along the top edge of a span (winter bridges).
func _draw_snow(x0: float, x1: float, y: float) -> void:
	var c := Palette.color("$")
	var x := ceilf(x0)
	while x < x1:
		var h := rw._hash(int(x) * 13 + int(y))
		if h % 4 != 0:
			rw.draw_rect(Rect2(x, y, minf(float(2 + h % 4), x1 - x), 1.0 + float((h >> 3) % 2)), c)
		x += float(3 + (h >> 5) % 4)


func _draw_bridge(top: float, bottom: float) -> void:
	var by := rw.bridge_y()
	if by < top - 40.0 or by > bottom + 40.0:
		return
	var prog := rw.course.final_bridge_progress
	var l := roundf(rw.geo.left_bank(prog))
	var r := roundf(rw.geo.right_bank(prog))
	var c_m := _fc("deck_dark", "m")
	var c_n := _fc("deck", "n")
	var c_o := _fc("deck_mid", "o")
	var c_p := _fc("deck_lit", "p")
	var c_s := _fc("band", "s")
	var c_stone := _fc("stone", "A")
	var c_stone_dk := _fc("stone_dark", "B")
	var c_scorch := Palette.color("I")
	var deck_top := by - rw.BRIDGE_HALF_H
	var deck_h := rw.BRIDGE_HALF_H * 2.0

	# Shadow on the water and stone abutments on each bank.
	rw.draw_rect(Rect2(l, deck_top + deck_h, r - l, 3.0), Palette.color("a"))
	for ax in [l - 14.0, r + 2.0]:
		rw.draw_rect(Rect2(ax, deck_top - 4.0, 12.0, deck_h + 8.0), c_stone_dk)
		rw.draw_rect(Rect2(ax + 1.0, deck_top - 3.0, 10.0, deck_h + 6.0), c_stone)
	# Road continuing over land on both sides.
	rw.draw_rect(Rect2(0.0, deck_top + 2.0, l - 14.0, deck_h - 4.0), _fc("road", "j"))
	rw.draw_rect(Rect2(r + 14.0, deck_top + 2.0, rw.VIEW_W - r - 14.0, deck_h - 4.0), _fc("road", "j"))
	if bool(rw.biome.final_bridge.get("fortified", false)):
		# Fortified span: gun turrets on both abutments (scenery only).
		var greg := Sprites.region("gun")
		for gx in [l - 30.0, r + 16.0]:
			rw.draw_texture_rect_region(Sprites.atlas, Rect2(gx, deck_top - 4.0, greg.size.x, greg.size.y), greg)

	if not rw.state.final_bridge_destroyed:
		_draw_deck(l - 2.0, r + 2.0, deck_top, deck_h, c_m, c_n, c_o, c_p, c_s)
		if rw.biome.final_bridge.has("snow"):
			_draw_snow(l - 2.0, r + 2.0, deck_top + 1.0)
		# Damage scorch marks.
		var damage := rw.tuning.final_bridge_hp - rw.bridge_hp
		for i in damage:
			var sx := l + (r - l) * (0.2 + 0.6 * i / maxf(1.0, rw.tuning.final_bridge_hp - 2.0))
			rw.draw_rect(Rect2(roundf(sx), deck_top + 3.0, 6.0, deck_h - 6.0), c_scorch)
			rw.draw_rect(Rect2(roundf(sx) + 2.0, deck_top + 5.0, 2.0, deck_h - 10.0), Palette.color("H"))
		if rw.bridge_flash > 0.0:
			rw.draw_rect(Rect2(l, deck_top + 1.0, r - l, deck_h - 2.0), Palette.color("q"))
		return

	# Collapse: the span breaks from the middle outwards and drops into the river.
	var t := clampf(rw.bridge_collapse_t / 1.0, 0.0, 1.0)
	var mid := (l + r) * 0.5
	var gap := lerpf(0.0, (r - l) * 0.5 - 6.0, t * t * (3.0 - 2.0 * t))
	_draw_deck(l - 2.0, roundf(mid - gap), deck_top, deck_h, c_m, c_n, c_o, c_p, c_s)
	_draw_deck(roundf(mid + gap), r + 2.0, deck_top, deck_h, c_m, c_n, c_o, c_p, c_s)
	var fall := roundf(t * 10.0)
	var pieces := 8
	for i in pieces:
		var px := mid - gap + (2.0 * gap) * (float(i) + 0.5) / float(pieces)
		if t < 0.85 or i % 2 == 0:
			var col := c_n if i % 2 == 0 else c_stone_dk
			rw.draw_rect(Rect2(roundf(px) - 3.0, deck_top + 2.0 + fall + float(i % 3), 6.0, 4.0), col)


## Optional wooden bridges: a plank deck on stone towers. The towers are
## solid; the deck can be shot down for points.
func _draw_wood_bridges(top: float, bottom: float) -> void:
	for wb in rw.bridges:
		var by := wb.pos.y
		if by < top - 30.0 or by > bottom + 30.0:
			continue
		var l := wb.deck_l
		var r := wb.deck_r
		var deck_top := by - rw.WOOD_BRIDGE_HALF_H
		var deck_h := rw.WOOD_BRIDGE_HALF_H * 2.0
		# Dirt road on both banks.
		for seg in [Rect2(0.0, deck_top + 1.0, l - 6.0, deck_h - 2.0), Rect2(r + 6.0, deck_top + 1.0, rw.VIEW_W - r - 6.0, deck_h - 2.0)]:
			rw.draw_rect(seg, _bc("road_dark", "i"))
			rw.draw_rect(seg.grow_individual(0.0, -1.0, 0.0, -1.0), _bc("road", "j"))
		var t := clampf(wb.collapse_t / 0.9, 0.0, 1.0) if wb.collapse_t >= 0.0 else 0.0
		if wb.collapse_t < 0.0 or t < 1.0:
			if t <= 0.0:
				_draw_planks(l - 6.0, r + 6.0, deck_top, deck_h)
			else:
				# Planks break away from the middle and sink.
				var mid := (l + r) * 0.5
				var gap := lerpf(0.0, (r - l) * 0.5 - 4.0, t)
				_draw_planks(l - 6.0, roundf(mid - gap), deck_top, deck_h)
				_draw_planks(roundf(mid + gap), r + 6.0, deck_top, deck_h)
				for i in 6:
					var px := mid - gap + 2.0 * gap * (float(i) + 0.5) / 6.0
					rw.draw_rect(Rect2(roundf(px) - 2.0, deck_top + 2.0 + roundf(t * 8.0) + float(i % 2), 5.0, 3.0), _bc("plank_gap", "i"))
		else:
			# Broken stubs at each bank.
			_draw_planks(l - 6.0, l + 4.0, deck_top, deck_h)
			_draw_planks(r - 4.0, r + 6.0, deck_top, deck_h)
		if wb.alive and wb.collapse_t < 0.0 and rw.biome.bridge.has("snow"):
			_draw_snow(l - 6.0, r + 6.0, deck_top)
		# 0.9.1: a scorch mark for each hit taken (it takes six to bring down).
		if wb.alive:
			var dmg := rw.tuning.wood_bridge_hp - wb.hp
			for i in dmg:
				var sx := roundf(lerpf(l + 4.0, r - 9.0, (float(i) + 0.5) / float(maxi(1, rw.tuning.wood_bridge_hp - 1))))
				rw.draw_rect(Rect2(sx, deck_top + 2.0, 5.0, deck_h - 4.0), Palette.color("I"))
				rw.draw_rect(Rect2(sx + 2.0, deck_top + 4.0, 1.0, deck_h - 8.0), Palette.color("H"))
		if wb.flash > 0.0 and wb.alive:
			rw.draw_rect(Rect2(l, deck_top + 1.0, r - l, deck_h - 2.0), Palette.color("q"))
		for tw in wb.towers:
			rw.draw_rect(Rect2(tw.position + Vector2(2, 2), tw.size), Palette.color("a"))  # shadow on the water
			rw.draw_rect(tw, _bc("tower_dark", "7"))
			rw.draw_rect(tw.grow(-1.0), _bc("tower", "B"))
			rw.draw_rect(Rect2(tw.position.x + 1.0, tw.position.y + 1.0, tw.size.x - 3.0, tw.size.y - 3.0), _bc("tower_mid", "A"))
			rw.draw_rect(Rect2(tw.position.x + 1.0, tw.position.y + 1.0, tw.size.x - 3.0, 1.0), _bc("tower_lit", "6"))
			rw.draw_rect(Rect2(tw.position.x + 1.0, tw.position.y + 1.0, 1.0, tw.size.y - 3.0), _bc("tower_lit", "6"))
			# Stone courses.
			for cy in range(5, int(tw.size.y) - 2, 4):
				rw.draw_rect(Rect2(tw.position.x + 2.0, tw.position.y + cy, tw.size.x - 4.0, 1.0), _bc("tower", "B"))


func _draw_planks(x0: float, x1: float, deck_top: float, deck_h: float) -> void:
	var w := x1 - x0
	if w <= 0.0:
		return
	rw.draw_rect(Rect2(x0, deck_top + deck_h, w, 2.0), Palette.color("a"))  # shadow on the water
	rw.draw_rect(Rect2(x0, deck_top, w, deck_h), _bc("plank_dark", "R"))
	rw.draw_rect(Rect2(x0, deck_top + 1.0, w, deck_h - 2.0), _bc("plank", "j"))
	var c_gap := _bc("plank_gap", "i")
	var c_lit := _bc("plank_lit", "S")
	var x := ceilf(x0 / 4.0) * 4.0
	while x < x1:
		rw.draw_rect(Rect2(x, deck_top + 2.0, 1.0, deck_h - 4.0), c_gap)
		if int(x) % 8 == 0:
			rw.draw_rect(Rect2(x + 1.0, deck_top + 3.0, 1.0, 1.0), c_lit)
		x += 4.0
	# Hand rails along both edges, with posts every 8 px.
	rw.draw_rect(Rect2(x0, deck_top + 1.0, w, 1.0), _bc("rail", "k"))
	rw.draw_rect(Rect2(x0, deck_top + deck_h - 2.0, w, 1.0), c_gap)
	var post := ceilf(x0 / 8.0) * 8.0
	while post < x1:
		rw.draw_rect(Rect2(post, deck_top, 1.0, 2.0), _bc("post", "l"))
		rw.draw_rect(Rect2(post, deck_top + deck_h - 2.0, 1.0, 2.0), _bc("plank_dark", "R"))
		post += 8.0


func _draw_deck(x0: float, x1: float, deck_top: float, deck_h: float,
		c_m: Color, c_n: Color, c_o: Color, c_p: Color, c_s: Color) -> void:
	var w := x1 - x0
	if w <= 0.0:
		return
	rw.draw_rect(Rect2(x0, deck_top, w, deck_h), c_m)
	rw.draw_rect(Rect2(x0, deck_top + 1.0, w, deck_h - 2.0), c_n)
	rw.draw_rect(Rect2(x0, deck_top + 1.0, w, 1.0), c_p)
	rw.draw_rect(Rect2(x0, deck_top + deck_h - 2.0, w, 1.0), c_o)
	# Steel truss: diagonal braces every 8 px.
	var x := ceilf(x0 / 8.0) * 8.0
	while x < x1 - 1.0:
		for k in 4:
			var bx := x + float(k)
			if bx < x1:
				rw.draw_rect(Rect2(bx, deck_top + 3.0 + float(k) * 2.0, 1.0, 2.0), c_o)
		x += 8.0
	# Rivets along the top chord.
	var rv := ceilf(x0 / 8.0) * 8.0 + 4.0
	while rv < x1 - 1.0:
		rw.draw_rect(Rect2(rv, deck_top + 2.0, 1.0, 1.0), c_p)
		rv += 8.0
	# Orange warning bands mark this as the objective bridge.
	var band_x := ceilf(x0 / 16.0) * 16.0
	while band_x < x1 - 4.0:
		rw.draw_rect(Rect2(band_x, deck_top, 4.0, 1.0), c_s)
		rw.draw_rect(Rect2(band_x, deck_top + deck_h - 1.0, 4.0, 1.0), c_s)
		band_x += 16.0


## 0.9.0: the smart bomb's shock wave and the active power-ups, shown in
## the top-left corner of the view (both players see their own).
func draw_fx() -> void:
	_draw_chaff_clouds()
	if rw.bomb_wave_t >= 0.0:
		var r := rw.bomb_wave_t / rw.BOMB_WAVE_TIME * 300.0
		var c := rw.player_pos().round()
		rw.fx_layer.draw_arc(c, r, 0.0, TAU, 64, Palette.color("q"), 2.0)
		if r > 8.0:
			rw.fx_layer.draw_arc(c, r - 4.0, 0.0, TAU, 64, Palette.color("t"), 1.0)
	if rw.splash_t >= 0.0:
		_draw_splash()
	if not rw.player_alive:
		return
	_draw_seeker_markers()
	var x := 4.0
	var y := rw.cam_top + 4.0
	# 0.15.1: the smart bombs and chaff carried are no longer drawn on the
	# view; the HUD shows them (right panel solo, bottom strip in a race).
	for item in [["spread", rw.spread_t], ["shield", rw.shield_t]]:
		var left: float = item[1]
		if left <= 0.0:
			continue
		var low := left < 3.0 and not Settings.reduce_flashing and int(left * 8.0) % 2 == 1
		rw.fx_layer.draw_texture(Sprites.get_tex("pow_" + String(item[0])), Vector2(x, y))
		PixelFont.draw_text_shadow(rw.fx_layer, "%d" % int(ceil(left)), Vector2(x + 17, y + 4), Palette.color("x" if low else "q"), Palette.color("m"))
		x += 36.0


## 0.23.0: the plane hitting the water. A white burst of spray that
## collapses, droplets thrown out and falling back, and two rings of foam
## spreading over the water. Pixel-sized pieces, palette colours only.
func _draw_splash() -> void:
	var t := rw.splash_t / rw.SPLASH_TIME
	var c := rw.splash_pos.round()
	var foam := Palette.color("d")
	var white := Palette.color("q")
	var light := Palette.color("N")
	# Rings of foam spreading out (the second one follows the first).
	for ring in [[0.0, 26.0, foam], [0.18, 18.0, light]]:
		var rt := (t - float(ring[0])) / (1.0 - float(ring[0]))
		if rt > 0.0 and rt < 1.0:
			var rr := 3.0 + float(ring[1]) * sqrt(rt)
			rw.fx_layer.draw_arc(c, roundf(rr), 0.0, TAU, 32, ring[2], 1.0)
	# The burst of spray: big at first, collapsing back into the water.
	if t < 0.55:
		var br := roundf(lerpf(9.0, 2.0, t / 0.55))
		rw.fx_layer.draw_circle(c, br, foam)
		rw.fx_layer.draw_circle(c + Vector2(-1, -1), maxf(1.0, br - 3.0), white)
	# Droplets thrown out in a ring, rising then falling back.
	for i in 14:
		var a := TAU * float(i) / 14.0 + float(i % 3) * 0.3
		var reach := (10.0 + float((i * 7) % 5) * 2.0) * minf(1.0, t * 1.8)
		var lift := 10.0 * sin(clampf(t * 1.6, 0.0, 1.0) * PI) * (0.6 + 0.4 * float(i % 2))
		if t < 0.85:
			var dp := c + Vector2(cos(a), sin(a) * 0.75) * reach + Vector2(0.0, -lift)
			rw.fx_layer.draw_rect(Rect2(dp.round(), Vector2(2, 2)), white if i % 2 == 0 else light)


## 0.11.0: a heat seeker still out of sight shows as a blinking red marker
## at the edge of the view where it is.
func _draw_seeker_markers() -> void:
	var on := Settings.reduce_flashing or int(rw.anim_time * 8.0) % 2 == 0
	if not on:
		return
	for b in rw.enemy_bullets:
		if not (b.active and b.homing and b.decoy_t < 0.0):
			continue
		var r := b.pos - Vector2(0, rw.cam_top)
		if r.x >= 0.0 and r.x < rw.VIEW_W and r.y >= 0.0 and r.y < rw.VIEW_H:
			continue
		var p := Vector2(clampf(r.x, 1.0, rw.VIEW_W - 6.0), clampf(r.y, 1.0, rw.VIEW_H - 6.0) + rw.cam_top).round()
		rw.fx_layer.draw_rect(Rect2(p, Vector2(5, 5)), Palette.color("m"))
		rw.fx_layer.draw_rect(Rect2(p + Vector2(1, 1), Vector2(3, 3)), Palette.color("u"))
		rw.fx_layer.draw_rect(Rect2(p + Vector2(2, 2), Vector2(1, 1)), Palette.color("r"))


## 0.11.0: a chaff cloud, a burst of bright flakes that spread, fall back
## and fade from white to amber to red.
func _draw_chaff_clouds() -> void:
	for c in rw.chaff_clouds:
		var at: Vector2 = c[0]
		var t: float = c[1]
		var k := t / rw.tuning.chaff_cloud_time
		var col := Palette.color("q" if k < 0.3 else ("x" if k < 0.65 else "u"))
		for i in 10:
			var ang := float(i) * TAU / 10.0 + float(i % 3) * 0.4
			var r := (6.0 + float(i % 4) * 3.0) * minf(1.0, t * 3.0)
			var p := at + Vector2(cos(ang) * r, sin(ang) * r * 0.6 + t * 10.0)
			if Settings.reduce_flashing or (i + int(t * 20.0)) % 3 != 0:
				rw.fx_layer.draw_rect(Rect2(p.round(), Vector2(1, 1) if k > 0.5 else Vector2(2, 2)), col)


func draw_debug() -> void:
	if not rw.debug_draw:
		return
	var top := rw.cam_top
	var bottom := rw.cam_top + rw.VIEW_H
	var left_pts := PackedVector2Array()
	var right_pts := PackedVector2Array()
	var y := floorf(top / 8.0) * 8.0
	while y <= bottom + 8.0:
		left_pts.append(Vector2(rw.geo.left_bank(-y), y))
		right_pts.append(Vector2(rw.geo.right_bank(-y), y))
		y += 8.0
	var c_bank := Palette.color("u")
	rw.debug_layer.draw_polyline(left_pts, c_bank)
	rw.debug_layer.draw_polyline(right_pts, c_bank)
	if rw.player_alive:
		rw.debug_layer.draw_rect(rw.player_rect(), Palette.color("r"), false)
	for e in rw.enemies:
		if e.active and e.alive:
			rw.debug_layer.draw_rect(e.rect(), Palette.color("w"), false)
	for g in rw.fuel_gates:
		if g.active and g.alive:
			rw.debug_layer.draw_rect(g.rect(), Palette.color("y"), false)
	for wb in rw.bridges:
		for tw in wb.towers:
			rw.debug_layer.draw_rect(tw.grow(-1.0), Palette.color("w"), false)
	for b in rw.enemy_bullets:
		if b.active:
			rw.debug_layer.draw_rect(Rect2(b.pos - Vector2(1, 1), Vector2(3, 3)), Palette.color("w"), false)
	if not rw.state.final_bridge_destroyed:
		var by := rw.bridge_y()
		rw.debug_layer.draw_rect(Rect2(0.0, by - rw.BRIDGE_HALF_H, rw.VIEW_W, rw.BRIDGE_HALF_H * 2.0), Palette.color("x"), false)
	# Camera anchor tick on the left edge of the view.
	var ay := rw.cam_top + roundf(rw.current_anchor())
	rw.debug_layer.draw_rect(Rect2(0.0, ay, 6.0, 1.0), Palette.color("t"))
