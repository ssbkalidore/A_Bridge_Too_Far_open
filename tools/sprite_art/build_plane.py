#!/usr/bin/env python3
"""0.27.1 player aircraft: the PixelLab sprite
(24 x 24, nose up, symmetrical) plus banked frames, written to assets/sprites/.

    python3 tools/sprite_art/build_plane.py plane.png out_dir

Banked frames: the wing and tailplane on the low side of the bank lose
`cut` columns (1 for the half bank, 2 for the full bank) out of the middle
of the span and drop into shadow; the high side catches a little more light.
Every frame is then snapped to the master palette (assets/palettes), so the
plane keeps the 0.27.0 rule that all art uses palette colours only.
The damaged frames and the shadow are rebuilt in the game from "plane".
"""
import sys
from PIL import Image

PAL = [tuple(int(l.strip()[i:i + 2], 16) for i in (0, 2, 4))
       for l in open("assets/palettes/master_palette.hex") if l.strip()]


def snap(img):
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    for y in range(img.height):
        for x in range(img.width):
            r, g, b, a = img.getpixel((x, y))
            if a >= 128:
                best = min(PAL, key=lambda p: 2 * (p[0] - r) ** 2 + 4 * (p[1] - g) ** 2 + 3 * (p[2] - b) ** 2)
                out.putpixel((x, y), best + (255,))
    return out

src = Image.open(sys.argv[1]).convert("RGBA")
out = sys.argv[2].rstrip("/") + "/"
W, H = src.size
MID = W // 2           # columns 0..MID-1 are the left half
FUSELAGE = 3           # half-width of the fuselage, never foreshortened


def shade(c, k):
    r, g, b, a = c
    if a == 0:
        return c
    # Keep the outline (near black) as it is.
    if r + g + b < 60:
        return c
    return (min(255, int(r * k)), min(255, int(g * k)), min(255, int(b * k)), a)


def bank(cut, low_left):
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    k_low = 1.0 - 0.11 * cut
    k_high = 1.0 + 0.04 * cut
    for y in range(H):
        row = [src.getpixel((x, y)) for x in range(W)]
        if low_left:
            half = row[:MID]
            # Drop `cut` columns from the middle of the span (outside the
            # fuselage), then pad on the outside.
            span = MID - FUSELAGE
            drop = [span // 2 - i for i in range(cut)]
            kept = [p for i, p in enumerate(half) if i not in drop]
            half = [(0, 0, 0, 0)] * cut + kept
            new = [shade(p, k_low) if i < MID - FUSELAGE else p for i, p in enumerate(half)]
            new += [shade(p, k_high) if i >= FUSELAGE else p for i, p in enumerate(row[MID:])]
        else:
            half = row[MID:]
            span = MID - FUSELAGE
            drop = [FUSELAGE + span // 2 + i for i in range(cut)]
            kept = [p for i, p in enumerate(half) if i not in drop]
            half = kept + [(0, 0, 0, 0)] * cut
            new = [shade(p, k_high) if i < MID - FUSELAGE else p for i, p in enumerate(row[:MID])]
            new += [shade(p, k_low) if i >= FUSELAGE else p for i, p in enumerate(half)]
        for x, p in enumerate(new):
            img.putpixel((x, y), p)
    return img


snap(src).save(out + "plane.png")
snap(bank(1, True)).save(out + "plane_left_half.png")
snap(bank(2, True)).save(out + "plane_left.png")
snap(bank(1, False)).save(out + "plane_right_half.png")
snap(bank(2, False)).save(out + "plane_right.png")
print("plane written to", out)
