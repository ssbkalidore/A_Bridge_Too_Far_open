extends RefCounted
## Builds a RunWorld's contents once, when it enters the tree (0.26.6:
## moved out of run_world.gd): every encounter in the course (boats,
## helicopters, gunboats, barges, jets, shore guns, power-up pods, floes,
## piers, vents, sandbars, rapids), the fuel pads, the wooden bridges with
## their AA guns and gunships, the final-bridge gunboat, the broken bridges
## and the island props.

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const RiverGeometry = preload("res://scripts/generation/river_geometry.gd")
const Entity = preload("res://scripts/gameplay/run_entity.gd")

## The world being built.
var rw: RunWorld


func _init(world: RunWorld) -> void:
	rw = world


func build() -> void:
	for idx in rw.course.encounters.size():
		var d: Dictionary = rw.course.encounters[idx]
		var kind := String(d.get("type", "boat"))
		if kind in ["fighter", "gun", "barge", "floe", "pier", "vent", "sandbar"]:
			_build_m5_entity(idx, d)
			continue
		if kind == "powerup":
			_build_powerup(idx, d)
			continue
		if kind == "rapids":
			var rp := float(d.get("progress", 0.0))
			rw.rapids.append({"p0": rp, "p1": rp + float(d.get("length", 300.0)), "push": float(d.get("push", 40.0)), "announced": false})
			continue
		if kind != "boat" and kind != "heli" and kind != "gunboat":
			continue
		var e := Entity.new()
		e.id = "%s_%d" % [kind, idx]
		e.kind = kind
		e.spawn_progress = float(d.get("progress", 0.0))
		e.dir = 1.0 if float(d.get("dir", 1.0)) >= 0.0 else -1.0
		var lane := clampf(float(d.get("lane", 0.0)), -1.0, 1.0)
		var hw := rw.geo.half_width_at(e.spawn_progress)
		if kind == "heli":
			e.half = Vector2(6, 7)
			e.sway = float(d.get("sway", 24.0))
			e.spawn_x = rw.geo.center_at(e.spawn_progress) + lane * maxf(0.0, hw - e.half.x - e.sway - 4.0)
			e.spawn_x = float(d.get("x", e.spawn_x))
			e.score = rw.tuning.heli_score
			e.sprite = rw._make_sprite("heli", rw.Z_AIR)
			e.rotor = Sprite2D.new()
			e.rotor.texture = Sprites.get_tex("rotor_0")
			e.rotor.centered = false
			e.rotor.offset = Vector2(-12, -12)
			e.rotor.position = Vector2(0, 1)
			e.sprite.add_child(e.rotor)
			e.shadow = Sprite2D.new()
			e.shadow.texture = Sprites.get_tex("heli_shadow")
			e.shadow.centered = false
			e.shadow.offset = e.sprite.offset
			e.shadow.position = rw.HELI_SHADOW_OFFSET
			e.shadow.z_as_relative = false
			e.shadow.z_index = rw.Z_SHADOW
			e.sprite.add_child(e.shadow)
		elif kind == "gunboat":
			# 0.9.0: armed gunboat with a turret that aims. 0.9.1: five hits
			# to sink, and it always heads upriver (whatever the course
			# says) until it nears the final bridge.
			e.half = Vector2(15, 5)
			e.spawn_x = rw.geo.center_at(e.spawn_progress) + lane * maxf(0.0, hw - e.half.x - 6.0)
			e.spawn_x = float(d.get("x", e.spawn_x))
			e.base_speed = rw.tuning.gunboat_speed * float(d.get("speed", 1.0))
			_setup_travel(e, d, lane, rw.tuning.gunboat_speed * rw.TRAVEL_SPEED_BOAT * rw.tuning.gunboat_upriver_scale * float(d.get("speed", 1.0)))
			e.vmove0 = 1.0
			e.travel0 = maxf(0.0, rw.course.final_bridge_progress - rw.GUNBOAT_BRIDGE_STOP - e.spawn_progress)
			e.score = rw.tuning.gunboat_score
			e.sprite = rw._make_sprite("gunboat", rw.Z_ENEMY)
			e.wake = Sprite2D.new()
			e.wake.texture = Sprites.get_tex("wake_a")
			e.wake.centered = false
			e.wake.offset = Vector2(-3, -2)
			e.sprite.add_child(e.wake)
			e.turret = Sprite2D.new()
			e.turret.texture = Sprites.get_tex("gunboat_turret")
			e.turret.centered = false
			e.turret.offset = Vector2(-4, -4)
			e.turret.position = Vector2(rw.GUNBOAT_TURRET_DX, 0)
			e.sprite.add_child(e.turret)
		else:
			e.half = Vector2(10, 4)
			e.spawn_x = rw.geo.center_at(e.spawn_progress) + lane * maxf(0.0, hw - e.half.x - 4.0)
			e.spawn_x = float(d.get("x", e.spawn_x))
			e.base_speed = rw.tuning.boat_speed * float(d.get("speed", 1.0))
			_setup_travel(e, d, lane, rw.tuning.boat_speed * rw.TRAVEL_SPEED_BOAT * float(d.get("speed", 1.0)))
			e.score = rw.tuning.boat_score
			e.sprite = rw._make_sprite("boat", rw.Z_ENEMY)
			e.wake = Sprite2D.new()
			e.wake.texture = Sprites.get_tex("wake_a")
			e.wake.centered = false
			e.wake.offset = Vector2(-3, -2)
			e.sprite.add_child(e.wake)
		rw._reset_entity(e)
		rw.enemies.append(e)
	var sites := rw.course.bridge_sites()
	for idx in sites.size():
		var p := float(sites[idx].get("progress", 0.0))
		var wb := Entity.new()
		wb.id = "bridge_%d" % idx
		wb.kind = "bridge"
		wb.spawn_progress = p
		wb.hp = rw.tuning.wood_bridge_hp
		wb.score = rw.tuning.wood_bridge_score
		wb.deck_l = roundf(rw.geo.left_bank(p))
		wb.deck_r = roundf(rw.geo.right_bank(p))
		wb.pos = Vector2((wb.deck_l + wb.deck_r) * 0.5, -p)
		wb.half = Vector2((wb.deck_r - wb.deck_l) * 0.5, rw.WOOD_BRIDGE_HALF_H)
		# Two stone towers stand in the water; fly through one of the three gaps.
		for f in [1.0 / 3.0, 2.0 / 3.0]:
			var tx := roundf(lerpf(wb.deck_l, wb.deck_r, f))
			wb.towers.append(Rect2(tx - 4.0, -p - 9.0, 8.0, 18.0))
		rw.bridges.append(wb)
		# 0.9.0: an anti-aircraft gun on each tower fires down the river at
		# the plane as it comes up to the bridge. The two take turns.
		for k in 2:
			var aa := Entity.new()
			aa.id = "aa_%d_%d" % [idx, k]
			aa.kind = "aa"
			aa.spawn_progress = p
			aa.spawn_x = wb.towers[k].get_center().x
			aa.half = Vector2(5, 5)
			aa.score = rw.tuning.aa_score
			aa.delay0 = rw.tuning.aa_first_shot + k * rw.tuning.aa_fire_interval * 0.5
			aa.sprite = rw._make_sprite("aa_gun", rw.Z_ENEMY)
			rw._reset_entity(aa)
			rw.enemies.append(aa)
		_build_gunships(idx, p)
	_build_boss()
	for idx in rw.course.fuel_gates.size():
		var d: Dictionary = rw.course.fuel_gates[idx]
		var g := Entity.new()
		g.id = "fuel_%d" % idx
		g.kind = "fuel"
		g.half = Vector2(7, 11)  # upright pad, 14 x 23 sprite
		g.spawn_progress = float(d.get("progress", 0.0))
		var lane := clampf(float(d.get("lane", 0.0)), -1.0, 1.0)
		var hw := rw.geo.half_width_at(g.spawn_progress)
		g.spawn_x = rw.geo.center_at(g.spawn_progress) + lane * maxf(0.0, hw - g.half.x - 6.0)
		g.spawn_x = float(d.get("x", g.spawn_x))
		g.pos = Vector2(g.spawn_x, -g.spawn_progress)
		g.sprite = rw._make_sprite("fuel_gate", rw.Z_GATE)
		g.sprite.visible = false
		rw.fuel_gates.append(g)
	# Broken bridges: a solid stub from each bank, fly through the gap.
	for idx in rw.course.sites.size():
		var site: Dictionary = rw.course.sites[idx]
		if String(site.get("type", "")) != "ruin":
			continue
		var p := float(site.get("progress", 0.0))
		var r := Entity.new()
		r.id = "ruin_%d" % idx
		r.kind = "ruin"
		r.spawn_progress = p
		var l := roundf(rw.geo.left_bank(p))
		var rr := roundf(rw.geo.right_bank(p))
		var gap_w := float(site.get("gap_w", 64.0))
		var gc := roundf(lerpf(l + gap_w * 0.5 + 10.0, rr - gap_w * 0.5 - 10.0, (clampf(float(site.get("gap", 0.0)), -1.0, 1.0) + 1.0) * 0.5))
		r.deck_l = gc - roundf(gap_w * 0.5)
		r.deck_r = gc + roundf(gap_w * 0.5)
		r.pos = Vector2(gc, -p)
		r.towers.append(Rect2(l - 8.0, -p - rw.RUIN_HALF_H, r.deck_l - l + 8.0, rw.RUIN_HALF_H * 2.0))
		r.towers.append(Rect2(r.deck_r, -p - rw.RUIN_HALF_H, rr + 8.0 - r.deck_r, rw.RUIN_HALF_H * 2.0))
		rw.solids.append(r)
	_place_island_props()



