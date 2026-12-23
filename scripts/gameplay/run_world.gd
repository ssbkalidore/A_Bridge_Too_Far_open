extends Node2D
## One player's world instance: terrain drawing, aircraft, enemies
## (patrol boats, helicopters, fighters, shore guns, cargo barges), fuel
## gates, bullets, islands, solid obstacles (ice floes, piers, broken
## bridges), wooden bridges and the final bridge. The look comes from the
## course's biome pack (data/biomes/), so every river shares this code. Owns no global state, so a second
## player can get a second instance built from the same CourseDefinition.
##
## The world does not read input or tick itself. Its owner calls
## step(delta, input) from _physics_process with a plain input dictionary,
## which keeps the simulation fixed-timestep and easy to drive from an
## autopilot or a test.
##
## Coordinates: x is 0..320 across the view; world y = -progress (upstream
## is up the screen). The node's position is moved to act as the camera.

const RunState = preload("res://scripts/gameplay/run_state.gd")
const RiverGeometry = preload("res://scripts/generation/river_geometry.gd")
const FlightTuning = preload("res://scripts/gameplay/flight_tuning.gd")
const CourseDefinition = preload("res://scripts/gameplay/course_definition.gd")
const BiomeDefinition = preload("res://scripts/gameplay/biome_definition.gd")
const Difficulty = preload("res://scripts/gameplay/difficulty.gd")
const ConditionsFX = preload("res://scripts/gameplay/conditions_fx.gd")
const RunAutopilot = preload("res://scripts/gameplay/run_autopilot.gd")
const RunPainter = preload("res://scripts/gameplay/run_painter.gd")
const RunEnemies = preload("res://scripts/gameplay/run_enemies.gd")
const RunBuilder = preload("res://scripts/gameplay/run_builder.gd")

const PROP_FRAMES := ["prop_a", "prop_b", "prop_c", "prop_d"]
const VIEW_W := 320.0
const VIEW_H := 256.0
const BRIDGE_HALF_H := 7.0
const WOOD_BRIDGE_HALF_H := 5.0
const BULLET_POOL := 36  # 0.9.0: room for spread shot (three per burst)
const ENEMY_BULLET_POOL := 24  # 0.13.0: room for the gunships' rounds
const EXPLOSION_POOL := 20
const EXPLOSION_FRAME_TIME := 0.06
const EXPLOSION_FRAMES := 8
## Where the plane's and helicopters' shadows fall (light from the top left).
const PLANE_SHADOW_OFFSET := Vector2(11, 17)
const HELI_SHADOW_OFFSET := Vector2(6, 9)
const GUNSHIP_SHADOW_OFFSET := Vector2(8, 12)
const FIGHTER_SHADOW_OFFSET := Vector2(10, 14)
## Collision half sizes of the three ice floe sizes (inset from the art).
const FLOE_HALF := [Vector2(5, 3), Vector2(9, 5), Vector2(13, 7)]
## 0.19.0: collision half sizes of the three Emerald Delta sandbar sizes.
const SANDBAR_HALF := [Vector2(6, 3), Vector2(11, 4), Vector2(16, 5)]
const PIER_HALF_H := 6.0
## 0.18.0 Ember Basin steam vents: each one rests, glows as a warning and
## then blows a column of steam for VENT_BLOW s (solid while it blows), on
## a VENT_CYCLE s loop with its own offset so neighbours don't fire together.
const VENT_HALF := Vector2(8, 8)
const VENT_CYCLE := 3.2
const VENT_WARN := 0.7
const VENT_BLOW := 0.9
const RUIN_HALF_H := 6.0
## Upriver / downriver speed of travelling boats and barges, as a multiple
## of their side-to-side speed (always slower than the plane, which passes them).
const TRAVEL_SPEED_BOAT := 1.3
const TRAVEL_SPEED_BARGE := 1.5
## 0.9.0: where the gunboat's turret sits, px forward of the hull centre.
const GUNBOAT_TURRET_DX := 5.0
## 0.9.1: a gunboat stops heading upriver this far short of the final bridge.
const GUNBOAT_BRIDGE_STOP := 160.0
## 0.10.0: the final-bridge gunboat's hull half size and where its two
## turrets sit, px from the hull centre with the bow to the right.
const BOSS_HALF := Vector2(23, 7)
const BOSS_TURRETS := [-15.0, 9.0]
const BOMB_WAVE_TIME := 0.5
## 0.23.0 out of fuel: the engine dies and the plane glides down for
## DITCH_GLIDE s (the river slows to DITCH_END_SPEED of its speed under
## it), hits the water with a splash, and blows up DITCH_SPLASH s later.
## Then the usual respawn_delay, so the whole thing takes about 4.3 s.
const DITCH_GLIDE := 2.5
const DITCH_SPLASH := 0.6
const DITCH_END_SPEED := 0.45
## How small the plane looks just before it touches the water (x its size).
const DITCH_LOW_SCALE := 0.7
const SPLASH_TIME := 1.1
const POWERUP_KINDS := ["spread", "shield", "bomb"]

const Z_SHADOW := 0
const Z_GATE := 1
const Z_ENEMY := 2
const Z_BULLET := 3
const Z_AIR := 4
const Z_PLAYER := 5
const Z_FX := 6
const Z_DEBUG := 20


## The things a world holds (0.26.3: these were classes inside this file).
const Entity = preload("res://scripts/gameplay/run_entity.gd")
const Bullet = preload("res://scripts/gameplay/run_bullet.gd")
const Explosion = preload("res://scripts/gameplay/run_explosion.gd")
var course: CourseDefinition
var biome: BiomeDefinition
var geo: RiverGeometry
var tuning: FlightTuning
var state: RunState

var god_mode := false
var debug_draw := true

var cam_top := 0.0
## Progress of the bottom edge of the view. The camera scrolls at exactly the
## throttle speed; the plane sits `anchor` px down from the top of the view,
## so when the anchor moves (throttle change) the plane surges ahead of, or
## drops back through, the scrolling river instead of the river slowing down.
var scroll_progress := 0.0
var lateral_vel := 0.0
var invuln := 0.0
var fire_cooldown := 0.0
var state_timer := 0.0
var finished_time := 0.0
var player_alive := true
var anim_time := 0.0
## 0.23.0: seconds since the engine died of fuel starvation (-1 when not
## gliding down), whether the plane has reached the water, and the splash.
var ditch_t := -1.0
var ditch_down := false
var _ditch_prop := 0.0
var splash_t := -1.0
var splash_pos := Vector2.ZERO

var bridge_hp := 3
var bridge_flash := 0.0
var bridge_collapse_t := -1.0
var bridge_fx_timer := 0.0
var completion_bonus_awarded := 0
## 0.15.0 leftover bonus, paid with the completion bonus: points for the
## chaff and smart bombs still carried, and what each one was worth.
var chaff_bonus_awarded := 0
var bomb_bonus_awarded := 0
var chaff_bonus_each := 0

var message := ""
var message_t := 0.0
var section_name := ""

