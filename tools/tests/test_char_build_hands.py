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
import re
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

# Blob geometry (opaque bbox = x 15..22 (w 8), rows 9..30; head column = middle 50 %
# of the width = x [17, 21]). Face = topmost skin blob inside the head column -> dropped.
FACE_RECT = (20, 22, 9, 12)    # x0, x1, y0, y1 -> 12 px, centroid (21.0, 10.5)  (face, must be dropped)
HAND_RECT = (19, 22, 22, 24)   # x0, x1, y0, y1 -> 12 px (meets the min_blob_px floor), centroid (20.5, 23.0)  (hand, must be chosen)
TORSO_RECT = (15, 17, 12, 30)  # shirt, never skin

# hand_r pixel mapping: x_px = 16 + x*1, y_px = 31 - y*1.
OFF_VALUE = [5, 20]        # -> px (21, 11): sits ON the face blob (dropped); 12.0 px from the hand
ON_VALUE = [4.5, 7.5]     # -> px (20.5, 23.5): 0.5 px from the hand blob centroid -> stays
WANT_VALUE = [4.5, 8.0]   # hand centroid (20.5, 23) -> metres ((20.5-16)/1, (31-23)/1)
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


def skin_block(px, x0, x1, y0, y1, colour=SKIN):
    """Opaque block used to build the R2 synthetic figures."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            px[x, y] = (colour[0], colour[1], colour[2], 255)


class HandsR2Case(unittest.TestCase):
    """Shared plumbing for the round-2 hands tests (same CLI invocation as the
    round-1 class above). Subclasses override R2_ANIMS/R2_FIGURE/R2_HAND_R."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="charbuild_hands_r2_"))
        self.out = self.tmp / "out"
        self.out.mkdir()
        self.hand_r_path = self.tmp / "hand_r.json"
        self.config_path = self.tmp / "config.json"
        fig = self.r2_figure()
        for anim, spec in self.R2_ANIMS.items():
            for i in range(spec["frames"]):
                fig.save(self.out / frame_name(anim, "front", i))
        self.hand_r_path.write_text(json.dumps(self.r2_hand_r()))

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    R2_ANIMS = {"cast": {"frames": 1, "fps": 6, "loop": False}}

    def r2_figure(self):
        raise NotImplementedError

    def r2_hand_r(self):
        raise NotImplementedError

    def make_config(self, hands_cfg, hand_value):
        cfg = {
            "name": "hands-r2-toy",
            "out": str(self.out),
            "cell": [CELL, CELL],
            "anchor": ANCHOR,
            "ppu": PPU,
            "views": VIEWS,
            "anims": self.R2_ANIMS,
            "hand_r": str(self.hand_r_path),
            "hands": hands_cfg,
        }
        self.config_path.write_text(json.dumps(cfg))
        # single-frame hand_r for the one off frame under test
        self.hand_r_path.write_text(json.dumps(
            {"cast": {"front": [list(hand_value)]}}))

    def run_hands(self, write=True):
        args = ["python3", str(CLI), "hands", str(self.config_path)]
        if write:
            args.append("--write")
        return subprocess.run(args, cwd=str(REPO), capture_output=True, text=True, timeout=120)

    def load_hand_r(self):
        return json.loads(self.hand_r_path.read_text())

    def verdict(self, r):
        m = re.search(r"HANDS (\{.*\})", r.stdout)
        self.assertIsNotNone(m, "missing HANDS verdict line in: %s" % r.stdout)
        return json.loads(m.group(1))


