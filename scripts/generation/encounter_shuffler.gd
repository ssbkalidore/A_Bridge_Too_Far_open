extends RefCounted
## 0.6.0: a fresh enemy layout every game.
##
## Takes a course's authored encounters and moves every enemy, boat and
## barge to a new spot, keeping the same number of each type and each one's
## own settings (speed, sway, dive or cross, up / down / across travel).
## Solid obstacles (ice floes, piers, steam vents, sandbars) and the boats authored inside island
## channels stay where they are, as do the fuel pads.
##
## Fairness rules, the same ones the layout tools use:
##   * nothing in the launch stretch, the final approach, on or near a
##     bridge, a broken ice bridge, the narrows, an island split or a fuel pad;
##   * spots are spread evenly along the free river (one slot per
##     encounter, jittered), so there are no impossible clusters or long
##     empty stretches;
##   * shore guns only where the river is at least 124 px wide, 500 px
##     apart, on the outside of a bend; barges only where it is 144 px wide;
##     helicopters, jets and boats coming downriver at you where it is at
##     least 120 px wide, so there is room to dodge;
##   * a travelling boat or barge's whole path stays in open water;
##   * 0.9.0: gunboats want the same 120 px of water as helicopters and
##     jets, stay 200 px from them, the guns and each other where they can,
##     and keep out of the grace zones; power-up pods move like boats;
##   * helicopters, jets and guns at least 300 px apart where the river
##     allows (never three in a row), none in the first 1800 px after the
##     launch stretch and none just past a checkpoint, so a respawn never
##     drops you straight into fire.
##
## The same seed always gives the same layout, so both screens of a
## two-player race share one shuffle.

const CourseDefinition = preload("res://scripts/gameplay/course_definition.gd")

const MOVABLE := ["boat", "heli", "fighter", "gun", "barge", "gunboat", "powerup"]
const HARD := ["heli", "fighter", "gun"]
## 0.9.0: gunboats shoot too; they are placed after the helicopters, jets
## and guns, as far as they can be from them and from each other
## (GUNBOAT_GAP where the river allows).
const GUNBOAT_GAP := 200.0
const GUN_MIN_HW := 62.0
## Helicopters and jets, and boats heading downriver at you, want room to
## dodge: water at least 120 px wide.
const DODGE_MIN_HW := 60.0
const GUN_GAP := 500.0
const BARGE_MIN_HW := 72.0
const BOAT_MIN_HW := 48.0
## Helicopters, jets and guns stay this far apart where they can.
const HARD_GAP := 300.0
## No helicopter, jet or gun this soon after the launch stretch, nor just
## past a checkpoint (where you respawn after a crash).
const START_GRACE := 1800.0
const CHECKPOINT_GRACE := 450.0


## A copy of `course` with its encounters re-placed using `seed_value`.
static func shuffled(course, geo, seed_value: int):
	var out = course.duplicate()
	out.encounters = shuffle_encounters(course, geo, seed_value)
	return out


