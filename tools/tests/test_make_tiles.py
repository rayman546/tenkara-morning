"""Failing test: terraced-pool tile generator tools/terraced_pool/make_tiles.py.

Contract: make_tile(kind, seed) -> PIL.Image for kind in
['stone_course', 'cobble_path', 'grass_top', 'shore_dirt', 'moss_stone']:
  1. exactly 64x64, mode RGB or RGBA with alpha all 255;
  2. every colour present in data/palette_master.gpl (GIMP 'R G B name' lines);
  3. at most 16 distinct colours;
  4. tileable: mean |left col - right col| and |top row - bottom row| (luminance)
     below 1.5x the mean |adjacent interior columns| difference;
  5. deterministic: same seed twice -> identical bytes, different seeds differ;
  6. stone_course luminance std (0..1 scale) >= 0.12.

Today make_tiles.py does not exist, so this fails at import (red by design).
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "tools" / "terraced_pool"))
import make_tiles  # noqa: E402  (must be missing today -> this file fails at import)

KINDS = ("stone_course", "cobble_path", "grass_top", "shore_dirt", "moss_stone")


def load_palette() -> set[tuple[int, int, int]]:
    """Parse the GIMP palette: colour lines are 'R G B name'."""
    colours: set[tuple[int, int, int]] = set()
    for line in (REPO / "data" / "palette_master.gpl").read_text().splitlines():
        line = line.strip()
        if not line or line.startswith(("GIMP Palette", "Name:", "Columns:", "#")):
            continue
        parts = line.split()
        if len(parts) < 3:
            continue
        try:
            colours.add((int(parts[0]), int(parts[1]), int(parts[2])))
        except ValueError:
            continue
    return colours


PALETTE = load_palette()


def luminance_grid(img) -> list[list[float]]:
    """Rec. 601 luma per pixel (0..255 scale)."""
    rgb = img.convert("RGB")
    px = rgb.load()
    w, h = rgb.size
    return [[0.299 * px[x, y][0] + 0.587 * px[x, y][1] + 0.114 * px[x, y][2]
             for x in range(w)] for y in range(h)]


def mean_abs_gap(pairs: list[tuple[float, float]]) -> float:
    return sum(abs(a - b) for a, b in pairs) / len(pairs)


def _std_01(img) -> float:
    """Luminance standard deviation on the 0..1 scale."""
    flat = [v for row in luminance_grid(img) for v in row]
    mean = sum(flat) / len(flat)
    var = sum((v - mean) ** 2 for v in flat) / len(flat)
    return (var ** 0.5) / 255.0


class MakeTilesTest(unittest.TestCase):
    def test_size_mode_alpha(self) -> None:
        for kind in KINDS:
            with self.subTest(kind=kind):
                img = make_tiles.make_tile(kind, 1)
                self.assertEqual(img.size, (64, 64))
                self.assertIn(img.mode, ("RGB", "RGBA"))
                if img.mode == "RGBA":
                    alpha = img.getchannel("A")
                    self.assertTrue(all(v == 255 for v in alpha.getdata()),
                                    f"{kind}: alpha must be fully opaque")

    def test_colours_all_in_palette_master(self) -> None:
        for kind in KINDS:
            with self.subTest(kind=kind):
                img = make_tiles.make_tile(kind, 2)
                rgb = img.convert("RGB")
                stray = {c for c in rgb.getcolors(maxcolors=64 * 64)
                         if c[1] not in PALETTE}
                self.assertEqual(stray, set(), f"{kind}: colours not in palette_master.gpl: {sorted(stray)[:8]}")

    def test_at_most_16_distinct_colours(self) -> None:
        for kind in KINDS:
            with self.subTest(kind=kind):
                img = make_tiles.make_tile(kind, 3).convert("RGB")
                n = len(img.getcolors(maxcolors=64 * 64))
                self.assertLessEqual(n, 16, f"{kind}: {n} distinct colours > 16")

    def test_tileable_edges(self) -> None:
        for kind in KINDS:
            with self.subTest(kind=kind):
                lum = luminance_grid(make_tiles.make_tile(kind, 4))
                w = len(lum[0])
                h = len(lum)
                horiz = [(lum[y][x], lum[y][x + 1]) for y in range(h) for x in range(1, w - 2)]
                interior = mean_abs_gap(horiz)
                self.assertGreater(interior, 0.0, f"{kind}: interior has no texture to tile against")
                left_right = [(lum[y][0], lum[y][w - 1]) for y in range(h)]
                top_bottom = [(lum[0][x], lum[h - 1][x]) for x in range(w)]
                self.assertLess(mean_abs_gap(left_right), 1.5 * interior,
                                f"{kind}: left/right column seam")
                self.assertLess(mean_abs_gap(top_bottom), 1.5 * interior,
                                f"{kind}: top/bottom row seam")

    def test_deterministic(self) -> None:
        for kind in KINDS:
            with self.subTest(kind=kind):
                a = make_tiles.make_tile(kind, 11)
                b = make_tiles.make_tile(kind, 11)
                self.assertEqual(a.tobytes(), b.tobytes(), f"{kind}: same seed differs")
                c = make_tiles.make_tile(kind, 12)
                self.assertNotEqual(a.tobytes(), c.tobytes(), f"{kind}: different seeds identical")

    def test_stone_course_has_contrast(self) -> None:
        lum = luminance_grid(make_tiles.make_tile("stone_course", 5))
        flat = [v for row in lum for v in row]
        mean = sum(flat) / len(flat)
        var = sum((v - mean) ** 2 for v in flat) / len(flat)
        std = (var ** 0.5) / 255.0
        self.assertGreaterEqual(std, 0.12, f"stone_course luminance std {std:.3f} < 0.12")


class FieldstoneTests(unittest.TestCase):
    """Failing test: new kind 'fieldstone' in make_tiles.make_tile(kind, seed).

    Contract:
      1. 64x64, mode RGB or RGBA with alpha all 255;
      2. every colour present in data/palette_master.gpl;
      3. at most 14 distinct colours;
      4. tileable with the same wrap-edge criterion as MakeTilesTest;
      5. deterministic per seed, different across seeds;
      6. luminance std (0..1) >= 0.14;
      7. mortar share: fraction of pixels with luminance < 0.25 in [0.10, 0.30];
      8. moss share: fraction of pixels whose green channel exceeds both red
         and blue by >= 12 in [0.04, 0.20].

    Today make_tile does not know 'fieldstone', so every test here fails at
    the call (ValueError: unknown tile kind) or via the assertions below.
    """

    def test_size_mode_alpha(self) -> None:
        img = make_tiles.make_tile("fieldstone", 1)
        self.assertEqual(img.size, (64, 64))
        self.assertIn(img.mode, ("RGB", "RGBA"))
        if img.mode == "RGBA":
            alpha = img.getchannel("A")
            self.assertTrue(all(v == 255 for v in alpha.getdata()),
                            "fieldstone: alpha must be fully opaque")

    def test_colours_all_in_palette_master(self) -> None:
        img = make_tiles.make_tile("fieldstone", 2).convert("RGB")
        stray = {c[1] for c in img.getcolors(maxcolors=64 * 64)
                 if c[1] not in PALETTE}
        self.assertEqual(stray, set(),
                         f"fieldstone: colours not in palette_master.gpl: {sorted(stray)[:8]}")

    def test_at_most_14_distinct_colours(self) -> None:
        img = make_tiles.make_tile("fieldstone", 3).convert("RGB")
        n = len(img.getcolors(maxcolors=64 * 64))
        self.assertLessEqual(n, 14, f"fieldstone: {n} distinct colours > 14")

    def test_tileable_edges(self) -> None:
        lum = luminance_grid(make_tiles.make_tile("fieldstone", 4))
        w = len(lum[0])
        h = len(lum)
        horiz = [(lum[y][x], lum[y][x + 1]) for y in range(h) for x in range(1, w - 2)]
        interior = mean_abs_gap(horiz)
        self.assertGreater(interior, 0.0, "fieldstone: interior has no texture to tile against")
        left_right = [(lum[y][0], lum[y][w - 1]) for y in range(h)]
        top_bottom = [(lum[0][x], lum[h - 1][x]) for x in range(w)]
        self.assertLess(mean_abs_gap(left_right), 1.5 * interior,
                        "fieldstone: left/right column seam")
        self.assertLess(mean_abs_gap(top_bottom), 1.5 * interior,
                        "fieldstone: top/bottom row seam")

    def test_deterministic(self) -> None:
        a = make_tiles.make_tile("fieldstone", 11)
        b = make_tiles.make_tile("fieldstone", 11)
        self.assertEqual(a.tobytes(), b.tobytes(), "fieldstone: same seed differs")
        c = make_tiles.make_tile("fieldstone", 12)
        self.assertNotEqual(a.tobytes(), c.tobytes(), "fieldstone: different seeds identical")

    def test_has_contrast(self) -> None:
        std = _std_01(make_tiles.make_tile("fieldstone", 5))
        self.assertGreaterEqual(std, 0.14, f"fieldstone luminance std {std:.3f} < 0.14")

    def test_mortar_share(self) -> None:
        flat = [v / 255.0 for row in luminance_grid(make_tiles.make_tile("fieldstone", 6))
                for v in row]
        share = sum(1 for v in flat if v < 0.25) / len(flat)
        self.assertGreaterEqual(share, 0.10, f"fieldstone mortar share {share:.3f} < 0.10")
        self.assertLessEqual(share, 0.30, f"fieldstone mortar share {share:.3f} > 0.30")

    def test_moss_share(self) -> None:
        rgb = make_tiles.make_tile("fieldstone", 7).convert("RGB")
        px = rgb.load()
        w, h = rgb.size
        moss = 0
        for y in range(h):
            for x in range(w):
                r, g, b = px[x, y]
                if g - r >= 12 and g - b >= 12:
                    moss += 1
        share = moss / (w * h)
        self.assertGreaterEqual(share, 0.04, f"fieldstone moss share {share:.3f} < 0.04")
        self.assertLessEqual(share, 0.20, f"fieldstone moss share {share:.3f} > 0.20")


if __name__ == "__main__":
    unittest.main()