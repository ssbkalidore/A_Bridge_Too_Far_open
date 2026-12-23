extends RefCounted
## Builds river geometry from a CourseDefinition using a local seeded RNG.
## Courses are assembled from controllable segments (GDD section 15), each
## stretched so no bank moves faster than max_bank_slope, which keeps every
## bend flyable at top speed.

const RiverGeometry = preload("res://scripts/generation/river_geometry.gd")
const CourseDefinition = preload("res://scripts/gameplay/course_definition.gd")

const VIEW_CENTER := 160.0
## A site is approached once it is this close (longer than any ordinary
## segment can run, so a segment never runs into a site).
const SITE_LEAD := 1800.0
const SITE_EASE_SLACK := 48.0
## Flat river held either side of a wooden bridge.
const BRIDGE_CLEARANCE := 220.0
## Flat river held before and after an island.
const ISLAND_CLEARANCE := 120.0


static func generate(def: CourseDefinition) -> RiverGeometry:
	var rng := RandomNumberGenerator.new()
	rng.seed = def.course_seed
	var step := RiverGeometry.SAMPLE_STEP
	var n := int(ceil(def.length_px / step)) + 1
	var centers := PackedFloat32Array()
	var halves := PackedFloat32Array()
	centers.resize(n)
	halves.resize(n)

	var c := VIEW_CENTER
	var hw := def.launch_half_width
	var i := 0

	# 1. Safe launch stretch: straight and wide.
	var launch_n := mini(n, int(def.launch_length_px / step))
	while i < launch_n:
		centers[i] = c
		halves[i] = hw
		i += 1

	# 2. Seeded segments up to the final approach, shaped around authored
	#    sites (wooden bridges, the narrows).
	var approach_start := clampi(int((def.final_bridge_progress - def.final_approach_px) / step), i, n)
	var last_side := 1.0
	var site_idx := 0
	while i < approach_start:
		# An authored site coming up: ease into its shape so the river is
		# already settled when the site starts, then hold it through the site.
		if site_idx < def.sites.size():
			var site: Dictionary = def.sites[site_idx]
			var region := _site_region(site)
			var gap: float = region.x - float(i) * step
			if gap < SITE_LEAD:
				var site_hw := maxf(float(site.get("half_width", 90.0)), def.min_half_width)
				var site_c := _clamp_center(c, site_hw, def.bank_margin)
				if gap > step:
					i = _ease_run(centers, halves, i, approach_start, c, hw, site_c, site_hw, gap - SITE_EASE_SLACK, def.max_bank_slope)
				var hold_end := mini(approach_start, int(ceil(region.y / step)) + 1)
				while i < hold_end:
					centers[i] = site_c
					halves[i] = site_hw
					i += 1
				c = site_c
				hw = site_hw
				site_idx += 1
				continue
		var weights: Dictionary = def.segment_weights
		if not def.sections.is_empty():
			weights = def.section_at(float(i) * step).get("weights", def.segment_weights)
		var seg := _pick_segment(rng, weights)
		var target_c := c
		var target_hw := hw
		var seg_len := 400.0
		match seg:
			"straight":
				target_hw = rng.randf_range(70.0, 110.0)
				target_c = c + rng.randf_range(-12.0, 12.0)
				seg_len = rng.randf_range(300.0, 600.0)
			"meander":
				last_side = -1.0 if rng.randf() < 0.5 else 1.0
				target_hw = rng.randf_range(55.0, 95.0)
				target_c = VIEW_CENTER + last_side * rng.randf_range(30.0, 90.0)
				seg_len = rng.randf_range(400.0, 800.0)
			"s_curve":
				last_side = -last_side
				target_hw = rng.randf_range(55.0, 85.0)
				target_c = VIEW_CENTER + last_side * rng.randf_range(50.0, 95.0)
				seg_len = rng.randf_range(350.0, 600.0)
			"narrow":
				target_hw = rng.randf_range(def.min_half_width, def.min_half_width + 12.0)
				target_c = c + rng.randf_range(-20.0, 20.0)
				seg_len = rng.randf_range(250.0, 450.0)
			# Milestone 5 segment types (Green Valley never picks these).
			"long_straight":
				# Wide, fast canyon straight: tempting to open the throttle.
				target_hw = rng.randf_range(80.0, 112.0)
				target_c = c + rng.randf_range(-10.0, 10.0)
				seg_len = rng.randf_range(900.0, 1500.0)
			"sharp_bend":
				# A sudden swing to the far side, as steep as the banks may
				# move (the ease run stretches it just enough).
				last_side = -last_side
				target_hw = rng.randf_range(50.0, 68.0)
				target_c = VIEW_CENTER + last_side * rng.randf_range(65.0, 100.0)
				seg_len = 40.0
			"wide":
				# Open water, room for floes and patrol lanes.
				target_hw = rng.randf_range(105.0, 132.0)
				target_c = c + rng.randf_range(-16.0, 16.0)
				seg_len = rng.randf_range(400.0, 700.0)
		target_hw = maxf(target_hw, def.min_half_width)
		target_c = _clamp_center(target_c, target_hw, def.bank_margin)
		i = _ease_run(centers, halves, i, approach_start, c, hw, target_c, target_hw, seg_len, def.max_bank_slope)
		c = centers[i - 1]
		hw = halves[i - 1]

	# 3. Final approach: ease to a wide centred channel, then hold it through
	#    the bridge and to the end of the course.
	var target_c2 := VIEW_CENTER
	var target_hw2 := def.approach_half_width
	i = _ease_run(centers, halves, i, n, c, hw, target_c2, target_hw2, def.final_approach_px * 0.5, def.max_bank_slope)
	while i < n:
		centers[i] = target_c2
		halves[i] = target_hw2
		i += 1

	# Round so the hash is stable across CPUs.
	for k in n:
		centers[k] = snappedf(centers[k], 0.25)
		halves[k] = snappedf(halves[k], 0.25)

	var geo := RiverGeometry.new()
	geo.centers = centers
	geo.half_widths = halves
	geo.length_px = def.length_px
	_add_islands(geo, def)
	return geo