## 0.13.0: helicopter gunships guarding a lesser (wooden) bridge at
## `p`: one on Easy and Normal, two on Hard (0.26.0: 0.3 nm apart, the
## first one met waiting and holding that much further down the river,
## each in mid-river and keeping its own timing). Never at the
## final bridge, which has its gunboat.
func _build_gunships(idx: int, p: float) -> void:
	var n := maxi(0, rw.tuning.gunships_per_bridge)
	for k in n:
		var e := Entity.new()
		e.id = "gunship_%d_%d" % [idx, k]
		e.kind = "gunship"
		e.half = Vector2(10, 9)
		e.bridge_p = p
		# 0.26.0: with two (Hard) they no longer wait side by side: the
		# first (k = 0) waits and holds gunship_stagger px (0.3 nm) further
		# down the river, so it shows up and is fought before the second.
		var off := (n - 1 - k) * rw.tuning.gunship_stagger
		e.hold_p = p - rw.tuning.gunship_hold_gap - off
		e.spawn_progress = maxf(0.0, p - rw.tuning.gunship_start_gap - off)
		var lane := 0.0
		var hw := rw.geo.half_width_at(e.spawn_progress)
		e.spawn_x = rw.geo.center_at(e.spawn_progress) + lane * maxf(0.0, hw - e.half.x - 8.0)
		e.dir = -1.0 if k % 2 == 0 else 1.0
		e.delay0 = 0.0
		e.score = rw.tuning.gunship_score
		e.sprite = rw._make_sprite("gunship", rw.Z_AIR)
		e.rotor = Sprite2D.new()
		e.rotor.texture = Sprites.get_tex("gunship_rotor_0")
		e.rotor.centered = false
		e.rotor.offset = Vector2(-16, -16)
		e.rotor.position = Vector2(0, -1)
		e.sprite.add_child(e.rotor)
		e.shadow = Sprite2D.new()
		e.shadow.texture = Sprites.get_tex("gunship_shadow")
		e.shadow.centered = false
		e.shadow.offset = e.sprite.offset
		e.shadow.position = rw.GUNSHIP_SHADOW_OFFSET
		e.shadow.z_as_relative = false
		e.shadow.z_index = rw.Z_SHADOW
		e.sprite.add_child(e.shadow)
		rw._reset_entity(e)
		rw.enemies.append(e)



