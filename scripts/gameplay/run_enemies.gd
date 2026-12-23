extends RefCounted
## How a RunWorld's enemies move and shoot (0.26.5: moved out of
## run_world.gd): patrol and travelling boats and barges, helicopters,
## gunships, shore guns, gunboats and the final-bridge gunboat, the AA guns
## on the bridges, and diving and crossing jets. The world calls
## step_entities() once per step; shots, hits and scoring stay in the world.

const RunWorld = preload("res://scripts/gameplay/run_world.gd")
const Entity = preload("res://scripts/gameplay/run_entity.gd")
const RunState = preload("res://scripts/gameplay/run_state.gd")

## The world whose enemies these are.
var rw: RunWorld


func _init(world: RunWorld) -> void:
	rw = world


func step_entities(delta: float) -> void:
	var top_prog := -rw.cam_top + 24.0
	var bottom_prog := -(rw.cam_top + rw.VIEW_H) - 32.0
	var moving := rw.state.status != RunState.Status.READY
	for e in rw.enemies:
		if e.kind == "fighter":
			_step_fighter(e, delta, top_prog, moving)
			continue
		if e.kind == "gunship" and e.alive:
			# 0.13.0: it backs off up the river ahead of the plane, so it
			# comes into view (and stays in play) where it is now.
			_step_gunship_station(e, delta, moving)
		if not e.alive:
			if e.kind == "gun" or e.kind == "aa":
				e.sprite.visible = e.spawn_progress <= top_prog and e.spawn_progress >= bottom_prog
			continue
		# Travellers move, so they come into view where they are now.
		var at_prog := -e.pos.y if e.vmove0 != 0.0 or e.kind == "gunship" else e.spawn_progress
		var in_range := at_prog <= top_prog and at_prog >= bottom_prog
		if not e.active:
			if not in_range:
				continue
			e.active = true
			e.sprite.visible = true
		elif not in_range:
			e.active = false
			e.sprite.visible = false
			continue
		if not moving:
			continue
		if e.kind == "heli":
			_step_heli(e, delta)
			continue
		if e.kind == "gunship":
			_step_gunship(e, delta)
			continue
		if e.kind == "gun":
			_step_gun(e, delta)
			continue
		if e.kind == "aa":
			_step_aa(e, delta)
			continue
		e.flash = maxf(0.0, e.flash - delta)
		if e.kind == "gunboat":
			_step_gunboat_gun(e, delta)
		elif e.kind == "boss":
			_step_boss_gun(e, delta)
		if e.vmove != 0.0:
			_step_traveller(e, delta)
			continue
		var prog := -e.pos.y
		var lo := rw.geo.left_bank(prog) + e.half.x + 3.0
		var hi := rw.geo.right_bank(prog) - e.half.x - 3.0
		if not rw.geo.islands.is_empty():
			# Boats and barges stay in their own channel beside an island.
			var span := _channel_for(prog, e.pos.x, e.half)
			lo = span.x + e.half.x + 3.0
			hi = span.y - e.half.x - 3.0
		e.pos.x += e.vel.x * delta
		if e.pos.x < lo:
			e.pos.x = lo
			e.vel.x = absf(e.vel.x)
		elif e.pos.x > hi:
			e.pos.x = hi
			e.vel.x = -absf(e.vel.x)
		e.anim_t += delta
	for g in rw.fuel_gates:
		g.active = g.spawn_progress <= top_prog and g.spawn_progress >= bottom_prog
		g.sprite.visible = g.active and g.alive
	for pu in rw.powerups:
		pu.active = pu.spawn_progress <= top_prog and pu.spawn_progress >= bottom_prog
		pu.sprite.visible = pu.active and not pu.used
	for wb in rw.bridges:
		wb.flash = maxf(0.0, wb.flash - delta)
		if wb.collapse_t >= 0.0 and wb.collapse_t < 2.0:
			wb.collapse_t += delta



## Boats and barges heading upriver or downriver: they keep their place
## across the river through the bends, and once they have gone their
## distance they turn and cruise side to side like the others.
func _step_traveller(e: Entity, delta: float) -> void:
	e.anim_t += delta
	var dy := e.vel.y * delta
	e.pos.y += dy
	e.travel -= absf(dy)
	var prog := -e.pos.y
	var hw := rw.geo.half_width_at(prog)
	var x := rw.geo.center_at(prog) + e.lane * maxf(0.0, hw - e.half.x - 6.0)
	var span := _channel_for(prog, x, e.half) if not rw.geo.islands.is_empty() else Vector2(rw.geo.left_bank(prog), rw.geo.right_bank(prog))
	e.pos.x = clampf(x, span.x + e.half.x + 3.0, maxf(span.x + e.half.x + 3.0, span.y - e.half.x - 3.0))
	if e.travel <= 0.0:
		e.vmove = 0.0
		e.half = rw._water_half(e)
		e.vel = Vector2(e.base_speed * e.dir, 0.0)



