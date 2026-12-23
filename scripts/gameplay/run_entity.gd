## One thing in a RunWorld: an enemy, fuel pad, power-up pod, wooden
## bridge or solid obstacle (0.26.3: was the class RunWorld.Entity, which
## still names it).

var id := ""
var kind := ""
var spawn_progress := 0.0
var spawn_x := 0.0
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var half := Vector2(8, 5)
var base_speed := 0.0
var dir := 1.0
var score := 0
var alive := true
var active := false
var used := false
var anim_t := 0.0
var sprite: Sprite2D = null
var wake: Sprite2D = null
# Helicopters
var sway := 0.0
var fire_t := 0.0
var telling := false
var rotor: Sprite2D = null
var shadow: Sprite2D = null
# Wooden bridges
var hp := 1
var flash := 0.0
var collapse_t := -1.0
var deck_l := 0.0
var deck_r := 0.0
var towers: Array[Rect2] = []
var announced := false
# Milestone 5: fighters (0 dive, +-1 cross), shore guns, barges, solids.
var side := 0.0
var gone := false
var warn := 0.0
var size := 0
var length := 0.0
# 0.5.2: boats and barges that travel along the river. vmove0 is the
# course setting (+1 upriver, -1 downriver, 0 side to side); vmove is the
# current mode (a traveller turns to cruise side to side when it has
# gone `travel0` px). `lane` keeps it at the same place across the
# river through bends.
var vmove0 := 0.0
var vmove := 0.0
var vspeed := 0.0
var travel0 := 0.0
var travel := 0.0
var lane := 0.0
# 0.5.4: a shore gun's second shot of the pair is on its way.
var follow_up := false
# 0.8.1: a crossing jet flies a fixed line across the view, so it keeps
# its height on screen (sy) and its velocity in screen space (svel).
var sy := 0.0
var svel := Vector2.ZERO
# 0.9.0: gunboat turret, AA gun first-shot delay, power-up kind.
var turret: Sprite2D = null
var delay0 := 0.0
var pkind := ""
# 0.9.1: shells a gunboat has left to fire.
var shots_left := 0
# 0.10.0: the final-bridge gunboat's second turret, and which fires next.
var turret2: Sprite2D = null
var gun_k := 0
# 0.13.0 gunships: 0 hovering, 1 sliding over to start a pass, 2 raking
# the river with its gun; where the pass ends; the bridge it guards and
# how close to it it holds.
var mode := 0
var strafe_to := 0.0
var bridge_p := 0.0
var hold_p := 0.0

func rect() -> Rect2:
	return Rect2(pos - half, half * 2.0)
