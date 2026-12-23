extends RefCounted
## 0.10.0: difficulty levels. Normal is the game as it was through 0.9.4.
##
##   EASY    15% fewer enemies, fuel lasts longer (10% less fuel burned).
##   NORMAL  unchanged.
##   HARD    15% more enemies, and every enemy shot (helicopter and jet
##           missiles, shore-gun and gunboat shells, AA flak) flies 20%
##           faster.
##
## 0.11.0: chaff for the jets' heat seekers, per river: 8 Easy, 4 Normal,
## 2 Hard.
##
## 0.12.0: exactly 5 crossing jets per river on every level (Normal changes
## too: the rivers had 0 to 12 of them).
##
## 0.13.0: helicopter gunships guard the lesser (wooden) bridges, never the
## final bridge. Three hits each on every level. Easy: one per bridge, 3
## rounds a pass, 2.1 s between passes. Normal: one per bridge, 4 rounds,
## 1.6 s. Hard: two per bridge (they take turns), 5 rounds, 1.25 s, and
## their rounds fly 20% faster like every Hard shot.
##
## "Enemies" are the things that move or shoot on the river: patrol boats,
## helicopters, jets, shore guns, cargo barges and gunboats. The count of
## each type is scaled on its own (rounded, so a river with 4 gunboats gets
## 3 on Easy and 5 on Hard). Ice floes, piers, fuel pads, power-ups, the
## bridges with their AA guns and the final-bridge gunboat are the same on
## every level.
##
## 0.25.0 (balance pass): Easy has 15% fewer of every enemy type,
## crossing jets included (5 -> 4). Hard has 15% more of the SHOOTING
## enemies only (gunboats, helicopters, diving jets, shore guns); patrol
## boats, cargo barges and the 5 crossing jets stay as on Normal. Bridge AA
## guns and the final-bridge gunboat are the same on every level.
## Gunships: one per lesser bridge on Easy and Normal; 0.26.0: two on Hard,
## the first 0.3 nm further down the river than the second. On the crowded rivers
## the extra Hard shooters may sit closer together than usual: the game is
## meant to be much harder there.
##
## High scores and personal bests are kept separately for each level. Normal
## keeps the tables saved before 0.10.0.

const EncounterShuffler = preload("res://scripts/generation/encounter_shuffler.gd")

const EASY := 0
const NORMAL := 1
const HARD := 2
const NAMES := ["EASY", "NORMAL", "HARD"]
const KEYS := ["easy", "normal", "hard"]

const ENEMY_KINDS := ["boat", "heli", "fighter", "gun", "barge", "gunboat"]
const ENEMY_SCALE := [0.85, 1.0, 1.15]
## 0.25.0: the types Hard adds to. Boats and barges keep their Normal count.
const SHOOTER_KINDS := ["heli", "fighter", "gun", "gunboat"]
const FUEL_SCALE := [0.9, 1.0, 1.0]
const SHOT_SCALE := [1.0, 1.0, 1.2]
## 0.11.0: chaff each plane carries for a river (X on the pad). The heat
## seekers it decoys keep the same speed on every level (no Hard speed-up).
const CHAFF := [8, 4, 2]
## 0.12.0: crossing (diagonal) jets per river; they are not scaled with the
## other enemies. Diving jets still are. 0.25.0: Easy has 15% fewer of them
## too (5 -> 4).
const CROSSING_JETS_BY_LEVEL := [4, 5, 5]
## 0.13.0 gunships per lesser bridge, rounds per strafing pass, and the
## seconds between passes, per level. 0.25.0: one gunship per bridge on
## every level (Hard had two). 0.26.0: two again on Hard, 0.3 nm apart
## (FlightTuning.gunship_stagger), so you meet one and then the other.
const GUNSHIPS := [1, 1, 2]
const GUNSHIP_ROUNDS := [3, 4, 5]
const GUNSHIP_PAUSE := [2.1, 1.6, 1.25]
## An added enemy stays this far from every other encounter where it can.
const ADD_GAP := 160.0


static func clamp_level(level: int) -> int:
	return clampi(level, EASY, HARD)


static func chaff_for(level: int) -> int:
	return CHAFF[clamp_level(level)]


static func name_of(level: int) -> String:
	return NAMES[clamp_level(level)]


## "--difficulty=hard" and friends; -1 if the text is not a level name.
static func from_key(key: String) -> int:
	return KEYS.find(key.strip_edges().to_lower())


## A copy of the flight tuning for this level (the shared resource itself
## for Normal). Fuel burn is scaled on Easy; enemy shot speed on Hard:
## every shot's speed is enemy_bullet_speed times its own scale.
static func tuning_for(base, level: int):
	level = clamp_level(level)
	if level == NORMAL:
		return base
	var t = base.duplicate()
	t.fuel_drain_min = base.fuel_drain_min * FUEL_SCALE[level]
	t.fuel_drain_max = base.fuel_drain_max * FUEL_SCALE[level]
	t.enemy_bullet_speed = base.enemy_bullet_speed * SHOT_SCALE[level]
	t.gunships_per_bridge = GUNSHIPS[level]
	t.gunship_rounds = GUNSHIP_ROUNDS[level]
	t.gunship_pause = GUNSHIP_PAUSE[level]
	return t