static func shuffle_encounters(course, geo, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var fixed := []
	var movers := []
	for d in course.encounters:
		var e: Dictionary = d.duplicate(true)
		if String(e.get("type", "boat")) in MOVABLE and not e.has("x"):
			movers.append(e)
		else:
			fixed.append(e)
	if movers.is_empty():
		return course.encounters.duplicate(true)

	var zones := _zones(course, geo, fixed)
	var lo: float = course.launch_length_px + 600.0
	var hi: float = course.final_bridge_progress - course.final_approach_px - 450.0
	var free := _free_intervals(lo, hi, zones)
	var slots := _slots(free, movers.size(), rng)
	var taken := []
	taken.resize(slots.size())
	taken.fill(false)

	# Most constrained first: guns, then barges, then travelling boats, then
	# the rest. Within each group the order is shuffled.
	var order := movers.duplicate()
	_shuffle(order, rng)
	order.sort_custom(func(a, b): return _rank(a) < _rank(b))
	var placed := []  # [slot index, encounter]
	var gun_spots := []
	var hard_spots := []
	var gunboat_spots := []
	for e in order:
		var kind := String(e["type"])
		var cands := []
		for i in slots.size():
			if not taken[i] and _fits(e, kind, slots[i], geo, zones, gun_spots, fixed):
				cands.append(i)
		if cands.is_empty() and e.has("move"):
			# No room for this one's full trip: it cruises side to side.
			e.erase("move")
			e.erase("travel")
			for i in slots.size():
				if not taken[i] and _fits(e, kind, slots[i], geo, zones, gun_spots, fixed):
					cands.append(i)
		if cands.is_empty():
			for i in slots.size():
				if not taken[i] and (kind != "gun" or geo.half_width_at(slots[i]) >= GUN_MIN_HW):
					cands.append(i)
		if cands.is_empty():
			continue
		var si: int = cands[rng.randi_range(0, cands.size() - 1)]
		if kind in HARD:
			si = _hard_pick(cands, slots, hard_spots, course, rng)
			hard_spots.append(slots[si])
		elif kind == "gunboat":
			si = _hard_pick(cands, slots, hard_spots + gunboat_spots, course, rng, GUNBOAT_GAP)
			gunboat_spots.append(slots[si])
		taken[si] = true
		if kind == "gun":
			gun_spots.append(slots[si])
		placed.append([si, e])

	placed.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
	_break_up_runs(placed, slots, course, geo, zones, fixed, rng)

	var result := fixed.duplicate()
	for pe in placed:
		var e: Dictionary = pe[1]
		var p: float = slots[int(pe[0])]
		_finish(e, p, geo, rng)
		result.append(e)
	result.sort_custom(func(a, b): return float(a["progress"]) < float(b["progress"]))
	return result


## For a helicopter, jet or gun: a random candidate out of the grace
## zones and HARD_GAP from the others; failing that, the candidate furthest
## from them.
static func _hard_pick(cands: Array, slots: Array, hard_spots: Array, course, rng: RandomNumberGenerator, gap: float = HARD_GAP) -> int:
	var good := []
	var best := -1
	var best_d := -1.0
	for i in cands:
		var p: float = slots[i]
		var d := 1e9
		for h in hard_spots:
			d = minf(d, absf(h - p))
		if _in_grace(p, course):
			d = minf(d, 0.0)
		if d >= gap:
			good.append(i)
		if d > best_d:
			best_d = d
			best = i
	if not good.is_empty():
		return good[rng.randi_range(0, good.size() - 1)]
	return best


static func _in_grace(p: float, course) -> bool:
	if p < course.launch_length_px + START_GRACE:
		return true
	var sp: float = course.checkpoint_spacing
	if sp > 0.0:
		var cp := floorf(p / sp) * sp
		if cp > 0.0 and p - cp < CHECKPOINT_GRACE:
			return true
	return false


static func _rank(e: Dictionary) -> int:
	match String(e["type"]):
		"gun":
			return 0
		"heli", "fighter":
			return 1
		"gunboat":
			return 2
		"barge":
			return 3
	return 4 if e.has("move") else 5


static func _zones(course, geo, fixed: Array) -> Array:
	var zones := [Vector2(0.0, course.launch_length_px + 500.0),
		Vector2(course.final_bridge_progress - course.final_approach_px - 400.0, course.length_px + 1000.0)]
	for s in course.sites:
		var p := float(s["progress"])
		match String(s["type"]):
			"bridge":
				zones.append(Vector2(p - 280.0, p + 200.0))
			"ruin":
				zones.append(Vector2(p - 260.0, p + 200.0))
			"narrows":
				zones.append(Vector2(p - 150.0, p + float(s["length"]) + 320.0))
	for isl in geo.islands:
		zones.append(Vector2(float(isl["p0"]) - 160.0, float(isl["p1"]) + 160.0))
	for g in course.fuel_gates:
		zones.append(Vector2(float(g["progress"]) - 140.0, float(g["progress"]) + 140.0))
	for e in fixed:
		var p := float(e["progress"])
		zones.append(Vector2(p - 70.0, p + 70.0))
	return zones


static func _in_zones(p: float, zones: Array) -> bool:
	for z in zones:
		if p >= z.x and p <= z.y:
			return true
	return false


## The stretches of [lo, hi] outside every zone.
static func _free_intervals(lo: float, hi: float, zones: Array) -> Array:
	var cuts := zones.duplicate()
	cuts.sort_custom(func(a, b): return a.x < b.x)
	var out := []
	var cur := lo
	for z in cuts:
		if z.y < cur:
			continue
		if z.x > cur:
			out.append(Vector2(cur, minf(z.x, hi)))
		cur = maxf(cur, z.y)
		if cur >= hi:
			break
	if cur < hi:
		out.append(Vector2(cur, hi))
	return out.filter(func(v): return v.y - v.x > 1.0)


## `n` spots spread evenly along the free stretches, each jittered by up
## to a quarter of the spacing.
static func _slots(free: Array, n: int, rng: RandomNumberGenerator) -> Array:
	var total := 0.0
	for v in free:
		total += v.y - v.x
	var step := total / float(n)
	var out := []
	for k in n:
		var d := (k + 0.5) * step + rng.randf_range(-0.25, 0.25) * step
		d = clampf(d, 0.0, total - 0.01)
		for v in free:
			var len: float = v.y - v.x
			if d <= len:
				out.append(snappedf(v.x + d, 0.1))
				break
			d -= len
	out.sort()
	return out


static func _fits(e: Dictionary, kind: String, p: float, geo, zones: Array, gun_spots: Array, fixed: Array) -> bool:
	match kind:
		"gun":
			if geo.half_width_at(p) < GUN_MIN_HW:
				return false
			for g in gun_spots:
				if absf(g - p) < GUN_GAP:
					return false
			return true
		"heli", "fighter", "gunboat":
			return geo.half_width_at(p) >= DODGE_MIN_HW
		"powerup":
			return geo.half_width_at(p) >= BOAT_MIN_HW
		"boat", "barge":
			var need := BARGE_MIN_HW if kind == "barge" else BOAT_MIN_HW
			if String(e.get("move", "")) == "down":
				need = maxf(need, DODGE_MIN_HW)
			var travel := float(e.get("travel", 0.0)) if e.has("move") else 0.0
			var from := p - travel if String(e.get("move", "")) == "down" else p
			var to := p + travel if String(e.get("move", "")) == "up" else p
			var q := from
			while q <= to + 0.1:
				if geo.half_width_at(q) < need or (q != p and _in_zones(q, zones)):
					return false
				q += 40.0
			if travel > 0.0:
				for f in fixed:
					var fp := float(f["progress"])
					if fp >= from - 90.0 and fp <= to + 90.0 and String(f["type"]) in ["floe", "pier", "vent", "sandbar"]:
						return false
			return true
	return true


## Never three hard targets in a row: swap one of them with a boat, barge
## or power-up pod where it makes no new run, and where each suits the
## other's spot (wide enough, a whole trip in open water, and a gun 500 px
## from the other guns). 0.25.0: up to ten passes, guns can move, and
## travelling boats, barges and pods can swap too, for the rivers crowded
## with shooters.
static func _break_up_runs(placed: Array, slots: Array, course, geo, zones: Array, fixed: Array, rng: RandomNumberGenerator) -> void:
	for pass_i in 10:
		var changed := false
		for i in range(1, placed.size() - 1):
			if not (_hard(placed[i - 1]) and _hard(placed[i]) and _hard(placed[i + 1])):
				continue
			# Move the middle one if it can go somewhere, else a neighbour.
			for m in [i, i + 1, i - 1]:
				var opts := _run_swaps(placed, slots, course, geo, zones, fixed, m)
				if opts.is_empty():
					continue
				var j: int = opts[rng.randi_range(0, opts.size() - 1)]
				var tmp = placed[m][1]
				placed[m][1] = placed[j][1]
				placed[j][1] = tmp
				changed = true
				break
		if not changed:
			return


## The boats, barges and pods the hard target at `m` could swap places with.
static func _run_swaps(placed: Array, slots: Array, course, geo, zones: Array, fixed: Array, m: int) -> Array:
	var e: Dictionary = placed[m][1]
	var kind := String(e["type"])
	var guns := []
	if kind == "gun":
		for k in placed.size():
			if k != m and String(placed[k][1]["type"]) == "gun":
				guns.append(slots[int(placed[k][0])])
	var opts := []
	for j in placed.size():
		var o: Dictionary = placed[j][1]
		var okind := String(o["type"])
		if not (okind in ["boat", "barge", "powerup"]):
			continue
		if absf(float(j - m)) < 3.0:
			continue
		# Its hard neighbours are fine as long as the swap leaves fewer runs
		# of three (on crowded rivers every boat sits between shooters).
		if _runs_near(placed, j, e) > 0:
			continue
		var p: float = slots[int(placed[j][0])]
		if _in_grace(p, course):
			continue
		if not _fits(e, kind, p, geo, [], guns, []):
			continue
		if not _fits(o, okind, slots[int(placed[m][0])], geo, zones, [], fixed):
			continue
		opts.append(j)
	return opts


## Runs of three hard targets through index `j` if `e` took its place.
static func _runs_near(placed: Array, j: int, e: Dictionary) -> int:
	var n := 0
	for a in range(j - 2, j + 1):
		if a < 0 or a + 2 >= placed.size():
			continue
		var all_hard := true
		for k in range(a, a + 3):
			var t := String((e if k == j else placed[k][1])["type"])
			if not (t in HARD):
				all_hard = false
		if all_hard:
			n += 1
	return n


static func _hard(pe: Array) -> bool:
	return String(pe[1]["type"]) in HARD


## New progress and lane; a gun goes on the outside of the bend.
static func _finish(e: Dictionary, p: float, geo, rng: RandomNumberGenerator) -> void:
	e["progress"] = snappedf(p, 0.1)
	match String(e["type"]):
		"boat":
			e["lane"] = snappedf(rng.randf_range(-0.75, 0.75), 0.01)
		"barge", "gunboat", "powerup":
			e["lane"] = snappedf(rng.randf_range(-0.5, 0.5), 0.01)
		"heli":
			e["lane"] = snappedf(rng.randf_range(-0.55, 0.55), 0.01)
		"fighter":
			e["lane"] = snappedf(rng.randf_range(-0.6, 0.6), 0.01)
		"gun":
			var drift: float = geo.center_at(p + 200.0) - geo.center_at(p)
			e["side"] = -1 if drift > 4.0 else (1 if drift < -4.0 else (-1 if rng.randf() < 0.5 else 1))
	if e.has("dir") and String(e["type"]) != "fighter":
		e["dir"] = -1 if rng.randf() < 0.5 else 1


static func _shuffle(a: Array, rng: RandomNumberGenerator) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t
