#!/usr/bin/env python3
"""Failing tests for the char-build `tone_match` normalize stage.

Spec: docs/design/2026-12-18-angler-tone-hands.md section 1. Optional config key
``tone_match``: ``{"ref_anims": [...], "anims": [...]}``. In `normalize`, for each
listed anim and each view: ratio = (median luma of opaque pixels over the ref anims'
frames of that view) / (same over this anim's frames of that view), clamped to
0.85..1.30. Multiply RGB of every frame of that anim+view by the ratio (clip 0..255,
alpha untouched) BEFORE placement. One ratio per anim+view, so frames inside an
animation stay consistent. Without the key, output is byte-identical to today.

Frames are synthetic flat-grey figures so median luma equals the grey value under
any standard luma formula. The CLI stage is invoked exactly the way
tests/test_char_build.py invokes it. These tests FAIL red until the tone_match
stage lands; that is the point of the job.

Run: cd tools/tests && python3 -m unittest test_char_build_tone -q
"""
import json
import shutil
import subprocess
import statistics
import tempfile
import unittest
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parents[2]
CLI = REPO / "tools" / "char-build"

CELL = 32
ANCHOR = [16, 31]
TARGET_H = 20
VIEWS = ["front", "side"]
FRAMES = 2
# Grey figures: luma == the grey value under 0.299R + 0.587G + 0.114B.
REF_LUMA = {"front": 120, "side": 100}   # per-view ref medians differ -> exercises per-view ratios
TGT_LUMA = {"front": 96, "side": 96}
CLAMP_LO, CLAMP_HI = 0.85, 1.30

ANIMS = {
    "ref": {"frames": FRAMES, "fps": 4, "loop": True},
    "target": {"frames": FRAMES, "fps": 4, "loop": True},
}
TONE = {"ref_anims": ["ref"], "anims": ["target"]}


def frame_name(anim, view, i):
    return "%s_%s_%d.png" % (anim, view, i)


def gray_figure(h, gray, w=5, x0=4, bottom=30):
    """Flat blocky grey figure on a 32x32 cell, hard alpha, opaque bottom row 30."""
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    px = img.load()
    for y in range(bottom - h + 1, bottom + 1):
        for x in range(x0, x0 + w):
            px[x, y] = (gray, gray, gray, 255)
    return img


def opaque_luma_median(img):
    """Median luma over opaque pixels (ITU-R BT.601 weights)."""
    vals = [0.299 * r + 0.587 * g + 0.114 * b for r, g, b, a in img.getdata() if a > 0]
    assert vals, "no opaque pixels"
    return statistics.median(vals)


def alpha_bytes(img):
    return bytes(p[3] for p in img.getdata())


def color_figure(h, rgb, w=5, x0=4, bottom=30):
    """Flat blocky figure of one solid RGB colour on a 32x32 cell, hard alpha."""
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    px = img.load()
    for y in range(bottom - h + 1, bottom + 1):
        for x in range(x0, x0 + w):
            px[x, y] = (rgb[0], rgb[1], rgb[2], 255)
    return img


def opaque_rgb_medians(img):
    """Median (R, G, B) over opaque pixels (BT.601 luma weights, per channel)."""
    px = [p[:3] for p in img.getdata() if p[3] > 0]
    assert px, "no opaque pixels"
    return tuple(statistics.median(c[i] for c in px) for i in range(3))


