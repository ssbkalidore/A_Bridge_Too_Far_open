extends RefCounted
## Pixel-art toolkit used to build the Green Valley art at startup.
##
## Everything here writes palette colors only (looked up by key through the
## Palette autoload), with fully opaque or fully transparent pixels, so the
## palette-discipline test can check every pixel of the finished atlas.
##
## Two kinds of art are made here:
##   * Authored sprites: text grids, one character per pixel. Characters in
##     a sprite's legend are "materials" that get automatic top-left bevel
##     shading from a palette ramp; every other character is a raw palette
##     key; "." is transparent. An outline is added around the silhouette.
##     0.24.0: vehicles use form() instead, which lights each part as a
##     real surface (tube, dome or plate) with long ramps, cast shadows,
##     a specular glint and selective (coloured) outlines.
##   * Generated art: terrain tiles, shoreline strips, water, foliage,
##     rocks, explosions. These use seeded noise and ordered (Bayer)
##     dithering between ramp steps, the way 1990s Amiga artists blended
##     colours without gradients. Same seed, same pixels, every run.

const BAYER4 := [
	[0, 8, 2, 10],
	[12, 4, 14, 6],
	[3, 11, 1, 9],
	[15, 7, 13, 5],
]

## Light comes from the top left, slightly above.
const LIGHT := Vector3(-0.55, -0.65, 0.75)


static func blank(w: int, h: int) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func px(img: Image, x: int, y: int, key: String) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, Palette.color(key))


static func opaque(img: Image, x: int, y: int) -> bool:
	if x < 0 or y < 0 or x >= img.get_width() or y >= img.get_height():
		return false
	return img.get_pixel(x, y).a > 0.5


static func hash2(x: int, y: int, s: int) -> int:
	var h := x * 374761393 + y * 668265263 + s * 2147483647
	h = (h ^ (h >> 13)) * 1274126177
	h = h ^ (h >> 16)
	return h & 0x7fffffff


## 0..1 pseudo-random value for a pixel.
static func noise(x: int, y: int, s: int) -> float:
	return float(hash2(x, y, s) % 10007) / 10007.0


## Picks a ramp entry for a continuous level 0..1 with ordered dithering.
static func dither_pick(ramp: Array, level: float, x: int, y: int) -> String:
	var n := ramp.size()
	var v := clampf(level, 0.0, 1.0) * float(n - 1)
	var i := int(floor(v))
	var frac := v - float(i)
	var threshold := (float(BAYER4[y & 3][x & 3]) + 0.5) / 16.0
	if frac > threshold:
		i += 1
	return ramp[clampi(i, 0, n - 1)]


# ------------------------------------------------------------ authored sprites

static func mirror_h(half: Array, odd: bool = false) -> Array:
	var rows := []
	for r in half:
		var s: String = r
		var rev := s.reverse()
		rows.append(s + (rev.substr(1) if odd else rev))
	return rows


static func mirror_v(top: Array, odd: bool = false) -> Array:
	var rows := top.duplicate()
	var start := top.size() - (2 if odd else 1)
	for i in range(start, -1, -1):
		rows.append(top[i])
	return rows


## Left half from one source and the mirrored right half from another (used
## for the banking frames, where one wing is foreshortened).
static func join_halves(left: Array, right_source: Array) -> Array:
	var rows := []
	for y in left.size():
		rows.append(String(left[y]) + String(right_source[y]).reverse())
	return rows


## Builds a shaded sprite. `legend` maps material characters to ramps of 3
## or 4 palette keys (shadow, mid, light[, highlight]). `outline` is the key
## drawn around the silhouette ("" for none); the image grows 1 px per side.
static func shade(rows: Array, legend: Dictionary = {}, outline: String = "m") -> Image:
	var h := rows.size()
	var w := String(rows[0]).length()
	var pad := 1 if outline != "" else 0
	var img := blank(w + pad * 2, h + pad * 2)
	var at := func(x: int, y: int) -> String:
		if x < 0 or y < 0 or y >= h:
			return "."
		var row: String = rows[y]
		return row[x] if x < row.length() else "."
	for y in h:
		for x in w:
			var ch: String = at.call(x, y)
			if ch == ".":
				continue
			var key := ch
			if legend.has(ch):
				var ramp: Array = legend[ch]
				var up: bool = at.call(x, y - 1) == ch
				var left: bool = at.call(x - 1, y) == ch
				var down: bool = at.call(x, y + 1) == ch
				var right: bool = at.call(x + 1, y) == ch
				var hi: String = ramp[3] if ramp.size() > 3 else ramp[2]
				if not up and not left:
					key = hi
				elif not up or not left:
					key = ramp[2]
				elif not down or not right:
					key = ramp[0]
				else:
					key = ramp[1]
			px(img, x + pad, y + pad, key)
	if outline != "":
		add_outline(img, outline)
	return img


static func add_outline(img: Image, key: String) -> void:
	var w := img.get_width()
	var h := img.get_height()
	var mark := []
	for y in h:
		for x in w:
			if opaque(img, x, y):
				continue
			if opaque(img, x - 1, y) or opaque(img, x + 1, y) or opaque(img, x, y - 1) or opaque(img, x, y + 1):
				mark.append(Vector2i(x, y))
	for p in mark:
		px(img, p.x, p.y, key)


# ------------------------------------------------------------ 0.24.0 form shading

## A material for form(): a ramp (dark to light, any length), the shape it
## is lit as, the part it belongs to (pixels of one part are lit as one
## surface, so a canopy rounds off with the fuselage around it), how high
## that part sits (higher parts cast a shadow down-right onto lower ones),
## and a fixed step offset (negative for panel lines, positive for trim).
## Shapes: "cyl_v" (a tube running up the screen: fuselages, tail booms),
## "cyl_h" (a tube across: hulls seen side on), "dome" (rounded both ways:
## spinners, turrets, cabins), "plate" (flat: wings, decks, with a lit
## leading edge and a dark trailing edge), "flat" (one step, for decals).
static func mat(ramp: Array, shape: String = "plate", part: String = "", z: int = 0, offset: int = 0) -> Dictionary:
	return {"r": ramp, "f": shape, "g": part, "z": z, "o": offset}


