#!/usr/bin/env python3
"""zone_gates: measurable look gates for a proof zone. usage: zone_gates.py FRAMES_DIR ZONE_ID
Expects FRAMES_DIR/<ZONE_ID>_0800.png, _1700.png, _night.png (gshot scenario shot names). Exit 0 only if all pass."""
import subprocess, sys
from pathlib import Path
from PIL import Image
d, zone = Path(sys.argv[1]), sys.argv[2]
ROOT = Path(__file__).resolve().parents[2]
ok = True
def gate(name, passed, detail):
    global ok
    ok &= bool(passed); print(("PASS " if passed else "FAIL ") + name, detail)
def stats(png, flags):
    r = subprocess.run([sys.executable, str(ROOT / "tools/look_stats.py"), str(png)] + flags, capture_output=True, text=True)
    return r.returncode == 0, r.stdout.strip().split(": ")[-1]
p, s0 = stats(d / f"{zone}_0800.png", ["--min-std", "50", "--min-bright", "1.0", "--max-bright", "8", "--min-dark", "18", "--min-sat", "90"])
gate("0800_look_stats_band", p, s0)
p, s = stats(d / f"{zone}_1700.png", ["--min-std", "35", "--max-bright", "10"])
gate("1700_std>=35", p, s)
im = Image.open(d / f"{zone}_0800.png").convert("RGB"); W, H = im.size
assert (W, H) == (1600, 900), (W, H)
def lum(p): return 0.299 * p[0] + 0.587 * p[1] + 0.114 * p[2]
def box(b): return list(im.crop(b).getdata())
bw, bh = int(W * .12), int(H * .12)
cl = [sum(lum(p) for p in box(b)) / (bw * bh) for b in [(0, 0, bw, bh), (W - bw, 0, W, bh), (0, H - bh, bw, H), (W - bw, H - bh, W, H)]]
import re
m = re.search(r"sat=([0-9.]+)", s0)
gate("0800_sat<=130", m is not None and float(m.group(1)) <= 130.0, m.group(1) if m else "?")
import numpy as np
_a = np.asarray(im).astype(float)
_rb = float((_a[..., 0] - _a[..., 2]).mean())
gate("0800_warm_cast_R-B_in_20..42", 20.0 <= _rb <= 42.0, round(_rb, 1))
gate("0800_corner_lum>=28", min(cl) >= 28, round(min(cl), 1))
ang = box((752, 540, 850, 760)); n = len(ang)
gate("0800_angler_maxchan<=205", sum(max(p) for p in ang) / n <= 205, round(sum(max(p) for p in ang) / n, 1))
gate("0800_angler_clip<=0.01", sum(1 for p in ang if min(p) >= 235) / n <= 0.01, round(sum(1 for p in ang if min(p) >= 235) / n, 3))
nt = Image.open(d / f"{zone}_night.png").convert("RGB"); px = list(nt.getdata())
warm = sum(1 for p in px if p[0] > 150 and p[0] - p[2] > 60)
gate("night_warm_lantern_pixels>=250", warm >= 250, warm)
gate("night_frame_mean>=22", sum(lum(p) for p in px) / len(px) >= 22, round(sum(lum(p) for p in px) / len(px), 1))
sys.exit(0 if ok else 1)
