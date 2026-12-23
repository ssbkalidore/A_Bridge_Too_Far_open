extends RefCounted
## River corridor sampled every SAMPLE_STEP px of upstream progress.
##
## Coordinates: x runs 0..320 across the player's view. "Progress" is
## distance travelled upstream from the launch point; world y = -progress.

const SAMPLE_STEP := 16.0
const VIEW_WIDTH := 320.0

var centers := PackedFloat32Array()
var half_widths := PackedFloat32Array()
var length_px := 0.0
## Islands standing in the river (Milestone 5), sorted by start. Each is
## {"p0": start progress, "p1": end progress, "x": centre x, "hw": widest
## half width, "taper": px over which each end narrows to a point}. The
## water either side of an island is a channel; island land is as lethal
## as the banks.
var islands: Array = []


func _sample(arr: PackedFloat32Array, progress: float) -> float:
	var last := arr.size() - 1
	if last < 0:
		return 0.0
	var f := clampf(progress / SAMPLE_STEP, 0.0, float(last))
	var i0 := int(floor(f))
	var i1 := mini(i0 + 1, last)
	var t := f - float(i0)
	return lerpf(arr[i0], arr[i1], t)


func center_at(progress: float) -> float:
	return _sample(centers, progress)


func half_width_at(progress: float) -> float:
	return _sample(half_widths, progress)


func left_bank(progress: float) -> float:
	return center_at(progress) - half_width_at(progress)


func right_bank(progress: float) -> float:
	return center_at(progress) + half_width_at(progress)


## Short stable identifier of the static geometry. Two instances built from
## the same definition must report the same hash (GDD section 15).
func course_hash() -> String:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	ctx.update(centers.to_byte_array())
	ctx.update(half_widths.to_byte_array())
	# Rivers without islands hash exactly as before Milestone 5.
	if not islands.is_empty():
		var flat := PackedFloat32Array()
		for isl in islands:
			flat.append_array([isl["p0"], isl["p1"], isl["x"], isl["hw"], isl["taper"]])
		ctx.update(flat.to_byte_array())
	return ctx.finish().hex_encode().substr(0, 12)


# ---------------------------------------------------------------- islands

## Half width of an island at a progress (0 outside it). Both ends narrow
## with a smoothstep, so the shore never moves faster than the banks may.
static func island_half_at(isl: Dictionary, progress: float) -> float:
	var p0: float = isl["p0"]
	var p1: float = isl["p1"]
	if progress <= p0 or progress >= p1:
		return 0.0
	var t := clampf(minf(progress - p0, p1 - progress) / maxf(1.0, float(isl["taper"])), 0.0, 1.0)
	return float(isl["hw"]) * t * t * (3.0 - 2.0 * t)


## Islands overlapping the progress range [a, b].
func islands_between(a: float, b: float) -> Array:
	var out := []
	for isl in islands:
		if float(isl["p1"]) >= a and float(isl["p0"]) <= b:
			out.append(isl)
	return out


## Land spans of islands at a progress, as Vector2(x0, x1).
func island_spans(progress: float) -> Array:
	var out := []
	for isl in islands:
		var w := island_half_at(isl, progress)
		if w > 0.0:
			out.append(Vector2(float(isl["x"]) - w, float(isl["x"]) + w))
	return out


## Open water at a progress, as Vector2(x0, x1) spans from left to right:
## the river between its banks, split by any islands.
func water_spans(progress: float) -> Array:
	var l := left_bank(progress)
	var r := right_bank(progress)
	var land := island_spans(progress)
	if land.is_empty():
		return [Vector2(l, r)]
	land.sort_custom(func(a, b): return a.x < b.x)
	var out := []
	var x := l
	for s in land:
		if s.x > x:
			out.append(Vector2(x, minf(s.x, r)))
		x = maxf(x, s.y)
	if x < r:
		out.append(Vector2(x, r))
	return out


## The water span at a progress that contains x, or the nearest one.
func span_at(progress: float, x: float) -> Vector2:
	var best := Vector2(left_bank(progress), right_bank(progress))
	var best_d := INF
	for s in water_spans(progress):
		var d := 0.0 if (x >= s.x and x <= s.y) else minf(absf(x - s.x), absf(x - s.y))
		if d < best_d:
			best_d = d
			best = s
	return best


## True if the horizontal range [x0, x1] at a progress touches island land.
func hits_island(progress: float, x0: float, x1: float) -> bool:
	for s in island_spans(progress):
		if x1 > s.x and x0 < s.y:
			return true
	return false


## Geometry checks used by the generator and the tests.
func validate(max_bank_slope: float, min_half_width: float, bank_margin: float) -> Dictionary:
	var worst_slope := 0.0
	var narrowest := INF
	var min_margin := INF
	for i in centers.size():
		var c := centers[i]
		var hw := half_widths[i]
		narrowest = minf(narrowest, hw)
		min_margin = minf(min_margin, minf(c - hw, VIEW_WIDTH - (c + hw)))
		if i > 0:
			var dl := absf((c - hw) - (centers[i - 1] - half_widths[i - 1]))
			var dr := absf((c + hw) - (centers[i - 1] + half_widths[i - 1]))
			worst_slope = maxf(worst_slope, maxf(dl, dr) / SAMPLE_STEP)
	# Islands: each channel beside one stays at least as wide as the
	# narrowest river allowed, and the island shore is no steeper than a bank.
	var narrowest_channel := INF
	var worst_island_slope := 0.0
	for isl in islands:
		var p := float(isl["p0"])
		while p <= float(isl["p1"]):
			for s in water_spans(p):
				narrowest_channel = minf(narrowest_channel, s.y - s.x)
			p += SAMPLE_STEP
		worst_island_slope = maxf(worst_island_slope, 1.5 * float(isl["hw"]) / maxf(1.0, float(isl["taper"])))
	var ok := worst_slope <= max_bank_slope + 0.001 and narrowest >= min_half_width - 0.001 and min_margin >= bank_margin - 0.001
	if not islands.is_empty():
		ok = ok and narrowest_channel >= 2.0 * min_half_width - 0.001 and worst_island_slope <= max_bank_slope + 0.001
	return {
		"ok": ok,
		"worst_bank_slope": worst_slope,
		"narrowest_half_width": narrowest,
		"min_bank_margin": min_margin,
		"samples": centers.size(),
		"islands": islands.size(),
		"narrowest_channel": narrowest_channel,
	}