## Builds a sprite from a text grid the way an AGA artist would light it by
## hand: each part is shaded as a real surface (tube, dome or plate) lit
## from the top left with a specular glint, parts cast short shadows onto
## the parts below them, steps blend with a light ordered dither, and the
## outline takes the darkest colour of the part it wraps on the lit side
## and near-black on the shadow side (selective outlining) instead of one
## hard black line all round. `legend` maps characters to mat(); other
## characters are raw palette keys; "." is transparent. `tilt` rolls every
## surface left (negative) or right (positive), for banking frames.
static func form(rows: Array, legend: Dictionary, outline_dark: String = "m", spec_power: float = 18.0, tilt: float = 0.0) -> Image:
	var h := rows.size()
	var w := 0
	for r in rows:
		w = maxi(w, String(r).length())
	var img := blank(w + 2, h + 2)
	var ch := func(x: int, y: int) -> String:
		if x < 0 or y < 0 or y >= h:
			return "."
		var row: String = rows[y]
		return row[x] if x < row.length() else "."
	var part := func(x: int, y: int) -> String:
		var c: String = ch.call(x, y)
		if c == ".":
			return ""
		if legend.has(c):
			var g: String = legend[c]["g"]
			return g if g != "" else c
		return "#raw"
	var zat := func(x: int, y: int) -> int:
		var c: String = ch.call(x, y)
		if c == "." or not legend.has(c):
			return -99
		return int(legend[c]["z"])
	var light := LIGHT.normalized()
	var half := (light + Vector3(0, 0, 1)).normalized()
	for y in h:
		for x in w:
			var c: String = ch.call(x, y)
			if c == ".":
				continue
			if not legend.has(c):
				px(img, x + 1, y + 1, c)
				continue
			var m: Dictionary = legend[c]
			var ramp: Array = m["r"]
			var g: String = part.call(x, y)
			var n := ramp.size()
			var shape: String = m["f"]
			var lvl: float
			if shape == "flat":
				lvl = float(n - 1) * 0.5
			else:
				# Extent of this part along the row and the column.
				var x0 := x
				while part.call(x0 - 1, y) == g:
					x0 -= 1
				var x1 := x
				while part.call(x1 + 1, y) == g:
					x1 += 1
				var y0 := y
				while part.call(x, y0 - 1) == g:
					y0 -= 1
				var y1 := y
				while part.call(x, y1 + 1) == g:
					y1 += 1
				var tx := ((x + 0.5) - (x0 + x1 + 1) * 0.5) / maxf((x1 - x0 + 1) * 0.5, 0.5)
				var ty := ((y + 0.5) - (y0 + y1 + 1) * 0.5) / maxf((y1 - y0 + 1) * 0.5, 0.5)
				var nrm := Vector3(0, 0, 1)
				match shape:
					"cyl_v":
						nrm = Vector3(tx * 0.92, 0.0, 0.0)
					"cyl_h":
						nrm = Vector3(0.0, ty * 0.92, 0.0)
					"dome":
						nrm = Vector3(tx * 0.8, ty * 0.8, 0.0)
					_:
						# Plate: flat face, bevelled one pixel at its edges.
						var bx := 0.0
						var by := 0.0
						if x == x0 and x1 > x0:
							bx = -0.55
						elif x == x1 and x1 > x0:
							bx = 0.55
						if y == y0 and y1 > y0:
							by = -0.55
						elif y == y1 and y1 > y0:
							by = 0.55
						nrm = Vector3(bx, by, 0.0)
				nrm.x = clampf(nrm.x + tilt, -0.97, 0.97)
				nrm.z = sqrt(maxf(0.08, 1.0 - nrm.x * nrm.x - nrm.y * nrm.y))
				nrm = nrm.normalized()
				var diffuse := maxf(0.0, nrm.dot(light))
				var spec := pow(maxf(0.0, nrm.dot(half)), spec_power)
				if shape == "plate":
					spec *= 0.4
				lvl = (0.02 + 0.8 * diffuse + 0.5 * spec) * float(n - 1)
				# Short cast shadow from a higher part up and to the left.
				var zz := int(m["z"])
				if zat.call(x - 1, y) > zz or zat.call(x, y - 1) > zz:
					lvl -= 1.6
				elif zat.call(x - 1, y - 1) > zz or zat.call(x - 2, y) > zz or zat.call(x, y - 2) > zz:
					lvl -= 0.8
			lvl += float(m["o"])
			var threshold := (float(BAYER4[y & 3][x & 3]) + 0.5) / 16.0
			var i := int(floor(lvl))
			# Mostly plain rounding; a light ordered dither only where a
			# step is nearly half way, so small sprites stay clean.
			if lvl - float(i) > 0.5 + (threshold - 0.5) * 0.3:
				i += 1
			px(img, x + 1, y + 1, ramp[clampi(i, 0, n - 1)])
	# Selective outline.
	var marks := []
	for y in h + 2:
		for x in w + 2:
			if opaque(img, x, y):
				continue
			var key := ""
			# Shadow side first: something to the left or above means this
			# outline pixel is on the right or bottom edge.
			for d in [Vector2i(-1, 0), Vector2i(0, -1)]:
				if opaque(img, x + d.x, y + d.y):
					key = outline_dark
			if key == "":
				for d in [Vector2i(1, 0), Vector2i(0, 1)]:
					if opaque(img, x + d.x, y + d.y):
						var c: String = ch.call(x + d.x - 1, y + d.y - 1)
						key = String(legend[c]["r"][0]) if legend.has(c) else outline_dark
						break
			if key != "":
				marks.append([x, y, key])
	for mk in marks:
		px(img, mk[0], mk[1], mk[2])
	return img


## Long ramps that short 3-4 step ramps are stretched along by lift().
const LONG_RAMPS := ["red7", "navy", "drab", "steel", "teak", "tell"]
const EXTRA_LONG := {
	"concrete5": ["/", ":", ";", "=", "q"],
	"snow6": ["Þ", "!", "#", "$", "q"],
	"stone6": ["7", "B", "A", "6", "q"],
	"canyon6": ["(", ")", "[", "]", "{", "T"],
	"basalt5": ["m", "&", "I", "%", "p"],
	"leaf6": ["O", "K", "e", "f", "P", "g"],
}


