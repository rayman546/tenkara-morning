#!/usr/bin/env python3
"""Failing tests for the generic `tools/char-build` CLI (chop / normalize / palette / manifest / all).

The CLI does not exist yet; these tests define its contract and must fail red until it lands.
Run: python3 -m unittest discover -s tests -p 'test_char_build*.py' -q   (cwd = repo root)
"""
import json
import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

from PIL import Image

REPO = Path(__file__).resolve().parents[1]
CLI = REPO / "tools" / "char-build"

CELL = 32
MAGENTA = (255, 0, 255)
TARGET_H = 20

# Per-sheet source bbox heights (frame index -> height); sheets all differ so each needs its own scale.
SHEET_HEIGHTS = {
    ("idle", "front"): (8, 10),
    ("idle", "side"): (9, 9),
    ("walk", "front"): (12, 15),
    ("walk", "side"): (10, 12),
}
SHEET_COLORS = {
    ("idle", "front"): (200, 30, 30),
    ("idle", "side"): (30, 160, 60),
    ("walk", "front"): (40, 60, 200),
    ("walk", "side"): (220, 180, 20),
}
ANIMS = {
    "idle": {"frames": 2, "fps": 4, "loop": True},
    "walk": {"frames": 2, "fps": 8, "loop": True},
}
VIEWS = ["front", "side"]


def frame_name(anim, view, i):
    return "%s_%s_%d.png" % (anim, view, i)


def figure_rgba(h, color, w=5, x0=4, bottom=30):
    """Flat blocky figure on a 32x32 cell, hard alpha, opaque bottom row 30, centre x ~6."""
    img = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    px = img.load()
    for y in range(bottom - h + 1, bottom + 1):
        for x in range(x0, x0 + w):
            px[x, y] = (color[0], color[1], color[2], 255)
    return img


def sheet_from_figs(figs):
    """Flat #FF00FF sheet, one 32x32 cell per figure (pixel_width 1)."""
    img = Image.new("RGB", (CELL * len(figs), CELL), MAGENTA)
    for i, fig in enumerate(figs):
        for y in range(CELL):
            for x in range(CELL):
                r, g, b, a = fig.getpixel((x, y))
                if a:
                    img.putpixel((i * CELL + x, y), (r, g, b))
    return img


def bbox(img):
    """(x0, y0, x1, y1, w, h) of the opaque pixels, or None."""
    xs, ys = [], []
    for y in range(img.height):
        for x in range(img.width):
            if img.getpixel((x, y))[3] > 0:
                xs.append(x)
                ys.append(y)
    if not xs:
        return None
    return (min(xs), min(ys), max(xs), max(ys), max(xs) - min(xs) + 1, max(ys) - min(ys) + 1)


def is_hard_alpha(img):
    return all(p[3] in (0, 255) for p in img.getdata())


def has_magenta(img):
    return any(p[3] > 0 and p[0] > 200 and p[2] > 200 and p[1] < 60 for p in img.getdata())


def opaque_rgb(img):
    return {p[:3] for p in img.getdata() if p[3] > 0}


def upper_centre_x(img, bb):
    """Centre x of the opaque pixels in the upper 45% of the frame's own bbox."""
    rows = range(bb[1], bb[1] + max(1, int(bb[5] * 0.45)))
    xs = [x for y in rows for x in range(img.width) if img.getpixel((x, y))[3] > 0]
    if not xs:
        raise AssertionError("no opaque pixels in upper 45% of bbox")
    return (min(xs) + max(xs)) / 2.0