## 0.10.0: one big gunboat guards every final bridge. It patrols straight
## across the river, bank to bank, boss_gap px in front of the bridge, side
## on (a big target, boss_hp hits), firing shells from its two turrets in
## turn while the plane comes up to it. Sink it, or time a pass round it:
## it blocks shots at the bridge while it is in the way, and flying into it
## costs a life (it is not sunk by that). The same on every difficulty.
func _build_boss() -> void:
	var e := Entity.new()
	e.id = "boss"
	e.kind = "boss"
	e.spawn_progress = rw.course.final_bridge_progress - rw.tuning.boss_gap
	e.spawn_x = rw.geo.center_at(e.spawn_progress)
	e.half = rw.BOSS_HALF
	e.base_speed = rw.tuning.boss_speed
	e.dir = 1.0 if rw.course.course_seed % 2 == 0 else -1.0
	e.score = rw.tuning.boss_score
	e.sprite = rw._make_sprite("boss_gunboat", rw.Z_ENEMY)
	e.wake = Sprite2D.new()
	e.wake.texture = Sprites.get_tex("wake_a")
	e.wake.centered = false
	e.wake.offset = Vector2(-3, -2)
	e.sprite.add_child(e.wake)
	for k in 2:
		var t := Sprite2D.new()
		t.texture = Sprites.get_tex("gunboat_turret")
		t.centered = false
		t.offset = Vector2(-4, -4)
		t.position = Vector2(rw.BOSS_TURRETS[k], 0)
		e.sprite.add_child(t)
		if k == 0:
			e.turret = t
		else:
			e.turret2 = t
	rw._reset_entity(e)
	rw.enemies.append(e)