## A short ramp stretched to a long one: if its darkest and lightest keys
## both sit on one of the long ramps, every step between them (and one more
## highlight) is used, so a 4-step ramp becomes 5 to 7 steps.
static func extend_ramp(ramp: Array) -> Array:
	var longs := []
	for n in LONG_RAMPS:
		longs.append(Palette.RAMPS[n])
	for k in EXTRA_LONG:
		longs.append(EXTRA_LONG[k])
	for lr in longs:
		var a: int = lr.find(ramp[0])
		var b: int = lr.find(ramp[ramp.size() - 1])
		if b < 0 and ramp.size() > 1:
			b = lr.find(ramp[ramp.size() - 2])
		if a >= 0 and b > a:
			return lr.slice(a, mini(b + 2, lr.size()))
	return ramp


## Turns an old shade() legend ({char: short ramp}) into a form() legend:
## `spec` gives each char [shape, part, z, offset] (missing chars default
## to a plate of their own).
static func lift(legend: Dictionary, spec: Dictionary) -> Dictionary:
	var out := {}
	for c in legend:
		var sp: Array = spec.get(c, ["plate", c, 0, 0])
		out[c] = mat(extend_ramp(legend[c]), sp[0], sp[1], sp[2], sp[3])
	return out


## Hit flash: every pixel goes white or pale grey by how light it was, the
## darkest outline stays, so the shape still reads while it flashes.
static func flash(src: Image) -> Image:
	var img: Image = src.duplicate()
	var dark := Palette.color("m")
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a < 0.5 or c.to_rgba32() == dark.to_rgba32():
				continue
			var l := c.get_luminance()
			img.set_pixel(x, y, Palette.color("q" if l > 0.32 else ("p" if l > 0.14 else "o")))
	return img


## Raw text grid without shading or outline.
static func raw(rows: Array, replace: Dictionary = {}) -> Image:
	var h := rows.size()
	var w := String(rows[0]).length()
	var img := blank(w, h)
	for y in h:
		var row: String = rows[y]
		for x in mini(w, row.length()):
			var ch := row[x]
			if replace.has(ch):
				ch = replace[ch]
			if ch != ".":
				px(img, x, y, ch)
	return img


## Copy of an image with some palette colors swapped (by key).
static func recolor(src: Image, swaps: Dictionary) -> Image:
	var img: Image = src.duplicate()
	var lookup := {}
	for k in swaps:
		lookup[Palette.color(k).to_rgba32()] = Palette.color(swaps[k])
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5 and lookup.has(c.to_rgba32()):
				img.set_pixel(x, y, lookup[c.to_rgba32()])
	return img


static func flip_x(src: Image) -> Image:
	var img: Image = src.duplicate()
	img.flip_x()
	return img


## Checkerboard silhouette of an image in one key: a dithered drop shadow
## that reads on grass and water alike and stays inside the palette.
static func dither_shadow(src: Image, key: String = "m") -> Image:
	var img := blank(src.get_width(), src.get_height())
	for y in src.get_height():
		for x in src.get_width():
			if src.get_pixel(x, y).a > 0.5 and (x + y) % 2 == 0:
				px(img, x, y, key)
	return img


## The image with a solid cast shadow (offset down-right) underneath it.
static func with_shadow(src: Image, dx: int, dy: int, key: String) -> Image:
	var img := blank(src.get_width() + dx, src.get_height() + dy)
	for y in src.get_height():
		for x in src.get_width():
			if src.get_pixel(x, y).a > 0.5:
				px(img, x + dx, y + dy, key)
	img.blend_rect(src, Rect2i(Vector2i.ZERO, src.get_size()), Vector2i.ZERO)
	return img


## Pixels in `overlay` ({Vector2i: key}) painted over a copy of src (only
## where src is opaque).
static func paint(src: Image, overlay: Dictionary) -> Image:
	var img: Image = src.duplicate()
	for p in overlay:
		if opaque(img, p.x, p.y):
			px(img, p.x, p.y, overlay[p])
	return img


# ------------------------------------------------------------ foliage, rocks

## Shading level for a point on a sphere-like clump (0 dark .. 1 lit).
static func _sphere_light(dx: float, dy: float, r: float) -> float:
	var d2 := dx * dx + dy * dy
	if d2 > r * r:
		return -1.0
	var nz := sqrt(r * r - d2)
	var n := Vector3(dx, dy, nz).normalized()
	return clampf(n.dot(LIGHT.normalized()), 0.0, 1.0)


## Broadleaf tree / bush seen from above: a few overlapping leaf clumps,
## dithered shading, a darker rim and leafy speckle. `size` is the canopy
## diameter; the image adds room for a solid cast shadow.
static func tree(size: int, seed_value: int, ramp: Array, clumps: int, shadow_key: String = "K") -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var r := size / 2.0
	var c := Vector2(r - 0.5, r - 0.5)
	var balls := [[c, r * 0.72]]
	for i in clumps:
		var ang := rng.randf() * TAU
		var dist := rng.randf_range(0.25, 0.45) * r
		balls.append([c + Vector2(cos(ang), sin(ang)) * dist, r * rng.randf_range(0.42, 0.58)])
	var canopy := blank(size, size)
	for y in size:
		for x in size:
			var best := -1.0
			for b in balls:
				var bc: Vector2 = b[0]
				var l := _sphere_light(float(x) - bc.x, float(y) - bc.y, b[1])
				if l >= 0.0:
					# The clump nearest the viewer wins; approximate with the brightest.
					best = maxf(best, l)
			if best < 0.0:
				continue
			var lvl := best * 0.78 + 0.02 + (noise(x, y, seed_value) - 0.5) * 0.35
			px(canopy, x, y, dither_pick(ramp, lvl, x, y))
	# Darken the rim so the canopy separates from grass.
	var rim := []
	for y in size:
		for x in size:
			if opaque(canopy, x, y) and (not opaque(canopy, x + 1, y) or not opaque(canopy, x, y + 1)):
				rim.append(Vector2i(x, y))
	for p in rim:
		px(canopy, p.x, p.y, ramp[0])
	return with_shadow(canopy, 2, 3, shadow_key)


