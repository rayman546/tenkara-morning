#!/usr/bin/env python3
"""Failing tests for the char-build `hands` stage.

Spec: docs/design/2026-12-18-angler-tone-hands.md section 2. New stage
``tools/char-build hands <config.json> [--write]`` reads the BUILT frames in
``out`` and the current ``hand_r`` json. Config key ``hands``:
``{"skin_rgb": [[r, g, b], ...], "tol": 18, "max_gap_px": 6, "head_frac": 0.30}``.

Per frame: skin pixels = within ``tol`` (max channel diff) of any ``skin_rgb``;
connected blobs (4-neighbour); drop blobs whose centroid lies in the top
``head_frac`` of the figure's opaque bbox (the face). If the current hand_r
(converted to pixels: x_px = anchor_x + x*ppu, y_px = anchor_y - y*ppu; NO
flip) is more than ``max_gap_px`` from every remaining blob the frame is "off":
report it, and with ``--write`` move hand_r to the centroid of the remaining
blob closest to the current value (metres, 4 decimals). Prints one line per
off frame and ``HANDS {"off": N, "checked": M}``.

Frames are synthetic flat-colour figures: a skin-coloured face blob near the
old hand_r, a skin-coloured hand blob lower, a shirt-coloured torso between
them (never skin). The CLI stage is invoked exactly the way
tests/test_char_build.py invokes it. These tests FAIL red until the `hands`
stage lands; that is the point of the job.

Run: cd tools/tests && python3 -m unittest test_char_build_hands -q
"""
import json
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parents[2]
CLI = REPO / "tools" / "char-build"

CELL = 32
ANCHOR = [16, 31]
PPU = 1  # metres == pixel offsets from the anchor; keeps the fixture arithmetic exact
VIEWS = ["front"]
ANIMS = {
    "cast": {"frames": 3, "fps": 6, "loop": False},
    "idle": {"frames": 1, "fps": 4, "loop": True},
}

SKIN = (200, 160, 120)
SHIRT = (60, 70, 120)  # max channel diff to SKIN is 140, far beyond tol
HANDS = {"skin_rgb": [list(SKIN)], "tol": 18, "max_gap_px": 6, "head_frac": 0.30}

# Blob geometry (opaque bbox = rows 9..30, height 22; face threshold row 9+0.30*22 = 15.6).
FACE_RECT = (20, 22, 9, 12)    # x0, x1, y0, y1 -> centroid (21.0, 10.5)  (face, must be dropped)
HAND_RECT = (19, 21, 22, 24)   # x0, x1, y0, y1 -> centroid (20.0, 23.0)  (hand, must be chosen)
TORSO_RECT = (14, 17, 12, 30)  # shirt, never skin

# hand_r pixel mapping: x_px = 16 + x*1, y_px = 31 - y*1.
OFF_VALUE = [5, 20]        # -> px (21, 11): sits ON the face blob (dropped); 12.0 px from the hand
ON_VALUE = [4.5, 7.5]     # -> px (20.5, 23.5): 0.71 px from the hand blob centroid -> stays
WANT_VALUE = [4.0, 8.0]   # hand centroid (20, 23) -> metres ((20-16)/1, (31-23)/1)
FACE_CENTROID_METRES = [5.0, 20.5]  # where a face-blind implementation would move an off frame


def frame_name(anim, view, i):
    return "%s_%s_%d.png" % (anim, view, i)


def figure_rgba():
    """Synthetic built frame: skin face blob, shirt torso, skin hand blob."""
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    px = img.load()
    for (x0, x1, y0, y1), colour in (
            (TORSO_RECT, SHIRT), (FACE_RECT, SKIN), (HAND_RECT, SKIN)):
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                px[x, y] = (colour[0], colour[1], colour[2], 255)
    return img


