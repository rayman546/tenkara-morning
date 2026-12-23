"""Seeded stone/ground tiles for the terraced pool.

Every colour is quantized to the nearest entry in data/palette_master.gpl,
so tiles stay on the project's master palette. Tiles are torus-tileable
(all coordinates wrap with modulo the tile size) and fully deterministic per
seed. Most kinds are 64x64 px (1 m at 64 px/m); `fieldstone_wide` is 256x256
px (4 m) so a cliff wall shows one irregular coursing instead of a 1 m stamp.
"""
from __future__ import annotations

import argparse
import random
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
PALETTE_PATH = REPO_ROOT / "data" / "palette_master.gpl"
SIZE = 64

KINDS = ("stone_course", "cobble_path", "grass_top", "shore_dirt", "moss_stone",
         "fieldstone", "fieldstone_wide")

WIDE_SIZE = 256  # px; 4 m at 64 px/m


def kind_size(kind: str) -> int:
    """Edge length in px for `kind` (64, except the 256 px wide fieldstone)."""
    return WIDE_SIZE if kind == "fieldstone_wide" else SIZE


# --------------------------------------------------------------------------
# Palette helpers
# --------------------------------------------------------------------------

def load_palette(path: Path = PALETTE_PATH) -> list[tuple[tuple[int, int, int], str]]:
    """Parse the GIMP 'R G B name' palette into (colour, name) pairs."""
    entries: list[tuple[tuple[int, int, int], str]] = []
    for line in path.read_text().splitlines():
        line = line.strip()
        if not line or line.startswith(("GIMP Palette", "Name:", "Columns:", "#")):
            continue
        parts = line.split(maxsplit=3)
        if len(parts) < 3:
            continue
        try:
            r, g, b = int(parts[0]), int(parts[1]), int(parts[2])
        except ValueError:
            continue
        name = parts[3] if len(parts) > 3 else ""
        entries.append(((r, g, b), name))
    return entries


def nearest_palette(rgb: tuple[int, int, int],
                    palette: list[tuple[tuple[int, int, int], str]]) -> tuple[int, int, int]:
    """Nearest palette entry by squared RGB distance (ties: first entry)."""
    best = min(palette, key=lambda e: (e[0][0] - rgb[0]) ** 2
               + (e[0][1] - rgb[1]) ** 2 + (e[0][2] - rgb[2]) ** 2)
    return best[0]


def _by_name(palette: list[tuple[tuple[int, int, int], str]], name: str) -> tuple[int, int, int]:
    for colour, entry_name in palette:
        if entry_name == name:
            return colour
    raise KeyError(f"palette entry not found: {name!r}")


# --------------------------------------------------------------------------
# Tile kinds
# --------------------------------------------------------------------------