## Conifer from above: an eight-point star of layered branches.
static func pine(size: int, seed_value: int, ramp: Array, shadow_key: String = "K") -> Image:
	var r := size / 2.0
	var cx := r - 0.5
	var img := blank(size, size)
	var phase := float(seed_value % 7) * 0.2
	for y in size:
		for x in size:
			var dx := float(x) - cx
			var dy := float(y) - cx
			var d := sqrt(dx * dx + dy * dy)
			var ang := atan2(dy, dx) + phase
			var edge := r * (0.62 + 0.38 * pow(absf(cos(ang * 4.0)), 0.7))
			if d > edge:
				continue
			# Cone normal: slopes away from the centre.
			var n := Vector3(dx, dy, r * 0.9).normalized()
			var lvl := clampf(n.dot(LIGHT.normalized()), 0.0, 1.0)
			# Branch tiers: rings slightly darker every few pixels.
			if int(d) % 3 == 2:
				lvl -= 0.18
			lvl += (noise(x, y, seed_value) - 0.5) * 0.25
			px(img, x, y, dither_pick(ramp, lvl, x, y))
	px(img, int(cx), int(cx), ramp[ramp.size() - 1])
	return with_shadow(img, 2, 3, shadow_key)


## Boulder: a lumpy blob in the stone ramp with a dark outline.
static func rock(w: int, h: int, seed_value: int, shadow_key: String = "K", ramp: Array = [], outline_key: String = "7") -> Image:
	var img := blank(w, h)
	var c := Vector2(w / 2.0 - 0.5, h / 2.0 - 0.5)
	if ramp.is_empty():
		ramp = Palette.RAMPS["stone"]
	for y in h:
		for x in w:
			var dx := (float(x) - c.x) / (w / 2.0)
			var dy := (float(y) - c.y) / (h / 2.0)
			var ang := atan2(dy, dx)
			var lump := 0.85 + 0.15 * sin(ang * 3.0 + float(seed_value))
			if dx * dx + dy * dy > lump * lump:
				continue
			var nz := sqrt(maxf(0.0, 1.0 - dx * dx - dy * dy))
			var lvl := clampf(Vector3(dx, dy, nz).normalized().dot(LIGHT.normalized()), 0.0, 1.0)
			lvl += (noise(x, y, seed_value) - 0.5) * 0.3
			px(img, x, y, dither_pick(ramp, lvl, x, y))
	add_outline(img, outline_key)
	return with_shadow(_trim_pad(img, outline_key), 1, 2, shadow_key)


## Round haystack in the wheat colours with a spiral of darker straw.
static func haystack(size: int, seed_value: int) -> Image:
	var img := blank(size, size)
	var r := size / 2.0
	var cx := r - 0.5
	var ramp := ["i", "U", "V", "l", "T"]
	for y in size:
		for x in size:
			var dx := float(x) - cx
			var dy := float(y) - cx
			var l := _sphere_light(dx, dy, r - 0.3)
			if l < 0.0:
				continue
			var d := sqrt(dx * dx + dy * dy)
			var spiral := sin(d * 1.6 - atan2(dy, dx) * 1.0 + float(seed_value))
			var lvl := l * 0.9 + 0.05 + (0.12 if spiral > 0.6 else 0.0)
			px(img, x, y, dither_pick(ramp, lvl, x, y))
	add_outline(img, "R")
	return with_shadow(img, 2, 2, "K")


static func _trim_pad(img: Image, outline_key: String = "7") -> Image:
	var out := blank(img.get_width() + 2, img.get_height() + 2)
	out.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(1, 1))
	add_outline(out, outline_key)
	return out


# ------------------------------------------------------------ terrain tiles

## Seamless 16x16 grass with little tufts. `variant` changes the seed and the
## extras: 0..2 plain, "flowers", "clover".
static func grass_tile(seed_value: int, extras: String = "") -> Image:
	var n := 16
	var img := blank(n, n)
	for y in n:
		for x in n:
			var v := noise(x, y, seed_value)
			var key := "f"
			if v < 0.10:
				key = "e"
			elif v < 0.30:
				key = "P"
			elif v > 0.97:
				key = "g"
			px(img, x, y, key)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 7:
		var tx := rng.randi_range(0, n - 1)
		var ty := rng.randi_range(0, n - 1)
		# A small tuft: lit tip, mid blades, dark root below.
		px(img, tx, ty, "g")
		px(img, (tx + 1) % n, (ty + 1) % n, "P")
		px(img, (tx + n - 1) % n, (ty + 1) % n, "P")
		px(img, tx, (ty + 1) % n, "e")
		if rng.randf() < 0.5:
			px(img, tx, (ty + n - 1) % n, "h")
	if extras == "flowers":
		var cols := ["q", "8", "l", "q", "8"]
		for i in 5:
			var fx := rng.randi_range(1, n - 2)
			var fy := rng.randi_range(1, n - 2)
			px(img, fx, fy, cols[i])
			px(img, fx, fy + 1, "e")
	elif extras == "clover":
		for i in 3:
			var fx := rng.randi_range(1, n - 3)
			var fy := rng.randi_range(1, n - 3)
			px(img, fx, fy, "g")
			px(img, fx + 1, fy, "h")
			px(img, fx, fy + 1, "h")
			px(img, fx + 1, fy + 1, "g")
			px(img, fx + 1, fy + 2, "e")
	return img


## Forest floor between trees: dark moss with needles and leaf litter.
static func forest_floor_tile(seed_value: int) -> Image:
	var n := 16
	var img := blank(n, n)
	for y in n:
		for x in n:
			var v := noise(x, y, seed_value)
			var key := "e"
			if v < 0.22:
				key = "K"
			elif v > 0.9:
				key = "f"
			elif v > 0.86:
				key = "i"
			px(img, x, y, key)
	return img


