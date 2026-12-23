extends Resource
## Immutable description of one river course. The river shape is rebuilt
## from course_seed by CourseGenerator, so the same definition always gives
## the same geometry (checked by the course hash). Bump `version` whenever a
## change would make old records incomparable.

@export var id := "course"
@export var display_name := "COURSE"
@export var description := ""                ## one line for the course select card
@export var biome_id := "green_valley"
@export var version := 1
@export var course_seed := 1
@export var length_px := 12000.0
@export var launch_length_px := 1100.0
@export var launch_half_width := 100.0
@export var final_bridge_progress := 11400.0
@export var final_approach_px := 1000.0
@export var approach_half_width := 90.0
@export var max_bank_slope := 0.5            ## bank px moved per px of progress
@export var min_half_width := 38.0
@export var bank_margin := 16.0              ## minimum land at each screen edge
@export var checkpoint_spacing := 1500.0
## Relative weights for the segment picker.
@export var segment_weights := {"straight": 2, "meander": 3, "s_curve": 2, "narrow": 1}
## Scenic sections, in order: {"from": px, "name": "MEADOWS", "scenery": "meadow"|"forest",
## "weights": {segment: weight}}. A section's weights replace segment_weights
## while the generator is inside it. Empty means one section for the course.
@export var sections := []
## Authored river features the generator shapes the river around, in order:
##   {"type": "bridge", "progress": px, "half_width": px}  wide straight, wooden bridge
##   {"type": "narrows", "progress": px, "length": px, "half_width": px}  short tight channel
## Milestone 5 additions:
##   {"type": "reach", "progress": px, "length": px, "half_width": px}  held straight
##       stretch (canals, frozen lakes, canyon straights)
##   {"type": "island", "progress": px, "length": px, "half_width": px,
##       "island_hw": px, "offset": px}  river splits around an island
##   {"type": "ruin", "progress": px, "half_width": px, "gap": -1..1, "gap_w": px}
##       broken bridge: solid stubs from both banks, fly through the gap
@export var sites := []
## Authored encounters (an optional "x" gives the exact spawn x instead of
## the lane, used beside islands):
##   {"type": "boat", "progress": px, "lane": -1..1, "dir": -1|1, "speed": mult}
##   {"type": "heli", "progress": px, "lane": -1..1, "dir": -1|1, "sway": px}
## Milestone 5 additions:
##   {"type": "fighter", "progress": px, "lane": -1..1, "dir": -1|0|1}  jet that
##       dives down the view (dir 0) or sweeps across it diagonally
##   {"type": "gun", "progress": px, "side": -1|1, "hidden": bool}  shore gun
##       on a bunker at the water's edge
##   {"type": "barge", "progress": px, "lane": -1..1, "dir": -1|1}  slow cargo
##       barge, three hits or one on the wheelhouse
##   {"type": "floe", "progress": px, "lane": -1..1, "size": 0..2}  ice floe (solid)
##   {"type": "pier", "progress": px, "side": -1|1, "length": px}  pier (solid)
## 0.18.0 and later:
##   {"type": "vent", "progress": px, "lane": -1..1, "phase": s}  steam vent
##       (solid only while it blows)
##   {"type": "sandbar", "progress": px, "lane": -1..1, "size": 0..2}  sandbar (solid)
##   {"type": "rapids", "progress": px, "length": px, "push": px/s}  white
##       water that pushes the plane sideways (+ right, - left)
@export var encounters := []
## Authored fuel gates: {"progress": px, "lane": -1..1} (or "x")
@export var fuel_gates := []


## The section dictionary that covers this progress (empty if none).
func section_at(progress: float) -> Dictionary:
	var found := {}
	for sec in sections:
		if float(sec.get("from", 0.0)) <= progress:
			found = sec
		else:
			break
	return found


func bridge_sites() -> Array:
	var out := []
	for site in sites:
		if String(site.get("type", "")) == "bridge":
			out.append(site)
	return out