## Helicopters hover over their spot, sway across the river and, while the
## player is close below them, flash amber and then fire one aimed shot.
func _step_heli(e: Entity, delta: float) -> void:
	e.anim_t += delta
	var prog := -e.pos.y
	var lo := rw.geo.left_bank(prog) + e.half.x + 2.0
	var hi := rw.geo.right_bank(prog) - e.half.x - 2.0
	e.pos.x = clampf(e.spawn_x + sin(e.anim_t * rw.tuning.heli_sway_speed) * e.sway * e.dir, lo, hi)
	var ahead := prog - rw.state.world_progress
	if rw.state.status != RunState.Status.ACTIVE or not rw.player_alive or ahead < 50.0 or ahead > 230.0:
		e.telling = false
		return
	e.fire_t -= delta
	var was_telling := e.telling
	e.telling = e.fire_t <= rw.tuning.heli_tell_time
	if e.telling and not was_telling:
		rw._sfx("tell")
	if e.fire_t <= 0.0:
		rw._fire_enemy(e.pos + Vector2(0, 9), rw.player_pos(), "missile_heli")
		e.fire_t = rw.tuning.heli_fire_interval
		e.telling = false



## 0.13.0 gunship, part 1 (runs even before it is in view): once the plane
## is within gunship_max_range + 80 px it backs off up the river, keeping
## gunship_lead px ahead (less at high throttle, so it stays near the top
## of the view), never coming back down, until it reaches hold_p in front
## of its bridge. There it holds and the plane flies past it.
func _step_gunship_station(e: Entity, delta: float, moving: bool) -> void:
	if not moving or rw.state.status != RunState.Status.ACTIVE or not rw.player_alive:
		return
	var prog := -e.pos.y
	var ahead := prog - rw.state.world_progress
	if ahead > rw.tuning.gunship_max_range + 80.0 or ahead < 0.0:
		return
	var lead := minf(rw.tuning.gunship_lead, rw.current_anchor() - 30.0)
	var want := minf(rw.state.world_progress + lead, e.hold_p)
	if want > prog:
		e.pos.y = -move_toward(prog, want, (rw.current_speed() + 60.0) * delta)



## 0.13.0 gunship, part 2: hover with a slow drift; when the plane is in
## range below, flash for gunship_tell_time while sliding over to start a
## pass across the plane's line, then rake a gunship_pass_width px strip
## with gunship_rounds rounds fired straight down, evenly spaced. Dodge
## out of the strip or through a gap; shoot it three times.
func _step_gunship(e: Entity, delta: float) -> void:
	e.anim_t += delta
	e.flash = maxf(0.0, e.flash - delta)
	var prog := -e.pos.y
	var lo := rw.geo.left_bank(prog) + e.half.x + 4.0
	var hi := maxf(lo, rw.geo.right_bank(prog) - e.half.x - 4.0)
	var ahead := prog - rw.state.world_progress
	var live := rw.state.status == RunState.Status.ACTIVE and rw.player_alive
	if e.mode == 2:
		var from_x := e.strafe_to - e.dir * rw.tuning.gunship_pass_width
		e.pos.x = move_toward(e.pos.x, e.strafe_to, rw.tuning.gunship_rake_speed * delta)
		var n := maxi(1, rw.tuning.gunship_rounds)
		var done := clampf(absf(e.pos.x - from_x) / maxf(1.0, rw.tuning.gunship_pass_width), 0.0, 1.0)
		var due := 1 + int(floor(done * (n - 1) + 0.001))
		if absf(e.pos.x - e.strafe_to) < 0.5:
			due = n  # end of the pass: the last round goes now (0.13.1)
		while live and n - e.shots_left < due and e.shots_left > 0:
			e.shots_left -= 1
			rw._fire_enemy(e.pos + Vector2(0, 12), e.pos + Vector2(0, 200), "bullet_enemy", "gunship_gun", rw.tuning.gunship_round_speed)
		if absf(e.pos.x - e.strafe_to) < 0.5 or not live:
			e.mode = 0
			e.fire_t = rw.tuning.gunship_pause
			e.telling = false
		e.pos.x = clampf(e.pos.x, lo, hi)
		return
	if e.mode == 1:
		var start_x := e.strafe_to - e.dir * rw.tuning.gunship_pass_width
		e.pos.x = clampf(move_toward(e.pos.x, start_x, rw.tuning.gunship_move_speed * delta), lo, hi)
		e.fire_t -= delta
		if not live:
			e.mode = 0
			e.telling = false
			e.fire_t = rw.tuning.gunship_pause
		elif e.fire_t <= 0.0 and absf(e.pos.x - start_x) < 2.0:
			e.mode = 2
			e.telling = false
			e.shots_left = maxi(1, rw.tuning.gunship_rounds)
		return
	# Hovering: a slow drift over its spot.
	e.pos.x = clampf(e.pos.x + sin(e.anim_t * 1.7) * 6.0 * delta, lo, hi)  # 0.13.1: 25% slower (was 8)
	if not live or ahead < rw.tuning.gunship_min_range or ahead > rw.tuning.gunship_max_range:
		e.telling = false
		return
	e.fire_t -= delta
	if e.fire_t <= rw.tuning.gunship_tell_time:
		# Pick the pass: a strip centred on the plane's line, raked away
		# from the side the gunship is on now (so it slides over first).
		var half_w := rw.tuning.gunship_pass_width * 0.5
		var centre := clampf(rw.state.lateral_x, lo + half_w, maxf(lo + half_w, hi - half_w))
		e.dir = 1.0 if e.pos.x <= centre else -1.0
		e.strafe_to = centre + e.dir * half_w
		e.mode = 1
		e.telling = true
		rw._sfx("tell")