var enemies: Array[Entity] = []
var fuel_gates: Array[Entity] = []
## 0.9.0: rare power-up pods (spread shot, shield, smart bomb).
var powerups: Array[Entity] = []
## Seconds of spread shot / shield left (0: none).
var spread_t := 0.0
var shield_t := 0.0
## Smart bomb shock wave: seconds since it went off (-1: none).
var bomb_wave_t := -1.0
## 0.9.1: smart bombs carried, set off with the Bomb button (pad B). They
## are kept when the plane goes down.
var bombs := 0
## 0.11.0: chaff left for this river (X on the pad); set by the difficulty.
var chaff := 0
## Chaff clouds on show: [world position, seconds since dropped]. A cloud
## drifts back slowly on screen (it keeps CHAFF_DRIFT of the plane's speed),
## so a fooled seeker blows up where the player can see it.
var chaff_clouds: Array = []
## 0.12.0: the score that earns the next extra life.
var next_life_score := 0
const CHAFF_DRIFT := 0.85
var shield_sprite: Sprite2D
var fx_layer: Node2D
var bridges: Array[Entity] = []
## Solid, indestructible obstacles: ice floes, piers and broken bridges.
var solids: Array[Entity] = []
## 0.20.0 Cascade Pass rapids: {"p0", "p1", "push" (px/s, + is right),
## "announced"}, in course order.
var rapids: Array = []
## Island props: [x, y, atlas region], placed once per run.
var island_props: Array = []
var bullets: Array[Bullet] = []
var enemy_bullets: Array[Bullet] = []
var explosions: Array[Explosion] = []

var player_sprite: Sprite2D
var player_shadow: Sprite2D
var propeller: Sprite2D
var muzzle: Sprite2D
var debug_layer: Node2D
var _fx_rng := RandomNumberGenerator.new()
## 0.26.4: the drawing is in run_painter.gd.
var _painter: RunPainter = null
## 0.26.5: how the enemies move and shoot is in run_enemies.gd.
var enemy_ai := RunEnemies.new(self)

## False for the silent title-screen demo.
var sound_enabled := true
## 0.14.0: flying conditions (Conditions.DAY, NIGHT or FOG); set before the
## world enters the tree. Only the picture changes.
var conditions := 0
var conditions_fx: ConditionsFX = null
var _warn_t := 0.0
var _was_critical := false
var _last_count := -1
var _final_alert_sounded := false


func setup(p_course: CourseDefinition, p_geo: RiverGeometry, p_tuning: FlightTuning, player_id: int, p_difficulty: int = 1) -> void:
	course = p_course
	biome = load_biome(course.biome_id)
	geo = p_geo
	tuning = p_tuning
	state = RunState.new()
	state.player_id = player_id
	state.course_id = course.id
	state.course_version = course.version
	state.course_hash = geo.course_hash()
	state.difficulty = p_difficulty
	chaff = Difficulty.chaff_for(p_difficulty)
	next_life_score = tuning.extra_life_every
	state.lives = tuning.start_lives
	state.fuel = tuning.start_fuel
	state.throttle = tuning.start_throttle
	state.world_progress = 0.0
	scroll_progress = state.world_progress - (VIEW_H - tuning.anchor_for(state.throttle))
	state.lateral_x = geo.center_at(0.0)
	state.checkpoint_progress = 0.0
	state.status = RunState.Status.READY
	state_timer = tuning.ready_time
	bridge_hp = tuning.final_bridge_hp
	section_name = String(course.section_at(0.0).get("name", ""))
	_fx_rng.seed = course.course_seed + 1000 * player_id


## The biome pack for a course (Green Valley if the pack is missing).
static func load_biome(biome_id: String) -> BiomeDefinition:
	var path := "res://data/biomes/%s.tres" % biome_id
	if ResourceLoader.exists(path):
		return load(path)
	return load("res://data/biomes/green_valley.tres")


## A sprite name after this biome's swaps (winter boats and so on).
func _skin(sprite_name: String) -> String:
	return biome.skin(sprite_name) if biome else sprite_name


func _ready() -> void:
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_build_entities()
	for i in BULLET_POOL:
		var b := Bullet.new()
		b.sprite = _make_sprite("bullet_player_hc" if Settings.high_contrast else "bullet_player", Z_BULLET)
		b.sprite.visible = false
		bullets.append(b)
	for i in ENEMY_BULLET_POOL:
		var eb := Bullet.new()
		eb.sprite = _make_sprite("bullet_enemy", Z_BULLET)
		eb.sprite.visible = false
		enemy_bullets.append(eb)
	for i in EXPLOSION_POOL:
		var x := Explosion.new()
		x.sprite = _make_sprite("explosion_small_0", Z_FX)
		x.sprite.visible = false
		explosions.append(x)
	player_shadow = _make_sprite("plane_shadow", Z_SHADOW)
	player_sprite = _make_sprite("plane", Z_PLAYER)
	propeller = Sprite2D.new()
	propeller.texture = Sprites.get_tex("prop_a")
	propeller.centered = false
	propeller.position = Vector2(-4, -12)
	player_sprite.add_child(propeller)
	muzzle = Sprite2D.new()
	muzzle.texture = Sprites.get_tex("muzzle")
	muzzle.centered = false
	muzzle.position = Vector2(-2, -16)
	muzzle.visible = false
	player_sprite.add_child(muzzle)
	shield_sprite = Sprite2D.new()
	shield_sprite.texture = Sprites.get_tex("shield_ring_0")
	shield_sprite.centered = false
	shield_sprite.offset = -(shield_sprite.texture.get_size() / 2.0).floor()
	shield_sprite.visible = false
	player_sprite.add_child(shield_sprite)
	fx_layer = Node2D.new()
	fx_layer.z_index = Z_DEBUG - 1
	add_child(fx_layer)
	fx_layer.draw.connect(_draw_fx)
	debug_layer = Node2D.new()
	debug_layer.z_index = Z_DEBUG
	add_child(debug_layer)
	debug_layer.draw.connect(_draw_debug)
	if conditions != 0:
		conditions_fx = ConditionsFX.new()
		add_child(conditions_fx)
		conditions_fx.setup(self, conditions)
	_update_camera()
	_sync_sprites()
	if conditions_fx:
		conditions_fx.sync(0.0, player_sprite.position, cam_top)


