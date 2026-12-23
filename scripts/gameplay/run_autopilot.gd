extends RefCounted
## The simple pilot used by the benchmark, the title screen demo and the
## tests (0.26.3: moved out of run_world.gd, which calls it from
## autopilot_input). It follows the river, dodges boats, helicopters and
## their shots, threads the gaps in bridges, flies through fuel pads, and
## sweeps the throttle between both extremes (or holds the world's
## `hold_throttle` when it is 0..1).

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const Entity = preload("res://scripts/gameplay/run_entity.gd")

## The world it flies.
var w: RunWorld

var _ap_dodge_until := -1.0
var _ap_dodge_dx := 0.0


func _init(world: RunWorld) -> void:
	w = world


func input(t: float) -> Dictionary:
	var me := w.state.lateral_x
	var target := _ap_channel_target(me)
	var fire := true
	var gate_d := INF
	for g in w.fuel_gates:
		var ahead := -g.pos.y - w.state.world_progress
		if g.active and g.alive and not g.used and ahead > 0.0 and ahead < 160.0 and absf(g.pos.x - me) < gate_d:
			if not w.geo.islands.is_empty() and absf(g.pos.x - target) > 50.0:
				continue  # the pad in the other channel
			gate_d = absf(g.pos.x - me)
			target = g.pos.x
			fire = false
	if gate_d == INF:
		# 0.9.0: pick up a power-up just ahead (when no fuel pad is wanted).
		for pu in w.powerups:
			var ahead := -pu.pos.y - w.state.world_progress
			if pu.active and not pu.used and ahead > 0.0 and ahead < 160.0 and absf(pu.pos.x - me) < 70.0:
				if not w.geo.islands.is_empty() and absf(pu.pos.x - target) > 50.0:
					continue
				target = pu.pos.x
				break
	for g in w.fuel_gates:
		# Never shoot a fuel pad that is lined up further ahead.
		var ahead := -g.pos.y - w.state.world_progress
		if g.alive and not g.used and ahead > 0.0 and ahead < 300.0 and absf(g.pos.x - me) < 12.0:
			fire = false
	# 0.9.1: steering round something close wins over lining up a shot on
	# something further off (a long gunboat beside us mattered more once it
	# took five hits).
	var avoid := NAN
	var lined_up := false
	for e in w.enemies:
		if not (e.active and e.alive) or e.kind == "fighter":
			continue
		var ahead := -e.pos.y - w.state.world_progress
		if e.kind == "aa":
			continue  # on a bridge tower: the gap logic below handles it
		if e.kind == "boss":
			var b_avoid := _ap_boss(e, ahead, me)
			if not is_nan(b_avoid):
				avoid = b_avoid
			continue
		if e.kind == "gunship" and ahead > 90.0 and ahead < 260.0 and e.mode != 2:
			# 0.13.0: line up under a gunship between its passes and shoot it.
			if absf(e.pos.x - me) < 70.0:
				target = e.pos.x
				lined_up = true
			continue
		if e.kind == "gunship" and e.mode == 2 and ahead > 0.0:
			# Get out of the strip it is raking.
			var half_w := w.tuning.gunship_pass_width * 0.5 + 12.0
			var centre := e.strafe_to - e.dir * w.tuning.gunship_pass_width * 0.5
			if absf(me - centre) < half_w:
				var sp := w.geo.span_at(w.state.world_progress, me)
				var left_room := (centre - half_w) - sp.x
				var right_room := sp.y - (centre + half_w)
				avoid = centre - half_w - 4.0 if left_room > right_room else centre + half_w + 4.0
			continue
		var reach := 26.0 if e.kind == "boat" else (e.half.x + 16.0 if e.kind == "barge" or e.kind == "gunboat" else 22.0 + e.sway)
		if (e.kind == "boat" and ahead > 55.0 and ahead < 150.0) or (e.kind == "gunboat" and ahead > 130.0 and ahead < 230.0 and not _ap_blocked(e, ahead)):
			# Line up on where the boat will be and shoot it first.
			var tb := (ahead - 20.0) / (w.current_speed() + w.tuning.bullet_speed)
			var aim := clampf(e.pos.x + e.vel.x * tb, w.geo.span_at(-e.pos.y, e.pos.x).x + 8.0, w.geo.span_at(-e.pos.y, e.pos.x).y - 8.0)
			if absf(aim - me) < 40.0:
				target = aim
				lined_up = true
				continue
		# 0.9.1: gunboats are long and take five hits, so give them more room.
		var near_top := 160.0 if e.kind == "gunboat" else 120.0
		if ahead > -10.0 - e.half.y and ahead < near_top and absf(e.pos.x - me) < reach:
			var span := w.geo.span_at(-e.pos.y, e.pos.x)
			var lb := span.x
			var rb := span.y
			if e.kind == "heli" or e.kind == "gun":
				# Pass on the side of the river away from the hover spot.
				avoid = (lb + e.spawn_x - e.sway) * 0.5 if e.spawn_x - lb > rb - e.spawn_x else (rb + e.spawn_x + e.sway) * 0.5
			elif e.kind == "barge" or e.kind == "gunboat":
				avoid = (lb + e.pos.x - e.half.x) * 0.5 if e.pos.x - lb > rb - e.pos.x else (rb + e.pos.x + e.half.x) * 0.5
			elif e.pos.x - lb > rb - e.pos.x:
				avoid = (lb + e.pos.x) * 0.5
			else:
				avoid = (rb + e.pos.x) * 0.5
	if not is_nan(avoid):
		target = avoid
		lined_up = false
	for wb in w.bridges:
		var ahead := wb.spawn_progress - w.state.world_progress
		if ahead > -12.0 and ahead < 260.0:
			# Head for the middle of the gap nearest to where we are.
			var edges := [wb.deck_l, wb.towers[0].position.x, wb.towers[0].end.x, wb.towers[1].position.x, wb.towers[1].end.x, wb.deck_r]
			var best := target
			var best_d := INF
			for k in 3:
				var gc: float = (edges[k * 2] + edges[k * 2 + 1]) * 0.5
				if absf(gc - target) < best_d:
					best_d = absf(gc - target)
					best = gc
			target = best
	target = _ap_avoid_solids(target)
	for e in w.enemies:
		if e.kind != "fighter" or not (e.active and e.alive):
			continue
		# Where will the jet cross our row? Step aside from that spot.
		var ahead := -e.pos.y - w.state.world_progress
		if ahead < -10.0 or ahead > 260.0:
			continue
		var tt := ahead / (w.tuning.fighter_speed + w.current_speed())
		var px := e.pos.x + e.vel.x * (tt + e.warn)
		if e.dir != 0.0:
			# Crossing jets fly a fixed line on screen: where is it at our row?
			tt = maxf(0.0, (w.player_pos().y - w.cam_top - e.sy) / maxf(1.0, e.svel.y))
			px = e.pos.x + e.svel.x * (tt + e.warn)
		if absf(px - target) < 24.0:
			var sp := w.geo.span_at(w.state.world_progress, me)
			target = clampf(px + (26.0 if px < target or px - sp.x < 30.0 else -26.0), sp.x + 10.0, sp.y - 10.0)
	for b in w.enemy_bullets:
		if not b.active or b.homing:
			continue  # heat seekers come from behind: chaff (below), not a dodge
		var ahead := -b.pos.y - w.state.world_progress
		var tb := maxf(0.0, ahead) / maxf(1.0, b.vel.y + w.current_speed())
		var cross := b.pos.x + b.vel.x * tb
		# Look further ahead the faster the shot closes (0.5.4 shells are faster).
		var look := maxf(90.0, 0.5 * (b.vel.y + w.current_speed()))
		# 0.9.1: don't slide across into a shot just to line up on a boat.
		if lined_up and ahead > -6.0 and ahead < look:
			var my_x := me + clampf(target - me, -w.tuning.lateral_speed * tb, w.tuning.lateral_speed * tb)
			if absf(cross - my_x) < 14.0:
				target = me
		# 0.9.4: once dodging, keep going until well clear, so lining up on
		# the gunboat that fired doesn't pull us straight back under it.
		var clear := 18.0 if t < _ap_dodge_until else 12.0
		if ahead > -6.0 and ahead < look and (absf(b.pos.x - me) < clear or absf(cross - me) < clear):
			# Commit to one side for a moment, so the dodge doesn't flip back
			# and forth into the shot as we move (0.5.4: busier rivers).
			if t >= _ap_dodge_until:
				_ap_dodge_dx = _ap_sidestep(me) - me
			_ap_dodge_until = t + 0.3
			var sp2 := w.geo.span_at(w.state.world_progress, me)
			target = clampf(me + _ap_dodge_dx, sp2.x + 10.0, sp2.y - 10.0)
	# 0.20.0: lean against the rapids' push.
	var steer := clampf((target - me) / 12.0 - w.rapids_push(w.state.world_progress) / w.tuning.lateral_speed, -1.0, 1.0)
	var want := w.hold_throttle if w.hold_throttle >= 0.0 else 0.5 + 0.5 * sin(t * 0.35)
	return {"steer": steer, "throttle": clampf((want - w.state.throttle) * 4.0, -1.0, 1.0), "fire": fire, "bomb": _ap_wants_bomb(), "chaff": _ap_wants_chaff()}


