#!/usr/bin/env python3
"""ph_radio_b fix-up pixel-art texture generator (CPU-only, deterministic, PIL).
Warm mid-brown cedar matching ph_radio_a (base ~ (108,69,39)), real radial amber dial gradient,
readable rear vents + socket, warm cream woven cloth with a subtle circular cone shadow.
Run with system python3 before bk-run. Outputs tex/{cedar_wood,speaker_cloth,dial_b,rear_b}.png
"""
import math, os, random
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "tex")
os.makedirs(TEX, exist_ok=True)

CEDAR_BASE = (108, 69, 39)
CEDAR_LIGHT = (136, 90, 52)
CEDAR_DARK = (72, 44, 24)
CEDAR_WEAR = (148, 108, 66)
INK = (42, 24, 10)
SLOT = (22, 14, 9)


def clamp(v):
    return max(0, min(255, int(round(v))))


def mix(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def cedar_grain(w, h, seed):
    """Warm mid-brown cedar field: grain value v in 0..1 drives dark valleys -> base -> light streaks."""
    rng = random.Random(seed)
    im = Image.new("RGB", (w, h))
    px = im.load()
    for y in range(h):
        phase = (y * 3) % 17
        for x in range(w):
            n = ((x * 13 + y * 7 + phase * 101) % 17) / 17.0
            band = 0.5 + 0.5 * math.sin(x * 0.22 + phase + y * 0.05)
            streak = ((x // 3) % 5) / 4.0 * 0.5 + ((x * 29 + y * 11) % 7) / 6.0 * 0.5
            v = 0.45 * band + 0.35 * streak + 0.20 * n + (rng.random() - 0.5) * 0.10
            v = max(0.0, min(1.0, v))
            if v < 0.45:
                c = mix(CEDAR_DARK, CEDAR_BASE, v / 0.45)
            else:
                c = mix(CEDAR_BASE, CEDAR_LIGHT, (v - 0.45) / 0.55)
            px[x, y] = c
    # faint lighter chamfer/edge wear streaks on the tile's top and bottom rows
    for y in (0, h - 1):
        for x in range(w):
            r, g, b = px[x, y]
            px[x, y] = (clamp(r * 0.45 + CEDAR_WEAR[0] * 0.55), clamp(g * 0.45 + CEDAR_WEAR[1] * 0.55),
                        clamp(b * 0.45 + CEDAR_WEAR[2] * 0.55))
    return im


# ---------------- cedar_wood 64x64 (tileable warm mid-brown cedar, horizontal grain) ----------------
W = H = 64
im = cedar_grain(W, H, 11)
d = ImageDraw.Draw(im)
for i in range(10):  # short darker grain dashes (wrap in x)
    y = (i * 7 + 3) % H
    x0 = (i * 19 + 5) % W
    ln = 10 + (i * 5) % 16
    for k in range(ln):
        im.putpixel(((x0 + k) % W, y), CEDAR_DARK)
for by in (0, 32):  # subtle plank seam rows (tiles vertically)
    for x in range(W):
        r, g, b = im.getpixel((x, by))
        im.putpixel((x, by), (int(r * 0.80), int(g * 0.80), int(b * 0.80)))
im.save(os.path.join(TEX, "cedar_wood.png"))

# ---------------- speaker_cloth 64x64 (warm cream/oatmeal weave + subtle circular cone shadow) ----------------
THREAD_A = (198, 180, 142)
THREAD_B = (168, 150, 114)
SEAM = (108, 90, 64)
rng = random.Random(7)
im = Image.new("RGB", (W, H))
px = im.load()
for y in range(H):
    for x in range(W):
        over = ((x // 4) + (y // 4)) % 2
        c = THREAD_A if over else THREAD_B
        if x % 4 == 0 or y % 4 == 0:
            c = SEAM
        n = rng.randint(-4, 4)
        px[x, y] = (clamp(c[0] + n), clamp(c[1] + n), clamp(c[2] + n))
# smooth radial circular inner cone shadow: 0.74x inside r<18px, soft transition out to 24px,
# plus a gentle outer border vignette to 0.85x at the very edge
for y in range(H):
    for x in range(W):
        r = math.hypot(x - 32.0, y - 32.0)
        f = 0.74 if r <= 18.0 else (1.0 if r >= 24.0 else 0.74 + 0.26 * (r - 18.0) / 6.0)
        edge = min(min(x, W - 1 - x) / 6.0, min(y, H - 1 - y) / 6.0, 1.0)
        f *= 0.85 + 0.15 * edge
        c = px[x, y]
        px[x, y] = (clamp(c[0] * f), clamp(c[1] * f), clamp(c[2] * f))
im.save(os.path.join(TEX, "speaker_cloth.png"))

# ---------------- dial_b 128x64 (radial warm backlit amber gradient + arch scale + ticks + needle) ----------------
DW, DH = 128, 64
DIAL_C = (238, 190, 108)
DIAL_E = (152, 92, 36)
NEEDLE = (220, 62, 18)
NEEDLE_DK = (46, 26, 12)
rng = random.Random(19)
im = Image.new("RGB", (DW, DH))
px = im.load()
cx0, cy0 = 64.0, 44.0
rmax = math.hypot(64.0, 44.0)
for y in range(DH):
    for x in range(DW):
        edge = x < 4 or x >= DW - 4 or y < 3 or y >= DH - 3
        if edge:
            px[x, y] = INK
            continue
        t = min(1.0, math.hypot(x - cx0, y - cy0) / rmax)
        n = rng.randint(-2, 2)
        c = mix(DIAL_C, DIAL_E, t ** 0.9)
        px[x, y] = (clamp(c[0] + n), clamp(c[1] + n), clamp(c[2] + n))
d = ImageDraw.Draw(im)
# curved analog arch scale centred low-middle + tick marks
arc_c = (64, 52)
R = 40
d.arc([arc_c[0] - R, arc_c[1] - R, arc_c[0] + R, arc_c[1] + R], start=200, end=340, fill=INK, width=2)
for ang in range(205, 340, 15):
    a = math.radians(ang)
    x0, y0 = arc_c[0] + math.cos(a) * (R - 4), arc_c[1] + math.sin(a) * (R - 4)
    x1, y1 = arc_c[0] + math.cos(a) * (R + 2), arc_c[1] + math.sin(a) * (R + 2)
    d.line([(x0, y0), (x1, y1)], fill=INK, width=2)
# bold high-contrast red-orange needle with a dark 1px outline underneath (survives distance)
tip = (90, 24)
tail = (arc_c[0] - 5, arc_c[1] + 6)
d.line([tail, tip], fill=NEEDLE_DK, width=4)
d.line([tail, tip], fill=NEEDLE, width=2)
d.ellipse([arc_c[0] - 3, arc_c[1] - 3, arc_c[0] + 3, arc_c[1] + 3], fill=INK)
d.ellipse([arc_c[0] - 1, arc_c[1] - 1, arc_c[0] + 1, arc_c[1] + 1], fill=NEEDLE)
im.save(os.path.join(TEX, "dial_b.png"))

# ---------------- rear_b 128x64 (warm cedar, vent slots upper-RIGHT + cord socket lower-LEFT, REAR view) ----
# drawn as seen from BEHIND: image right = world -X. Slots upper-right, socket lower-left (world +X).
DW, DH = 128, 64
im = cedar_grain(DW, DH, 23)
d = ImageDraw.Draw(im)
for i in range(14):  # longer grain dashes
    y = (i * 11 + 4) % DH
    x0 = (i * 23 + 7) % DW
    for k in range(14 + (i * 3) % 20):
        if x0 + k < DW:
            im.putpixel((x0 + k, y), CEDAR_DARK)
# two crisp columns of 4 horizontal ventilation slots, upper right of the rear view
for x0 in (76, 104):
    for i in range(4):
        y0 = 10 + i * 8
        d.rectangle([x0, y0, x0 + 20, y0 + 3], fill=SLOT)
# crisp dark socket box, lower left of the rear view (cord attaches in 3D just below it)
d.rectangle([14, 40, 30, 52], fill=(60, 36, 18))
d.rectangle([17, 43, 27, 50], fill=SLOT)
im.save(os.path.join(TEX, "rear_b.png"))

for f in ("cedar_wood", "speaker_cloth", "dial_b", "rear_b"):
    p = os.path.join(TEX, f + ".png")
    print(f, Image.open(p).size, os.path.getsize(p), "bytes")