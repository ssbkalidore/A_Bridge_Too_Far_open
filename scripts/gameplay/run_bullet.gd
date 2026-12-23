## A shot in a RunWorld, the plane's or an enemy's (0.26.3: was the class
## RunWorld.Bullet, which still names it).

var active := false
var look := ""
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var sprite: Sprite2D = null
# 0.11.0: a crossing jet's heat seeker steers after the plane. Chaff
# decoys it: it chases `decoy_at` and blows up when decoy_t runs out.
var homing := false
var life := 0.0
var decoy_t := -1.0
var decoy_cloud: Array = []  # the chaff cloud it chases: [position, age]
