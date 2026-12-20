"""Tests for tools/part-masks (pure numpy/PIL)."""
from __future__ import annotations

import json
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools"))

from part_masks import cli  # noqa: E402


def _scene(td: Path) -> Path:
    """200x100 light-grey background, a brown 'post' block, a red 'board' on it, an enclosed grey hole in the post."""
    im = np.full((100, 200, 3), (210, 211, 205), np.uint8)
    im[10:90, 60:140] = (120, 80, 45)                 # post
    im[30:50, 40:160] = (200, 60, 50)                 # board (wider than the post)
    im[60:70, 90:110] = (210, 211, 205)               # grey hole inside the post (not border-connected)
    Image.fromarray(im).save(td / "s.png")
    return td / "s.png"


class MasksTest(unittest.TestCase):
    def setUp(self) -> None:
        self.td = tempfile.TemporaryDirectory()
        self.d = Path(self.td.name)
        _scene(self.d)

    def tearDown(self) -> None:
        self.td.cleanup()

    def _build(self, parts, background=None):
        spec = {"name": "s", "image": "s.png", "parts": parts}
        if background:
            spec["background"] = background
        return cli.build(spec, self.d)

    def test_rect_part_overrides_base_and_background_is_zero(self) -> None:
        _, fg, lab, counts = self._build([{"id": 1, "name": "post", "base": True}, {"id": 2, "name": "board", "where": [{"rect": [40, 30, 159, 49]}]}])
        self.assertEqual(lab[0, 0], 0)
        self.assertEqual(lab[40, 100], 2)
        self.assertEqual(lab[80, 100], 1)
        self.assertEqual(counts["board"], 120 * 20)

    def test_enclosed_hole_is_foreground_unless_pocket_keyed(self) -> None:
        _, fg, _, _ = self._build([{"id": 1, "name": "all", "base": True}])
        self.assertTrue(fg[65, 100])                                  # border flood fill cannot reach an enclosed hole
        _, fg, _, _ = self._build([{"id": 1, "name": "all", "base": True}], {"pockets": {"lum_min": 150, "sat_max": 40}})
        self.assertFalse(fg[65, 100])
        _, fg, _, _ = self._build([{"id": 1, "name": "all", "base": True}],
                                  {"pockets": {"lum_min": 150, "sat_max": 40, "keep_rects": [[90, 60, 110, 70]]}})
        self.assertTrue(fg[65, 100])                                  # keep_rects protects it (e.g. silver tins)

    def test_color_rule_and_union_list(self) -> None:
        red = {"r": [180, 255], "g": [0, 90], "b": [0, 90]}
        _, _, lab, _ = self._build([{"id": 1, "name": "post", "base": True}, {"id": 2, "name": "red", "where": [{"color": red}]}])
        self.assertEqual(int((lab == 2).sum()), 120 * 20)
        brown = {"r": [100, 140], "g": [60, 100], "b": [30, 60]}
        _, _, lab, _ = self._build([{"id": 1, "name": "x", "base": True}, {"id": 2, "name": "either", "where": [{"color": [red, brown]}]}])
        self.assertGreater(int((lab == 2).sum()), 120 * 20)

    def test_polygon_and_strip(self) -> None:
        _, _, lab, _ = self._build([{"id": 1, "name": "p", "base": True},
                                    {"id": 2, "name": "poly", "where": [{"polygon": [[60, 10], [100, 10], [60, 50]]}]}])
        self.assertEqual(lab[12, 62], 2)
        self.assertEqual(lab[80, 130], 1)
        _, _, lab, _ = self._build([{"id": 1, "name": "p", "base": True},
                                    {"id": 2, "name": "strip", "where": [{"strip": {"x0": 100, "y0": 0, "slope": 0.0, "half_width": 5, "y_range": [10, 89]}}]}])
        self.assertEqual(lab[50, 100], 2)
        self.assertEqual(lab[50, 70], 1)

    def test_later_parts_override_earlier_ones(self) -> None:
        _, _, lab, _ = self._build([{"id": 1, "name": "a", "base": True}, {"id": 2, "name": "b", "where": [{"rect": [60, 10, 139, 89]}]},
                                    {"id": 3, "name": "c", "where": [{"rect": [90, 10, 110, 89]}]}])
        self.assertEqual(lab[50, 100], 3)
        self.assertEqual(lab[50, 70], 2)

    def test_cli_writes_outputs_and_flags_empty_parts(self) -> None:
        spec = {"name": "s", "image": "s.png", "parts": [{"id": 1, "name": "post", "base": True}, {"id": 2, "name": "ghost", "where": [{"rect": [0, 0, 5, 5]}]}]}
        (self.d / "spec.json").write_text(json.dumps(spec), encoding="utf-8")
        rc = cli.run(self.d / "spec.json", self.d / "out")
        self.assertEqual(rc, 1)                                       # 'ghost' matches no foreground pixel
        rep = json.loads((self.d / "out" / "s_masks.json").read_text())
        self.assertEqual(rep["empty_parts"], ["ghost"])
        for f in ("s_rgba.png", "s_labels.png", "s_labels_preview.png"):
            self.assertTrue((self.d / "out" / f).is_file(), f)
        rgba = Image.open(self.d / "out" / "s_rgba.png")
        self.assertEqual(rgba.mode, "RGBA")
        self.assertEqual(rgba.getpixel((0, 0))[3], 0)

    def test_bad_ids_rejected(self) -> None:
        spec = {"name": "s", "image": "s.png", "parts": [{"id": 1, "name": "a", "base": True}, {"id": 1, "name": "b"}]}
        (self.d / "spec.json").write_text(json.dumps(spec), encoding="utf-8")
        self.assertEqual(cli.run(self.d / "spec.json", None), 1)


if __name__ == "__main__":
    unittest.main()