## 0.9.0: a power-up pod floating on the river; fly into it to collect.
func _build_powerup(idx: int, d: Dictionary) -> void:
	var e := Entity.new()
	e.id = "pow_%d" % idx
	e.kind = "powerup"
	e.pkind = String(d.get("kind", "spread"))
	if not (e.pkind in rw.POWERUP_KINDS):
		e.pkind = "spread"
	e.half = Vector2(7, 7)
	e.spawn_progress = float(d.get("progress", 0.0))
	var lane := clampf(float(d.get("lane", 0.0)), -1.0, 1.0)
	var hw := rw.geo.half_width_at(e.spawn_progress)
	e.spawn_x = rw.geo.center_at(e.spawn_progress) + lane * maxf(0.0, hw - e.half.x - 10.0)
	e.spawn_x = float(d.get("x", e.spawn_x))
	e.pos = Vector2(e.spawn_x, -e.spawn_progress)
	e.sprite = rw._make_sprite("pow_" + e.pkind, rw.Z_GATE)
	e.sprite.visible = false
	rw.powerups.append(e)



## Upriver / downriver travel for a boat or barge (encounter "move": "up"
## or "down", "travel" px; anything else cruises side to side).
func _setup_travel(e: Entity, d: Dictionary, lane: float, speed: float) -> void:
	var mv := String(d.get("move", "across"))
	e.lane = lane
	e.vmove0 = 1.0 if mv == "up" else (-1.0 if mv == "down" else 0.0)
	e.travel0 = float(d.get("travel", 500.0)) if e.vmove0 != 0.0 else 0.0
	e.vspeed = speed



