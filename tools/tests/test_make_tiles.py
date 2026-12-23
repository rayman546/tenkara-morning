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

from PIL import Image

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "tools" / "terraced_pool"))
import make_tiles  # noqa: E402  (must be missing today -> this file fails at import)

KINDS = ("stone_course", "cobble_path", "grass_top", "shore_dirt", "moss_stone")

# The seed make_tiles.main() bakes into the committed assets (2026-12-20).
COMMITTED_SEED = 20261220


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


class FieldstoneWideTests(unittest.TestCase):
    """New kind 'fieldstone_wide': the 256x256 px (4 m) wide cliff-wall tile.

    Contract (same style as FieldstoneTests, plus the wide-tile specifics):
      1. 256x256, mode RGB or RGBA with alpha all 255;
      2. every colour present in data/palette_master.gpl;
      3. at most 16 distinct colours;
      4. tileable with the same wrap-edge criterion;
      5. deterministic per seed, different across seeds;
      6. irregular coursed stones of clearly varied size: connected
         non-mortar components have widths in ~[6, 56] px, heights in
         ~[6, 30] px, at least 8 distinct widths, and >= 20 components
         (no single repeated stone rhythm);
      7. some darker (slate-dark tone) and mossy pixels are present.
    """

    KIND = "fieldstone_wide"

    def _img(self, seed: int):
        return make_tiles.make_tile(self.KIND, seed)

    def test_size_mode_alpha(self) -> None:
        img = self._img(1)
        self.assertEqual(img.size, (256, 256))
        self.assertIn(img.mode, ("RGB", "RGBA"))
        if img.mode == "RGBA":
            alpha = img.getchannel("A")
            self.assertTrue(all(v == 255 for v in alpha.getdata()),
                            "fieldstone_wide: alpha must be fully opaque")

    def test_colours_all_in_palette_master(self) -> None:
        img = self._img(2).convert("RGB")
        stray = {c[1] for c in img.getcolors(maxcolors=256 * 256)
                 if c[1] not in PALETTE}
        self.assertEqual(stray, set(),
                         f"fieldstone_wide: colours not in palette_master.gpl: {sorted(stray)[:8]}")

    def test_at_most_16_distinct_colours(self) -> None:
        img = self._img(3).convert("RGB")
        n = len(img.getcolors(maxcolors=256 * 256))
        self.assertLessEqual(n, 16, f"fieldstone_wide: {n} distinct colours > 16")

    def test_tileable_edges(self) -> None:
        lum = luminance_grid(self._img(4))
        w = len(lum[0])
        h = len(lum)
        horiz = [(lum[y][x], lum[y][x + 1]) for y in range(h) for x in range(1, w - 2)]
        interior = mean_abs_gap(horiz)
        self.assertGreater(interior, 0.0,
                           "fieldstone_wide: interior has no texture to tile against")
        left_right = [(lum[y][0], lum[y][w - 1]) for y in range(h)]
        top_bottom = [(lum[0][x], lum[h - 1][x]) for x in range(w)]
        self.assertLess(mean_abs_gap(left_right), 1.5 * interior,
                        "fieldstone_wide: left/right column seam")
        self.assertLess(mean_abs_gap(top_bottom), 1.5 * interior,
                        "fieldstone_wide: top/bottom row seam")

    def test_deterministic(self) -> None:
        a = self._img(11)
        b = self._img(11)
        self.assertEqual(a.tobytes(), b.tobytes(), "fieldstone_wide: same seed differs")
        c = self._img(12)
        self.assertNotEqual(a.tobytes(), c.tobytes(),
                            "fieldstone_wide: different seeds identical")

    def test_stone_sizes_varied_and_coursed(self) -> None:
        """Connected non-mortar blobs must look like varied coursed stones."""
        mortar = make_tiles._by_name(make_tiles.load_palette(), "cnc 03")
        rgb = self._img(5).convert("RGB")
        px = rgb.load()
        w, h = rgb.size
        seen = [[False] * w for _ in range(h)]
        widths: list[int] = []
        heights: list[int] = []

        def is_stone(x: int, y: int) -> bool:
            r, g, b = px[x, y]
            return px[x, y] != mortar and not (g - r >= 12 and g - b >= 12)

        for y0 in range(h):
            for x0 in range(w):
                if seen[y0][x0] or not is_stone(x0, y0):
                    continue
                stack = [(x0, y0)]
                seen[y0][x0] = True
                xs: list[int] = []
                ys: list[int] = []
                while stack:
                    x, y = stack.pop()
                    xs.append(x)
                    ys.append(y)
                    for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                        if 0 <= nx < w and 0 <= ny < h and not seen[ny][nx] \
                                and is_stone(nx, ny):
                            seen[ny][nx] = True
                            stack.append((nx, ny))
                widths.append(max(xs) - min(xs) + 1)
                heights.append(max(ys) - min(ys) + 1)
        # Drop speck-sized components (stray moss pixels in the mortar can
        # bridge two stones); a real stone is at least ~12 px across.
        real = [(w, h) for w, h in zip(widths, heights) if w * h >= 100]
        widths = [w for w, h in real]
        heights = [h for w, h in real]
        self.assertGreaterEqual(len(widths), 20,
                                f"fieldstone_wide: only {len(widths)} stone blobs")
        self.assertLessEqual(max(widths), 56, "fieldstone_wide: stone wider than 56 px")
        self.assertLessEqual(max(heights), 30, "fieldstone_wide: stone taller than 30 px")
        self.assertGreaterEqual(len(set(widths)), 8,
                                "fieldstone_wide: stone widths repeat in a rhythm")

    def test_dark_and_mossy_stones_present(self) -> None:
        palette = make_tiles.load_palette()
        slate_dark = make_tiles._by_name(palette, "slate dark")
        rgb = self._img(7).convert("RGB")
        px = rgb.load()
        w, h = rgb.size
        dark = 0
        moss = 0
        for y in range(h):
            for x in range(w):
                if px[x, y] == slate_dark:
                    dark += 1
                r, g, b = px[x, y]
                if g - r >= 12 and g - b >= 12:
                    moss += 1
        self.assertGreater(dark, 50, "fieldstone_wide: no darker stones")
        self.assertGreater(moss, 50, "fieldstone_wide: no mossy stones")
        share = moss / (w * h)
        self.assertLessEqual(share, 0.25, "fieldstone_wide: too much moss")

    def test_wide_tile_is_256x256(self) -> None:
        self.assertEqual(self._img(COMMITTED_SEED).size, (256, 256),
                         "fieldstone_wide: the wide tile must be 256x256 px")

    def test_no_glaring_bright_pixels(self) -> None:
        """At most 2% of the wide tile may glare: max channel above 190.

        The palest cliff stones used to sit at 'stone pale' (206) and read
        white next to the brown stones in sunlit frames; the tone ramp for
        this kind is now capped so no stone base exceeds 175.
        """
        rgb = self._img(COMMITTED_SEED).convert("RGB")
        px = rgb.load()
        w, h = rgb.size
        bright = 0
        for y in range(h):
            for x in range(w):
                r, g, b = px[x, y]
                if max(r, g, b) > 190:
                    bright += 1
        share = bright / (w * h)
        self.assertLessEqual(share, 0.02,
                             f"fieldstone_wide: {share:.3f} of pixels glare (max channel > 190) > 0.02")


class FieldstoneCommittedTest(unittest.TestCase):
    """The 1 m fieldstone tile must stay byte-identical to the committed asset.

    The wide-tile tone fix must not touch the 64x64 'fieldstone' kind.
    """

    def test_fieldstone_matches_committed_tile(self) -> None:
        path = REPO / "game" / "assets" / "textures" / "tiles" / "tp_fieldstone.png"
        self.assertTrue(path.exists(), f"committed tile missing: {path}")
        img = make_tiles.make_tile("fieldstone", COMMITTED_SEED).convert("RGB")
        committed = Image.open(path).convert("RGB")
        self.assertEqual(img.size, (64, 64))
        self.assertEqual(img.tobytes(), committed.tobytes(),
                         "fieldstone: regenerated tile differs from the committed tp_fieldstone.png")


if __name__ == "__main__":
    unittest.main()