class TestCharBuildHands(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="charbuild_hands_"))
        self.out = self.tmp / "out"
        self.out.mkdir()
        self.hand_r_path = self.tmp / "hand_r.json"
        self.config_path = self.tmp / "config.json"
        # Built frames, one identical synthetic figure for every anim/view/frame.
        fig = figure_rgba()
        for anim, spec in ANIMS.items():
            for view in VIEWS:
                for i in range(spec["frames"]):
                    fig.save(self.out / frame_name(anim, view, i))
        # hand_r: [anim][view] -> list of [x, y] per frame; all frames start "off"
        # except cast front f1 which already sits on the hand.
        self.hand_r = {
            "cast": {"front": [list(OFF_VALUE), list(ON_VALUE), list(OFF_VALUE)]},
            "idle": {"front": [list(OFF_VALUE)]},
        }
        self.hand_r_path.write_text(json.dumps(self.hand_r))
        self.hand_r_bytes = self.hand_r_path.read_bytes()

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def make_config(self):
        cfg = {
            "name": "hands-toy",
            "out": str(self.out),
            "cell": [CELL, CELL],
            "anchor": ANCHOR,
            "ppu": PPU,
            "views": VIEWS,
            "anims": ANIMS,
            "hand_r": str(self.hand_r_path),
            "hands": HANDS,
        }
        self.config_path.write_text(json.dumps(cfg))
        return cfg

    def run_hands(self, write):
        args = ["python3", str(CLI), "hands", str(self.config_path)]
        if write:
            args.append("--write")
        return subprocess.run(args, cwd=str(REPO), capture_output=True, text=True, timeout=120)

    def load_hand_r(self):
        return json.loads(self.hand_r_path.read_text())

    def test_face_blob_ignored_hand_blob_chosen(self):
        """Off frame: the old value sits on the face blob; it must be dropped and
        the frame moved to the HAND centroid, not the face centroid."""
        self.make_config()
        r = self.run_hands(write=True)
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        hr = self.load_hand_r()
        got = hr["cast"]["front"][0]
        self.assertEqual(len(got), 2, "hand_r must stay [x, y]: %r" % (got,))
        self.assertAlmostEqual(got[0], WANT_VALUE[0], places=3,
                               msg="hand_r x %.4f, want hand centroid %.4f" % (got[0], WANT_VALUE[0]))
        self.assertAlmostEqual(got[1], WANT_VALUE[1], places=3,
                               msg="hand_r y %.4f, want hand centroid %.4f" % (got[1], WANT_VALUE[1]))
        moved_to_face = (abs(got[0] - FACE_CENTROID_METRES[0]) < 1e-6
                         and abs(got[1] - FACE_CENTROID_METRES[1]) < 1e-6)
        self.assertFalse(moved_to_face,
                         "off frame moved to the FACE centroid: face blob was not dropped")

    def test_on_hand_value_stays(self):
        """A frame whose hand_r already sits within max_gap_px of the hand blob is
        not off: --write must leave its value untouched."""
        self.make_config()
        r = self.run_hands(write=True)
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        got = self.load_hand_r()["cast"]["front"][1]
        self.assertAlmostEqual(got[0], ON_VALUE[0], places=4,
                               msg="on-hand frame moved: %r" % (got,))
        self.assertAlmostEqual(got[1], ON_VALUE[1], places=4,
                               msg="on-hand frame moved: %r" % (got,))

    def test_write_changes_only_off_frames(self):
        """--write rewrites exactly the off frames (cast f0, cast f2, idle f0);
        the on frame and everything else are preserved."""
        self.make_config()
        r = self.run_hands(write=True)
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        hr = self.load_hand_r()
        self.assertEqual(len(hr["cast"]["front"]), 3, "frame list length changed")
        self.assertEqual(len(hr["idle"]["front"]), 1, "frame list length changed")
        for i in (0, 2):
            self.assertAlmostEqual(hr["cast"]["front"][i][0], WANT_VALUE[0], places=3,
                                   msg="off cast f%d not moved to the hand" % i)
            self.assertAlmostEqual(hr["cast"]["front"][i][1], WANT_VALUE[1], places=3,
                                   msg="off cast f%d not moved to the hand" % i)
        self.assertAlmostEqual(hr["idle"]["front"][0][0], WANT_VALUE[0], places=3)
        self.assertAlmostEqual(hr["idle"]["front"][0][1], WANT_VALUE[1], places=3)
        self.assertAlmostEqual(hr["cast"]["front"][1][0], ON_VALUE[0], places=4,
                               msg="on-hand cast f1 was modified")
        self.assertAlmostEqual(hr["cast"]["front"][1][1], ON_VALUE[1], places=4,
                               msg="on-hand cast f1 was modified")

    def test_without_write_changes_nothing(self):
        """Without --write the hand_r json is untouched byte-for-byte, but the run
        still checks every frame and reports the off ones."""
        self.make_config()
        r = self.run_hands(write=False)
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        self.assertEqual(self.hand_r_path.read_bytes(), self.hand_r_bytes,
                         "hand_r json changed without --write")
        # REPORT: one OFF line per off frame and the HANDS verdict line.
        lines = [ln for ln in r.stdout.splitlines() if ln.strip()]
        hands_lines = [ln for ln in lines if ln.startswith("HANDS ")]
        self.assertEqual(len(hands_lines), 1, "expected one HANDS line, got %r" % (lines,))
        verdict = json.loads(hands_lines[0][len("HANDS "):])
        self.assertEqual(verdict.get("off"), 3, "expected 3 off frames: %s" % (verdict,))
        self.assertEqual(verdict.get("checked"), 4, "expected 4 checked frames: %s" % (verdict,))
        off_lines = [ln for ln in lines if ln.startswith("OFF ")]
        self.assertEqual(len(off_lines), 3,
                         "expected one OFF line per off frame, got %r" % (off_lines,))
        for ln in off_lines:
            self.assertIn("front", ln, "OFF line missing the view: %r" % ln)
            self.assertTrue("cast" in ln or "idle" in ln,
                            "OFF line missing the anim: %r" % ln)


if __name__ == "__main__":
    unittest.main()