## Dirt patch on grass (opaque tile): a soft blob of earth.
static func dirt_tile(seed_value: int) -> Image:
	var img := grass_tile(seed_value + 5)
	var ramp := ["i", "j", "S", "k"]
	for y in 16:
		for x in 16:
			var dx := (float(x) - 7.5) / 6.5
			var dy := (float(y) - 7.5) / 5.0
			var d := dx * dx + dy * dy + (noise(x, y, seed_value) - 0.5) * 0.5
			if d > 1.0:
				continue
			var lvl := 0.55 - dy * 0.25 + (noise(x, y, seed_value + 3) - 0.5) * 0.5
			px(img, x, y, dither_pick(ramp, lvl, x, y))
	return img


## Seamless field tile: crop rows running across the screen.
## kind: "wheat", "crop" (green), "plough" (bare earth).
static func field_tile(kind: String, seed_value: int) -> Image:
	var rows := {
		"wheat": ["l", "V", "V", "U"],
		"crop": ["g", "P", "P", "e"],
		"plough": ["S", "j", "j", "i"],
	}
	var pattern: Array = rows[kind]
	var img := blank(16, 16)
	for y in 16:
		for x in 16:
			var key: String = pattern[y % 4]
			var v := noise(x, y, seed_value)
			if v < 0.12:
				key = pattern[(y + 1) % 4]
			elif v > 0.94 and kind == "wheat":
				key = "T"
			px(img, x, y, key)
	return img


## Seamless 16x16 patch of dense forest canopy (clumps wrap at the edges).
static func canopy_tile(seed_value: int, ramp: Array) -> Image:
	var n := 16
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var balls := []
	for i in 7:
		balls.append([Vector2(rng.randf() * n, rng.randf() * n), rng.randf_range(3.2, 5.2)])
	var img := blank(n, n)
	for y in n:
		for x in n:
			var best := -1.0
			for b in balls:
				var bc: Vector2 = b[0]
				for ox in [-n, 0, n]:
					for oy in [-n, 0, n]:
						var l := _sphere_light(float(x) - bc.x - ox, float(y) - bc.y - oy, b[1])
						best = maxf(best, l)
			var key: String = ramp[0]
			if best >= 0.0:
				var lvl := best * 0.8 + 0.04 + (noise(x, y, seed_value) - 0.5) * 0.35
				key = dither_pick(ramp, lvl, x, y)
			px(img, x, y, key)
	return img


# ------------------------------------------------------------ river

## Shoreline strip for the left bank, 16 x 32, seamless top to bottom. The
## lethal water line is column 12 (white foam); columns 0..11 are land, with
## transparent pixels at the outer edge so the grass shows through raggedly;
## columns 13..15 dither into the water. Column 11 is always the lightest
## sand, so every variant shows the bank line the same way.
## kind: "sand", "grass", "rocky", "mud", "reeds".
static func shore_strip(kind: String, seed_value: int, shallows: Array = ["N", "c"]) -> Image:
	var w := 16
	var h := 32
	var img := blank(w, h)
	for y in h:
		var t := float(y) / float(h) * TAU
		var wob := sin(t + float(seed_value)) * 1.2 + sin(t * 2.0 + float(seed_value) * 1.7) * 0.8
		var outer := clampi(int(round(2.0 + wob + noise(0, y, seed_value) * 1.2)), 0, 5)
		for x in range(outer, 12):
			var key := ""
			var v := noise(x, y, seed_value)
			match kind:
				"sand":
					key = "k" if x < 9 else "l"
					if x == outer:
						key = "S"
					elif v < 0.12:
						key = "S"
					elif v > 0.92:
						key = "T"
				"grass":
					if x < 8:
						key = "g" if x == 7 else ("P" if v < 0.4 else "f")
						if x == outer:
							key = "e"
					elif x < 10:
						key = "i" if x == 8 else "j"
					else:
						key = "k"
				"rocky":
					key = "k" if v > 0.3 else "S"
				"mud":
					key = ["i", "j", "j", "S"][int(v * 3.99)]
					if x >= 10:
						key = "S"
				"reeds":
					if x < 9:
						key = "f" if v < 0.6 else "P"
						if x == outer:
							key = "e"
					else:
						key = "S" if x == 9 else "k"
				# Milestone 5 kinds. Column 11 is still the light edge.
				"redsand":
					key = "]" if x < 9 else "{"
					if x == outer or v < 0.12:
						key = "["
					elif v > 0.92:
						key = "l"
				"redrock":
					key = "[" if v > 0.35 else ")"
					if x >= 9:
						key = "]"
				"peat":
					key = ["R", "i", "_", "i"][int(v * 3.99)]
					if x >= 9:
						key = "j" if x == 9 else "S"
				"rushes":
					if x < 9:
						key = "~" if v < 0.55 else "_"
						if x == outer:
							key = "R"
					else:
						key = "i" if x == 9 else "S"
				"snow":
					key = "$" if v > 0.18 else "#"
					if x == outer:
						key = "!"
					elif x >= 9:
						key = "#" if x == 9 else "$"
				"ice":
					if x < 6:
						key = "$" if v > 0.2 else "#"
					else:
						key = "N" if v < 0.3 else "d"
						if x == 6:
							key = "#"
				"palestone":
					key = "6" if v > 0.4 else "A"
					if v > 0.9:
						key = "$"
					if x >= 9:
						key = "#"
				"quay":
					key = ";" if (y % 16) != 0 else ":"
					if x >= 9:
						key = ":" if x == 9 else "="
					if x == outer:
						key = ":"
				"riprap":
					var blk := hash2(int(x / 3), int((y + x % 2) / 3), seed_value) % 3
					key = ["B", "A", "6"][blk]
					if x % 3 == 0 or (y + x % 2) % 3 == 0:
						key = "7"
				"steel":
					key = "/" if x < 8 else (":" if y % 2 == 0 else ";")
				# 0.18.0 Ember Basin: black basalt blocks and loose cinders.
				"basalt":
					var bb := hash2(int(x / 3), int((y + x % 2) / 4), seed_value) % 3
					key = ["&", "I", "I"][bb]
					if x % 3 == 0 or (y + x % 2) % 4 == 0:
						key = "m"
					if x >= 10:
						key = "I"
				"cinder":
					key = ["&", "I", "&", "%"][int(v * 3.99)]
					if x == outer:
						key = "m"
					elif v > 0.95:
						key = "H"  # a cinder still glowing
				# 0.19.0 Emerald Delta: mangrove roots and bare mud banks.
				"mangrove":
					if x < 8:
						key = "e" if v < 0.5 else ("f" if v < 0.85 else "K")
						if x == outer:
							key = "K"
					else:
						key = "i" if (y + x) % 3 != 0 else "R"
					# Roots arching down into the water.
					if x >= outer and x < 9 and (y * 5 + seed_value) % 7 == 0:
						key = "R"
				# 0.20.0 Cascade Pass: granite slabs and river shingle.
				"granite":
					var gb := hash2(int(x / 4), int((y + x % 2) / 5), seed_value) % 3
					key = ["B", "A", "6"][gb]
					if x % 4 == 0 or (y + x % 2) % 5 == 0:
						key = "7" if x < 9 else "B"
				"shingle":
					key = ["A", "6", "B", "p"][int(v * 3.99)]
					if x == outer:
						key = "B"
				"mudbank":
					key = ["i", "j", "j", "S"][int(v * 3.99)]
					if x == outer:
						key = "R"
					elif x >= 9:
						key = "S" if x == 9 else "k"
			if x == 11:
				match kind:
					"sand":
						key = "T"
					"snow", "ice":
						key = "q"
					"quay", "steel":
						key = "="
					"riprap":
						key = "6"
					"basalt", "cinder":
						key = "%"
					"mangrove":
						key = "j"
					"granite", "shingle":
						key = "6"
					_:
						key = "l"
			px(img, x, y, key)
		# Foam on the lethal line, then shallows breaking up into the water.
		px(img, 12, y, "d")
		px(img, 13, y, shallows[0] if (y + seed_value) % 3 != 0 else "d")
		if (y + seed_value) % 2 == 0:
			px(img, 14, y, shallows[1])
		if (y * 7 + seed_value) % 5 == 0:
			px(img, 15, y, shallows[1])
	if kind == "redrock":
		var rr := RandomNumberGenerator.new()
		rr.seed = seed_value
		for i in 6:
			var rx := rr.randi_range(4, 9)
			var ry := rr.randi_range(0, h - 1)
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if absi(dx) + absi(dy) > 1 and rr.randf() < 0.5:
						continue
					var key := "]" if dy < 0 or dx < 0 else "["
					if dx == -1 and dy == -1:
						key = "{"
					px(img, rx + dx, (ry + dy + h) % h, key)
			px(img, rx + 1, (ry + 2) % h, "(")
	elif kind == "quay":
		# Mooring bollards and old tyres hung on the wall.
		for by in range(4, h, 16):
			px(img, 7, by, "m")
			px(img, 8, by, "n")
			px(img, 7, by + 1, "n")
			px(img, 8, by + 1, "m")
			px(img, 10, by + 7, "m")
			px(img, 10, by + 8, "m")
	if kind == "rocky":
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value
		for i in 6:
			var rx := rng.randi_range(4, 9)
			var ry := rng.randi_range(0, h - 1)
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					if absi(dx) + absi(dy) > 1 and rng.randf() < 0.5:
						continue
					var key := "A" if dy < 0 or dx < 0 else "B"
					if dx == -1 and dy == -1:
						key = "6"
					px(img, rx + dx, (ry + dy + h) % h, key)
			px(img, rx + 1, (ry + 2) % h, "7")
	elif kind == "reeds":
		var rng2 := RandomNumberGenerator.new()
		rng2.seed = seed_value
		for i in 10:
			var rx := rng2.randi_range(5, 10)
			var ry := rng2.randi_range(0, h - 1)
			var ln := rng2.randi_range(2, 4)
			for k in ln:
				px(img, rx, (ry + k) % h, "Y" if k == 0 else "X")
			px(img, rx, (ry + ln) % h, "W")
			if rng2.randf() < 0.4:
				px(img, rx, ry, "S")  # seed head
	return img