class TestHandsBlobFloor(HandsR2Case):
    """Round 2 R2b (docs/design/2026-12-18-angler-tone-hands.md): hands config key
    ``min_blob_px`` (default 12). Blobs smaller than the floor are NOT hand
    candidates -- a stray 3px skin fragment must not capture an off frame.

    Fixture (anchor 16,31, ppu 1): shirt torso x18..23 y13..30; face skin
    x19..23 y9..12 (centroid 21,10.5); 3px skin fragment x21..23 y20 (centroid
    22,20); real hand skin x24..27 y26..28 = 12px (centroid 25.5,27).
    Old hand_r [6,11] -> px (22,20): ON the fragment; 7.8px from the real hand.
    """

    def r2_figure(self):
        img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        px = img.load()
        skin_block(px, 18, 23, 13, 30, SHIRT)     # torso, never skin
        skin_block(px, 19, 23, 9, 12)             # face (dropped: topmost, head column)
        skin_block(px, 21, 23, 20, 20)            # 3px fragment (below default floor 12)
        skin_block(px, 24, 27, 26, 28)            # 12px hand (exactly the default floor)
        return img

    def r2_hand_r(self):
        return {"cast": {"front": [[6.0, 11.0]]}}

    def test_default_floor_skips_small_fragment(self):
        """No min_blob_px key -> default 12: the fragment is skipped, the frame is
        off, and --write moves it to the 12px hand centroid (25.5,27) px =
        (9.5, 4.0) m. Today the 3px fragment wins (gap 0) and nothing moves."""
        self.make_config(HANDS, [6.0, 11.0])
        r = self.run_hands()
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        self.assertEqual(self.verdict(r), {"off": 1, "checked": 1},
                         "fragment counted as a hand: %s" % r.stdout)
        got = self.load_hand_r()["cast"]["front"][0]
        self.assertAlmostEqual(got[0], 9.5, places=3, msg="moved to %r, want (9.5, 4.0)" % (got,))
        self.assertAlmostEqual(got[1], 4.0, places=3)

    def test_low_floor_keeps_fragment(self):
        """min_blob_px 2 <= 3px fragment: the fragment IS a candidate, gap 0,
        the frame is not off and hand_r stays. (Green today too: guards that the
        floor is a real config knob, not a hard-coded 12.)"""
        cfg = dict(HANDS, min_blob_px=2)
        self.make_config(cfg, [6.0, 11.0])
        r = self.run_hands()
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        self.assertEqual(self.verdict(r), {"off": 0, "checked": 1})
        got = self.load_hand_r()["cast"]["front"][0]
        self.assertAlmostEqual(got[0], 6.0, places=4)
        self.assertAlmostEqual(got[1], 11.0, places=4)


class TestHandsFaceOnlyCut(HandsR2Case):
    """Round 2 R2c: the head cut becomes a FACE-ONLY cut. Face = the single skin
    blob whose centroid is topmost AND within the middle 50% of the figure width
    (the head column); ONLY that blob is dropped. A raised hand at head height
    beside the face (outside the head column) stays a candidate -- the old
    head_frac cut dropped every blob above 30% of the bbox height.

    Fixture (anchor 16,31, ppu 1): shirt torso x13..20 y13..30; face skin
    x14..19 y9..12 (centroid 16.5,10.5); raised hand skin x22..25 y9..12
    (centroid 23.5,10.5); lowered hand skin x10..13 y24..26 (centroid 11.5,25).
    Opaque bbox x10..25 (w16) -> middle 50% = x [14,22]: face inside, both hands
    outside. Old cut row 9+0.30*22=15.6 drops face AND raised hand.
    """

    def r2_figure(self):
        img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        px = img.load()
        skin_block(px, 13, 20, 13, 30, SHIRT)     # torso, never skin
        skin_block(px, 14, 19, 9, 12)             # face (topmost, head column)
        skin_block(px, 22, 25, 9, 12)             # raised hand beside the face
        skin_block(px, 10, 13, 24, 26)            # lowered hand
        return img

    def r2_hand_r(self):
        return {"cast": {"front": [[1.0, 18.0]]}}

    def test_raised_hand_next_to_face_is_kept(self):
        """Old hand_r [1,18] -> px (17,13): 6.96px from the raised hand (23.5,10.5),
        13.2px from the lowered hand (11.5,25) -> off, moved to the RAISED hand
        centroid = (7.5, 20.5) m. Today the raised hand is cut away as "face" and
        the move goes to the lowered hand (-4.5, 6.0) m."""
        self.make_config(dict(HANDS, min_blob_px=4), [1.0, 18.0])
        r = self.run_hands()
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        self.assertEqual(self.verdict(r), {"off": 1, "checked": 1})
        got = self.load_hand_r()["cast"]["front"][0]
        self.assertAlmostEqual(got[0], 7.5, places=3, msg="moved to %r, want raised hand (7.5, 20.5)" % (got,))
        self.assertAlmostEqual(got[1], 20.5, places=3)

    def test_face_blob_still_ignored(self):
        """Old hand_r [0.5,20.5] -> px (16.5,10.5) = the face centroid: the face
        blob must still be dropped, so the frame is off and moves to the nearest
        surviving blob (raised hand, 7.0px) = (7.5, 20.5) m -- never the face
        centroid (0.5, 20.5) m."""
        self.make_config(dict(HANDS, min_blob_px=4), [0.5, 20.5])
        r = self.run_hands()
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        got = self.load_hand_r()["cast"]["front"][0]
        self.assertAlmostEqual(got[0], 7.5, places=3, msg="moved to %r, want raised hand (7.5, 20.5)" % (got,))
        self.assertAlmostEqual(got[1], 20.5, places=3)
        self.assertFalse(abs(got[0] - 0.5) < 1e-6 and abs(got[1] - 20.5) < 1e-6,
                         "moved to the FACE centroid: face blob was not dropped")


if __name__ == "__main__":
    unittest.main()