## 0.10.0: steering for the final-bridge gunboat. Far off, keep shooting
## (it crosses the line of fire); once close, keep out of the stretch of
## river it will be crossing when we reach its row. NAN: no change.
func _ap_boss(e: Entity, ahead: float, me: float) -> float:
	if ahead < -10.0 - e.half.y or ahead > 170.0:
		return NAN
	var span := w.geo.span_at(-e.pos.y, e.pos.x)
	var lo := span.x + e.half.x + 3.0
	var hi := span.y - e.half.x - 3.0
	# Where it will be when we get there, bouncing off the banks.
	var tt := maxf(0.0, ahead + 10.0) / maxf(1.0, w.current_speed())
	var x := e.pos.x
	var v := e.vel.x
	var left := tt
	while left > 0.0:
		var step := minf(left, 0.1)
		x += v * step
		if x < lo:
			x = lo
			v = absf(v)
		elif x > hi:
			x = hi
			v = -absf(v)
		left -= step
	var reach := e.half.x + 14.0
	var now_close := absf(e.pos.x - me) < reach and ahead < 40.0
	if absf(x - me) >= reach and not now_close:
		return NAN
	# The side with more open water from where it will be.
	var l_room := (x - e.half.x) - span.x
	var r_room := span.y - (x + e.half.x)
	if l_room > r_room:
		return (span.x + x - e.half.x) * 0.5
	return (span.y + x + e.half.x) * 0.5


