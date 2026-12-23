#!/usr/bin/env python3
"""night_check: the 21:00 frame must show a warm lantern pool on the left bank, and not be black. usage: night_check.py frame.png"""
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
assert im.size == (1600, 900), im.size
px = list(im.crop((0, 430, 330, 800)).getdata())
n = len(px)
lum = sum(0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2] for p in px) / n
warm = sum(p[0] - p[2] for p in px) / n
whole = list(im.getdata()); wl = sum(0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2] for p in whole) / len(whole)
print("lantern_box_lum", round(lum, 1), "warm_r_minus_b", round(warm, 1), "frame_mean_lum", round(wl, 1))
sys.exit(0 if lum >= 40 and warm >= 10 and wl >= 22 else 1)
