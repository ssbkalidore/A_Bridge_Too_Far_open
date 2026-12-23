extends Node
## Master palette (autoload "Palette").
##
## Every pixel the game draws comes from this table. Sprites are authored as
## strings of palette keys or shaded material masks (scripts/art/), terrain
## is generated from palette ramps, and code-drawn shapes ask for colors by
## key, so nothing can sneak outside the palette. The design rule (GDD 12) is
## at most 256 colors per frame; the master palette has 121 (Green Valley's
## 64, 21 for the Milestone 5 rivers, 3 for Ember Basin, 3 for Emerald
## Delta and 30 for the 0.24.0 vehicle ramps). Add new colors here
## only; tools/export_art_previews.gd rewrites assets/palettes/ from this.
##
## Ramps run dark to light. Each key is one character so sprite text stays a
## one-character-per-pixel grid.

const COLORS := {
	# Water (7)
	"L": "0c1f3f", # abyss
	"a": "163a6e", # deep water
	"b": "22579a", # water
	"M": "2f72b8", # water light
	"c": "4d93d4", # shallows / ripple
	"N": "86c3ec", # shallows light
	"d": "d4eefa", # foam
	# Grass and foliage (8)
	"O": "0d2a12", # canopy deepest
	"K": "163a1a", # forest shadow
	"e": "1f4d22", # grass dark
	"f": "2f7a2f", # grass
	"P": "3f8f34", # grass mid
	"g": "55a83c", # grass light
	"h": "8ccf4f", # grass highlight
	"Q": "c4e67e", # leaf glint
	# Pine (3)
	"W": "0f3a32", # pine dark
	"X": "1f5e4c", # pine
	"Y": "3a8a68", # pine light
	# Earth and sand (7)
	"R": "3a2412", # earth darkest
	"i": "5a3b1f", # dirt dark / timber
	"j": "8b6a3a", # dirt
	"S": "a8844e", # dirt light
	"k": "c9a46a", # sand
	"l": "e8d49a", # sand light
	"T": "f6ecc4", # sand highlight
	# Crops (2)
	"U": "a0802c", # wheat dark
	"V": "d8b448", # wheat
	# Neutrals (5)
	"m": "14161c", # outline
	"n": "3c3f4a", # gray dark
	"o": "6c7180", # gray
	"p": "a4aab6", # gray light
	"q": "eef0f4", # white
	# Player accents (4)
	"r": "ffcc33", # yellow
	"0": "fff08a", # yellow highlight
	"s": "e0662a", # orange
	"t": "5fd3e8", # cockpit cyan
	# Hostile (5)
	"2": "3c0e0c", # red darkest
	"v": "6e1a18", # red dark
	"u": "b8322a", # red
	"1": "ee6a50", # red light
	"w": "ff4fd8", # hostile projectile magenta
	# Hostile hulls and metal (3)
	"3": "25303e", # hull dark
	"4": "435266", # hull
	"5": "6f8299", # hull light
	# Friendly / signals (3)
	"x": "ffa020", # amber light
	"y": "2fd060", # signal green
	"z": "1f7a3c", # signal green dark
	# Stone (4)
	"7": "3a3832", # stone darkest
	"B": "5e5a52", # stone dark
	"A": "8a8478", # stone
	"6": "bcb6aa", # stone light
	# Flowers (1)
	"8": "e86a9a", # pink blossom
	# Interface (6)
	"C": "0d1018", # HUD background
	"D": "1d2533", # HUD panel
	"9": "2a3850", # HUD bevel shadow side
	"E": "3d4f6b", # HUD frame
	"@": "5a7398", # HUD bevel light
	"J": "7d8fa8", # HUD dim text
	# Fire and smoke (6)
	"F": "fff1a8", # fire core
	"G": "ffb030", # fire
	"H": "e04a1a", # fire dark
	"%": "7a5a50", # smoke light
	"I": "4a2a22", # smoke
	"&": "2a1814", # smoke dark
	# --- Milestone 5 biome packs. Each new river adds a few ramps; frames
	# still use far fewer than 256 colours.
	# Redstone Gorge: canyon rock, ochre to terracotta (kept browner than the
	# hostile red so rock never reads as an enemy) and dry sage scrub (7).
	"(": "3e2016", # canyon shadow
	")": "6e3a22", # rock dark
	"[": "9a5430", # terracotta
	"]": "c27a46", # ochre
	"{": "dca468", # ochre light
	"}": "6f7a4c", # sage
	"Z": "9aa46a", # sage light
	# Blackwater Marsh: murky green-brown water and olive bog plants (6).
	"<": "142a26", # marsh water deep
	">": "1f3d33", # marsh water
	"^": "33574a", # marsh water light
	"_": "3d4a1e", # olive dark
	"~": "5f6e2c", # olive
	"|": "8e9646", # olive light / reed tops
	# Frostfall River: snow and ice, blue-shaded whites (4).
	"!": "7d93b4", # snow shadow
	"#": "a9bfd9", # snow shade
	"$": "d6e4f2", # snow
	"-": "123a5c", # cold water
	# Iron Harbor: concrete, asphalt and rust (4).
	"/": "2a2e36", # asphalt
	":": "565c66", # concrete dark
	";": "868c94", # concrete
	"=": "b2b6ba", # concrete light
	# 0.18.0 Ember Basin: mineral-teal crater-lake water, bluer than the
	# marsh and well clear of the blue-grey hulls (3). The basalt, ash and
	# lava come from the smoke and fire ramps above.
	"*": "0f3440", # ember water deep
	"+": "1a5560", # ember water
	",": "2f7f86", # ember water light
	# 0.19.0 Emerald Delta: muddy olive-brown delta water.
	"?": "3a3418", # delta water deep
	"'": "5e5426", # delta water
	"`": "8a7c44", # delta water light
	# --- 0.24.0 vehicle ramps (A1200 AGA pass). Long, hue-shifted ramps
	# (cool shadows, warm highlights) for the plane and the enemy craft, so
	# hand-placed light and shadow can round off fuselages, hulls and
	# rotors the way 256-colour AGA sprites did. Keys are single letters
	# outside ASCII because every ASCII key is taken.
	# Player steel: blue-black to warm white, the plane only (8).
	"À": "151b28", # steel deepest
	"Á": "262f42", # steel shadow
	"Â": "3b4860", # steel dark
	"Ã": "576781", # steel
	"Ä": "7d8ea6", # steel mid
	"Å": "a9b8c9", # steel light
	"Æ": "d5dee6", # steel bright
	"Ç": "fbf8e8", # steel glint
	# Player trim: burnt amber to pale yellow, round the existing yellows (3).
	"È": "5a300c", # trim deepest
	"É": "9c5a14", # trim dark
	"Ê": "d68a1c", # trim
	# Canopy glass (4).
	"Ì": "0a1830", # glass deepest
	"Í": "163e6a", # glass dark
	"Î": "2a78ac", # glass
	"Ï": "c4f4ff", # glass glint
	# Hostile red, filled out to seven steps (3).
	"Ð": "941f18", # red mid-dark
	"Ñ": "d84c34", # red mid-light
	"Ò": "ff9c78", # red glint
	# Navy hull, filled out to eight steps (5).
	"Ô": "121822", # hull deepest
	"Õ": "334052", # hull dark-mid
	"Ö": "586c84", # hull mid
	"Ø": "98aabe", # hull light
	"Ù": "c8d4e0", # hull glint
	# Olive drab for the gunship, filled out to seven steps (4).
	"Ú": "1a200c", # olive deepest
	"Û": "4d5a26", # olive dark-mid
	"Ü": "76843a", # olive mid-light
	"Ý": "b8bc72", # olive glint
	# Warm tell and engine glow, a darker base (1).
	"Þ": "8a3a10", # ember dark
	# Teak deck, between the earth ramp steps (2).
	"ß": "6e4a26", # teak dark
	"à": "b08850", # teak light
}

