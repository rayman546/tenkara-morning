#!/usr/bin/env python3
"""water_hue_check: the 08:00 river must read as natural blue-teal, not violet. usage: water_hue_check.py frame.png"""
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
assert im.size == (1600, 900), im.size
px = list(im.crop((900, 495, 1500, 565)).getdata()); n = len(px)
r = sum(p[0] for p in px) / n; g = sum(p[1] for p in px) / n; b = sum(p[2] for p in px) / n
print("water_rgb", round(r), round(g), round(b), "g_minus_r", round(g - r), "b_minus_g", round(b - g))
sys.exit(0 if (g - r >= 22 and b - g <= 40 and b - r >= 25 and (r + g + b) / 3 >= 55) else 1)