def _stone_course(rng: random.Random, palette: list[tuple[tuple[int, int, int], str]],
                  moss: bool = False) -> list[list[tuple[int, int, int]]]:
    """Running-bond stone blocks 16x8 px, 1 px dark mortar, per-block tone
    jitter, 1 px light highlight on the top and left edge of each block."""
    mortar = _by_name(palette, "cnc 03")
    tones = [_by_name(palette, name) for name in
             ("cnc 24", "stone mid", "cnc 34", "stone light", "cnc 39")]
    highlight = _by_name(palette, "cnc 02")
    if moss:
        moss_colours = [_by_name(palette, name) for name in
                        ("moss shadow", "moss dark", "grass mid")]
        patches: list[tuple[int, int, int]] = []
        for _ in range(10):
            patches.append((rng.randrange(SIZE), rng.randrange(SIZE),
                            rng.randrange(2, 5), rng.randrange(len(moss_colours))))
    buf: list[list[tuple[int, int, int]]] = [[highlight] * SIZE for _ in range(SIZE)]
    # Per-course/per-block tone jitter (bounded table, deterministic order).
    tone_table = [[rng.randrange(len(tones)) for _ in range(32)] for _ in range(8)]
    for y in range(SIZE):
        course = y // 8 % 8
        within = y % 8
        offset = 8 if course % 2 else 0
        for x in range(SIZE):
            jx = (x + offset) % 16
            if within == 7 or jx == 15:
                colour = mortar
            elif within == 0 or jx == 0:
                colour = highlight
            else:
                colour = tones[tone_table[course][(x + offset) // 16 % 32]]
            if moss and colour != mortar:
                for px, py, r, ci in patches:
                    dx = abs(x - px)
                    dy = abs(y - py)
                    dx = min(dx, SIZE - dx)
                    dy = min(dy, SIZE - dy)
                    if dx * dx + dy * dy <= r * r:
                        colour = moss_colours[ci]
                        break
            buf[y][x] = colour
    return buf


def _cobble_path(rng: random.Random, palette: list[tuple[tuple[int, int, int], str]]
                 ) -> list[list[tuple[int, int, int]]]:
    """Wrapped Voronoi cobbles (~12 cells per tile) with dark joints."""
    joint = _by_name(palette, "cnc 00")
    cell_tones = [_by_name(palette, name) for name in
                  ("cnc 03", "slate dark", "cnc 15", "stone mid", "cnc 24", "stone light")]
    seeds: list[tuple[int, int, tuple[int, int, int]]] = []
    for i in range(12):
        seeds.append((rng.randrange(SIZE), rng.randrange(SIZE),
                      cell_tones[i % len(cell_tones)]))
    buf: list[list[tuple[int, int, int]]] = [[joint] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            d1 = 1e9
            d2 = 1e9
            colour = joint
            for sx, sy, sc in seeds:
                dx = min(abs(x - sx), SIZE - abs(x - sx))
                dy = min(abs(y - sy), SIZE - abs(y - sy))
                d = dx * dx + dy * dy
                if d < d1:
                    d2 = d1
                    d1 = d
                    colour = sc
                elif d < d2:
                    d2 = d
            if d2 - d1 > 3.0:  # thick-enough cell interior keeps its colour
                buf[y][x] = colour
            else:
                buf[y][x] = joint
    return buf


def _grass_top(rng: random.Random, palette: list[tuple[tuple[int, int, int], str]]
               ) -> list[list[tuple[int, int, int]]]:
    """Speckled turf in three green tones plus short 2 px tuft strokes."""
    tones = [_by_name(palette, name) for name in
             ("moss shadow", "moss dark", "grass mid")]
    tuft = _by_name(palette, "grass light")
    accent = _by_name(palette, "grass sun")
    dry = _by_name(palette, "dry grass")
    buf: list[list[tuple[int, int, int]]] = [[tones[1]] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            v = rng.random()
            if v < 0.35:
                buf[y][x] = tones[0]
            elif v < 0.85:
                buf[y][x] = tones[1]
            elif v < 0.97:
                buf[y][x] = tones[2]
            else:
                buf[y][x] = dry
    for _ in range(28):
        tx = rng.randrange(SIZE)
        ty = rng.randrange(SIZE)
        buf[ty % SIZE][tx] = tuft if rng.random() < 0.5 else accent
        buf[(ty + 1) % SIZE][tx] = tuft
    return buf


def _shore_dirt(rng: random.Random, palette: list[tuple[tuple[int, int, int], str]]
                ) -> list[list[tuple[int, int, int]]]:
    """Warm brown dirt speckle with sparse light pebbles."""
    tones = [_by_name(palette, name) for name in
             ("cnc 03", "cnc 05", "cnc 12", "cnc 19", "cnc 21", "cnc 28")]
    pebble = _by_name(palette, "stone pale")
    buf: list[list[tuple[int, int, int]]] = [[tones[1]] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            buf[y][x] = rng.choice(tones)
    for _ in range(18):
        px = rng.randrange(SIZE)
        py = rng.randrange(SIZE)
        buf[py][px] = pebble
    return buf


def _fieldstone(rng: random.Random, palette: list[tuple[tuple[int, int, int], str]]
                ) -> list[list[tuple[int, int, int]]]:
    """Irregular rounded fieldstones packed on a jittered 4x4 grid (16 stones).

    Each stone is an ellipse (wrapped coordinates, so the tile repeats) shaded
    in three tones with light from the top-left plus a per-stone tone jitter of
    1-2 palette steps; gaps stay dark 1-2 px mortar. ~35% of stones get moss on
    their top two rows, plus isolated green pixels in the mortar.
    """
    mortar = _by_name(palette, "cnc 03")
    tones = [_by_name(palette, name) for name in
             ("slate dark", "cnc 15", "stone mid", "stone light", "stone pale")]
    moss = _by_name(palette, "moss dark")
    # Jittered grid: every cell gets a stone.
    cells = [(x, y) for y in range(4) for x in range(4)]
    rng.shuffle(cells)
    stones: list[tuple[float, float, float, float, int, bool]] = []
    for cx0, cy0 in cells:
        cx = cx0 * 16 + 8 + rng.uniform(-3.0, 3.0)
        cy = cy0 * 16 + 8 + rng.uniform(-3.0, 3.0)
        rx = rng.uniform(7.0, 9.0)
        ry = rng.uniform(7.5, 9.0)
        base = rng.randrange(1, 4)  # start mid-palette, jitter 1-2 steps
        jitter = rng.choice((-2, -1, 1, 2))
        stones.append((cx, cy, rx, ry, max(0, min(len(tones) - 1, base + jitter)),
                       rng.random() < 0.35))
    buf: list[list[tuple[int, int, int]]] = [[mortar] * SIZE for _ in range(SIZE)]
    for y in range(SIZE):
        for x in range(SIZE):
            colour = mortar
            if x not in (0, SIZE - 1) and y not in (0, SIZE - 1):
                # outermost ring stays mortar so the wrap seam is quiet
                for cx, cy, rx, ry, tone, mossy in stones:
                    dx = ((x - cx + SIZE / 2) % SIZE) - SIZE / 2
                    dy = ((y - cy + SIZE / 2) % SIZE) - SIZE / 2
                    u = dx / rx
                    v = dy / ry
                    if u * u + v * v <= 1.0:
                        s = u + v  # light from the top-left
                        if s < -0.45:
                            idx = min(tone + 1, len(tones) - 1)
                        elif s > 0.5:
                            idx = max(tone - 1, 0)
                        else:
                            idx = tone
                        colour = tones[idx]
                        if mossy and dy + ry < 2.0:  # top two rows of the stone
                            colour = moss
                        break
            buf[y][x] = colour
    # A few isolated moss pixels in the mortar.
    for _ in range(750):
        px = rng.randrange(SIZE)
        py = rng.randrange(SIZE)
        if buf[py][px] == mortar:
            buf[py][px] = moss
    return buf


def _fieldstone_wide(rng: random.Random,
                     palette: list[tuple[tuple[int, int, int], str]]
                     ) -> list[list[tuple[int, int, int]]]:
    """256x256 (4 m) irregularly coursed fieldstones for wide cliff walls.

    Same mortar colour and stone-tone ramp as `_fieldstone`, but the stones
    are coursed: horizontal courses 10-26 px tall, each course filled with
    stones 12-48 px wide and 2-3 px mortar gaps, widths randomised per stone
    so no rhythm repeats. ~25% of stones are biased dark (slate dark), ~30%
    get moss on their top rows. All x positions wrap, so the tile is seamless
    in both axes.
    """
    n = WIDE_SIZE
    mortar = _by_name(palette, "cnc 03")
    # Wide-tile tone cap (2026-12): no stone base may have a max channel
    # above 175, so "stone pale" (206) is excluded; the darkest-to-lightest
    # spread stays >= 50 (slate dark 79 .. stone light 169 = 90).
    tones = [_by_name(palette, name) for name in
             ("slate dark", "cnc 15", "stone mid", "stone light")]
    moss = _by_name(palette, "moss dark")

    # Courses tile y exactly (the last course takes the remainder, 1-26 px).
    courses: list[int] = []
    total = 0
    while True:
        remaining = n - total
        if remaining <= 0:
            break
        if remaining <= 26:
            courses.append(remaining)
            break
        courses.append(rng.randrange(10, 27))
        total += courses[-1]

    # (cx, cy, rx, ry, tone_index, mossy) per stone; cx may wrap past n.
    stones: list[tuple[float, float, float, float, int, bool]] = []
    y0 = 0
    for h in courses:
        x0 = rng.uniform(0.0, float(n))  # random course phase: no shared grid
        cy = y0 + h / 2.0
        ry = h / 2.0 - 1.0
        # Widths for this course: random, then scaled so widths + gaps add up
        # to exactly n (gaps average ~2.5 px). Exact fit = the ring is covered
        # once, with no overlap at the x seam and no dead gap.
        k = rng.randrange(6, 10)
        widths = [rng.uniform(12.0, 48.0) for _ in range(k)]
        target = n - 2.5 * k
        f = target / sum(widths)
        widths = [min(48.0, max(12.0, w * f)) for w in widths]
        gap = (n - sum(widths)) / k
        cursor = x0
        for w in widths:
            cx = (cursor + w / 2.0) % n
            base = rng.randrange(1, 4)
            jitter = rng.choice((-2, -1, 1, 2))
            tone = max(0, min(len(tones) - 1, base + jitter))
            if rng.random() < 0.25:  # darker stone
                tone = 0
            stones.append((cx, cy, w / 2.0 - 1.0, ry, tone, rng.random() < 0.30))
            cursor += w + gap
        y0 += h

    buf: list[list[tuple[int, int, int]]] = [[mortar] * n for _ in range(n)]
    for y in range(n):
        for x in range(n):
            colour = mortar
            for cx, cy, rx, ry, tone, mossy in stones:
                dx = ((x - cx + n / 2) % n) - n / 2
                dy = y - cy
                u = dx / rx
                v = dy / ry
                if u * u + v * v <= 1.0:
                    s = u + v  # light from the top-left
                    if s < -0.45:
                        idx = min(tone + 1, len(tones) - 1)
                    elif s > 0.5:
                        idx = max(tone - 1, 0)
                    else:
                        idx = tone
                    colour = tones[idx]
                    if mossy and dy + ry < 2.0:  # top two rows of the stone
                        colour = moss
                    break
            buf[y][x] = colour
    # A few isolated moss pixels in the mortar.
    for _ in range(3000):
        px = rng.randrange(n)
        py = rng.randrange(n)
        if buf[py][px] == mortar:
            buf[py][px] = moss
    return buf


def _build(kind: str, rng: random.Random,
           palette: list[tuple[tuple[int, int, int], str]]) -> list[list[tuple[int, int, int]]]:
    if kind == "stone_course":
        return _stone_course(rng, palette, moss=False)
    if kind == "moss_stone":
        return _stone_course(rng, palette, moss=True)
    if kind == "cobble_path":
        return _cobble_path(rng, palette)
    if kind == "grass_top":
        return _grass_top(rng, palette)
    if kind == "shore_dirt":
        return _shore_dirt(rng, palette)
    if kind == "fieldstone":
        return _fieldstone(rng, palette)
    if kind == "fieldstone_wide":
        return _fieldstone_wide(rng, palette)
    raise ValueError(f"unknown tile kind: {kind!r}")


def make_tile(kind: str, seed: int) -> Image.Image:
    """Render a deterministic, torus-tileable RGB tile for `kind` (see kind_size)."""
    palette = load_palette()
    rng = random.Random(seed)
    grid = _build(kind, rng, palette)
    size = kind_size(kind)
    img = Image.new("RGB", (size, size))
    px = img.load()
    for y in range(size):
        for x in range(size):
            rgb = nearest_palette(grid[y][x], palette)
            px[x, y] = rgb
    return img


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", required=True, type=Path,
                        help="directory to write the PNG tiles into")
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    for kind in KINDS:
        img = make_tile(kind, 20261220)
        img.save(args.out / f"{kind}.png")
        print(f"wrote {args.out / (kind + '.png')}")


if __name__ == "__main__":
    main()