class CharBuildCase(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="charbuild_"))
        self.src = self.tmp / "src"
        self.src.mkdir()
        self.out = self.tmp / "out"
        self.palette_out = self.tmp / "pal.gpl"
        self.hand_r_path = self.tmp / "hand_r.json"
        self.config_path = self.tmp / "config.json"
        # source frames
        self.figures = {}
        for (anim, view), heights in SHEET_HEIGHTS.items():
            for i, h in enumerate(heights):
                fig = figure_rgba(h, SHEET_COLORS[(anim, view)])
                self.figures[frame_name(anim, view, i)] = fig
                fig.save(self.src / frame_name(anim, view, i))
        # hand_r: [anim][view] -> list of 2 [x, y]
        self.hand_r = {
            anim: {view: [[6, 20], [6, 20]] for view in VIEWS} for anim in ANIMS
        }
        self.hand_r_path.write_text(json.dumps(self.hand_r))
        # chop strips: reproduce the idle/front sheet from magenta cells
        self.strip_sheet = self.tmp / "strip.png"
        sheet_from_figs(
            [self.figures[frame_name("idle", "front", i)] for i in range(2)]
        ).save(self.strip_sheet)

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def make_config(self, **over):
        cfg = {
            "name": "toy",
            "src": str(self.src),
            "out": str(self.out),
            "cell": [CELL, CELL],
            "anchor": [16, 31],
            "ppu": 32,
            "views": VIEWS,
            "anims": ANIMS,
            "target_height_px": TARGET_H,
            "palette_colors": 8,
            "palette_out": str(self.palette_out),
            "hand_r": str(self.hand_r_path),
            "strips": [
                {
                    "file": str(self.strip_sheet),
                    "anim": "cast",
                    "view": "front",
                    "first": 0,
                    "frames": 2,
                    "pixel_width": 1,
                }
            ],
        }
        cfg.update(over)
        self.config_path.write_text(json.dumps(cfg))
        return cfg

    def run_cli(self, *args):
        return subprocess.run(
            ["python3", str(CLI), *args],
            cwd=str(REPO),
            capture_output=True,
            text=True,
            timeout=120,
        )

    def find_frame(self, name, prefer=None):
        """Locate a produced frame under tmp; prefer dirs listed in `prefer`."""
        hits = [p for p in self.tmp.rglob(name) if p.is_file()]
        if not hits:
            return None
        for d in prefer or []:
            for p in hits:
                try:
                    p.relative_to(d)
                    return p
                except ValueError:
                    continue
        return hits[0]


class TestCharBuildCli(CharBuildCase):
    def test_unknown_command_exits_nonzero(self):
        cfg = self.make_config()
        r = self.run_cli("bogus", str(self.config_path))
        self.assertNotEqual(r.returncode, 0)

    def test_missing_config_exits_nonzero(self):
        r = self.run_cli("normalize")
        self.assertNotEqual(r.returncode, 0)
        r = self.run_cli()
        self.assertNotEqual(r.returncode, 0)


class TestCharBuildChop(CharBuildCase):
    def test_chop_cuts_cells_from_sheet(self):
        self.make_config()
        r = self.run_cli("chop", str(self.config_path))
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        for i in range(2):
            p = self.find_frame(frame_name("cast", "front", i))
            self.assertIsNotNone(p, "chop output frame missing: %s\n%s" % (frame_name("cast", "front", i), r.stdout))
            img = Image.open(p).convert("RGBA")
            self.assertEqual(img.size, (CELL, CELL))
            self.assertTrue(is_hard_alpha(img), "chop frame %s has soft alpha" % p.name)
            self.assertFalse(has_magenta(img), "chop frame %s still has magenta" % p.name)
            # chop crops the figure and re-centres it on anchor x=16, so the bytes are NOT the raw cell
            bb = bbox(img)
            self.assertIsNotNone(bb, "chop frame %s empty" % p.name)
            self.assertEqual(bb[3], 30, "chop frame %s bbox does not end on row 30" % p.name)
            self.assertEqual(bb[4], 5, "chop frame %s bbox width != 5" % p.name)
            self.assertEqual(bb[5], SHEET_HEIGHTS[("idle", "front")][i],
                             "chop frame %s bbox height != source height" % p.name)
            self.assertEqual(opaque_rgb(img), {(200, 30, 30)},
                             "chop frame %s opaque colour != (200, 30, 30)" % p.name)
            cx = upper_centre_x(img, bb)
            self.assertLessEqual(abs(cx - 16), 2, "chop frame %s upper centre x %.1f" % (p.name, cx))