## Named ramps (dark to light) used by the material shader in
## scripts/art/pixel_art.gd and by generated terrain.
const RAMPS := {
	"water": ["L", "a", "b", "M", "c", "N", "d"],
	"grass": ["O", "K", "e", "f", "P", "g", "h", "Q"],
	"pine": ["O", "W", "X", "Y", "g"],
	"earth": ["R", "i", "j", "S", "k", "l", "T"],
	"stone": ["7", "B", "A", "6"],
	"metal": ["n", "o", "p", "q"],
	"hull": ["3", "4", "5", "p"],
	"red": ["2", "v", "u", "1"],
	"hud": ["C", "D", "9", "E", "@", "J"],
	"fire": ["&", "I", "H", "G", "F"],
	"canyon": ["(", ")", "[", "]", "{"],
	"sage": ["_", "}", "Z"],
	"marsh_water": ["<", ">", "^"],
	"olive": ["_", "~", "|"],
	"snow": ["!", "#", "$", "q"],
	"concrete": ["/", ":", ";", "="],
	"ember_water": ["*", "+", ","],
	"delta_water": ["?", "'", "`"],
	# 0.24.0 vehicle ramps, dark to light.
	"steel": ["À", "Á", "Â", "Ã", "Ä", "Å", "Æ", "Ç"],
	"trim": ["È", "É", "Ê", "r", "0"],
	"glass": ["Ì", "Í", "Î", "t", "Ï"],
	"red7": ["2", "v", "Ð", "u", "Ñ", "1", "Ò"],
	"navy": ["Ô", "3", "Õ", "4", "Ö", "5", "Ø", "Ù"],
	"drab": ["Ú", "_", "Û", "~", "Ü", "|", "Ý"],
	"teak": ["R", "ß", "i", "j", "à", "S", "k"],
	"tell": ["Þ", "H", "s", "x", "G", "F"],
}

var _cache := {}
var _rgb_index := {}


func _ready() -> void:
	_build()


func _build() -> void:
	for key in COLORS:
		var c := Color.html(COLORS[key])
		_cache[key] = c
		_rgb_index[c.to_rgba32()] = key


## Returns the palette color for a key. Unknown keys return magenta-pink so
## mistakes are obvious on screen.
func color(key: String, alpha: float = 1.0) -> Color:
	if _cache.is_empty():
		_build()
	var c: Color = _cache.get(key, Color(1, 0, 1))
	if alpha < 1.0:
		c.a = alpha
	return c


## The palette key of an opaque color, or "" if the color is not in the
## palette (used by the palette-discipline tests).
func key_of(c: Color) -> String:
	if _cache.is_empty():
		_build()
	var opaque := Color(c.r, c.g, c.b, 1.0)
	return _rgb_index.get(opaque.to_rgba32(), "")


func count() -> int:
	return COLORS.size()
