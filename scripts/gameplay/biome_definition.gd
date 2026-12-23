extends Resource
## A biome pack (GDD Milestone 5): everything that makes a river look and
## sound like its environment, kept as data so a new biome needs no change
## to the player controls or enemy classes. Courses name their biome with
## CourseDefinition.biome_id; the pack lives in data/biomes/<id>.tres.
## The sprites themselves come from scripts/art/ (biome_art.gd).

@export var id := "green_valley"
## Looping music cue (assets/audio/<music>.pcm).
@export var music := "river"
## Water colours: "river", "marsh", "cold" or "harbor" (Sprites.water_sets).
@export var water := "river"
## Scenery rules by scenery name (the "scenery" of a course section).
##   {"mode": "meadow"} or {"mode": "forest"}: the Green Valley painters.
##   Generic rules:
##   {"near": [tile, ...]            tiles beside the river (picked by hash)
##    "rare": [tile, ...]            sprinkled into the near tiles (1 in 16)
##    "far": [tile, ...], "far_b": [tile, ...]  dense tiles beyond far_clear,
##                                   the two sets alternating in big clumps
##    "far_clear": px                clear land before the far tiles start
##    "props": [sprite, ...], "tries": n, "skip": n (of 5)  scenery props
##    "band": bool                   props hug the far-tile edge (like forest)
##    "shores": [kind, ...]}         shoreline strips, picked per 64 px
@export var sceneries := {}
## Sprite swaps for this biome, e.g. {"boat": "boat_ff"}.
@export var skins := {}
## Colours of the optional bridges (palette keys by role); missing roles
## keep the Green Valley wood-and-stone look.
@export var bridge := {}
## Colours of the final bridge by role, plus "fortified": true for gun
## turrets on the abutments.
@export var final_bridge := {}
## Islands: {"tiles": [tile, ...], "props": [sprite, ...], "shore": kind}
@export var island := {}
## Course-select map colours (land, water).
@export var map_land := "f"
@export var map_water := "b"
## Piers and broken bridges: {"deck": key, "deck_dark": key, "post": key, "lit": key}
@export var structures := {}


func skin(sprite_name: String) -> String:
	return String(skins.get(sprite_name, sprite_name))


func scenery(name: String) -> Dictionary:
	if sceneries.has(name):
		return sceneries[name]
	for k in sceneries:
		return sceneries[k]
	return {"mode": "meadow"}