## Open water a boat of half size `half` can use at its row (checks the
## top, middle and bottom of the hull against islands).
func _channel_for(prog: float, x: float, half: Vector2) -> Vector2:
	var span := rw.geo.span_at(prog, x)
	for dy in [-half.y, half.y]:
		var s2 := rw.geo.span_at(prog + dy, x)
		span = Vector2(maxf(span.x, s2.x), minf(span.y, s2.y))
	return span



## Shore guns: while the player is in range below them, flash amber and
## fire an aimed shot every few seconds.
func _step_gun(e: Entity, delta: float) -> void:
	e.anim_t += delta
	var ahead := -e.pos.y - rw.state.world_progress
	# 0.5.5: a gun works the whole time it is on screen. The first shot needs
	# it in front of the plane; the follow-up comes gun_second_shot s later,
	# even from beside or behind (shells are aimed straight at the plane), or
	# just before the gun scrolls off the bottom, so every gun fires twice.
	var top := minf(220.0, rw.current_anchor() - 6.0)
	var bottom := -(rw.VIEW_H - rw.current_anchor()) + 6.0
	var low := bottom if e.follow_up else 40.0
	if rw.state.status != RunState.Status.ACTIVE or not rw.player_alive or ahead < low or ahead > top:
		e.telling = false
		return
	e.fire_t -= delta
	if e.follow_up and ahead < bottom + 6.0:
		e.fire_t = minf(e.fire_t, 0.0)  # leaving the view: fire the second shot now
	var was_telling := e.telling
	e.telling = e.fire_t <= rw.tuning.gun_tell_time
	if e.telling and not was_telling:
		rw._sfx("tell")
	if e.fire_t <= 0.0:
		# 0.5.6: the follow-up shell is a lead shot, aimed where the plane
		# will be when the shell gets there.
		var from := e.pos + Vector2(0, 8)
		var aim := rw._lead_point(from, rw.tuning.enemy_bullet_speed * rw.tuning.shell_speed_scale) if e.follow_up else rw.player_pos()
		rw._fire_enemy(from, aim, "shell", "cannon")
		# Shots come in pairs: a second one gun_second_shot s after the first,
		# then the usual pause.
		e.follow_up = not e.follow_up
		e.fire_t = rw.tuning.gun_second_shot if e.follow_up else rw.tuning.gun_fire_interval
		e.telling = false