func _make_sprite(tex_name: String, z: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = Sprites.get_tex(_skin(tex_name))
	s.centered = false
	s.offset = -(s.texture.get_size() / 2.0).floor()
	s.z_index = z
	add_child(s)
	return s


## Builds every encounter of the course, the gunships, the final-bridge
## gunboat, the bridges and the solid obstacles (0.26.6: the building is
## in run_builder.gd).
func _build_entities() -> void:
	RunBuilder.new(self).build()


## The final-bridge gunboat (null if this world has none).
func boss() -> Entity:
	for e in enemies:
		if e.kind == "boss":
			return e
	return null


## Hull half size for the current heading (a traveller is turned end-on).
func _water_half(e: Entity) -> Vector2:
	var h := Vector2(10, 4) if e.kind == "boat" else (Vector2(15, 5) if e.kind == "gunboat" else Vector2(19, 5))
	return Vector2(h.y, h.x) if e.vmove != 0.0 else h


## Testing aid: put the plane `progress` px into the course (as if it had
## reached a checkpoint there).
func jump_to(progress: float) -> void:
	state.world_progress = progress
	state.checkpoint_progress = progress
	state.lateral_x = geo.center_at(progress)
	scroll_progress = progress - (VIEW_H - current_anchor())
	section_name = String(course.section_at(progress).get("name", ""))
	for wb in bridges:
		wb.announced = wb.spawn_progress < progress
	_update_camera()


func _reset_entity(e: Entity) -> void:
	e.active = false
	e.pos = Vector2(e.spawn_x, -e.spawn_progress)
	e.vel = Vector2(e.base_speed * e.dir, 0.0)
	e.anim_t = 0.0
	e.fire_t = tuning.heli_first_shot
	e.telling = false
	e.gone = false
	e.warn = 0.0
	e.used = false
	if e.kind == "gun":
		e.fire_t = tuning.gun_first_shot
		e.follow_up = false
	elif e.kind == "barge":
		e.hp = tuning.barge_hp
	elif e.kind == "gunboat":
		e.hp = tuning.gunboat_hp
		e.fire_t = tuning.gunboat_first_shot
		e.shots_left = tuning.gunboat_shots
	elif e.kind == "aa":
		e.pos = Vector2(e.spawn_x, -e.spawn_progress)
		e.fire_t = e.delay0
	elif e.kind == "boss":
		e.hp = tuning.boss_hp
		e.fire_t = tuning.boss_first_shot
		e.gun_k = 0
		e.flash = 0.0
	elif e.kind == "fighter":
		e.vel = Vector2(e.dir * tuning.fighter_cross_speed, tuning.fighter_speed)
		e.follow_up = false
	elif e.kind == "gunship":
		e.hp = tuning.gunship_hp
		e.fire_t = tuning.gunship_first_pass + e.delay0
		e.mode = 0
		e.flash = 0.0
		e.shots_left = 0
	if e.kind == "boat" or e.kind == "barge" or e.kind == "gunboat":
		e.vmove = e.vmove0
		e.travel = e.travel0
		e.half = _water_half(e)
		if e.vmove != 0.0:
			e.vel = Vector2(0.0, -e.vspeed * e.vmove)
	if e.sprite:
		e.sprite.visible = false


# ---------------------------------------------------------------- queries

func player_pos() -> Vector2:
	return Vector2(state.lateral_x, -state.world_progress)


func player_rect() -> Rect2:
	var hb := tuning.player_hitbox_half
	return Rect2(player_pos() - hb, hb * 2.0)


func bridge_y() -> float:
	return -course.final_bridge_progress


func distance_to_bridge() -> float:
	return course.final_bridge_progress - state.world_progress


func final_alert_active() -> bool:
	return not state.final_bridge_destroyed and not state.is_finished() \
		and distance_to_bridge() < tuning.final_alert_distance and distance_to_bridge() > -BRIDGE_HALF_H


func current_speed() -> float:
	return tuning.speed_for(state.throttle)


func current_anchor() -> float:
	return tuning.anchor_for(state.throttle)


## Tests: set to an Array to collect the name of every effect played.
var sfx_log = null


func _sfx(sound_name: String) -> void:
	if sfx_log != null:
		sfx_log.append(sound_name)
	if sound_enabled:
		Sound.play(sound_name)


func show_message(text: String, seconds: float = 1.6) -> void:
	message = text
	message_t = seconds


# ---------------------------------------------------------------- simulation

func step(delta: float, inp: Dictionary) -> void:
	anim_time += delta
	if message_t > 0.0:
		message_t -= delta

	var s := state.status
	if s == RunState.Status.READY:
		state_timer -= delta
		var n := int(ceil(state_timer))
		if n != _last_count and n > 0:
			_last_count = n
			_sfx("count")
		if state_timer <= 0.0:
			state.status = RunState.Status.ACTIVE
			show_message("GO!", 1.0)
			_sfx("go")
	elif s == RunState.Status.ACTIVE:
		_move_player(delta, inp, true)
	elif s == RunState.Status.RESPAWNING:
		if ditch_t >= 0.0:
			_step_ditch(delta)
		else:
			state_timer -= delta
			if state_timer <= 0.0:
				_respawn()
	else:
		finished_time += delta
		if player_alive:
			_move_player(delta, {"steer": 0.0, "throttle": 0.0, "fire": false}, false)

	enemy_ai.step_entities(delta)
	_step_bullets(delta)
	if state.status == RunState.Status.ACTIVE:
		_check_player()
	_check_extra_life()
	_step_bridge(delta)
	_step_explosions(delta)
	if splash_t >= 0.0:
		splash_t += delta
		if splash_t > SPLASH_TIME:
			splash_t = -1.0
	if not _final_alert_sounded and final_alert_active():
		_final_alert_sounded = true
		_sfx("alarm")
	if bomb_wave_t >= 0.0:
		bomb_wave_t += delta
		if bomb_wave_t > BOMB_WAVE_TIME:
			bomb_wave_t = -1.0
	for c in chaff_clouds:
		c[1] += delta
		c[0].y -= current_speed() * CHAFF_DRIFT * delta
	while not chaff_clouds.is_empty() and chaff_clouds[0][1] > tuning.chaff_cloud_time:
		chaff_clouds.pop_front()
	_update_camera()
	_sync_sprites()
	if conditions_fx:
		conditions_fx.sync(delta, player_sprite.position, cam_top)
	queue_redraw()
	fx_layer.queue_redraw()
	debug_layer.queue_redraw()


func _move_player(delta: float, inp: Dictionary, live: bool) -> void:
	var steer := clampf(float(inp.get("steer", 0.0)), -1.0, 1.0)
	var thr_in := clampf(float(inp.get("throttle", 0.0)), -1.0, 1.0)
	state.throttle = clampf(state.throttle + thr_in * tuning.throttle_rate * delta, 0.0, 1.0)
	lateral_vel = move_toward(lateral_vel, steer * tuning.lateral_speed, tuning.lateral_accel * delta)
	# 0.20.0: white-water rapids carry the plane sideways.
	var push := rapids_push(state.world_progress) if live else 0.0
	state.lateral_x = clampf(state.lateral_x + (lateral_vel + push) * delta, 4.0, VIEW_W - 4.0)
	scroll_progress += current_speed() * delta
	state.world_progress = scroll_progress + VIEW_H - current_anchor()
	if not live:
		return
	state.elapsed_ms += delta * 1000.0
	var drain := lerpf(tuning.fuel_drain_min, tuning.fuel_drain_max, state.throttle) / 60.0
	state.fuel = maxf(0.0, state.fuel - drain * delta)
	_warn_t -= delta
	if state.fuel <= tuning.critical_fuel_warn and not _was_critical:
		_warn_t = 0.0  # just went critical: the urgent pips start at once
	if state.fuel <= tuning.low_fuel_warn and _warn_t <= 0.0:
		# 0.10.0: a cockpit chime for low fuel, urgent pips when critical.
		var critical := state.fuel <= tuning.critical_fuel_warn
		_sfx("fuel_critical" if critical else "fuel_low")
		_was_critical = critical
		_warn_t = 0.6 if critical else 1.6
	invuln = maxf(0.0, invuln - delta)
	spread_t = maxf(0.0, spread_t - delta)
	shield_t = maxf(0.0, shield_t - delta)
	fire_cooldown -= delta
	if bool(inp.get("fire", false)) and fire_cooldown <= 0.0:
		_fire()
		fire_cooldown = tuning.fire_interval
	if bool(inp.get("bomb", false)) and bombs > 0 and player_alive:
		bombs -= 1
		_smart_bomb()
	if bool(inp.get("chaff", false)) and chaff > 0 and player_alive:
		chaff -= 1
		_drop_chaff()
	_check_checkpoint()
	_check_section()


## 0.20.0: how hard the rapids under this point push the plane sideways
## (px/s, + is right; 0 outside them). The push builds up over the first
## RAPIDS_EASE px of a stretch and dies away over the last.
const RAPIDS_EASE := 60.0


func rapids_push(progress: float) -> float:
	for rz in rapids:
		var p0: float = rz["p0"]
		var p1: float = rz["p1"]
		if progress < p0:
			break
		if progress <= p1:
			var k := clampf(minf(progress - p0, p1 - progress) / RAPIDS_EASE, 0.0, 1.0)
			return float(rz["push"]) * k
	return 0.0


func _check_section() -> void:
	var nm := String(course.section_at(state.world_progress).get("name", ""))
	if nm != section_name:
		section_name = nm
		show_message(nm, 2.0)
	for rz in rapids:
		var r_ahead: float = float(rz["p0"]) - state.world_progress
		if not rz["announced"] and r_ahead < 360.0 and r_ahead > 0.0:
			rz["announced"] = true
			show_message("RAPIDS: CURRENT PUSHES %s" % ("RIGHT" if float(rz["push"]) > 0.0 else "LEFT"), 2.0)
	for wb in bridges:
		var ahead := wb.spawn_progress - state.world_progress
		if not wb.announced and ahead < 420.0 and ahead > 0.0:
			wb.announced = true
			show_message("BRIDGE: FLY BETWEEN THE TOWERS", 2.5)


func _fire() -> void:
	# 0.9.0: with spread shot, two more bullets angle out to the sides.
	var n := 3 if spread_t > 0.0 else 1
	var fwd := current_speed() + tuning.bullet_speed
	var fired := 0
	for k in n:
		var side := 0.0 if n == 1 else float(k - 1)
		for b in bullets:
			if b.active:
				continue
			b.active = true
			b.pos = player_pos() + Vector2(side * 3.0, -12)
			b.vel = Vector2(side * fwd * tuning.spread_angle, -fwd)
			b.sprite.rotation = b.vel.angle() + PI / 2.0
			b.sprite.visible = true
			fired += 1
			break
	if fired > 0:
		state.shots_fired += fired
		_sfx("shot")


func _check_checkpoint() -> void:
	var spacing := course.checkpoint_spacing
	if spacing <= 0.0:
		return
	var cp := floorf(state.world_progress / spacing) * spacing
	if cp > state.checkpoint_progress and cp < course.final_bridge_progress - 400.0:
		state.checkpoint_progress = cp
		show_message("CHECKPOINT")
		_sfx("checkpoint")


func _check_player() -> void:
	var prect := player_rect()
	for g in fuel_gates:
		if g.active and g.alive and not g.used and g.rect().intersects(prect):
			g.used = true
			state.used_pickup_ids[g.id] = true
			var before := state.fuel
			state.fuel = minf(100.0, state.fuel + tuning.fuel_gate_amount)
			show_message("FUEL +%d%%" % int(round(state.fuel - before)))
			_sfx("fuel")
	for pu in powerups:
		if pu.active and not pu.used and pu.rect().intersects(prect):
			_collect_powerup(pu)

	if not state.final_bridge_destroyed and state.world_progress > course.final_bridge_progress + BRIDGE_HALF_H:
		state.status = RunState.Status.FAILED
		state.fail_reason = "OBJECTIVE MISSED"
		show_message("OBJECTIVE MISSED", 3.0)
		return

	if god_mode:
		return
	if state.fuel <= 0.0:
		_start_ditch()
		return
	if invuln > 0.0:
		return
	if _hits_bank(player_pos()):
		_crash("HIT THE BANK")
		return
	if _hits_island(prect):
		_crash("HIT AN ISLAND")
		return
	for so in solids:
		if absf(so.pos.y - player_pos().y) < 40.0:
			if so.kind == "vent" and vent_stage(so) != 2:
				continue  # only the steam column itself is deadly
			for t in so.towers:
				if t.grow(-1.0).intersects(prect):
					_crash({"floe": "HIT THE ICE", "pier": "HIT THE PIER", "ruin": "HIT THE BROKEN BRIDGE", "vent": "CAUGHT IN THE STEAM", "sandbar": "RAN AGROUND"}.get(so.kind, "CRASHED"))
					return
	for wb in bridges:
		if absf(wb.pos.y - player_pos().y) < 32.0:
			for t in wb.towers:
				if t.grow(-1.0).intersects(prect):
					_crash("HIT THE BRIDGE")
					return
	for eb in enemy_bullets:
		if eb.homing and eb.decoy_t >= 0.0:
			continue  # 0.11.0: fooled by chaff, harmless
		if eb.active and Rect2(eb.pos - Vector2(1, 1), Vector2(3, 3)).intersects(prect):
			eb.active = false
			eb.sprite.visible = false
			if _shield_absorbs():
				return
			_crash("SHOT DOWN")
			return
	for e in enemies:
		if e.active and e.alive and e.warn <= 0.0 and e.rect().intersects(prect):
			if e.kind == "aa":
				continue  # sits on a bridge tower; the tower itself is the hazard
			if e.kind == "boss":
				# 0.10.0: too big to ram. The shield takes the knock (and the
				# gunboat a hit); otherwise the plane is lost and it sails on.
				if shield_t > 0.0:
					_shield_absorbs()
					_damage_enemy(e, 1, player_pos())
					return
				_crash("HIT THE GUNBOAT")
				return
			if shield_t > 0.0:
				_destroy_enemy(e, true)
				_shield_absorbs()
				return
			_destroy_enemy(e, false)
			_crash("COLLISION")
			return


## 0.9.0: the shield stops one shot or collision, then pops (a moment of
## safety follows so the next shot of a pair can't catch you at once).
func _shield_absorbs() -> bool:
	if shield_t <= 0.0:
		return false
	shield_t = 0.0
	invuln = maxf(invuln, tuning.shield_grace)
	_spawn_explosion(player_pos() + Vector2(0, -6), false)
	show_message("SHIELD HIT")
	_sfx("shield_hit")
	_sfx("damage")  # 0.10.0: damage warning, no shield now
	return true


func _collect_powerup(pu: Entity) -> void:
	pu.used = true
	pu.sprite.visible = false
	state.used_pickup_ids[pu.id] = true
	match pu.pkind:
		"spread":
			spread_t = tuning.spread_time
			show_message("SPREAD SHOT!")
		"shield":
			shield_t = tuning.shield_time
			show_message("SHIELD UP!")
		"bomb":
			# 0.9.1: kept for later, not set off at once.
			bombs = mini(bombs + 1, tuning.smart_bomb_max)
			show_message("SMART BOMB READY")
	_sfx("pow_" + pu.pkind)  # 0.10.0: each kind has its own sound


## 0.9.1: set off with the Bomb button. Every enemy on screen takes
## smart_bomb_damage hits (as if shot that many times; it scores for what
## it destroys) and all enemy fire in the air is cleared. Bridges, fuel
## pads and jets still on their warning don't count.
func _smart_bomb() -> void:
	bomb_wave_t = 0.0
	_sfx("smart_bomb")
	for e in enemies:
		if e.active and e.alive and e.warn <= 0.0 and e.pos.y >= cam_top - 4.0 and e.pos.y <= cam_top + VIEW_H + 4.0:
			_damage_enemy(e, tuning.smart_bomb_damage, e.pos)
	for b in enemy_bullets:
		if b.active:
			b.active = false
			b.sprite.visible = false


## 0.12.0: an extra life for every extra_life_every points (each threshold
## once: losing points to a crash doesn't give it back twice).
func _check_extra_life() -> void:
	if tuning.extra_life_every <= 0 or state.is_finished():
		return
	while state.score >= next_life_score:
		next_life_score += tuning.extra_life_every
		state.lives += 1
		show_message("EXTRA LIFE!", 2.0)
		_sfx("extra_life")


## 0.11.0: chaff (X on the pad). A cloud of hot flakes drops behind the
## plane and every heat seeker in the air goes after it instead, blowing up
## chaff_decoy_time later. A decoyed seeker can't hurt the plane.
func _drop_chaff() -> void:
	var at := player_pos() + Vector2(0, 12)
	at.y = minf(at.y, cam_top + VIEW_H - 14.0)
	var cloud := [at, 0.0]
	chaff_clouds.append(cloud)
	if chaff_clouds.size() > 4:
		chaff_clouds.pop_front()
	_sfx("chaff")
	var fooled := 0
	for b in enemy_bullets:
		if b.active and b.homing and b.decoy_t < 0.0:
			b.decoy_t = tuning.chaff_decoy_time
			b.decoy_cloud = cloud
			fooled += 1
	show_message("CHAFF! MISSILE FOOLED" if fooled > 0 else "CHAFF", 1.2)


func _hits_bank(p: Vector2) -> bool:
	var hb := tuning.player_hitbox_half
	for dy in [-hb.y, 0.0, hb.y]:
		var prog: float = -(p.y + dy)
		if p.x - hb.x < geo.left_bank(prog) or p.x + hb.x > geo.right_bank(prog):
			return true
	return false


func _hits_island(prect: Rect2) -> bool:
	if geo.islands.is_empty():
		return false
	for dy in [prect.position.y, prect.get_center().y, prect.end.y]:
		if geo.hits_island(-dy, prect.position.x, prect.end.x):
			return true
	return false


## 0.23.0: out of fuel. The engine coughs and stops; nothing can hit the
## plane now (the shots in the air are cleared and the enemies hold fire,
## as after a crash) while it glides down to the water.
func _start_ditch() -> void:
	ditch_t = 0.0
	ditch_down = false
	_ditch_prop = 0.0
	spread_t = 0.0
	shield_t = 0.0
	_clear_bullets()
	state.status = RunState.Status.RESPAWNING
	show_message("OUT OF FUEL", DITCH_GLIDE + DITCH_SPLASH + tuning.respawn_delay)
	_sfx("sputter")


## The dead-stick glide: the river slows under the plane and its sideways
## drift dies away; at DITCH_GLIDE it touches down (a splash on water, or
## straight into the explosion on land), then blows up.
func _step_ditch(delta: float) -> void:
	ditch_t += delta
	if ditch_t < DITCH_GLIDE:
		var k := ditch_t / DITCH_GLIDE
		_ditch_prop += delta * 30.0 * (1.0 - k) * (1.0 - k)  # the propeller winds down
		lateral_vel = move_toward(lateral_vel, 0.0, tuning.lateral_accel * 0.5 * delta)
		state.lateral_x = clampf(state.lateral_x + lateral_vel * delta, 4.0, VIEW_W - 4.0)
		scroll_progress += current_speed() * lerpf(1.0, DITCH_END_SPEED, k) * delta
		state.world_progress = scroll_progress + VIEW_H - current_anchor()
		return
	if not ditch_down:
		ditch_down = true
		if _over_water(player_pos()):
			splash_t = 0.0
			splash_pos = player_pos()
			_sfx("splash")
		else:
			ditch_t = DITCH_GLIDE + DITCH_SPLASH  # came down on land: it blows up at once
	if ditch_t >= DITCH_GLIDE + DITCH_SPLASH:
		ditch_t = -1.0
		_crash("OUT OF FUEL")


## True if the point is over open water (not a bank or an island).
func _over_water(p: Vector2) -> bool:
	var prog := -p.y
	if p.x < geo.left_bank(prog) or p.x > geo.right_bank(prog):
		return false
	return geo.islands.is_empty() or not geo.hits_island(prog, p.x - 1.0, p.x + 1.0)


func _crash(reason: String) -> void:
	_spawn_explosion(player_pos(), true)
	_sfx("crash")
	player_alive = false
	lateral_vel = 0.0
	spread_t = 0.0  # 0.9.0: power-ups are lost with the plane
	shield_t = 0.0
	_clear_bullets()
	state.apply_crash(tuning.crash_time_penalty_ms, tuning.crash_score_penalty)
	if state.lives <= 0:
		state.status = RunState.Status.FAILED
		state.fail_reason = "OUT OF LIVES"
		show_message(reason, 3.0)
	else:
		state.status = RunState.Status.RESPAWNING
		state_timer = tuning.respawn_delay
		show_message(reason, tuning.respawn_delay)


func _respawn() -> void:
	state.world_progress = state.checkpoint_progress
	state.lateral_x = geo.center_at(state.checkpoint_progress)
	state.throttle = tuning.start_throttle
	scroll_progress = state.world_progress - (VIEW_H - current_anchor())
	state.fuel = maxf(state.fuel, tuning.respawn_min_fuel)
	lateral_vel = 0.0
	invuln = tuning.invuln_time
	player_alive = true
	# Clear the out-of-fuel touchdown flag, or the plane (which is
	# hidden while it is set) comes back invisible after running dry.
	ditch_t = -1.0
	ditch_down = false
	for e in enemies:
		if e.alive:
			_reset_entity(e)
	_clear_bullets()
	state.status = RunState.Status.ACTIVE
	_sfx("respawn")
	if state.lives == 1:
		# 0.10.0: damage warning. The last plane (it shows scorch marks).
		show_message("LAST PLANE!", 2.0)
		_sfx("damage")
	else:
		show_message("LIVES LEFT %d" % state.lives)


func _destroy_enemy(e: Entity, award: bool) -> void:
	e.alive = false
	e.active = false
	e.sprite.visible = false
	if e.kind == "gun" or e.kind == "aa":
		# The bunker leaves rubble on the bank; an AA gun, scorched sandbags.
		e.sprite.rotation = 0.0
		e.sprite.texture = Sprites.get_tex("gun_rubble" if e.kind == "gun" else "aa_wreck")
		e.sprite.offset = -(e.sprite.texture.get_size() / 2.0).floor()
		e.sprite.visible = true
	state.destroyed_ids[e.id] = true
	if award:
		state.add_score(e.score)
		state.enemies_destroyed += 1
		state.record_kill(e.kind, e.score)
	if e.kind == "boss":
		# 0.10.0: the final-bridge gunboat goes down in a string of blasts.
		for k in 3:
			_spawn_explosion(e.pos + Vector2((k - 1) * 14.0, 0.0), k != 1)
		_sfx("explode_big")
		show_message("GUNBOAT SUNK +%d" % e.score if award else "GUNBOAT SUNK")
		return
	if e.kind == "gunship":
		# 0.13.0: a gunship comes down in a big blast.
		_spawn_explosion(e.pos, true)
		_spawn_explosion(e.pos + Vector2(6, 4), false)
		_sfx("explode_big")
		if award:
			show_message("GUNSHIP DOWN +%d" % e.score)
		return
	_spawn_explosion(e.pos, false)
	_sfx("explode")


## World position of turret k (0 aft, 1 fore) of the final-bridge gunboat.
func _boss_turret_pos(e: Entity, k: int) -> Vector2:
	var dx: float = BOSS_TURRETS[k]
	return e.pos + Vector2(-dx if e.vel.x < 0.0 else dx, 0.0)


## World position of a gunboat's turret (it sits forward of the middle).
func _turret_pos(e: Entity) -> Vector2:
	if e.vmove != 0.0:
		return e.pos + Vector2(0.0, -GUNBOAT_TURRET_DX if e.vel.y < 0.0 else GUNBOAT_TURRET_DX)
	return e.pos + Vector2(-GUNBOAT_TURRET_DX if e.vel.x < 0.0 else GUNBOAT_TURRET_DX, 0.0)


## 0.11.0: a heat seeker (0.11.1: launched from the crossing jet).
func _launch_seeker(from: Vector2) -> void:
	for b in enemy_bullets:
		if b.active:
			continue
		b.active = true
		b.homing = true
		b.life = 0.0
		b.decoy_t = -1.0
		b.pos = from
		b.vel = (player_pos() - from).normalized() * tuning.seeker_speed(current_speed())
		_set_bullet_look(b, "missile_seeker")
		b.sprite.rotation = b.vel.angle() - PI / 2.0
		b.sprite.visible = true
		_sfx("seeker")
		show_message("HEAT SEEKER! PRESS %s" % _chaff_button() if chaff > 0 else "HEAT SEEKER! OUTRUN IT", 1.6)
		return


## The pad button that drops chaff (X unless remapped in Options).
func _chaff_button() -> String:
	return InputSetup.code_name("pad", InputSetup.bound("pad", "chaff")).substr(0, 6)


## True while a fighter is flying or about to appear (for the HUD-free
## edge warning and the autopilot).
func fighter_warning(e: Entity) -> bool:
	return e.kind == "fighter" and e.active and e.alive and e.warn > 0.0


## Helicopters and fighters launch a missile (whoosh); shore guns pass
## "cannon" (boom), gunboats "gunboat_gun" (0.10.0: a sharper deck gun).
## `look` is the projectile sprite: "missile_heli" (magenta), "missile_jet"
## (green) or "shell" (the shore gun's yellow-orange cannon ball).
## Where the plane will be when a shot of `speed` px/s fired from `from`
## reaches it, if it keeps its current speed and drift. If the shot can't
## catch it (the plane is faster and pulling away), aim 0.6 s ahead of it.
func _lead_point(from: Vector2, speed: float) -> Vector2:
	var p := player_pos()
	var v := Vector2(lateral_vel, -current_speed())
	var t := 0.0
	for i in 6:
		var at := p + v * t
		t = from.distance_to(at) / maxf(speed, 1.0)
	var aim := p + v * t
	# Converged if the shot really arrives when the plane does.
	if absf(from.distance_to(aim) / speed - t) > 0.05 or t > 3.0:
		aim = p + v * 0.6
	return aim


func _fire_enemy(from: Vector2, at: Vector2, look: String = "missile_heli", sound: String = "missile", speed_mul: float = 1.0) -> void:
	for b in enemy_bullets:
		if b.active:
			continue
		var dir := at - from
		var aimed := look == "shell" or look == "flak"
		if not aimed:
			dir.y = maxf(dir.y, 40.0)  # missiles always head down the screen
		if look == "missile_jet":
			# 0.8.2: never flatter than 45 degrees, so a jet's missile can't
			# sweep sideways along the plane's row (only dodgeable by speed).
			dir.y = maxf(dir.y, absf(dir.x))
		elif dir.length() < 1.0:
			dir = Vector2(0, 1)  # shells aim straight at the plane, any way
		b.active = true
		b.homing = false
		b.decoy_t = -1.0
		b.pos = from
		var scale := tuning.missile_speed_scale
		if look == "shell":
			scale = tuning.shell_speed_scale
		elif look == "flak":
			scale = tuning.flak_speed_scale
		b.vel = dir.normalized() * tuning.enemy_bullet_speed * scale * speed_mul
		_set_bullet_look(b, look)
		# Missiles are drawn nose-down; turn them to face where they fly.
		b.sprite.rotation = 0.0 if aimed else b.vel.angle() - PI / 2.0
		b.sprite.visible = true
		_sfx(sound)
		return


func _set_bullet_look(b: Bullet, look: String) -> void:
	if b.look != look:
		b.look = look
		b.sprite.texture = Sprites.get_tex(look + "_hc" if Settings.high_contrast else look)
		b.sprite.offset = -(b.sprite.texture.get_size() / 2.0).floor()


## 0.11.0: a heat seeker turns toward the plane (or the chaff) at
## seeker_turn_rate and flies at seeker_speed. It blows up when its fuel
## (seeker_life) or a decoy's chaff_decoy_time runs out, and is given up
## once it falls seeker_margin px out of the view (outrun).
func _step_seeker(b: Bullet, delta: float) -> void:
	b.life += delta
	var target := player_pos()
	if b.decoy_t >= 0.0:
		b.decoy_t -= delta
		target = b.decoy_cloud[0]
		if b.decoy_t <= 0.0:
			_seeker_blast(b)
			return
	elif b.life >= tuning.seeker_life:
		_seeker_blast(b)
		return
	var speed := tuning.seeker_speed(current_speed())
	var heading := b.vel.angle()
	var want := (target - b.pos).angle()
	var turn := wrapf(want - heading, -PI, PI)
	var step := tuning.seeker_turn_rate * delta
	heading += clampf(turn, -step, step)
	b.vel = Vector2.from_angle(heading) * speed
	b.pos += b.vel * delta
	# While the plane is not outrunning it, it keeps up at the bottom edge
	# of the view instead of sagging out of sight behind a slow plane (the
	# plane sits close to the bottom at low throttle).
	if b.decoy_t < 0.0 and speed >= current_speed():
		b.pos.y = minf(b.pos.y, cam_top + VIEW_H - 4.0)
	b.sprite.rotation = heading - PI / 2.0
	var m := tuning.seeker_margin
	if b.decoy_t < 0.0 and (b.pos.y > cam_top + VIEW_H + m or b.pos.y < cam_top - m or b.pos.x < -m or b.pos.x > VIEW_W + m):
		b.active = false
		b.sprite.visible = false


func _seeker_blast(b: Bullet) -> void:
	b.active = false
	b.sprite.visible = false
	if b.pos.y > cam_top - 8.0 and b.pos.y < cam_top + VIEW_H + 8.0 and b.pos.x > -8.0 and b.pos.x < VIEW_W + 8.0:
		_spawn_explosion(b.pos, false)
		_sfx("explode")


func _step_bullets(delta: float) -> void:
	for b in bullets:
		if not b.active:
			continue
		b.pos += b.vel * delta
		if b.pos.y < cam_top - 8.0 or b.pos.x < -8.0 or b.pos.x > VIEW_W + 8.0 or _bullet_hits(b):
			b.active = false
			b.sprite.visible = false
	for b in enemy_bullets:
		if not b.active:
			continue
		if b.homing:
			_step_seeker(b, delta)
			continue
		b.pos += b.vel * delta
		if b.pos.y > cam_top + VIEW_H + 8.0 or b.pos.y < cam_top - 16.0 or b.pos.x < -8.0 or b.pos.x > VIEW_W + 8.0:
			b.active = false
			b.sprite.visible = false


func _bullet_hits(b: Bullet) -> bool:
	var br := Rect2(b.pos - Vector2(1, 3), Vector2(2, 6))
	for e in enemies:
		if e.active and e.alive and e.warn <= 0.0 and e.rect().intersects(br):
			state.shots_hit += 1
			# A hit on a barge's wheelhouse sinks it outright.
			var n := e.hp if e.kind == "barge" and _barge_weak(e).intersects(br) else 1
			_damage_enemy(e, n, b.pos)
			return true
	for g in fuel_gates:
		if g.active and g.alive and g.rect().intersects(br):
			g.alive = false
			g.sprite.visible = false
			state.destroyed_ids[g.id] = true
			_spawn_explosion(g.pos, true)
			_sfx("explode_big")
			show_message("FUEL DEPOT LOST")
			return true
	for wb in bridges:
		if wb.alive and absf(b.pos.y - wb.pos.y) <= WOOD_BRIDGE_HALF_H and b.pos.x >= wb.deck_l - 4.0 and b.pos.x <= wb.deck_r + 4.0:
			_hit_wood_bridge(wb, b.pos)
			state.shots_hit += 1
			return true
	if not state.final_bridge_destroyed and absf(b.pos.y - bridge_y()) <= BRIDGE_HALF_H:
		_hit_bridge(b.pos)
		state.shots_hit += 1
		return true
	return false


## `n` hits on an enemy: gunboats and barges take several to sink,
## everything else goes down to one.
func _damage_enemy(e: Entity, n: int, at: Vector2) -> void:
	if e.kind == "gunboat" or e.kind == "barge" or e.kind == "boss" or e.kind == "gunship":
		e.hp -= n
		if e.hp > 0:
			e.flash = 0.08
			_spawn_explosion(at, false)
			_sfx("hit")
			return
	_destroy_enemy(e, true)


## The barge's wheelhouse (at the stern): one hit there sinks it.
func _barge_weak(e: Entity) -> Rect2:
	if e.vmove != 0.0:
		var stern_y := e.pos.y + e.half.y - 10.0 if e.vel.y < 0.0 else e.pos.y - e.half.y
		return Rect2(e.pos.x - e.half.x, stern_y, e.half.x * 2.0, 10.0)
	var stern_x := e.pos.x - e.half.x if e.vel.x >= 0.0 else e.pos.x + e.half.x - 10.0
	return Rect2(stern_x, e.pos.y - e.half.y, 10.0, e.half.y * 2.0)


func _clear_bullets() -> void:
	for b in bullets + enemy_bullets:
		b.active = false
		b.sprite.visible = false


func _hit_wood_bridge(wb: Entity, at: Vector2) -> void:
	wb.hp -= 1
	wb.flash = 0.08
	_spawn_explosion(Vector2(at.x, wb.pos.y + 1.0), false)
	if wb.hp > 0:
		_sfx("hit")
		return
	_sfx("explode_big")
	wb.alive = false
	wb.collapse_t = 0.0
	state.destroyed_ids[wb.id] = true
	state.add_score(wb.score)
	state.record_kill("bridge", wb.score)
	show_message("BRIDGE DOWN +%d" % wb.score)
	for k in 4:
		var x := lerpf(wb.deck_l + 8.0, wb.deck_r - 8.0, (float(k) + 0.5) / 4.0)
		_spawn_explosion(Vector2(x, wb.pos.y), k % 2 == 0)


func _hit_bridge(at: Vector2) -> void:
	bridge_hp -= 1
	bridge_flash = 0.08
	_spawn_explosion(Vector2(at.x, bridge_y() + 2.0), false)
	if bridge_hp > 0:
		show_message("BRIDGE HIT - %d MORE" % bridge_hp)
		_sfx("bridge_hit")
		return
	_sfx("bridge_collapse")
	state.final_bridge_destroyed = true
	bridge_collapse_t = 0.0
	state.add_score(tuning.final_bridge_score)
	state.record_kill("final_bridge", tuning.final_bridge_score)
	completion_bonus_awarded = tuning.completion_bonus + tuning.bonus_per_life * state.lives \
		+ tuning.bonus_per_fuel_pct * int(state.fuel)
	state.add_score(completion_bonus_awarded)
	_award_leftover_bonus()
	if state.status == RunState.Status.ACTIVE:
		state.status = RunState.Status.COMPLETE
	show_message("BRIDGE DESTROYED!", 3.0)


## 0.15.0: points for each chaff and smart bomb not used on the river.
func _award_leftover_bonus() -> void:
	chaff_bonus_each = leftover_chaff_value(tuning, state.difficulty)
	chaff_bonus_awarded = chaff * chaff_bonus_each
	bomb_bonus_awarded = bombs * tuning.bomb_bonus
	state.add_score(chaff_bonus_awarded + bomb_bonus_awarded)


## What one unused chaff is worth on a level: a full load is worth the same
## on every level, so Hard's two count for as much as Easy's eight.
static func leftover_chaff_value(p_tuning, level: int) -> int:
	return int(p_tuning.chaff_bonus_full / maxi(1, Difficulty.chaff_for(level)))


func _step_bridge(delta: float) -> void:
	bridge_flash = maxf(0.0, bridge_flash - delta)
	if bridge_collapse_t < 0.0 or bridge_collapse_t > 1.6:
		return
	bridge_collapse_t += delta
	bridge_fx_timer -= delta
	if bridge_fx_timer <= 0.0 and bridge_collapse_t < 1.1:
		bridge_fx_timer = 0.09
		var l := geo.left_bank(course.final_bridge_progress)
		var r := geo.right_bank(course.final_bridge_progress)
		var x := _fx_rng.randf_range(l, r)
		_spawn_explosion(Vector2(x, bridge_y() + _fx_rng.randf_range(-4.0, 4.0)), _fx_rng.randf() < 0.4)


func _spawn_explosion(at: Vector2, big: bool) -> void:
	var pick: Explosion = null
	var oldest_t := -1.0
	for x in explosions:
		if not x.active:
			pick = x
			break
		if x.t > oldest_t:
			oldest_t = x.t
			pick = x
	pick.active = true
	pick.big = big
	pick.t = 0.0
	pick.sprite.position = at.round()
	pick.sprite.visible = true
	_set_explosion_frame(pick, 0)


func _set_explosion_frame(x: Explosion, frame: int) -> void:
	var tex_name := ("explosion_big_%d" if x.big else "explosion_small_%d") % frame
	x.sprite.texture = Sprites.get_tex(tex_name)
	x.sprite.offset = -(x.sprite.texture.get_size() / 2.0).floor()


func _step_explosions(delta: float) -> void:
	for x in explosions:
		if not x.active:
			continue
		x.t += delta
		var frame := int(x.t / EXPLOSION_FRAME_TIME)
		if frame >= EXPLOSION_FRAMES:
			x.active = false
			x.sprite.visible = false
		else:
			_set_explosion_frame(x, frame)


func _update_camera() -> void:
	cam_top = -roundf(scroll_progress + VIEW_H)
	position = Vector2(0.0, -cam_top)


func _sync_sprites() -> void:
	var flashing := invuln > 0.0 and int(invuln * 12.0) % 2 == 1
	# Reduce flashing (Options): a steady see-through plane instead of a blink.
	if Settings.reduce_flashing:
		player_sprite.modulate.a = 0.55 if invuln > 0.0 else 1.0
		flashing = false
	var gliding := ditch_t >= 0.0 and not ditch_down
	player_sprite.visible = player_alive and not flashing and not ditch_down
	player_shadow.visible = player_alive and not ditch_down
	# Pin the plane to the anchor row so it never jitters a pixel against the camera.
	player_sprite.position = Vector2(roundf(state.lateral_x), cam_top + roundf(current_anchor()))
	player_shadow.position = player_sprite.position + PLANE_SHADOW_OFFSET
	player_sprite.scale = Vector2.ONE
	player_shadow.scale = Vector2.ONE
	# 0.24.0: two bank steps each way, a half bank as the plane starts to
	# slide and the full bank once it is moving fast sideways.
	var plane_tex := "plane"
	var full_bank := tuning.bank_frame_threshold * 2.0
	if lateral_vel < -full_bank:
		plane_tex = "plane_left"
	elif lateral_vel < -tuning.bank_frame_threshold:
		plane_tex = "plane_left_half"
	elif lateral_vel > full_bank:
		plane_tex = "plane_right"
	elif lateral_vel > tuning.bank_frame_threshold:
		plane_tex = "plane_right_half"
	if gliding:
		# 0.23.0: losing height. The plane shrinks a step at a time (whole
		# tenths, so the pixels don't shimmer) as it sinks towards its
		# shadow, faster as it goes, and it rocks its wings as it comes down.
		var k := clampf(ditch_t / DITCH_GLIDE, 0.0, 1.0)
		var height := 1.0 - k * k
		var sc := snappedf(lerpf(DITCH_LOW_SCALE, 1.0, height), 0.1)
		player_sprite.scale = Vector2(sc, sc)
		player_shadow.scale = Vector2(sc, sc)
		player_shadow.position = player_sprite.position + (PLANE_SHADOW_OFFSET * maxf(height, 0.15)).round()
		var rock := sin(ditch_t * TAU * 0.8)
		if k > 0.2 and absf(rock) > 0.6:
			plane_tex = "plane_left" if rock < 0.0 else "plane_right"
	# Last life: the plane shows scorch marks.
	if state.lives <= 1:
		plane_tex += "_damaged"
	player_sprite.texture = Sprites.get_tex(plane_tex)
	# 0.8.2: four-frame spin at 30 frames a second (it used to flick
	# between two near-identical frames every frame and looked still).
	var prop_frame := int(_ditch_prop if gliding else anim_time * 30.0) % PROP_FRAMES.size()
	propeller.texture = Sprites.get_tex(PROP_FRAMES[prop_frame] if player_alive else "prop_a")
	muzzle.visible = player_alive and state.status == RunState.Status.ACTIVE and fire_cooldown > tuning.fire_interval - 0.05

	var wake_frame := "wake_a" if int(anim_time * 8.0) % 2 == 0 else "wake_b"
	for e in enemies:
		if not e.active:
			continue
		e.sprite.position = e.pos.round()
		if e.kind == "heli":
			var tell_on := e.telling and int(anim_time * 12.0) % 2 == 0
			e.sprite.texture = Sprites.get_tex(_skin("heli_tell" if tell_on else "heli"))
			e.rotor.texture = Sprites.get_tex("rotor_%d" % (int(anim_time * 30.0) % 4))
			continue
		if e.kind == "gunship":
			var gs_tell := e.telling and int(anim_time * 12.0) % 2 == 0
			e.sprite.texture = Sprites.get_tex("gunship_hit" if e.flash > 0.0 else ("gunship_tell" if gs_tell else "gunship"))
			e.rotor.texture = Sprites.get_tex("gunship_rotor_%d" % (int(anim_time * 30.0) % 4))
			# It banks a little into a pass.
			e.sprite.rotation = 0.0 if e.mode == 0 else -0.12 * e.dir
			continue
		if e.kind == "aa":
			var aa_on := e.telling and int(anim_time * 12.0) % 2 == 0
			e.sprite.texture = Sprites.get_tex("aa_gun_tell" if aa_on else "aa_gun")
			# The guns turn to follow the plane (drawn pointing down the river).
			e.sprite.rotation = (player_pos() - e.pos).angle() - PI / 2.0
			continue
		if e.kind == "gun" or e.kind == "fighter":
			var flash_on := e.telling and int(anim_time * 12.0) % 2 == 0
			e.sprite.texture = Sprites.get_tex(_skin(e.kind + ("_tell" if flash_on else "")))
			if e.kind == "fighter":
				# Jets are drawn nose-down; a crossing jet points along its line.
				e.sprite.rotation = e.svel.angle() - PI / 2.0 if e.dir != 0.0 else 0.0
			continue
		if e.kind == "boss":
			var left := e.vel.x < 0.0
			e.sprite.flip_h = left
			e.sprite.texture = Sprites.get_tex("boss_gunboat_hit" if e.flash > 0.0 else "boss_gunboat")
			e.wake.flip_h = left
			e.wake.texture = Sprites.get_tex(wake_frame)
			e.wake.position = Vector2(e.half.x + 4.0, 0.0) if left else Vector2(-e.half.x - 4.0, 0.0)
			for k in 2:
				var tur: Sprite2D = e.turret if k == 0 else e.turret2
				var lit := e.telling and e.gun_k == k and int(anim_time * 12.0) % 2 == 0
				tur.texture = Sprites.get_tex("gunboat_turret_tell" if lit else "gunboat_turret")
				tur.position = Vector2(-BOSS_TURRETS[k] if left else BOSS_TURRETS[k], 0.0)
				tur.rotation = (player_pos() - _boss_turret_pos(e, k)).angle() - PI / 2.0
			continue
		# Travellers are drawn end-on: bow down the screen going downriver,
		# up the screen going upriver (the wake is a child, so it turns too).
		e.sprite.rotation = 0.0 if e.vmove == 0.0 else (-PI / 2.0 if e.vel.y < 0.0 else PI / 2.0)
		var facing_left := e.vmove == 0.0 and e.vel.x < 0.0
		e.sprite.flip_h = facing_left
		e.wake.flip_h = facing_left
		e.wake.texture = Sprites.get_tex(wake_frame)
		var wake_dx := 15.0 if e.kind == "boat" else (20.0 if e.kind == "gunboat" else e.half.x + 5.0)
		e.wake.position = Vector2(wake_dx, 0.0) if facing_left else Vector2(-wake_dx, 0.0)
		if e.kind == "barge":
			e.sprite.texture = Sprites.get_tex("barge_hit" if e.flash > 0.0 else "barge")
		elif e.kind == "gunboat":
			e.sprite.texture = Sprites.get_tex("gunboat_hit" if e.flash > 0.0 else "gunboat")
			var tell_on := e.telling and int(anim_time * 12.0) % 2 == 0
			e.turret.texture = Sprites.get_tex("gunboat_turret_tell" if tell_on else "gunboat_turret")
			e.turret.position = Vector2(-GUNBOAT_TURRET_DX if facing_left else GUNBOAT_TURRET_DX, 0.0)
			# The turret is a child of the (maybe turned) hull: aim in world
			# space, then take off the hull's turn.
			e.turret.rotation = (player_pos() - _turret_pos(e)).angle() - PI / 2.0 - e.sprite.rotation

	var blink := int(anim_time * 2.5) % 2 == 0
	for g in fuel_gates:
		if not g.active:
			continue
		g.sprite.position = g.pos.round()
		if g.used:
			g.sprite.texture = Sprites.get_tex("fuel_gate_dim")
		else:
			g.sprite.texture = Sprites.get_tex("fuel_gate_blink" if blink else "fuel_gate")

	var glint := int(anim_time * 4.0) % 2 == 0
	var bob := 1.0 if int(anim_time * 2.0) % 2 == 0 else 0.0
	for pu in powerups:
		if pu.active and not pu.used:
			pu.sprite.position = pu.pos.round() + Vector2(0, bob)
			pu.sprite.texture = Sprites.get_tex("pow_%s%s" % [pu.pkind, "_b" if glint else ""])

	# Shield bubble: blinks in its last three seconds (steady with Reduce
	# flashing on).
	var shield_on := shield_t > 0.0 and player_alive
	if shield_on and shield_t < 3.0 and not Settings.reduce_flashing:
		shield_on = int(shield_t * 8.0) % 2 == 0
	shield_sprite.visible = shield_on
	if shield_on:
		shield_sprite.texture = Sprites.get_tex("shield_ring_%d" % (int(anim_time * 10.0) % 2))

	for b in bullets + enemy_bullets:
		if b.active:
			b.sprite.position = b.pos.round()


# ---------------------------------------------------------------- autopilot

## Simple pilot used by the benchmark, the title screen and the tests:
## follows the river, dodges boats, helicopters and their shots, threads the
## gaps in bridges, flies through fuel gates, and sweeps the throttle between
## both extremes (or holds `hold_throttle` when it is 0..1).
var hold_throttle := -1.0

## 0.26.3: the autopilot itself is in run_autopilot.gd.
var _autopilot: RunAutopilot = null


func autopilot_input(t: float) -> Dictionary:
	if _autopilot == null:
		_autopilot = RunAutopilot.new(self)
	return _autopilot.input(t)


# ---------------------------------------------------------------- drawing

static func _hash(n: int) -> int:
	var h := n * 374761393 + 668265263
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return h & 0x7fffffff


## Clear land kept beside each bank: the shoreline strip reaches 12 px
## inland, and decoration never touches the lethal line.
const BANK_CLEAR := 14.0


## 0.18.0: where a steam vent is in its cycle: 0 resting, 1 glowing (it
## blows next), 2 blowing steam (deadly).
func vent_stage(so: Entity) -> int:
	var t := fmod(anim_time + so.fire_t, VENT_CYCLE)
	if t >= VENT_CYCLE - VENT_BLOW:
		return 2
	if t >= VENT_CYCLE - VENT_BLOW - VENT_WARN:
		return 1
	return 0


## The drawing itself is in run_painter.gd (0.26.4).
func _painter_now() -> RunPainter:
	if _painter == null:
		_painter = RunPainter.new(self)
	return _painter


func _draw() -> void:
	_painter_now().draw()


func _draw_fx() -> void:
	_painter_now().draw_fx()


func _draw_debug() -> void:
	_painter_now().draw_debug()
