#!/usr/bin/env python3
"""Check a game screenshot against the master palette (GDD 12 palette rule).

Usage: python3 tools/check_frame_palette.py shot1.png [shot2.png ...]
Take screenshots with:  godot --path . -- --autopilot --screenshot=shot.png
Prints the number of distinct colours in each frame and any colour that is
not in assets/palettes/master_palette.hex. Exit code 1 if a frame breaks
the rule (more than 256 colours, or off-palette colours). Needs Pillow.
"""
import sys
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
palette = {tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
           for h in (ROOT / "assets/palettes/master_palette.hex").read_text().split()}
# The font is drawn white and tinted, and the HUD/clear colours, all come
# from the palette too, so nothing else should ever appear.
failed = False
for path in sys.argv[1:]:
    img = Image.open(path).convert("RGB")
    colours = {c for _, c in img.getcolors(1 << 24)}
    off = colours - palette
    ok = len(colours) <= 256 and not off
    failed |= not ok
    print(f"{path}: {len(colours)} colours, {len(off)} off-palette {'OK' if ok else 'FAIL'}")
    for c in sorted(off)[:10]:
        print("   off-palette #%02x%02x%02x" % c)
sys.exit(1 if failed else 0)
