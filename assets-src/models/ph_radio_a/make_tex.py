#!/usr/bin/env python3
"""ph_radio_a v2 pixel-art texture generator (CPU-only, deterministic, PIL).
Paints crisp nearest-filter textures into tex/ :
  cedar_wood.png   64x64  tileable warm dark cedar plank streaks + edge shading
  speaker_cloth.png 64x64 woven cream/tan cross-hatch + outer vignette
  dial_a.png      128x64  backlit amber gradient, bezel, frequency line, ticks, needle
  rear_a.png      128x64  cedar grain + vent slots (upper right) + battery cover (lower left)
                          + cord socket (lower right), drawn AS SEEN FROM THE REAR VIEW.
Run with system python3 before bk-run.
"""
import os, random
from PIL import Image, ImageDraw

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "tex")
os.makedirs(TEX, exist_ok=True)


def clamp(v):
    return max(0, min(255, int(v)))


def cedar_px(w, h, x, y, tone, phase):
    """warm dark cedar streak value at (x,y): low albedo ~0.18-0.32 per channel."""
    n = (0.5 + 0.5 * ((x * 13 + y * 7 + phase * 101) % 17) / 17.0)  # cheap hash noise
    streak = 8.0 * ((x // 3) % 5) / 4.0 + 5.0 * ((x * 29 + y * 11) % 7) / 6.0
    base = 0.5 + 0.5 * __import__("math").sin((x * 0.22) + phase + y * 0.05)
    r = 106 + tone + streak * 0.9 + base * 10 + n * 8
    g = 68 + tone * 0.7 + streak * 0.55 + base * 6 + n * 5
    b = 38 + tone * 0.4 + streak * 0.3 + n * 4
    return clamp(r), clamp(g), clamp(b)


def make_cedar():
    w = h = 64
    im = Image.new("RGB", (w, h))
    px = im.load()
    board_h = 16
    for by in range(0, h, board_h):
        tone = random.Random(11 + by).uniform(-10, 12)
        phase = (by * 3) % 17
        for y in range(by, by + board_h):
            for x in range(w):
                px[x, y] = cedar_px(w, h, x, y, tone, phase)
        # dark seam + edge shading at board boundaries (tiles vertically)
        for y in (by, by + 1):
            for x in range(w):
                r, g, b = px[x, y]
                px[x, y] = (int(r * 0.55), int(g * 0.55), int(b * 0.55))
    im.save(os.path.join(TEX, "cedar_wood.png"))


def make_cloth():
    w = h = 64
    im = Image.new("RGB", (w, h))
    px = im.load()
    rng = random.Random(7)
    for y in range(h):
        for x in range(w):
            # woven cross-hatch: 4px basket weave with thread shading
            wx, wy = (x % 4), (y % 4)
            over = ((x // 4) + (y // 4)) % 2
            thread = 0.85 + 0.15 * ((wx if over else wy) / 3.0)
            base = (188, 170, 132) if over else (172, 154, 116)
            n = rng.uniform(-6, 6)
            r = base[0] * thread + n
            g = base[1] * thread + n
            b = base[2] * thread + n
            # outer vignette: darken toward the border
            dx = min(x, w - 1 - x) / 8.0
            dy = min(y, h - 1 - y) / 8.0
            vig = 0.86 + 0.14 * min(1.0, min(dx, dy))
            px[x, y] = (clamp(r * vig), clamp(g * vig), clamp(b * vig))
    im.save(os.path.join(TEX, "speaker_cloth.png"))


def make_dial():
    w, h = 128, 64
    im = Image.new("RGB", (w, h))
    px = im.load()
    for y in range(h):
        for x in range(w):
            # warm backlit amber gradient, brighter centre-left
            cx, cy = 0.42, 0.45
            d = ((x / w - cx) ** 2 + (y / h - cy) ** 2) ** 0.5
            f = max(0.0, 1.0 - d * 1.5)
            r = 120 + 80 * f
            g = 74 + 52 * f
            b = 26 + 22 * f
            px[x, y] = (clamp(r), clamp(g), clamp(b))
    d = ImageDraw.Draw(im)
    # frequency line (full width) at 58% height
    ly = int(h * 0.58)
    d.line([(0, ly), (w - 1, ly)], fill=(52, 32, 14), width=1)
    # fine vertical tick scale above the line, taller every 5th tick
    for i, x in enumerate(range(6, w - 6, 6)):
        th = 9 if i % 5 == 0 else 4
        d.line([(x, ly - th), (x, ly - 1)], fill=(58, 36, 16), width=1)
    # bright red-orange indicator needle at ~64% width
    nx = int(w * 0.64)
    d.line([(nx, ly - 16), (nx, h - 10)], fill=(110, 22, 6), width=5)   # dark outline for contrast
    d.line([(nx, ly - 16), (nx, h - 10)], fill=(255, 150, 66), width=3)  # bright core
    d.line([(nx, ly - 16), (nx, ly + 8)], fill=(255, 210, 150), width=1)  # hot centre line
    # dark bezel border
    for i in range(4):
        d.rectangle([(i, i), (w - 1 - i, h - 1 - i)], outline=(30, 19, 11))
    im.save(os.path.join(TEX, "dial_a.png"))


def make_rear():
    w, h = 128, 64
    im = Image.new("RGB", (w, h))
    px = im.load()
    for y in range(h):
        for x in range(w):
            px[x, y] = cedar_px(w, h, x, y, 4, 5)
    d = ImageDraw.Draw(im)
    # crisp dark vertical ventilation slots, upper right (rear-view orientation)
    for i in range(7):
        x = 74 + i * 7
        d.rectangle([(x, 8), (x + 3, 30)], fill=(24, 15, 9))
    # battery cover plate outline + screws, lower left
    d.rectangle([(10, 34), (50, 58)], outline=(38, 24, 13))
    for sx, sy in ((13, 37), (47, 37), (13, 55), (47, 55)):
        d.rectangle([(sx, sy), (sx + 1, sy + 1)], fill=(150, 118, 74))
    # cord plug socket, lower right (dark plate + two prong slots)
    d.rectangle([(94, 38), (118, 56)], fill=(40, 26, 15))
    d.rectangle([(94, 38), (118, 56)], outline=(24, 15, 9))
    d.rectangle([(99, 44), (102, 50)], fill=(16, 10, 6))
    d.rectangle([(109, 44), (112, 50)], fill=(16, 10, 6))
    im.save(os.path.join(TEX, "rear_a.png"))


if __name__ == "__main__":
    random.seed(20261219)
    make_cedar()
    make_cloth()
    make_dial()
    make_rear()
    for f in sorted(os.listdir(TEX)):
        print("WROTE tex/" + f, Image.open(os.path.join(TEX, f)).size)