## Water frame, 64 x 64, seamless. Low-contrast wave crests one ramp step
## up from the base, of varied length and spacing, that swell and fade over
## the four frames. Kept subtle so bullets and boats stay easy to see.
## `deep` uses the darker steps.
## `style` picks the water colours of a biome pack (Milestone 5):
## "river" (Green Valley, Redstone), "marsh", "cold", "harbor".
const WATER_STYLES := {
	"river": [["b", "M", "c"], ["a", "b", "M"]],
	"marsh": [["^", ">", "|"], [">", "^", "~"]],
	"cold": [["a", "b", "N"], ["-", "a", "M"]],
	"harbor": [["a", "b", "M"], ["a", "L", "b"]],
	# 0.18.0 Ember Basin: dark mineral-teal crater-lake water.
	"ember": [["+", ",", "c"], ["*", "+", ","]],
	# 0.19.0 Emerald Delta: muddy olive-brown delta water.
	"delta": [["'", "`", "l"], ["?", "'", "`"]],
	# 0.20.0 Cascade Pass: clear, bright mountain water.
	"alpine": [["b", "c", "N"], ["b", "M", "c"]],
}


static func water_tile(frame: int, deep: bool, style: String = "river") -> Image:
	var n := 64
	var keys: Array = WATER_STYLES.get(style, WATER_STYLES["river"])[1 if deep else 0]
	var base: String = keys[0]
	var crest: String = keys[1]
	var glint: String = keys[2]
	var img := blank(n, n)
	img.fill(Palette.color(base))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242 if deep else 777
	var count := 22 if deep else 34
	for i in count:
		var wx := rng.randi_range(0, n - 1)
		var wy := rng.randi_range(0, n - 1)
		var wl := rng.randi_range(2, 7)
		var phase := rng.randi_range(0, 3)
		var sparkle := rng.randf() < 0.35
		# Each crest swells and fades over the four frames.
		var life := (frame + phase) % 4
		if life == 3:
			continue
		var ln := wl + (1 if life == 1 else 0) - (1 if life == 2 else 0)
		for k in ln:
			var x := (wx + k + life / 2) % n
			var y := wy
			if ln > 3 and (k == 0 or k == ln - 1):
				y = (wy + 1) % n
			px(img, x, y, crest)
			if sparkle and life == 1 and k == ln / 2:
				px(img, x, y, glint)
	return img


