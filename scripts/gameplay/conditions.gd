extends RefCounted
## 0.14.0: flying conditions, chosen on the river select screen (X on the
## pad, C on the keyboard) and saved: DAY (the game as it was), NIGHT and
## FOG. They change only what you can see, not the enemies or scoring, so
## records and high-score tables are shared with day flights.
##
##   NIGHT  the river is dark; the plane's headlight lights a cone ahead,
##          and shots, explosions and fuel pads glow.
##   FOG    a haze that thickens with distance ahead of the plane (close by
##          stays clear), with fog banks drifting down the river.
##
## Both are drawn as one or two full-view overlays plus small glow sprites
## (no 2D lights), so they cost the Pi almost nothing.

const DAY := 0
const NIGHT := 1
const FOG := 2
const NAMES := ["DAY", "NIGHT", "FOG"]
const KEYS := ["day", "night", "fog"]
const NOTES := [
	"CLEAR DAYLIGHT",
	"DARK RIVER: YOUR HEADLIGHT SHOWS THE WAY, SHOTS GLOW",
	"THICK FOG AHEAD: TARGETS APPEAR LATE",
]
const COLOURS := ["r", "t", "p"]


static func clamp_mode(mode: int) -> int:
	return clampi(mode, DAY, FOG)


static func name_of(mode: int) -> String:
	return NAMES[clamp_mode(mode)]


## "--conditions=night" and friends; -1 if the text is not a name.
static func from_key(key: String) -> int:
	return KEYS.find(key.strip_edges().to_lower())
