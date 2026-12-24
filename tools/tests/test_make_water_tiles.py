"""Contract test: tools/make_water_tiles.py (water rework design section 5.3).

Both tiles must exist at game/assets/textures/water/ as committed PNGs and:
  1. be exactly 256x256, mode RGB;
  2. be deterministic: regenerating from the script reproduces the committed
     pixels exactly, and two in-memory runs are identical;
  3. wave_normal.png has mean blue > 200 and per-pixel unit-like normals
     (length of 2*(c/255)-1 within tolerance of 1);
  4. both tiles wrap without seams: the mean |row0 - row(-1)| and
     |col0 - col(-1)| deltas per channel never exceed the largest
     interior adjacent-pixel delta (the tiles are exactly periodic).
"""
from __future__ import annotations

import sys
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

REPO = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(REPO / "tools"))
import make_water_tiles  # noqa: E402

WATER_DIR = REPO / "game" / "assets" / "textures" / "water"
SIZE = 256


def load(name: str) -> np.ndarray:
    """Committed tile as a uint8 HxWx3 array."""
    with Image.open(WATER_DIR / f"{name}.png") as img:
        return np.asarray(img.convert("RGB"))


def wrap_delta(arr: np.ndarray) -> tuple[float, float]:
    """(row0-vs-rowN-1, col0-vs-colN-1) mean abs delta per channel."""
    row = float(np.abs(arr[0].astype(np.int32) - arr[-1].astype(np.int32)).mean())
    col = float(np.abs(arr[:, 0].astype(np.int32)
                       - arr[:, -1].astype(np.int32)).mean())
    return row, col


def interior_max_delta(arr: np.ndarray) -> tuple[float, float]:
    """Largest adjacent-pixel delta along rows / columns (seam-free ceiling)."""
    row = float(np.abs(np.diff(arr.astype(np.int32), axis=0)).max())
    col = float(np.abs(np.diff(arr.astype(np.int32), axis=1)).max())
    return row, col


class TestMakeWaterTiles(unittest.TestCase):
    def test_files_exist(self) -> None:
        for name in ("wave_normal.png", "caustic_foam.png"):
            self.assertTrue((WATER_DIR / name).is_file(), f"missing {name}")

    def test_size_and_mode(self) -> None:
        for name in ("wave_normal", "caustic_foam"):
            with Image.open(WATER_DIR / f"{name}.png") as img:
                self.assertEqual(img.size, (SIZE, SIZE), name)
                self.assertEqual(img.mode, "RGB", name)

    def test_deterministic(self) -> None:
        for name, gen in (("wave_normal", make_water_tiles.make_wave_normal),
                          ("caustic_foam", make_water_tiles.make_caustic_foam)):
            first = gen()
            second = gen()
            np.testing.assert_array_equal(first, second, f"{name} not deterministic")
            np.testing.assert_array_equal(first, load(name),
                                          f"{name} differs from committed PNG")

    def test_wave_normal_is_flat_biased_unit_normals(self) -> None:
        arr = load("wave_normal").astype(np.float64)
        self.assertGreater(float(arr[..., 2].mean()), 200.0)
        n = arr / 255.0 * 2.0 - 1.0  # (r,g,b) -> unit-ish vector
        length = np.sqrt((n * n).sum(axis=2))
        self.assertTrue(np.all(length > 0.9), "normal below unit length")
        self.assertTrue(np.all(length < 1.1), "normal above unit length")

    def test_edges_wrap_smoothly(self) -> None:
        # The tiles are exactly periodic, so the wrap delta is one sample of
        # the interior adjacent-delta distribution: it must not exceed the
        # largest legitimate adjacent-pixel jump anywhere in the interior.
        for name in ("wave_normal", "caustic_foam"):
            arr = load(name)
            wrap_row, wrap_col = wrap_delta(arr)
            ceil_row, ceil_col = interior_max_delta(arr)
            self.assertLessEqual(wrap_row, ceil_row + 1.0,
                                 f"{name} horizontal seam jump")
            self.assertLessEqual(wrap_col, ceil_col + 1.0,
                                 f"{name} vertical seam jump")


if __name__ == "__main__":
    unittest.main()