## 0.9.1: the autopilot (and the attract demo) sets off a smart bomb when a
## gunboat with shells left is lined up ahead, or the screen is busy.
func _ap_wants_bomb() -> bool:
	if w.bombs <= 0:
		return false
	var busy := 0
	for e in w.enemies:
		if not (e.active and e.alive) or e.warn > 0.0:
			continue
		var ahead := -e.pos.y - w.state.world_progress
		if ahead < 0.0 or ahead > 200.0:
			continue
		if e.kind == "gunboat" and e.shots_left > 0 and ahead > w.tuning.gunboat_min_range:
			return true
		busy += 1
	return busy >= 4


## True if another boat or barge is in the way of lining up on gunboat `gb`.
## 0.11.0: the autopilot drops chaff when a heat seeker it is not outrunning
## gets within 70 px.
func _ap_wants_chaff() -> bool:
	if w.chaff <= 0:
		return false
	for b in w.enemy_bullets:
		if b.active and b.homing and b.decoy_t < 0.0 and b.pos.distance_to(w.player_pos()) < 70.0 \
				and w.tuning.seeker_speed(w.current_speed()) >= w.current_speed():
			return true
	return false


func _ap_blocked(gb: Entity, gb_ahead: float) -> bool:
	for o in w.enemies:
		if o == gb or not (o.active and o.alive) or o.kind == "fighter" or o.kind == "aa":
			continue
		var ahead := -o.pos.y - w.state.world_progress
		if ahead > -16.0 and ahead < gb_ahead and absf(o.pos.x - gb.pos.x) < o.half.x + 24.0:
			return true
	return false


