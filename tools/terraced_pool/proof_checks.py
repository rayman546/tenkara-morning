#!/usr/bin/env python3
"""proof_checks: measurable guards for the terraced-pool 08:00 frame (default camera, 1600x900). usage: proof_checks.py frame.png
Exit 0 only when every gate passes; prints one line per gate."""
import sys
from PIL import Image
im = Image.open(sys.argv[1]).convert("RGB")
W, H = im.size
assert (W, H) == (1600, 900), (W, H)

def box_px(b): return list(im.crop(b).getdata())
def lum(p): return 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]
def mean(v): return sum(v) / len(v)

gates = []
sky = box_px((100, 75, 1500, 200))
gates.append(("sky_lum>=105", mean([lum(p) for p in sky]), mean([lum(p) for p in sky]) >= 105))
wat = box_px((900, 495, 1500, 565))
wb = mean([p[2] for p in wat]) - mean([p[0] for p in wat])
gates.append(("water_blue_minus_red>=25", wb, wb >= 25))
ang = box_px((752, 540, 850, 760))
gates.append(("angler_mean_maxchan<=205", mean([max(p) for p in ang]), mean([max(p) for p in ang]) <= 205))
gates.append(("angler_clip_frac<=0.01", sum(1 for p in ang if min(p) >= 235) / len(ang), sum(1 for p in ang if min(p) >= 235) / len(ang) <= 0.01))
bw, bh = int(W * .12), int(H * .12)
cl = [mean([lum(p) for p in box_px(b)]) for b in [(0, 0, bw, bh), (W - bw, 0, W, bh), (0, H - bh, bw, H), (W - bw, H - bh, W, H)]]
gates.append(("min_corner_lum>=28", min(cl), min(cl) >= 28))
ok = True
for name, v, g in gates:
    print(("PASS " if g else "FAIL ") + name, round(v, 3)); ok &= g
sys.exit(0 if ok else 1)