## How many of a type a river with `n` of them gets on this level. With no
## `kind`, the plain 15% either way.
static func scaled_count(n: int, level: int, kind: String = "") -> int:
	level = clamp_level(level)
	if level == HARD and kind != "" and not (kind in SHOOTER_KINDS):
		return n
	return maxi(0, roundi(n * ENEMY_SCALE[level])) if n > 0 else 0


## 0.25.0: crossing jets on this level (4 on Easy, 5 otherwise).
static func crossing_jets_for(level: int) -> int:
	return CROSSING_JETS_BY_LEVEL[clamp_level(level)]


## A copy of `course` with the enemy counts for this level (the course itself
## for Normal). Easy drops evenly spaced enemies of each type; Hard adds
## copies of evenly spaced shooters in the widest free stretches of river, using
## the random layout's fairness rules. Call this before shuffling, so a
## random layout spreads the new set out as usual.
static func adjusted(course, geo, level: int):
	level = clamp_level(level)
	var out = course.duplicate()
	out.encounters = adjusted_encounters(course, geo, level)
	return out


static func adjusted_encounters(course, geo, level: int) -> Array:
	var all: Array = course.encounters.duplicate(true)
	var by_kind := {}  # type -> indices into `all`, by progress
	for i in all.size():
		var k := String(all[i].get("type", "boat"))
		if is_crossing(all[i]):
			continue  # 0.12.0: a fixed number on every level (below)
		if k in ENEMY_KINDS:
			if not by_kind.has(k):
				by_kind[k] = []
			by_kind[k].append(i)
	var drop := {}
	var add := []
	for k in ENEMY_KINDS:
		if not by_kind.has(k):
			continue
		var list: Array = by_kind[k]
		list.sort_custom(func(a, b): return float(all[a]["progress"]) < float(all[b]["progress"]))
		var n := list.size()
		var diff := scaled_count(n, level, k) - n
		for j in absi(diff):
			# Evenly spread picks: the middle of each of |diff| equal shares.
			var src: int = list[mini(n - 1, int((j + 0.5) * n / absi(diff)))]
			if diff < 0:
				drop[src] = true
			else:
				var c: Dictionary = all[src].duplicate(true)
				c.erase("x")  # beside-an-island spots are not copied
				add.append(c)
	var result := []
	for i in all.size():
		if not drop.has(i):
			result.append(all[i])
	for c in add:
		var p := _free_spot(course, geo, result, c)
		if p < 0.0:
			continue
		c["progress"] = snappedf(p, 0.1)
		result.append(c)
	result = _set_crossing_jets(course, geo, result, crossing_jets_for(level))
	result.sort_custom(func(a, b): return float(a["progress"]) < float(b["progress"]))
	return result


static func is_crossing(e: Dictionary) -> bool:
	return String(e.get("type", "")) == "fighter" and float(e.get("dir", 0.0)) != 0.0


## Keeps `want` crossing jets: evenly spread ones if there are more, or adds
## new ones (alternating sides) in the widest free stretches of river.
static func _set_crossing_jets(course, geo, enc: Array, want: int) -> Array:
	var cross := []
	for e in enc:
		if is_crossing(e):
			cross.append(e)
	cross.sort_custom(func(a, b): return float(a["progress"]) < float(b["progress"]))
	var n := cross.size()
	if n > want:
		var keep := {}
		for j in want:
			keep[cross[int((j + 0.5) * n / want)]] = true
		var out := []
		for e in enc:
			if not is_crossing(e) or keep.has(e):
				out.append(e)
		return out
	var out2 := enc.duplicate()
	for j in want - n:
		var c := {"type": "fighter", "lane": 0.0, "dir": 1 if (n + j) % 2 == 0 else -1}
		var p := _free_spot(course, geo, out2, c)
		if p < 0.0:
			continue
		c["progress"] = snappedf(p, 0.1)
		out2.append(c)
	return out2


## The spot furthest from every other encounter (at least ADD_GAP where it
## can) that suits `e`, outside the launch stretch, the final approach,
## bridges, narrows, islands and fuel pads. -1 if there is none.
static func _free_spot(course, geo, current: Array, e: Dictionary) -> float:
	var zones: Array = EncounterShuffler._zones(course, geo, [])
	var lo: float = course.launch_length_px + 600.0
	var hi: float = course.final_bridge_progress - course.final_approach_px - 450.0
	var kind := String(e.get("type", "boat"))
	var taken := []
	for o in current:
		taken.append(float(o["progress"]))
	var guns := []
	for o in current:
		if String(o.get("type", "")) == "gun":
			guns.append(float(o["progress"]))
	var best := -1.0
	var best_d := -1.0
	var p := lo
	while p <= hi:
		if not EncounterShuffler._in_zones(p, zones) and EncounterShuffler._fits(e, kind, p, geo, zones, guns, current):
			var d := 1e9
			for q in taken:
				d = minf(d, absf(q - p))
			# Shooters keep out of the respawn grace zones where they can.
			if kind in EncounterShuffler.HARD or kind == "gunboat":
				if EncounterShuffler._in_grace(p, course):
					d = minf(d, ADD_GAP * 0.5)
			if d > best_d:
				best_d = d
				best = p
		p += 10.0
	return best