## Which way to sidestep a shot: the side with more room from the banks,
## islands and any boat or barge just ahead.
func _ap_sidestep(me: float) -> float:
	var span := w.geo.span_at(w.state.world_progress, me)
	var best := me
	var best_score := -INF
	for dx in [22.0, -22.0]:
		var x: float = me + dx
		var room := minf(x - span.x, span.y - x)
		var score := minf(room, 40.0)
		for e in w.enemies:
			if not (e.active and e.alive) or e.warn > 0.0:
				continue
			var ahead := -e.pos.y - w.state.world_progress
			if ahead > -12.0 and ahead < 90.0:
				score = minf(score, absf(e.pos.x - x) - e.half.x - 6.0)
		if score > best_score:
			best_score = score
			best = x
	return best


## Middle of the river 60 px ahead; beside an island, the middle of the
## channel nearest to us (chosen before the island's tip arrives).
func _ap_channel_target(me: float) -> float:
	var ahead := w.state.world_progress + 60.0
	if w.geo.islands.is_empty():
		return w.geo.center_at(ahead)
	for isl in w.geo.islands_between(w.state.world_progress - 20.0, w.state.world_progress + 260.0):
		var widest := clampf(w.state.world_progress + 60.0, float(isl["p0"]) + float(isl["taper"]), float(isl["p1"]) - float(isl["taper"]))
		var sp := w.geo.span_at(widest, me)
		# 0.9.1: take the other channel if an armed gunboat is in this one.
		if _ap_gunboat_in(sp):
			var other := w.geo.span_at(widest, sp.x - 24.0) if sp.x > w.geo.left_bank(widest) + 8.0 else w.geo.span_at(widest, sp.y + 24.0)
			if other != sp and other.y - other.x > 40.0 and not _ap_gunboat_in(other):
				sp = other
		return (sp.x + sp.y) * 0.5
	return w.geo.center_at(ahead)


func _ap_gunboat_in(sp: Vector2) -> bool:
	for e in w.enemies:
		if e.kind == "gunboat" and e.active and e.alive and e.shots_left > 0 and e.pos.x > sp.x and e.pos.x < sp.y:
			var ahead := -e.pos.y - w.state.world_progress
			if ahead > 0.0 and ahead < 260.0:
				return true
	return false


## Steers round floes, piers and broken bridges just ahead: picks the open
## stretch of water nearest the wanted x.
func _ap_avoid_solids(target: float) -> float:
	var blocks := []
	var nearest := INF
	var near_prog := 0.0
	for so in w.solids:
		var ahead := -so.pos.y - w.state.world_progress
		if ahead < -14.0 or ahead > 150.0:
			continue
		for tw in so.towers:
			blocks.append(Vector2(tw.position.x - 10.0, tw.end.x + 10.0))
		if ahead < nearest:
			nearest = ahead
			near_prog = -so.pos.y
	if blocks.is_empty():
		return target
	var span := w.geo.span_at(near_prog, target)
	var free := [Vector2(span.x + 9.0, span.y - 9.0)]
	for bl in blocks:
		var next := []
		for fr in free:
			if bl.y <= fr.x or bl.x >= fr.y:
				next.append(fr)
				continue
			if bl.x > fr.x:
				next.append(Vector2(fr.x, bl.x))
			if bl.y < fr.y:
				next.append(Vector2(bl.y, fr.y))
		free = next
	var best := target
	var best_d := INF
	for fr in free:
		if fr.y - fr.x < 4.0:
			continue
		var x := clampf(target, fr.x + 2.0, fr.y - 2.0)
		if absf(x - target) < best_d:
			best_d = absf(x - target)
			best = x
	return best