class ToneCase(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="charbuild_tone_"))
        self.src = self.tmp / "src"
        self.src.mkdir()
        self.out = self.tmp / "out"
        self.config_path = self.tmp / "config.json"
        self.write_src()

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def write_src(self, specs=None):
        """Default src: ref anim at REF_LUMA, target anim at TGT_LUMA per view."""
        if specs is None:
            specs = {}
            for view in VIEWS:
                specs[("ref", view)] = [REF_LUMA[view]] * FRAMES
                specs[("target", view)] = [TGT_LUMA[view]] * FRAMES
        for (anim, view), grays in specs.items():
            for i, g in enumerate(grays):
                gray_figure(8, g).save(self.src / frame_name(anim, view, i))

    def make_config(self, tone=None):
        cfg = {
            "name": "tone-toy",
            "src": str(self.src),
            "out": str(self.out),
            "cell": [CELL, CELL],
            "anchor": ANCHOR,
            "ppu": 32,
            "views": VIEWS,
            "anims": ANIMS,
            "target_height_px": TARGET_H,
        }
        if tone is not None:
            cfg["tone_match"] = tone
        self.config_path.write_text(json.dumps(cfg))
        return cfg

    def run_normalize(self):
        r = subprocess.run(
            ["python3", str(CLI), "normalize", str(self.config_path)],
            cwd=str(REPO),
            capture_output=True,
            text=True,
            timeout=120,
        )
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        return r

    def open_out(self, name):
        p = self.out / name
        self.assertTrue(p.is_file(), "output frame missing: %s" % name)
        img = Image.open(p).convert("RGBA")
        self.assertEqual(img.size, (CELL, CELL), "%s not 32x32" % name)
        return img

    def run_pair(self, tone):
        """Normalize with the key, return {frame_name: bytes} of every output frame."""
        self.run_normalize()
        return {p.name: p.read_bytes() for p in sorted(self.out.glob("*.png"))}


class TestToneMatch(ToneCase):
    def test_target_frames_reach_ref_luma_within_3pct(self):
        """96 -> 120: within 3% of the ref median; ref anim itself is untouched."""
        self.make_config(tone=TONE)
        self.run_normalize()
        for view in VIEWS:
            ref = REF_LUMA[view]
            for i in range(FRAMES):
                img = self.open_out(frame_name("target", view, i))
                got = opaque_luma_median(img)
                self.assertLessEqual(
                    abs(got - ref), 0.03 * ref,
                    "%s_%s f%d luma %.1f not within 3%% of ref %d" % (view, "target", i, got, ref))
                img = self.open_out(frame_name("ref", view, i))
                self.assertAlmostEqual(
                    opaque_luma_median(img), ref, delta=0.03 * ref,
                    msg="ref anim %s f%d changed but is not in tone_match.anims" % (view, i))

    def test_ratio_clamped_high(self):
        """Target far darker than ref: ratio 2.0 clamps to 1.30, output ~60*1.30 = 78."""
        self.write_src({("ref", v): [120, 120] for v in VIEWS}
                       | {("target", v): [60, 60] for v in VIEWS})
        self.make_config(tone=TONE)
        self.run_normalize()
        want = 60 * CLAMP_HI  # 78.0
        for view in VIEWS:
            for i in range(FRAMES):
                got = opaque_luma_median(self.open_out(frame_name("target", view, i)))
                self.assertLessEqual(abs(got - want), 2.0,
                                     "%s_%s f%d luma %.1f, want ~%.1f (clamped)" % (view, "target", i, got, want))
                self.assertGreater(abs(got - 120), 3.0,
                                   "%s_%s f%d: output looks unclamped (reached ref 120?)" % (view, "target", i))

    def test_ratio_clamped_low(self):
        """Target brighter than ref: ratio 100/130 ~ 0.769 clamps to 0.85, output ~130*0.85 = 110.5."""
        self.write_src({("ref", v): [100, 100] for v in VIEWS}
                       | {("target", v): [130, 130] for v in VIEWS})
        self.make_config(tone=TONE)
        self.run_normalize()
        want = 130 * CLAMP_LO  # 110.5
        for view in VIEWS:
            for i in range(FRAMES):
                got = opaque_luma_median(self.open_out(frame_name("target", view, i)))
                self.assertLessEqual(abs(got - want), 2.0,
                                     "%s_%s f%d luma %.1f, want ~%.1f (clamped)" % (view, "target", i, got, want))

    def test_one_ratio_per_anim_view_keeps_frames_consistent(self):
        """Target frames 96 and 120 share ONE ratio (median 108 -> 120/108), not per-frame matching."""
        self.write_src({("ref", v): [120, 120] for v in VIEWS}
                       | {("target", v): [96, 120] for v in VIEWS})
        self.make_config(tone=TONE)
        self.run_normalize()
        ratio = 120.0 / 108.0  # median luma of {96, 120} is 108
        for view in VIEWS:
            for i, g in enumerate((96, 120)):
                got = opaque_luma_median(self.open_out(frame_name("target", view, i)))
                want = g * ratio
                self.assertLessEqual(abs(got - want), 0.03 * want,
                                     "%s_%s f%d luma %.1f, want ~%.1f (shared ratio %.4f)"
                                     % (view, "target", i, got, want, ratio))
            # if the brighter frame were matched per-frame it would sit at 120, not 133.3
            got_hi = opaque_luma_median(self.open_out(frame_name("target", view, 1)))
            self.assertGreater(got_hi, 120.0 * 1.03,
                               "%s f1 at %.1f: looks per-frame matched, not one ratio per anim+view" % (view, got_hi))

    def test_no_key_leaves_unlisted_anims_byte_identical(self):
        """Anims not in tone_match.anims come out byte-identical with and without the key."""
        self.make_config()
        without = self.run_pair(tone=None)
        self.make_config(tone=TONE)
        with_tone = self.run_pair(tone=TONE)
        for view in VIEWS:
            for i in range(FRAMES):
                name = frame_name("ref", view, i)
                self.assertEqual(with_tone[name], without[name],
                                 "%s bytes changed although 'ref' is not in tone_match.anims" % name)

    def test_tone_run_actually_changes_target_frames(self):
        """Listed anims' frames must differ from the no-key baseline (tone was applied)."""
        self.make_config()
        without = self.run_pair(tone=None)
        self.make_config(tone=TONE)
        with_tone = self.run_pair(tone=TONE)
        for view in VIEWS:
            for i in range(FRAMES):
                name = frame_name("target", view, i)
                self.assertNotEqual(with_tone[name], without[name],
                                    "%s bytes unchanged although 'target' is in tone_match.anims" % name)

    def test_alpha_untouched_by_tone(self):
        """Alpha channel of tone-matched frames is byte-identical to the no-key run."""
        self.make_config()
        self.run_normalize()
        plain_alpha = {frame_name("target", v, i): alpha_bytes(self.open_out(frame_name("target", v, i)))
                       for v in VIEWS for i in range(FRAMES)}
        self.make_config(tone=TONE)
        self.run_normalize()
        for name, want in plain_alpha.items():
            self.assertEqual(alpha_bytes(self.open_out(name)), want,
                             "%s alpha changed under tone_match" % name)


