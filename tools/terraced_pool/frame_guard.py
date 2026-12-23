#!/usr/bin/env python3
"""frame_guard: reject frames that hit the look_stats band by cheating (black vignette corners, blown-out angler). usage: frame_guard.py frame.png"""
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
w, h = im.size
def lum(px): return 0.299 * px[0] + 0.587 * px[1] + 0.114 * px[2]
def mean_lum(box):
    c = im.crop(box); n = c.size[0] * c.size[1]
    return sum(lum(p) for p in c.getdata()) / n
bw, bh = int(w * 0.12), int(h * 0.12)
corners = [(0, 0, bw, bh), (w - bw, 0, w, bh), (0, h - bh, bw, h), (w - bw, h - bh, w, h)]
cl = [mean_lum(b) for b in corners]
box = (int(w * 0.47), int(h * 0.60), int(w * 0.53), int(h * 0.83))   # the angler at the default camera
c = im.crop(box); px = list(c.getdata())
clip = sum(1 for p in px if min(p) >= 235) / len(px)
print("corner_lum", [round(x, 1) for x in cl], "angler_clip_frac", round(clip, 3))
ok = min(cl) >= 28 and clip <= 0.03
sys.exit(0 if ok else 1)