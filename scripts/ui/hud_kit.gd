extends RefCounted
## Shared HUD drawing pieces for the Green Valley interface: bevelled metal
## panels lit from the top left, recessed instrument wells, segmented
## gauges and the colour-banded title style. Everything is whole-pixel
## rectangles in palette colours, so it stays crisp at any integer scale.

## Title bands: sunrise yellow to orange (logo) and cool steel (headers).
const BANDS_GOLD := ["0", "r", "r", "x", "G", "s", "H"]
const BANDS_STEEL := ["q", "q", "p", "p", "J", "o", "o"]
const BANDS_GREEN := ["Q", "h", "h", "y", "y", "z", "z"]
const BANDS_RED := ["1", "1", "u", "u", "u", "v", "v"]


static func c(key: String) -> Color:
	return Palette.color(key)


## Raised panel: dark outline, light top/left edge, shadowed bottom/right.
static func panel(ci: CanvasItem, r: Rect2, fill: String = "D") -> void:
	ci.draw_rect(r, c("m"))
	var inner := r.grow(-1)
	ci.draw_rect(inner, c("9"))
	ci.draw_rect(Rect2(inner.position, inner.size - Vector2(1, 1)), c("@"))
	ci.draw_rect(Rect2(inner.position + Vector2(1, 1), inner.size - Vector2(2, 2)), c("E"))
	ci.draw_rect(inner.grow(-2), c(fill))
	# Corner rivets.
	for p in [inner.position + Vector2(3, 3), Vector2(inner.end.x - 5, inner.position.y + 3),
			Vector2(inner.position.x + 3, inner.end.y - 5), inner.end - Vector2(5, 5)]:
		ci.draw_rect(Rect2(p, Vector2(2, 2)), c("9"))
		ci.draw_rect(Rect2(p, Vector2(1, 1)), c("J"))


## Recessed well for an instrument: shadow on the top/left, light lip below.
static func well(ci: CanvasItem, r: Rect2) -> void:
	ci.draw_rect(r.grow(1), c("@"))
	ci.draw_rect(Rect2(r.position - Vector2(1, 1), r.size + Vector2(1, 1)), c("m"))
	ci.draw_rect(r, c("C"))


## Segmented bar gauge (frac 0..1) with LED-style segments and a dim track.
static func gauge(ci: CanvasItem, r: Rect2, frac: float, on_key: String, lit_key: String, seg_w: int = 4) -> void:
	well(ci, r)
	var n := int(r.size.x / seg_w)
	var lit := int(round(clampf(frac, 0.0, 1.0) * n))
	for i in n:
		var sr := Rect2(r.position.x + i * seg_w + 1, r.position.y + 1, seg_w - 1, r.size.y - 2)
		if i < lit:
			ci.draw_rect(sr, c(on_key))
			ci.draw_rect(Rect2(sr.position, Vector2(sr.size.x, 1)), c(lit_key))
		else:
			ci.draw_rect(sr, c("D"))


## Small label in steel-blue capitals.
static func label(ci: CanvasItem, text: String, pos: Vector2) -> void:
	PixelFont.draw_text(ci, text, pos, c("J"))


## Separator groove.
static func groove(ci: CanvasItem, x: float, y: float, w: float) -> void:
	ci.draw_rect(Rect2(x, y, w, 1), c("9"))
	ci.draw_rect(Rect2(x, y + 1, w, 1), c("@"))
