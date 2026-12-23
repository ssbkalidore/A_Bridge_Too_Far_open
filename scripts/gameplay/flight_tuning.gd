extends Resource
## Flight, fuel, combat and scoring values for one ruleset.
## Values come from the GDD's "proposed" tables unless noted; tune them in
## data/balance/flight_tuning.tres, not in code.

@export_group("Throttle and camera")
@export var min_speed := 64.0                ## world px/s at throttle 0
@export var max_speed := 150.0               ## world px/s at throttle 1
## 0.16.0: real-world units on the HUD. One nautical mile is this many
## world px, so the plane's px/s become knots (x 3600 / px_per_nm): 154 kts
## at throttle 0, 257 at half, 360 at full, and a 36,000 px river is 24 NM.
## Speed and distance agree: at the knots shown, the NM count down in real
## time. Display only; the flight itself still uses min/max_speed.
@export var px_per_nm := 1500.0
@export var anchor_y_min_throttle := 226.0   ## plane screen Y at throttle 0 (256 px view)
@export var anchor_y_max_throttle := 108.0   ## plane screen Y at throttle 1
@export var start_throttle := 0.35
@export var throttle_rate := 1.1             ## throttle units per second at full input

@export_group("Steering")
@export var lateral_speed := 120.0           ## px/s at full stick
@export var lateral_accel := 900.0           ## px/s^2 ease toward target speed
@export var bank_frame_threshold := 40.0     ## lateral speed that shows bank frames
@export var player_hitbox_half := Vector2(5, 8)  ## inset from the plane sprite (24x24 since 0.27.1)

@export_group("Cannon")
@export var fire_interval := 0.12
@export var bullet_speed := 300.0            ## added to current forward speed

@export_group("Lives and recovery")
@export var start_lives := 3
@export var ready_time := 2.0
@export var respawn_delay := 1.2
@export var respawn_min_fuel := 50.0
@export var invuln_time := 2.0
@export var crash_time_penalty_ms := 10000
@export var crash_score_penalty := 500

@export_group("Fuel")
@export var start_fuel := 100.0
@export var fuel_drain_min := 24.0           ## % per minute at throttle 0 (doubled from 12 in 0.4.2)
@export var fuel_drain_max := 52.8           ## % per minute at throttle 1 (doubled from 24, then +10%)
@export var fuel_gate_amount := 35.0
@export var low_fuel_warn := 25.0
@export var critical_fuel_warn := 10.0

@export_group("Targets and scoring")
@export var boat_score := 100
@export var boat_speed := 30.0
@export var final_bridge_hp := 6  # 0.8.1: was 3; 0.9.1: was 4
@export var final_bridge_score := 1500
@export var completion_bonus := 1000
@export var bonus_per_life := 100
@export var bonus_per_fuel_pct := 5
## 0.15.0 leftover bonus, paid when the final bridge goes down: a full load
## of unused chaff is worth this on every level (each one is worth this
## divided by the level's load: 50 Easy, 100 Normal, 200 Hard), and each
## unused smart bomb is worth bomb_bonus.
@export var chaff_bonus_full := 400
@export var bomb_bonus := 250
@export var extra_life_every := 10000        ## 0.12.0: an extra life each time the score passes a multiple of this
@export var final_alert_distance := 900.0

@export_group("Helicopters")
@export var heli_score := 150
@export var heli_first_shot := 1.2           ## s after it comes into view
@export var heli_fire_interval := 2.4
@export var heli_tell_time := 0.5            ## s it flashes amber before each shot
@export var heli_sway_speed := 1.4           ## radians per second
@export var enemy_bullet_speed := 75.0       ## world px/s

@export_group("Milestone 5 enemies")
@export var fighter_score := 200
@export var fighter_speed := 70.0            ## world px/s down the river (toward the player)
@export var fighter_cross_speed := 95.0      ## px/s across the river on a crossing path
@export var fighter_warn_time := 0.8         ## s the edge warning shows before a jet appears
## 0.8.1 crossing jets: in at a top corner, out past the far side.
@export var fighter_cross_time := 2.4        ## s from the top corner to off the far side
@export var fighter_cross_exit := 0.72       ## height it leaves at, as a fraction of the view (never below the plane)
@export var gun_score := 125
@export var gun_first_shot := 0.2
@export var gun_fire_interval := 2.6
@export var gun_second_shot := 1.0             ## second shot of each pair, s after the first (0.5.6: was 2)
@export var shell_speed_scale := 1.15          ## 0.5.4: cannon shells, x enemy_bullet_speed
@export var missile_speed_scale := 1.2         ## 0.5.6: jet and helicopter missiles, x enemy_bullet_speed
@export var gun_tell_time := 0.5
@export var barge_score := 175
@export var barge_hp := 3                    ## hits to sink (one hit on the wheelhouse does it)
@export var barge_speed := 12.0

