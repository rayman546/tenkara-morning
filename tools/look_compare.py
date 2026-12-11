#!/usr/bin/env python3
"""Side-by-side comparison sheet for look work (crew tool). One command instead of throwaway PIL scripts.

    python3 tools/look_compare.py OUT.png [--crop x0,y0,x1,y1] [--scale 2] [--stats] PANEL [PANEL ...]

PANEL is  path[=label][@x0,y0,x1,y1]
  - label   text drawn on the panel (default: the file name)
  - @box    crop for this panel only; otherwise --crop applies to 1600x900 game frames, and reference
            images (any other size) are shown whole
Every panel is scaled to the same height with NEAREST-neighbour (texels stay crisp, so you can judge
pixel-art texture). Panels go left to right, wrapping after --cols (default 3).
--stats prints look_stats numbers for each game frame onto its panel (std, bright%, and, when --crop is
given, detail and strip inside the crop).

Then READ OUT.png (the read tool shows images). Example: your new frame, the previous round, and Octopath:
    python3 tools/look_compare.py shots/m6/polish/cmp_ground.png --crop 360,430,1260,690 --stats \\
        shots/m6/polish/golden_stream_idle.png=now \\
        /home/tomato/Games/vibes/tenkara-reference/compare/m6_base/golden_stream_idle.png=before \\
        /home/tomato/Games/vibes/tenkara-reference/octopath/ot2_102.jpg=OT2@760,390,1250,560
"""
import argparse
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import look_stats  # noqa: E402

GAME = (1600, 900)


def font(size: int):
    try:
        path = subprocess.run(["fc-match", "-f", "%{file}", "sans:bold"], capture_output=True, text=True).stdout
        return ImageFont.truetype(path, size)
    except Exception:
        return ImageFont.load_default()


def parse_panel(spec: str):
    box = None
    if "@" in spec:
        spec, b = spec.rsplit("@", 1)
        box = tuple(int(v) for v in b.split(","))
    label = None
    if "=" in spec:
        spec, label = spec.split("=", 1)
    return spec, label or os.path.basename(spec), box


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("out")
    ap.add_argument("panels", nargs="+")
    ap.add_argument("--crop", default=None, help="x0,y0,x1,y1 applied to 1600x900 game frames")
    ap.add_argument("--height", type=int, default=420, help="panel height in px (default 420)")
    ap.add_argument("--cols", type=int, default=3)
    ap.add_argument("--stats", action="store_true")
    a = ap.parse_args()
    crop = tuple(int(v) for v in a.crop.split(",")) if a.crop else None
    f = font(max(14, a.height // 18))
    tiles = []
    for spec in a.panels:
        path, label, box = parse_panel(spec)
        if not os.path.exists(path):
            print(f"missing: {path}", file=sys.stderr)
            return 2
        im = Image.open(path).convert("RGB")
        game = im.size == GAME
        use = box or (crop if game else None)
        if use:
            im = im.crop(use)
        w = max(1, round(im.width * a.height / im.height))
        im = im.resize((w, a.height), Image.NEAREST)
        lines = [label]
        if a.stats and game:
            s = look_stats.stats(path)
            line = f"std {s['std']:.1f}  bright {s['bright']:.1f}%"
            if use:
                line += f"  detail {look_stats.detail(path, use):.1f}  strip {look_stats.strip(path, use):.1f}"
            lines.append(line)
        d = ImageDraw.Draw(im)
        y = 6
        for ln in lines:
            d.text((8, y), ln, fill=(255, 255, 0), font=f, stroke_width=2, stroke_fill=(0, 0, 0))
            y += f.size + 6 if hasattr(f, "size") else 18
        tiles.append(im)
    cols = max(1, min(a.cols, len(tiles)))
    rows = [tiles[i:i + cols] for i in range(0, len(tiles), cols)]
    W = max(sum(t.width for t in r) + 4 * (len(r) - 1) for r in rows)
    H = len(rows) * a.height + 4 * (len(rows) - 1)
    sheet = Image.new("RGB", (W, H), (16, 16, 16))
    y = 0
    for r in rows:
        x = 0
        for t in r:
            sheet.paste(t, (x, y))
            x += t.width + 4
        y += a.height + 4
    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    sheet.save(a.out)
    print(f"wrote {a.out} ({W}x{H}); now READ it")
    return 0


if __name__ == "__main__":
    sys.exit(main())