class TestCharBuildNormalize(CharBuildCase):
    def test_normalize_geometry(self):
        self.make_config()
        r = self.run_cli("normalize", str(self.config_path))
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        for (anim, view), heights in SHEET_HEIGHTS.items():
            src_max = max(heights)
            scaled = []
            for i in range(len(heights)):
                name = frame_name(anim, view, i)
                p = self.find_frame(name, prefer=[self.out, self.src])
                self.assertIsNotNone(p, "normalized frame missing: %s\n%s" % (name, r.stdout))
                img = Image.open(p).convert("RGBA")
                self.assertEqual(img.size, (CELL, CELL), "%s not 32x32" % name)
                self.assertTrue(is_hard_alpha(img), "%s soft alpha" % name)
                self.assertFalse(has_magenta(img), "%s magenta" % name)
                bb = bbox(img)
                self.assertIsNotNone(bb, "%s empty" % name)
                scaled.append(bb[5])
                # bottom row == 30
                self.assertEqual(img.getpixel((bb[0], 30))[3], 255, "%s bottom row not opaque" % name)
                self.assertEqual(bb[3], 30, "%s bbox does not end on row 30" % name)
                # upper 45% of the frame's own opaque bbox centre x within 16 +/- 2
                cx = upper_centre_x(img, bb)
                self.assertLessEqual(abs(cx - 16), 2, "%s upper centre x %.1f" % (name, cx))
            # max bbox height 20 +/- 1 per sheet ...
            self.assertLessEqual(max(scaled), TARGET_H + 1)
            self.assertGreaterEqual(max(scaled), TARGET_H - 1, "%s_%s too short" % (anim, view))
            # ... and frames within the sheet keep their relative heights (one scale factor)
            for i, h in enumerate(heights):
                expect = round(h * TARGET_H / src_max)
                self.assertLessEqual(abs(scaled[i] - expect), 1,
                                     "%s_%s frame %d: got %d want ~%d" % (anim, view, i, scaled[i], expect))

    def test_normalize_frames_next_to_config_when_src_omitted(self):
        for name, fig in self.figures.items():
            fig.save(self.tmp / name)
        self.make_config(src=None)
        r = self.run_cli("normalize", str(self.config_path))
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        p = self.out / frame_name("idle", "front", 0)
        self.assertTrue(p.exists(), "normalized frame missing from out\n%s" % r.stdout)
        img = Image.open(p).convert("RGBA")
        self.assertEqual(img.size, (CELL, CELL))


class TestCharBuildPalette(CharBuildCase):
    def test_palette_limits_colours_and_keeps_frames_valid(self):
        self.make_config()
        r = self.run_cli("normalize", str(self.config_path))
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        r = self.run_cli("palette", str(self.config_path))
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        self.assertTrue(self.palette_out.exists(), "palette_out .gpl not written")
        gpl_colors = set()
        for line in self.palette_out.read_text().splitlines():
            mm = re.match(r"^\s*(\d+)\s+(\d+)\s+(\d+)", line)
            if mm:
                gpl_colors.add((int(mm.group(1)), int(mm.group(2)), int(mm.group(3))))
        self.assertGreaterEqual(len(gpl_colors), 1)
        self.assertLessEqual(len(gpl_colors), 8, ".gpl lists more than 8 colours")
        union = set()
        for name in self.figures:
            p = self.find_frame(name, prefer=[self.out, self.src])
            self.assertIsNotNone(p, "frame missing after palette: %s\n%s" % (name, r.stdout))
            img = Image.open(p).convert("RGBA")
            self.assertEqual(img.size, (CELL, CELL), "%s not 32x32 after palette" % name)
            self.assertTrue(is_hard_alpha(img), "%s soft alpha after palette" % name)
            union |= opaque_rgb(img)
        self.assertLessEqual(len(union), 8, "frame colours exceed palette_colors 8")
        self.assertTrue(union.issubset(gpl_colors), "frame colours not a subset of the .gpl")


class TestCharBuildManifest(CharBuildCase):
    def test_manifest_matches_config_and_missing_frame_fails(self):
        self.make_config()
        r = self.run_cli("normalize", str(self.config_path))
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        r = self.run_cli("manifest", str(self.config_path))
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        mpath = self.out / "manifest.json"
        self.assertTrue(mpath.exists(), "out/manifest.json not written")
        m = json.loads(mpath.read_text())
        cfg = json.loads(self.config_path.read_text())
        for key in ("name", "cell", "anchor", "ppu", "views", "anims"):
            self.assertIn(key, m, "manifest missing %r" % key)
            self.assertEqual(m[key], cfg[key])
        self.assertEqual(m["hand_r"], self.hand_r, "manifest hand_r != input JSON")
        self.assertIn("hand_r_note", m, "manifest missing hand_r_note")
        # deleting one required frame from the OUTPUT dir must make manifest fail
        victim = self.out / frame_name("walk", "side", 1)
        victim.unlink()
        r = self.run_cli("manifest", str(self.config_path))
        self.assertNotEqual(r.returncode, 0, "manifest accepted a missing frame")