## Foam trail behind a boat, two frames.
static func wake(frame: int) -> Image:
	var rows_a := [
		"...dN.",
		".dN..N",
		"dN.dN.",
		".dN..N",
		"...dN.",
	]
	var rows_b := [
		"..dN..",
		"dN..dN",
		".NdN..",
		"dN..dN",
		"..dN..",
	]
	return raw(rows_a if frame == 0 else rows_b)


# ------------------------------------------------------------ effects

## Explosion frame. A white-hot flash, a fireball of overlapping puffs, then
## fire breaking up into drifting smoke, with sparks thrown outward.
static func explosion(size: int, frame: int, frames: int, seed_value: int) -> Image:
	var img := blank(size, size)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var t := float(frame) / float(frames - 1)   # 0 .. 1
	var c := Vector2(size / 2.0 - 0.5, size / 2.0 - 0.5)
	var max_r := size / 2.0 - 1.0
	var puffs := []
	for i in 6:
		var ang := rng.randf() * TAU
		var off := Vector2(cos(ang), sin(ang)) * rng.randf_range(0.1, 0.45) * max_r
		puffs.append([off, rng.randf_range(0.45, 0.7)])
	var grow := 0.35 + 0.65 * sqrt(t)
	var fire: Array = Palette.RAMPS["fire"]
	for y in size:
		for x in size:
			var p := Vector2(x, y) - c
			var heat := -1.0
			for pf in puffs:
				var center: Vector2 = pf[0] * grow
				var rad: float = pf[1] * max_r * grow
				var d := p.distance_to(center)
				if d < rad:
					heat = maxf(heat, 1.0 - d / rad)
			if heat < 0.0:
				continue
			heat += (noise(x, y, seed_value + frame) - 0.5) * 0.35
			var key := ""
			if t < 0.15:
				key = "q" if heat > 0.45 else ("F" if heat > 0.2 else "G")
			elif t < 0.6:
				# Fireball cooling from the outside in.
				var lvl := clampf(heat * 1.4 - t * 0.6 + 0.25, 0.0, 1.0)
				key = dither_pick(fire, lvl, x, y)
			else:
				# Smoke thinning out; a few embers remain.
				var keep := heat - (t - 0.6) * 1.6
				if keep < 0.0:
					continue
				if (x + y + frame) % 2 == 0 and t > 0.8:
					continue
				key = "G" if heat > 0.85 and t < 0.75 else dither_pick(["&", "I", "%"], keep * 1.8, x, y)
			if key == "&" and t < 0.6:
				key = "H"
			px(img, x, y, key)
	# Sparks flying outward during the fireball.
	if t > 0.05 and t < 0.75:
		var srng := RandomNumberGenerator.new()
		srng.seed = seed_value * 3 + 1
		for i in 8:
			var ang := srng.randf() * TAU
			var dist := (0.45 + srng.randf() * 0.25 + t * 0.5) * max_r
			if dist > max_r:
				continue
			px(img, int(round(c.x + cos(ang) * dist)), int(round(c.y + sin(ang) * dist)), "F" if t < 0.4 else "G")
	return img


## Helicopter rotor: two long blades at an angle, tips lighter, with a faint
## dithered disc so the spin reads at 60 fps.
static func rotor(angle_deg: float, size: int = 25) -> Image:
	var img := blank(size, size)
	var c := (size - 1) / 2.0
	var rr := c
	for y in size:
		for x in size:
			var d := Vector2(x - c, y - c).length()
			if d > rr - 1.0 and d <= rr and (x * 3 + y) % 7 == 0:
				px(img, x, y, "n")
	var a := deg_to_rad(angle_deg)
	var dir := Vector2(cos(a), sin(a))
	for k in range(-int(rr), int(rr) + 1):
		var p := Vector2(c, c) + dir * float(k)
		var key := "o" if absi(k) < 3 else ("q" if absi(k) > int(rr) - 3 else "p")
		px(img, int(round(p.x)), int(round(p.y)), key)
	px(img, int(c), int(c), "n")
	return img


## Spinning propeller blur in front of the player's nose, 2 frames.
## 0.8.2: four frames of the propeller turning, seen edge-on from above:
## the blades sweep from full width to end-on and back, with a light glint
## and a darker back face, so cycled quickly it reads as a spinning blur.
static func propeller(frame: int) -> Image:
	var frames := [
		["opppnpppo", "........."],  # blades across
		[".oqpnpqo.", "........."],  # turning, front face catches the light
		["...pnp...", "........."],  # end-on
		[".onpnpno.", "........."],  # back face
	]
	return raw(frames[posmod(frame, frames.size())])


# ------------------------------------------------------------ Milestone 5 tiles

## Seamless 16x16 ground: `base` with speckles. `specks` is a list of
## [key, from, to] noise bands (0..1) painted over the base.
static func speckle_tile(seed_value: int, base: String, specks: Array) -> Image:
	var img := blank(16, 16)
	for y in 16:
		for x in 16:
			var v := noise(x, y, seed_value)
			var key := base
			for sp in specks:
				if v >= float(sp[1]) and v < float(sp[2]):
					key = sp[0]
			px(img, x, y, key)
	return img


## Small pebbles or clods dropped on a tile (wrapping at the edges): a body
## key with a lit top-left pixel and a dark bottom-right one.
static func scatter(img: Image, seed_value: int, count: int, body: String, lit: String, dark: String) -> Image:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in count:
		var x := rng.randi_range(0, 15)
		var y := rng.randi_range(0, 15)
		px(img, x, y, lit)
		px(img, (x + 1) % 16, y, body)
		px(img, x, (y + 1) % 16, body)
		px(img, (x + 1) % 16, (y + 1) % 16, dark)
	return img


## Cracked dry earth: thin dark cracks wandering across a base, seamless.
static func cracked_tile(seed_value: int, base: String, mid: String, crack: String) -> Image:
	var img := speckle_tile(seed_value, base, [[mid, 0.0, 0.25]])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 3:
		var x := rng.randi_range(0, 15)
		var y := rng.randi_range(0, 15)
		var dir := rng.randi_range(0, 3)
		for k in 14:
			px(img, posmod(x, 16), posmod(y, 16), crack)
			x += [1, 0, 1, -1][dir]
			y += [0, 1, 1, 1][dir]
			if rng.randf() < 0.3:
				dir = rng.randi_range(0, 3)
	return img