@export_group("Wooden bridges")
@export var wood_bridge_hp := 6              ## 0.9.1: was 2
@export var wood_bridge_score := 300

@export_group("0.9.0 gunboats")
@export var gunboat_hp := 5                  ## hits to sink (0.9.1: was 3)
@export var gunboat_score := 250
@export var gunboat_speed := 16.0            ## 0.9.1: x1.3 px/s, always heading upriver
@export var gunboat_first_shot := 0.25       ## s after it comes into play just above the view (0.9.4: was 0.9 once in range)
@export var gunboat_fire_interval := 1.2     ## s between shells (0.9.1: 1.3, 0.9.0: 2.8)
@export var gunboat_shell_speed := 1.05      ## 0.9.2: x the shore-gun shell speed
@export var gunboat_upriver_scale := 1.1     ## 0.9.3: upriver speed x this (stays on screen longer)
@export var gunboat_shots := 3               ## 0.9.1: shells per gunboat, then it stops firing
@export var gunboat_tell_time := 0.5
@export var gunboat_min_range := 50.0        ## px ahead of the plane: no shot from closer (0.9.4: was 60)
@export var gunboat_min_range_behind := 30.0 ## 0.9.4: px from the plane once it has passed

@export_group("0.10.0 final-bridge gunboat")
@export var boss_hp := 8                     ## hits to sink
@export var boss_score := 1000
@export var boss_speed := 42.0               ## px/s across the river, bank to bank
@export var boss_gap := 110.0                ## px in front of (below) the final bridge
@export var boss_first_shot := 0.5           ## s after it comes into play
@export var boss_fire_interval := 1.2        ## s between shells, from alternate turrets (as gunboats)
@export var boss_min_range := 50.0           ## px ahead of the plane: no shot from closer (as gunboats)
@export var boss_tell_time := 0.5

@export_group("0.9.0 bridge AA guns")
@export var aa_score := 150
@export var aa_first_shot := 0.3             ## first gun; the second fires half an interval later
@export var aa_fire_interval := 1.3          ## s between bursts from each gun (0.22.0: was 1.6)
@export var aa_tell_time := 0.4
@export var aa_min_range := 40.0             ## px from the gun to the plane: no burst from closer (0.22.0: was 90 px ahead)
@export var flak_speed_scale := 1.25         ## x enemy_bullet_speed

@export_group("0.9.0 power-ups")
@export var spread_time := 15.0              ## s of three-way fire
@export var spread_angle := 0.2              ## side shots' sideways speed, as a fraction of forward
@export var shield_time := 30.0              ## s, or until it stops one hit
@export var shield_grace := 0.6              ## s of safety after the shield pops
@export var smart_bomb_damage := 5           ## 0.9.1: hits dealt to every enemy on screen
@export var smart_bomb_max := 2              ## 0.9.1: most bombs a plane can carry (0.16.0: 2, one per bomb pod on a river)

@export_group("0.11.0 heat seekers and chaff")
## A crossing jet fires one heat seeker seeker_launch_delay s after it
## appears. The seeker flies seeker_speed_ratio x the plane's speed, but never
## faster than seeker_speed_ratio x the speed at seeker_ref_throttle, so
## flying faster than that outruns it.
@export var seeker_ref_throttle := 0.25      ## throttle whose speed sets the cap (minimum + 25% of the range)
@export var seeker_speed_ratio := 1.25       ## x the plane's speed (and x the speed at the cap)
@export var seeker_turn_rate := 2.4          ## radians per second it can turn toward the plane
@export var seeker_launch_delay := 2.1       ## s after a crossing jet appears before it fires (0.11.1: 2, 0.12.0: 2.75, 0.12.1: 2.1)
@export var seeker_life := 8.0               ## s before it runs out of fuel and blows up
@export var seeker_margin := 64.0            ## px outside the view before a seeker is given up (outrun)
@export var chaff_decoy_time := 2.0          ## s a decoyed seeker chases the chaff before it blows up
@export var chaff_cloud_time := 2.0          ## s the chaff cloud shows (as long as it decoys)