## Gunboats. 0.9.4: the burst starts as the gunboat comes on screen and
## carries on while it stays there, even once the plane has passed it
## (it then fires at the plane's tail), so all gunboat_shots shells are
## fired, gunboat_fire_interval apart, unless the plane flies past too fast.
## It never fires at the plane from closer than gunboat_min_range ahead,
## or gunboat_min_range_behind once the plane has passed; a shell held back
## by that goes as soon as it is allowed.
func _step_gunboat_gun(e: Entity, delta: float) -> void:
	# The countdown starts as it comes into play, just above the view, so
	# the first shell can go the moment it is on screen.
	var on_screen := e.pos.y >= rw.cam_top + 6.0 and e.pos.y <= rw.cam_top + rw.VIEW_H - 6.0
	if e.shots_left <= 0 or rw.state.status != RunState.Status.ACTIVE or not rw.player_alive or e.pos.y > rw.cam_top + rw.VIEW_H - 6.0:
		e.telling = false
		return
	e.fire_t = maxf(0.0, e.fire_t - delta)
	var was_telling := e.telling
	e.telling = e.fire_t <= rw.tuning.gunboat_tell_time
	if e.telling and not was_telling and on_screen:
		rw._sfx("tell")
	if e.fire_t > 0.0 or not on_screen:
		return
	var ahead := -e.pos.y - rw.state.world_progress
	var dist := rw._turret_pos(e).distance_to(rw.player_pos())
	if (ahead >= 0.0 and ahead < rw.tuning.gunboat_min_range) or (ahead < 0.0 and dist < rw.tuning.gunboat_min_range_behind):
		return  # too close to be fair: hold the shell a moment
	var from := rw._turret_pos(e)
	from += (rw.player_pos() - from).normalized() * 6.0
	rw._fire_enemy(from, rw.player_pos(), "shell", "gunboat_gun", rw.tuning.gunboat_shell_speed)  # 0.9.2: 5% faster than shore-gun shells; 0.10.0: own sound
	e.shots_left -= 1
	e.fire_t = rw.tuning.gunboat_fire_interval
	e.telling = false



## 0.10.0 final-bridge gunboat: while the plane is coming up to it (at least
## boss_min_range below), a shell every boss_fire_interval, aimed at the
## plane, from the fore and aft turrets in turn. It stops once you are past.
func _step_boss_gun(e: Entity, delta: float) -> void:
	var on_screen := e.pos.y >= rw.cam_top + 6.0 and e.pos.y <= rw.cam_top + rw.VIEW_H - 6.0
	var ahead := -e.pos.y - rw.state.world_progress
	if rw.state.status != RunState.Status.ACTIVE or not rw.player_alive or not on_screen or ahead < rw.tuning.boss_min_range:
		e.telling = false
		return
	e.fire_t -= delta
	var was_telling := e.telling
	e.telling = e.fire_t <= rw.tuning.boss_tell_time
	if e.telling and not was_telling:
		rw._sfx("tell")
	if e.fire_t > 0.0:
		return
	var from := rw._boss_turret_pos(e, e.gun_k)
	from += (rw.player_pos() - from).normalized() * 6.0
	rw._fire_enemy(from, rw.player_pos(), "shell", "gunboat_gun", rw.tuning.gunboat_shell_speed)
	e.gun_k = 1 - e.gun_k
	e.fire_t = rw.tuning.boss_fire_interval
	e.telling = false



## 0.9.0 bridge AA guns: each gun flashes and fires a flak burst at the
## plane; the two guns of a bridge take turns. 0.22.0: they keep firing,
## one burst every aa_fire_interval per gun, the whole time the gun is on
## screen (coming up to the bridge, while you go past and at your tail
## afterwards). The only pause is point blank: no burst while the plane is
## within aa_min_range of the gun; a held burst goes as soon as it is allowed.
func _step_aa(e: Entity, delta: float) -> void:
	e.anim_t += delta
	var on_screen := e.pos.y >= rw.cam_top + 6.0 and e.pos.y <= rw.cam_top + rw.VIEW_H - 6.0
	if rw.state.status != RunState.Status.ACTIVE or not rw.player_alive or not on_screen:
		e.telling = false
		return
	e.fire_t = maxf(0.0, e.fire_t - delta)
	var was_telling := e.telling
	e.telling = e.fire_t <= rw.tuning.aa_tell_time
	if e.telling and not was_telling:
		rw._sfx("tell")
	if e.fire_t > 0.0 or e.pos.distance_to(rw.player_pos()) < rw.tuning.aa_min_range:
		return
	var from := e.pos + (rw.player_pos() - e.pos).normalized() * 7.0
	rw._fire_enemy(from, rw.player_pos(), "flak", "flak")
	e.fire_t = rw.tuning.aa_fire_interval
	e.telling = false