## Islands from "island" sites. The river is held flat and wide through the
## site; the island sits `offset` px from the river's centre (positive is
## right), so the two channels can differ in width.
static func _add_islands(geo: RiverGeometry, def: CourseDefinition) -> void:
	for site in def.sites:
		if String(site.get("type", "")) != "island":
			continue
		var p := float(site.get("progress", 0.0))
		var ln := float(site.get("length", 400.0))
		var ihw := float(site.get("island_hw", 20.0))
		var mid := p + ln * 0.5
		geo.islands.append({
			"p0": snappedf(p, 0.25),
			"p1": snappedf(p + ln, 0.25),
			"x": snappedf(geo.center_at(mid) + float(site.get("offset", 0.0)), 0.25),
			"hw": snappedf(ihw, 0.25),
			# Ends narrow gently enough to stay under the bank slope limit.
			"taper": snappedf(minf(ln * 0.5, ceilf(1.65 * ihw / maxf(def.max_bank_slope, 0.05))), 0.25),
		})


## Writes samples easing from (c0, hw0) to (c1, hw1) with smoothstep. The run
## is lengthened until the steepest bank movement stays under max_slope.
## Returns the next free index.
static func _ease_run(centers: PackedFloat32Array, halves: PackedFloat32Array, start: int, stop: int,
		c0: float, hw0: float, c1: float, hw1: float, length: float, max_slope: float) -> int:
	var step := 16.0
	var bank_delta := maxf(absf((c1 - hw1) - (c0 - hw0)), absf((c1 + hw1) - (c0 + hw0)))
	# Smoothstep peaks at 1.5x the average slope; keep a 10% safety margin.
	var min_len := 1.65 * bank_delta / maxf(max_slope, 0.05)
	var seg_n := maxi(1, int(ceil(maxf(length, min_len) / step)))
	var i := start
	for k in seg_n:
		if i >= stop:
			break
		var t := float(k + 1) / float(seg_n)
		var s := t * t * (3.0 - 2.0 * t)
		centers[i] = lerpf(c0, c1, s)
		halves[i] = lerpf(hw0, hw1, s)
		i += 1
	return i


static func _clamp_center(c: float, hw: float, margin: float) -> float:
	return clampf(c, margin + hw, RiverGeometry.VIEW_WIDTH - margin - hw)


static func _pick_segment(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var total := 0.0
	var keys := weights.keys()
	keys.sort()
	for k in keys:
		total += float(weights[k])
	var roll := rng.randf() * total
	for k in keys:
		roll -= float(weights[k])
		if roll <= 0.0:
			return String(k)
	return String(keys[keys.size() - 1])


## Progress range [start, end] a site needs held flat.
static func _site_region(site: Dictionary) -> Vector2:
	var p := float(site.get("progress", 0.0))
	match String(site.get("type", "")):
		"bridge":
			return Vector2(p - BRIDGE_CLEARANCE, p + BRIDGE_CLEARANCE)
		"narrows", "reach":
			return Vector2(p, p + float(site.get("length", 500.0)))
		"island":
			# Settled before the island starts and after it ends.
			return Vector2(p - ISLAND_CLEARANCE, p + float(site.get("length", 400.0)) + ISLAND_CLEARANCE)
		"ruin":
			return Vector2(p - BRIDGE_CLEARANCE, p + BRIDGE_CLEARANCE)
	return Vector2(p, p)