@export_group("0.13.0 helicopter gunships")
## A gunship guards every lesser (wooden) bridge, never the final bridge.
## It waits gunship_start_gap px in front of the bridge; once the plane
## comes up, it backs off up the river ahead of the plane (staying near
## the top of the view) until it is gunship_hold_gap px from the bridge,
## and holds there. Every few seconds it flashes, slides over the plane's
## line and rakes a strip gunship_pass_width px wide with gunship_rounds
## cannon rounds fired straight down. Three hits bring it down.
@export var gunship_hp := 3
@export var gunship_score := 400
@export var gunships_per_bridge := 1         ## Difficulty: Easy 1, Normal 1, Hard 2 (0.25.0 had 1 on Hard; 0.26.0 brings back 2)
@export var gunship_stagger := 450.0         ## 0.26.0: px (0.3 nm) between the two gunships on Hard: the first waits and holds this much further down the river
@export var gunship_start_gap := 330.0       ## px in front of (below) its bridge where it waits
@export var gunship_hold_gap := 60.0         ## px in front of the bridge where it stops backing off
@export var gunship_lead := 175.0            ## px ahead of the plane it keeps while backing off
@export var gunship_first_pass := 0.9        ## s after the plane comes in range before the first pass
@export var gunship_pause := 1.6             ## s between passes (Difficulty: Easy 2.1, Hard 1.25)
@export var gunship_rounds := 4              ## rounds per pass (Difficulty: Easy 3, Hard 5)
@export var gunship_pass_width := 96.0       ## px across the river each pass rakes
@export var gunship_move_speed := 101.25     ## px/s sliding over to the start of a pass (0.13.1: 25% slower, was 150; 0.14.3: 10% slower again)
@export var gunship_rake_speed := 70.875     ## px/s across the river while firing (0.13.1: 25% slower, was 105; 0.14.3: 10% slower again)
@export var gunship_round_speed := 1.5       ## x enemy_bullet_speed (rounds fly straight down)
@export var gunship_tell_time := 0.5         ## s it flashes before each pass
@export var gunship_min_range := 60.0        ## px ahead of the plane: no new pass from closer
@export var gunship_max_range := 240.0       ## px ahead of the plane: starts passes once this close


## The fastest a heat seeker flies (px/s): 1.25 x the speed at 25% throttle.
func seeker_max_speed() -> float:
	return seeker_speed_ratio * speed_for(seeker_ref_throttle)


## A heat seeker's speed while the plane flies at `plane_speed`.
func seeker_speed(plane_speed: float) -> float:
	return minf(seeker_speed_ratio * plane_speed, seeker_max_speed())


func speed_for(throttle: float) -> float:
	return lerpf(min_speed, max_speed, throttle)


## The airspeed the HUD shows, in knots, at `throttle` (0.8.3 showed 95 to
## 240 with no unit). Display only; it does not change how fast the plane flies.
func shown_speed(throttle: float) -> int:
	return int(roundf(knots(speed_for(clampf(throttle, 0.0, 1.0)))))


## 0.16.0: world px/s as knots (nautical miles per hour).
func knots(px_per_s: float) -> float:
	return px_per_s * 3600.0 / px_per_nm


## 0.16.0: world px as nautical miles.
func nm(px: float) -> float:
	return px / px_per_nm


## 0.16.0: a distance still to fly, as "4.2 NM": tenths, rounded up so it
## only reads 0.0 once you're there, and never below zero.
func nm_text(px: float) -> String:
	var tenths := ceilf(nm(px) * 10.0 - 0.001)
	if tenths <= 0.0:
		tenths = 0.0  # also turns -0.0 into 0.0
	return "%.1f NM" % (tenths / 10.0)


func anchor_for(throttle: float) -> float:
	return lerpf(anchor_y_min_throttle, anchor_y_max_throttle, throttle)