## Fighters: when their spot scrolls into view, a chevron warns at the edge
## of the view for fighter_warn_time; then the jet flies a straight line
## down the view (dive) or diagonally across it.
## 0.8.1: a crossing jet comes in at a top corner, crosses the river
## diagonally (where it can be shot down) and leaves past the far side of
## the view. 0.11.0: it fires one heat seeker that chases the plane:
## outrun it or drop chaff. 0.11.1: it fires a set time after it appears
## (seeker_launch_delay; it used to wait until it was past the plane).
func _step_fighter(e: Entity, delta: float, top_prog: float, moving: bool) -> void:
	if not e.alive or e.gone:
		e.sprite.visible = false
		return
	if not e.active:
		if e.spawn_progress > top_prog or e.spawn_progress < top_prog - rw.VIEW_H - 64.0:
			return
		if not moving or rw.state.status != RunState.Status.ACTIVE:
			return
		e.active = true
		e.warn = rw.tuning.fighter_warn_time
		e.pos = Vector2(e.spawn_x, rw.cam_top - 12.0)
		e.vel = Vector2(e.dir * rw.tuning.fighter_cross_speed, rw.tuning.fighter_speed)
		if e.dir != 0.0:
			e.sy = 6.0
			e.pos.y = rw.cam_top + e.sy
			# It reaches the plane's row only once it is off the far side, so
			# over the river it is always above the plane (shootable, never
			# a collision), whatever the throttle.
			var plane_row := rw.player_pos().y - rw.cam_top
			var exit := Vector2(rw.VIEW_W + 14.0 if e.dir > 0.0 else -14.0,
				minf(rw.VIEW_H * rw.tuning.fighter_cross_exit, plane_row - 40.0))
			e.svel = (exit - Vector2(e.spawn_x, e.sy)) / maxf(0.5, rw.tuning.fighter_cross_time)
			e.vel = Vector2(e.svel.x, e.svel.y - rw.current_speed())
		e.sprite.visible = false
		rw._sfx("jet")
	if e.warn > 0.0:
		e.warn -= delta
		e.pos.y = rw.cam_top + e.sy if e.dir != 0.0 else rw.cam_top - 12.0
		if e.warn <= 0.0:
			e.sprite.visible = true
		return
	e.anim_t += delta
	if e.dir != 0.0:
		_step_crossing_jet(e, delta)
		return
	e.pos += e.vel * delta
	var ahead := -e.pos.y - rw.state.world_progress
	e.telling = not e.used and ahead < 210.0 and ahead > 150.0
	if not e.used and ahead <= 150.0 and rw.player_alive and rw.state.status == RunState.Status.ACTIVE:
		e.used = true
		rw._fire_enemy(e.pos + Vector2(0, 8), rw.player_pos(), "missile_jet")
	if e.pos.y > rw.cam_top + rw.VIEW_H + 24.0 or e.pos.x < -40.0 or e.pos.x > rw.VIEW_W + 40.0:
		e.active = false
		e.gone = true
		e.sprite.visible = false



func _step_crossing_jet(e: Entity, delta: float) -> void:
	e.sy += e.svel.y * delta
	e.pos.x += e.svel.x * delta
	e.pos.y = rw.cam_top + e.sy
	e.vel = Vector2(e.svel.x, e.svel.y - rw.current_speed())
	var off := e.sy > rw.VIEW_H + 24.0 or e.pos.x < -40.0 or e.pos.x > rw.VIEW_W + 40.0
	if off:
		e.sprite.visible = false
	# 0.11.1: it fires its heat seeker seeker_launch_delay s after it
	# appears (it flashes for the last half second as a warning).
	e.telling = not e.used and e.anim_t >= rw.tuning.seeker_launch_delay - 0.5
	# 0.12.0: at 2.75 s it has usually just left the view; it flies on out
	# of sight and the seeker comes in from the edge where it went.
	if not e.used and e.anim_t >= rw.tuning.seeker_launch_delay:
		e.used = true
		if rw.player_alive and rw.state.status == RunState.Status.ACTIVE:
			var from := e.pos + Vector2(0, 8)
			from = Vector2(clampf(from.x, -4.0, rw.VIEW_W + 4.0), clampf(from.y, rw.cam_top, rw.cam_top + rw.VIEW_H - 4.0))
			rw._launch_seeker(from)
	if off and (e.used or not rw.player_alive or rw.state.status != RunState.Status.ACTIVE):
		e.used = true
		e.active = false
		e.gone = true