class TestCharBuildAll(CharBuildCase):
    def test_all_with_chop_reproduces_strips(self):
        self.make_config()
        r = self.run_cli("all", str(self.config_path), "--chop")
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        for i in range(2):
            name = frame_name("cast", "front", i)
            p = self.src / name
            self.assertTrue(p.exists(), "all --chop did not write %s to src\n%s" % (name, r.stdout))
            img = Image.open(p).convert("RGBA")
            self.assertEqual(img.size, (CELL, CELL), "%s not 32x32" % name)
            self.assertTrue(is_hard_alpha(img), "%s soft alpha" % name)
            self.assertFalse(has_magenta(img), "%s still has magenta" % name)
            bb = bbox(img)
            self.assertIsNotNone(bb, "%s empty" % name)
            self.assertEqual(bb[3], 30, "%s bbox does not end on row 30" % name)
            self.assertEqual(bb[4], 5, "%s bbox width != 5" % name)
            self.assertEqual(bb[5], SHEET_HEIGHTS[("idle", "front")][i],
                             "%s bbox height != source height" % name)
            self.assertEqual(opaque_rgb(img), {(200, 30, 30)},
                             "%s opaque colour != (200, 30, 30)" % name)
            cx = upper_centre_x(img, bb)
            self.assertLessEqual(abs(cx - 16), 2, "%s upper centre x %.1f" % (name, cx))
        # normalized frames and manifest exist
        p = self.find_frame(frame_name("idle", "front", 0), prefer=[self.out, self.src])
        self.assertIsNotNone(p, "all --chop produced no normalized frames\n%s" % r.stdout)
        self.assertEqual(Image.open(p).convert("RGBA").size, (CELL, CELL))
        self.assertTrue((self.out / "manifest.json").exists(), "all --chop produced no manifest")

    def test_all_without_chop_does_not_chop(self):
        self.make_config()
        r = self.run_cli("all", str(self.config_path))
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        self.assertIsNone(self.find_frame(frame_name("cast", "front", 0)),
                          "all without --chop must not run chop")
        self.assertTrue((self.out / "manifest.json").exists(),
                        "all without --chop produced no manifest\n%s" % r.stdout)


class TestCharBuildClearOut(CharBuildCase):
    """Round 2 R2d (docs/design/2026-12-18-angler-tone-hands.md): clear_out()
    must KEEP ``*.import`` sidecars inside ``out`` while removing every stale
    build leftover. The round-1 rebuild wiped all 250 committed *.png.import
    sidecars; they must survive a rebuild untouched, and everything else
    (preview/ dirs, spec.json, old sheets, stale pngs) must still be cleaned.
    """

    def test_normalize_keeps_import_sidecars_and_cleans_the_rest(self):
        self.make_config()
        self.out.mkdir(parents=True, exist_ok=True)
        # A committed Godot import sidecar next to an out frame, plus stale junk.
        sidecar = self.out / (frame_name("idle", "front", 0) + ".import")
        sidecar_bytes = b'[remap]\nimporter="texture2d"\nmipmaps=false\n'
        sidecar.write_bytes(sidecar_bytes)
        (self.out / "preview").mkdir()
        (self.out / "preview" / "old.gif").write_bytes(b"GIF89a stale")
        (self.out / "spec.json").write_text('{"stale": true}')
        (self.out / "old_sheet.png").write_bytes(b"\x89PNG stale")
        (self.out / "stale_frame.png").write_bytes(b"\x89PNG stale")
        r = self.run_cli("normalize", str(self.config_path))
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        # sidecar survives, byte-identical
        self.assertTrue(sidecar.exists(),
                        "clear_out deleted a committed *.import sidecar")
        self.assertEqual(sidecar.read_bytes(), sidecar_bytes)
        # stale leftovers are gone; real frames rebuilt
        for junk in ("preview", "spec.json", "old_sheet.png", "stale_frame.png"):
            self.assertFalse((self.out / junk).exists(),
                             "stale %s survived clear_out" % junk)
        self.assertTrue((self.out / frame_name("idle", "front", 0)).exists(),
                        "normalize did not rebuild the frames")

    def test_all_with_chop_keeps_sidecars_and_cleans_the_rest(self):
        """The `all --chop` stage also clears out before building; committed
        *.import sidecars must survive there too (the `hands` stage reads built
        frames and never clears out -- it is not a clear_out caller)."""
        self.make_config()
        self.out.mkdir(parents=True, exist_ok=True)
        sidecar = self.out / (frame_name("idle", "front", 0) + ".import")
        sidecar_bytes = b'[remap]\nimporter="texture2d"\n'
        sidecar.write_bytes(sidecar_bytes)
        (self.out / "stale_frame.png").write_bytes(b"\x89PNG stale")
        r = self.run_cli("all", str(self.config_path), "--chop")
        self.assertEqual(r.returncode, 0, r.stderr + r.stdout)
        self.assertTrue(sidecar.exists(),
                        "all --chop cleared a committed *.import sidecar")
        self.assertEqual(sidecar.read_bytes(), sidecar_bytes)
        self.assertFalse((self.out / "stale_frame.png").exists(),
                         "stale png survived clear_out in the all --chop stage")


if __name__ == "__main__":
    unittest.main()