## Fighters, shore guns, barges, ice floes and piers (Milestone 5).
func _build_m5_entity(idx: int, d: Dictionary) -> void:
	var kind := String(d.get("type", ""))
	var e := Entity.new()
	e.id = "%s_%d" % [kind, idx]
	e.kind = kind
	e.spawn_progress = float(d.get("progress", 0.0))
	var p := e.spawn_progress
	var lane := clampf(float(d.get("lane", 0.0)), -1.0, 1.0)
	var hw := rw.geo.half_width_at(p)
	match kind:
		"fighter":
			e.half = Vector2(8, 6)
			e.dir = signf(float(d.get("dir", 0.0)))
			e.score = rw.tuning.fighter_score
			if e.dir == 0.0:
				e.spawn_x = rw.geo.center_at(p) + lane * maxf(0.0, hw - 20.0)
			else:
				# Crossing jets enter from the side they fly away from.
				e.spawn_x = -14.0 if e.dir > 0.0 else rw.VIEW_W + 14.0
			e.sprite = rw._make_sprite("fighter", rw.Z_AIR)
			e.shadow = Sprite2D.new()
			e.shadow.texture = Sprites.get_tex("fighter_shadow")
			e.shadow.centered = false
			e.shadow.offset = e.sprite.offset
			e.shadow.position = rw.FIGHTER_SHADOW_OFFSET
			e.shadow.z_as_relative = false
			e.shadow.z_index = rw.Z_SHADOW
			e.sprite.add_child(e.shadow)
		"gun":
			e.side = -1.0 if float(d.get("side", -1.0)) < 0.0 else 1.0
			e.half = Vector2(6, 6)
			e.score = rw.tuning.gun_score
			# The bunker stands at the water's edge, reaching about 13 px into
			# the river so the cannon can hit it.
			e.spawn_x = roundf(rw.geo.left_bank(p) + 6.0) if e.side < 0.0 else roundf(rw.geo.right_bank(p) - 6.0)
			e.sprite = rw._make_sprite("gun", rw.Z_ENEMY)
		"barge":
			e.half = Vector2(19, 5)
			e.hp = rw.tuning.barge_hp
			e.score = rw.tuning.barge_score
			e.dir = 1.0 if float(d.get("dir", 1.0)) >= 0.0 else -1.0
			e.base_speed = rw.tuning.barge_speed
			_setup_travel(e, d, lane, rw.tuning.barge_speed * rw.TRAVEL_SPEED_BARGE)
			e.spawn_x = rw.geo.center_at(p) + lane * maxf(0.0, hw - e.half.x - 6.0)
			e.spawn_x = float(d.get("x", e.spawn_x))
			e.sprite = rw._make_sprite("barge", rw.Z_ENEMY)
			e.wake = Sprite2D.new()
			e.wake.texture = Sprites.get_tex("wake_a")
			e.wake.centered = false
			e.wake.offset = Vector2(-3, -2)
			e.sprite.add_child(e.wake)
		"floe", "sandbar":
			e.size = clampi(int(d.get("size", 1)), 0, 2)
			e.half = rw.FLOE_HALF[e.size] if kind == "floe" else rw.SANDBAR_HALF[e.size]
			var fx := rw.geo.center_at(p) + lane * maxf(0.0, hw - e.half.x - 8.0)
			fx = float(d.get("x", fx))
			e.pos = Vector2(roundf(fx), -p)
			e.towers.append(Rect2(e.pos - e.half, e.half * 2.0))
			rw.solids.append(e)
			return
		"vent":
			e.half = rw.VENT_HALF
			var vx := rw.geo.center_at(p) + lane * maxf(0.0, hw - e.half.x - 10.0)
			vx = float(d.get("x", vx))
			e.pos = Vector2(roundf(vx), -p)
			# Where in its cycle the vent starts: from the course data, else
			# spread by its place in the list.
			e.fire_t = float(d.get("phase", fmod(float(idx) * 1.37, rw.VENT_CYCLE)))
			e.towers.append(Rect2(e.pos - e.half, e.half * 2.0))
			rw.solids.append(e)
			return
		"pier":
			e.side = -1.0 if float(d.get("side", -1.0)) < 0.0 else 1.0
			e.length = float(d.get("length", 40.0))
			var bank := roundf(rw.geo.left_bank(p)) if e.side < 0.0 else roundf(rw.geo.right_bank(p))
			var tip := bank - e.side * e.length
			e.deck_l = minf(bank, tip) - (12.0 if e.side < 0.0 else 0.0)
			e.deck_r = maxf(bank, tip) + (12.0 if e.side > 0.0 else 0.0)
			e.pos = Vector2(tip, -p)
			e.towers.append(Rect2(e.deck_l, -p - rw.PIER_HALF_H, e.deck_r - e.deck_l, rw.PIER_HALF_H * 2.0))
			rw.solids.append(e)
			return
	rw._reset_entity(e)
	rw.enemies.append(e)



## Trees, reeds and rocks on islands big enough to hold them.
func _place_island_props() -> void:
	if rw.geo.islands.is_empty():
		return
	var names: Array = rw.biome.island.get("props", [])
	if names.is_empty():
		return
	for ii in rw.geo.islands.size():
		var isl: Dictionary = rw.geo.islands[ii]
		var p := float(isl["p0"]) + 20.0
		var k := 0
		while p < float(isl["p1"]) - 30.0:
			var h := rw._hash(ii * 7919 + k * 104729 + 31)
			var reg := Sprites.region(String(names[h % names.size()]))
			var w := minf(RiverGeometry.island_half_at(isl, p), RiverGeometry.island_half_at(isl, p + reg.size.y))
			var room := 2.0 * w - 2.0 * rw.BANK_CLEAR - reg.size.x
			if room >= 0.0:
				var x := float(isl["x"]) - w + rw.BANK_CLEAR + float((h >> 8) % 1000) / 1000.0 * room
				rw.island_props.append([roundf(x), roundf(-p - reg.size.y), reg])
			p += 18.0 + float((h >> 4) % 22)
			k += 1