class TestToneMatchRgbMode(ToneCase):
    """Round 2 R2a: tone_match "mode": "rgb" (docs/design/2026-12-18-angler-tone-hands.md).

    One ratio per colour channel (median R, G, B of opaque pixels, ref anims vs this
    anim, same view), each clamped 0.85..1.30. Fixes the residual hue: cast/hookset/net
    measure olive (115, 115, 84) vs idle warm (148, 113, 81); a luma-only multiply
    cannot warm them. Default stays "luma" (covered by TestToneMatch above).
    """

    # The measured pair from docs/art/look-notes/angler-v2-fix.md frame 08:
    REF_RGB = (148, 113, 81)     # idle warm
    TGT_RGB = (115, 115, 84)     # cast olive

    def write_src_rgb(self, ref_rgb, tgt_rgb):
        """src: ref anim at ref_rgb, target anim at tgt_rgb (one view)."""
        for i in range(FRAMES):
            color_figure(8, ref_rgb).save(self.src / frame_name("ref", "front", i))
            color_figure(8, tgt_rgb).save(self.src / frame_name("target", "front", i))

    def run_rgb(self, tone_extra=None):
        tone = {"mode": "rgb", "ref_anims": ["ref"], "anims": ["target"]}
        if tone_extra:
            tone.update(tone_extra)
        self.make_config(tone=tone)
        self.run_normalize()

    def test_rgb_mode_matches_each_channel(self):
        """Olive target warmed to the ref's per-channel medians (each within 3%).

        Per-channel ratios: R 148/115=1.2870, G 113/115=0.9826, B 81/84=0.9643 --
        all inside the clamp. A luma-only multiply would leave R at ~124 (16% off).
        """
        self.write_src_rgb(self.REF_RGB, self.TGT_RGB)
        self.run_rgb()
        for i in range(FRAMES):
            got = opaque_rgb_medians(self.open_out(frame_name("target", "front", i)))
            for ch, want in enumerate(self.REF_RGB):
                self.assertLessEqual(abs(got[ch] - want), 0.03 * want,
                                     "target f%d channel %d %.1f, want ~%d (rgb mode)" % (i, ch, got[ch], want))
        # and the ref anim itself is untouched
        for i in range(FRAMES):
            got = opaque_rgb_medians(self.open_out(frame_name("ref", "front", i)))
            for ch, want in enumerate(self.REF_RGB):
                self.assertAlmostEqual(got[ch], want, delta=0.03 * want,
                                       msg="ref f%d channel %d changed" % (i, ch))

    def test_rgb_mode_clamps_each_channel(self):
        """Per-channel clamp: R ratio 2.0 -> 1.30 (60->78); G and B ratios 1.0 stay."""
        ref = (120, 60, 100)
        tgt = (60, 60, 100)
        self.write_src_rgb(ref, tgt)
        self.run_rgb()
        want = (60 * CLAMP_HI, 60.0, 100.0)  # (78.0, 60.0, 100.0)
        for i in range(FRAMES):
            got = opaque_rgb_medians(self.open_out(frame_name("target", "front", i)))
            for ch in range(3):
                self.assertLessEqual(abs(got[ch] - want[ch]), 2.0,
                                     "target f%d channel %d %.1f, want ~%.1f" % (i, ch, got[ch], want[ch]))
            # unclamped R would have been 120: the clamp must hold
            self.assertLess(got[0], 100.0,
                            "target f%d R %.1f: ratio looks unclamped (want 78, not 120)" % (i, got[0]))

    def test_rgb_mode_lower_clamp(self):
        """Lower clamp: ref darker than target, R ratio 0.5 -> 0.85 (120->102).
        An rgb path missing the 0.85 floor would return 60 here; we pin both sides
        so a missing floor cannot pass."""
        ref = (60, 120, 120)
        tgt = (120, 120, 120)
        self.write_src_rgb(ref, tgt)
        self.run_rgb()
        want = (120 * CLAMP_LO, 120.0, 120.0)  # (102.0, 120.0, 120.0)
        for i in range(FRAMES):
            got = opaque_rgb_medians(self.open_out(frame_name("target", "front", i)))
            for ch in range(3):
                self.assertLessEqual(abs(got[ch] - want[ch]), 2.0,
                                     "target f%d channel %d %.1f, want ~%.1f" % (i, ch, got[ch], want[ch]))
            # unclamped R would have been 60: the 0.85 floor must hold
            self.assertGreater(got[0], 80.0,
                               "target f%d R %.1f: ratio looks unclamped (want 102, not 60)" % (i, got[0]))

    def test_explicit_luma_mode_matches_round1_tone(self):
        """Default stays "luma": an explicit mode:luma config produces the same
        bytes as the round-1 tone config without a "mode" key."""
        self.make_config(tone=TONE)
        self.run_normalize()
        base = {p.name: p.read_bytes() for p in sorted(self.out.glob("*.png"))}
        tone = {"mode": "luma", "ref_anims": ["ref"], "anims": ["target"]}
        self.make_config(tone=tone)
        self.run_normalize()
        for p in sorted(self.out.glob("*.png")):
            self.assertEqual(p.read_bytes(), base[p.name],
                             "%s differs from the mode-less round-1 tone run" % p.name)


if __name__ == "__main__":
    unittest.main()