## Layered rock strata running across the tile (canyon walls seen from
## above): wavy bands of the ramp with darker joints, seamless.
static func strata_tile(seed_value: int, ramp: Array) -> Image:
	var img := blank(16, 16)
	for y in 16:
		for x in 16:
			var wob := sin(float(x) / 16.0 * TAU + float(seed_value)) * 1.4
			var band := posmod(int(floor(float(y) + wob)), 8)
			var lvl: float = [0.85, 0.7, 0.6, 0.55, 0.45, 0.4, 0.3, 0.05][band]
			lvl += (noise(x, y, seed_value) - 0.5) * 0.25
			px(img, x, y, dither_pick(ramp, lvl, x, y))
	return img


## Reed bed: olive ground with upright reed strokes and seed heads.
static func reed_tile(seed_value: int) -> Image:
	var img := speckle_tile(seed_value, "_", [["~", 0.0, 0.35], ["R", 0.92, 1.0]])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for i in 12:
		var x := rng.randi_range(0, 15)
		var y := rng.randi_range(0, 15)
		var ln := rng.randi_range(2, 4)
		for k in ln:
			px(img, x, (y + k) % 16, "|" if k == 0 else "~")
		px(img, x, (y + ln) % 16, "_")
		if rng.randf() < 0.3:
			px(img, x, y, "S")
	return img


## Concrete slab with a seam on its right and bottom edges, a few stains.
static func slab_tile(seed_value: int, base: String, seam: String, stain: String) -> Image:
	var img := speckle_tile(seed_value, base, [[stain, 0.0, 0.08], ["=", 0.97, 1.0]])
	for k in 16:
		px(img, 15, k, seam)
		px(img, k, 15, seam)
	return img


## Corrugated metal roof: ridges running down the tile, lit on the left.
static func roof_tile(seed_value: int, ramp: Array) -> Image:
	var img := blank(16, 16)
	for y in 16:
		for x in 16:
			var key: String = ramp[[1, 2, 3, 1][x % 4]] if ramp.size() > 3 else ramp[x % ramp.size()]
			var v := noise(x, y, seed_value)
			if v < 0.06:
				key = ramp[0]
			px(img, x, y, key)
	# A seam where two roof sheets overlap.
	for x in 16:
		px(img, x, 15, ramp[0])
	return img


## Rows of shipping containers seen from above (16x16, seamless across).
static func container_tile(seed_value: int) -> Image:
	var img := blank(16, 16)
	var cols := [["2", "v", "u"], ["a", "b", "M"], [")", "[", "]"], ["U", "V", "l"], ["3", "4", "5"]]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	for row in 2:
		var c: Array = cols[rng.randi_range(0, cols.size() - 1)]
		for y in range(row * 8, row * 8 + 8):
			for x in 16:
				var key: String = c[1]
				if y == row * 8 + 7:
					key = "m"
				elif y == row * 8:
					key = c[2]
				elif x % 2 == 0:
					key = c[0]
				if x == 15 and rng.randf() < 1.0 and row == 0:
					key = "m"
				px(img, x, y, key)
	return img


## Ice floe: a lumpy slab of ice, lit top-left, with a darker rim and a
## submerged shadow under its lower right edge.
static func floe(w: int, h: int, seed_value: int) -> Image:
	var img := blank(w, h)
	var c := Vector2(w / 2.0 - 0.5, h / 2.0 - 0.5)
	var ramp := ["#", "N", "d", "q"]
	for y in h:
		for x in w:
			var dx := (float(x) - c.x) / (w / 2.0)
			var dy := (float(y) - c.y) / (h / 2.0)
			var ang := atan2(dy, dx)
			var lump := 0.82 + 0.12 * sin(ang * 3.0 + float(seed_value)) + 0.06 * sin(ang * 7.0 + float(seed_value) * 2.0)
			if dx * dx + dy * dy > lump * lump:
				continue
			var lvl := 0.75 - (dx + dy) * 0.25 + (noise(x, y, seed_value) - 0.5) * 0.3
			px(img, x, y, dither_pick(ramp, lvl, x, y))
	# Cracks across the slab.
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var cx := rng.randi_range(2, w - 3)
	for y in h:
		if opaque(img, cx, y):
			px(img, cx, y, "#")
		cx += rng.randi_range(-1, 1)
	add_outline(img, "!")
	return with_shadow(img, 1, 2, "L")


## 0.19.0 sandbar: a low bank of wet sand in the river, lit top-left, with
## a darker wet rim and a submerged shadow, in three sizes.
static func sandbar(w: int, h: int, seed_value: int) -> Image:
	var img := blank(w, h)
	var c := Vector2(w / 2.0 - 0.5, h / 2.0 - 0.5)
	var ramp := ["j", "S", "k", "l"]
	for y in h:
		for x in w:
			var dx := (float(x) - c.x) / (w / 2.0)
			var dy := (float(y) - c.y) / (h / 2.0)
			var ang := atan2(dy, dx)
			var lump := 0.86 + 0.1 * sin(ang * 2.0 + float(seed_value)) + 0.05 * sin(ang * 5.0 + float(seed_value) * 1.3)
			var r2 := dx * dx + dy * dy
			if r2 > lump * lump:
				continue
			var lvl := 0.7 - (dx + dy) * 0.22 + (noise(x, y, seed_value) - 0.5) * 0.3
			var key: String = dither_pick(ramp, lvl, x, y)
			if r2 > (lump * 0.8) * (lump * 0.8):
				key = "S" if (x + y) % 2 == 0 else "j"  # wet edge
			px(img, x, y, key)
	# Ripple marks across the sand.
	for x in range(2, w - 2, 3):
		var yy := int(c.y) + ((x * 3 + seed_value) % 3) - 1
		if opaque(img, x, yy):
			px(img, x, yy, "S")
	add_outline(img, "i")
	return with_shadow(img, 1, 2, "?")
