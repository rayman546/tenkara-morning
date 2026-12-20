"""Unit & headless Blender 5.3 smoke tests for tools/part-crafter."""
from __future__ import annotations

import json
import os
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
TOOL = ROOT / "tools" / "part-crafter"
sys.path.insert(0, str(ROOT / "tools"))

from part_crafter.spec import (  # noqa: E402
    aabb_distance,
    build_provenance,
    glb_tris,
    sha256_file,
    validate_spec,
)


def _make_minimal_glb(path: Path, tris: int = 2) -> None:
    """Write a valid tiny GLB 2.0 containing one triangle mesh with `tris` triangles."""
    # Vertices for `tris` right triangles (non-indexed).
    verts = []
    for i in range(tris):
        x = float(i) * 0.1
        verts.extend([x, 0.0, 0.0, x + 0.1, 0.0, 0.0, x, 0.1, 0.0])
    bin_bytes = struct.pack(f"<{len(verts)}f", *verts)
    pad = (4 - (len(bin_bytes) % 4)) % 4
    bin_bytes += b"\x00" * pad
    gltf = {
        "asset": {"version": "2.0"},
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": [{"mesh": 0}],
        "buffers": [{"byteLength": len(bin_bytes)}],
        "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": len(bin_bytes)}],
        "accessors": [{
            "bufferView": 0,
            "componentType": 5126,
            "count": tris * 3,
            "type": "VEC3",
            "min": [0.0, 0.0, 0.0],
            "max": [tris * 0.1, 0.1, 0.0],
        }],
        "meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}],
    }
    js = json.dumps(gltf).encode("utf-8")
    jspad = (4 - (len(js) % 4)) % 4
    js += b" " * jspad
    total = 12 + 8 + len(js) + 8 + len(bin_bytes)
    header = struct.pack("<III", 0x46546C67, 2, total)
    jchunk = struct.pack("<II", len(js), 0x4E4F534A) + js
    bchunk = struct.pack("<II", len(bin_bytes), 0x004E4942) + bin_bytes
    path.write_bytes(header + jchunk + bchunk)


def _run_cli(args: list[str], env: dict[str, str] | None = None) -> tuple[int, dict | None, str]:
    merged = os.environ.copy()
    if env:
        merged.update(env)
    proc = subprocess.run([str(TOOL)] + args, capture_output=True, text=True, env=merged)
    parsed = None
    for line in reversed(proc.stdout.splitlines()):
        if line.startswith("PART-CRAFTER "):
            parsed = json.loads(line[len("PART-CRAFTER "):])
            break
    return proc.returncode, parsed, proc.stdout + proc.stderr


class TestPartCrafterSpec(unittest.TestCase):
    def test_aabb_distance(self) -> None:
        self.assertEqual(aabb_distance((0, 0, 0), (1, 1, 1), (0.5, 0.5, 0.5), (2, 2, 2)), 0.0)
        self.assertEqual(aabb_distance((0, 0, 0), (1, 1, 1), (1, 0, 0), (2, 1, 1)), 0.0)
        self.assertAlmostEqual(aabb_distance((0, 0, 0), (1, 1, 1), (1.3, 0, 0), (2, 1, 1)), 0.3, places=5)
        self.assertAlmostEqual(aabb_distance((0, 0, 0), (1, 1, 1), (4, 5, 1), (5, 6, 2)), 5.0, places=5)

    def test_cli_help_and_bad_args(self) -> None:
        proc = subprocess.run([str(TOOL), "--help"], capture_output=True, text=True)
        self.assertEqual(proc.returncode, 0)
        self.assertIn("validate", proc.stdout)
        rc, _, _ = _run_cli(["bogus"])
        self.assertNotEqual(rc, 0)
        rc, data, _ = _run_cli(["validate", "/nonexistent/assembly.json"])
        self.assertNotEqual(rc, 0)
        self.assertIsNotNone(data)
        self.assertFalse(data["ok"])

    def test_validate_valid_and_invalid_specs(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            glb = d / "base.glb"
            _make_minimal_glb(glb, tris=4)
            valid = {
                "name": "test_prop",
                "kind": "prop",
                "materials": {"iron": {"color": [0.1, 0.1, 0.1], "metallic": 0.7, "roughness": 0.5}},
                "parts": [
                    {"id": "base", "kind": "glb", "path": "base.glb", "ground": True},
                    {"id": "arm", "kind": "prim", "primitive": "box", "size": [0.3, 0.04, 0.04],
                     "material": "iron", "attach_to": "base", "anchor": "top", "offset": [0.1, 0, 0]},
                    {"id": "lamp", "kind": "prim", "primitive": "cyl", "radius": 0.08, "height": 0.2,
                     "material": "iron", "attach_to": "arm", "anchor": "right", "pivot_anchor": "top", "merge": False},
                ],
                "sockets": {"light": {"attach_to": "lamp", "anchor": "center"}},
                "budgets": {"tris_max": 5000, "mats_max": 4, "height": [0.1, 3.0]},
            }
            errs, _ = validate_spec(valid, d)
            self.assertEqual(errs, [])

            # Duplicate IDs
            bad = json.loads(json.dumps(valid))
            bad["parts"][1]["id"] = "base"
            self.assertTrue(any("duplicate" in e for e in validate_spec(bad, d)[0]))

            # Missing GLB
            bad = json.loads(json.dumps(valid))
            bad["parts"][0]["path"] = "missing.glb"
            self.assertTrue(any("not found" in e for e in validate_spec(bad, d)[0]))

            # Unknown parent
            bad = json.loads(json.dumps(valid))
            bad["parts"][1]["attach_to"] = "ghost"
            self.assertTrue(any("unknown parent" in e for e in validate_spec(bad, d)[0]))

            # Cycle A -> B -> A
            bad = json.loads(json.dumps(valid))
            bad["parts"] = [
                {"id": "a", "kind": "prim", "primitive": "box", "size": [0.1, 0.1, 0.1], "attach_to": "b"},
                {"id": "b", "kind": "prim", "primitive": "box", "size": [0.1, 0.1, 0.1], "attach_to": "a"},
            ]
            self.assertTrue(any("cycle" in e for e in validate_spec(bad, d)[0]))

            # Invalid primitive & anchor & negative max_gap_m & bad budget range
            bad = json.loads(json.dumps(valid))
            bad["parts"][1]["primitive"] = "teapot"
            bad["parts"][1]["anchor"] = "diagonal"
            bad["max_gap_m"] = -0.05
            bad["budgets"]["height"] = [3.0, 1.0]
            errs = validate_spec(bad, d)[0]
            self.assertTrue(any("invalid primitive" in e for e in errs))
            self.assertTrue(any("invalid anchor" in e for e in errs))
            self.assertTrue(any("max_gap_m" in e for e in errs))
            self.assertTrue(any("invalid range" in e for e in errs))

    def test_provenance_merges_sibling_source(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            glb = d / "part_a.glb"
            _make_minimal_glb(glb, tris=6)
            (d / "part_a.source.json").write_text(json.dumps({
                "source": "Colab TRELLIS",
                "license": "MIT",
                "installed_by": "claude",
            }), encoding="utf-8")
            spec_path = d / "assembly.json"
            spec = {
                "name": "combo_prop",
                "kind": "prop",
                "parts": [{"id": "a", "kind": "glb", "path": "part_a.glb"}],
            }
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            prov = build_provenance(spec, spec_path)
            self.assertEqual(prov["tool"], "part-crafter")
            self.assertEqual(len(prov["parts"]), 1)
            self.assertEqual(prov["parts"][0]["sha256"], sha256_file(glb))
            self.assertEqual(prov["parts"][0]["tris"], 6)
            self.assertEqual(prov["parts"][0]["source"], "Colab TRELLIS")
            self.assertEqual(prov["parts"][0]["license"], "MIT")

    def test_install_respects_root_replace_and_dry_run(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            out = d / "out"
            out.mkdir()
            root_env = d / "fake_repo"
            spec_path = d / "assembly.json"
            spec = {
                "name": "mini_lamp",
                "kind": "prop",
                "parts": [{"id": "body", "kind": "prim", "primitive": "box", "size": [0.2, 0.2, 0.4]}],
            }
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            _make_minimal_glb(out / "mini_lamp.glb", tris=12)
            (out / "mini_lamp.kit.json").write_text(json.dumps({"name": "mini_lamp", "tris": 12}), encoding="utf-8")
            (out / "mini_lamp.source.json").write_text(json.dumps({"name": "mini_lamp", "tool": "part-crafter"}), encoding="utf-8")
            (out / "mini_lamp_report.json").write_text(json.dumps({"ok": True, "errors": []}), encoding="utf-8")

            env = {"MODEL_INSTALL_ROOT": str(root_env)}
            rc, data, _ = _run_cli(["install", str(spec_path), "--out", str(out), "--dry-run"], env=env)
            self.assertEqual(rc, 0)
            self.assertTrue(data["dry_run"])
            self.assertFalse((root_env / "game/assets/models/mini_lamp.glb").exists())

            rc, _, _ = _run_cli(["install", str(spec_path), "--out", str(out)], env=env)
            self.assertEqual(rc, 0)
            self.assertTrue((root_env / "game/assets/models/mini_lamp.glb").is_file())
            self.assertTrue((root_env / "game/assets/models/mini_lamp.kit.json").is_file())
            self.assertTrue((root_env / "game/assets/models/mini_lamp.source.json").is_file())

            # Different content without --replace fails.
            _make_minimal_glb(out / "mini_lamp.glb", tris=16)
            rc, data, _ = _run_cli(["install", str(spec_path), "--out", str(out)], env=env)
            self.assertNotEqual(rc, 0)
            self.assertTrue(any("--replace" in e for e in data["errors"]))

            # With --replace succeeds.
            rc, _, _ = _run_cli(["install", str(spec_path), "--out", str(out), "--replace"], env=env)
            self.assertEqual(rc, 0)
            self.assertEqual(glb_tris(root_env / "game/assets/models/mini_lamp.glb"), 16)

    @unittest.skipUnless(shutil.which("blender"), "blender not installed")
    def test_blender_end_to_end_smoke(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            out = d / "out"
            spec_path = d / "assembly.json"
            spec = {
                "name": "smoke_lantern",
                "kind": "prop",
                "ground_root": True,
                "max_gap_m": 0.05,
                "materials": {
                    "wood": {"color": [0.42, 0.27, 0.15], "metallic": 0.0, "roughness": 0.88},
                    "iron": {"color": [0.10, 0.10, 0.11], "metallic": 0.7, "roughness": 0.55},
                    "glow": {"color": [0.95, 0.78, 0.42], "metallic": 0.0, "roughness": 0.6},
                },
                "parts": [
                    {"id": "post", "kind": "prim", "primitive": "cyl", "radius": 0.06, "height": 1.6,
                     "material": "wood", "ground": True},
                    {"id": "arm", "kind": "prim", "primitive": "box", "size": [0.40, 0.05, 0.05],
                     "material": "iron", "attach_to": "post", "anchor": "top", "offset": [0.18, 0.0, -0.02]},
                    {"id": "lamp", "kind": "prim", "primitive": "box", "size": [0.18, 0.18, 0.26],
                     "material": "glow", "attach_to": "arm", "anchor": "right",
                     "offset": [0.0, 0.0, -0.14], "pivot_anchor": "top", "merge": False},
                ],
                "sockets": {
                    "light_origin": {"attach_to": "lamp", "anchor": "center"},
                },
                "budgets": {"tris_max": 2000, "mats_max": 4, "height": [1.4, 2.0]},
            }
            spec_path.write_text(json.dumps(spec), encoding="utf-8")
            rc, data, out_txt = _run_cli(["all", str(spec_path), "--out", str(out)])
            self.assertEqual(rc, 0, f"build failed:\n{out_txt}")
            self.assertTrue(data["ok"])
            self.assertGreater(glb_tris(out / "smoke_lantern.glb"), 0)
            kit = json.loads((out / "smoke_lantern.kit.json").read_text(encoding="utf-8"))
            self.assertIn("lamp", kit["pivots"])
            self.assertIn("light_origin", kit["sockets"])
            self.assertTrue((out / "smoke_lantern.source.json").is_file())
            rep = json.loads((out / "smoke_lantern_report.json").read_text(encoding="utf-8"))
            self.assertEqual(len(rep["seam_checks"]), 2)
            sheet = out / "smoke_lantern_sheet.png"
            self.assertTrue(sheet.is_file())
            self.assertEqual(sheet.read_bytes()[:8], b"\x89PNG\r\n\x1a\n")


class CriticRulesTest(unittest.TestCase):
    """Pure-Python verdict rules (no Blender)."""

    def setUp(self) -> None:
        from part_crafter import critic_rules as r
        self.r = r
        self.th = r.thresholds({})

    def test_thresholds_override_and_ignore_junk(self) -> None:
        th = self.r.thresholds({"critic": {"min_visible": 0.3, "bogus": 1, "warn_visible": "x"}})
        self.assertEqual(th["min_visible"], 0.3)
        self.assertEqual(th["warn_visible"], self.r.DEFAULTS["warn_visible"])
        self.assertNotIn("bogus", th)

    def test_buried_is_an_error_mostly_hidden_a_warning(self) -> None:
        w, e = self.r.evaluate_part({"id": "strap", "visible_frac": 0.05, "islands": 1, "floaters": []}, self.th)
        self.assertTrue(e and "buried" in e[0])
        w, e = self.r.evaluate_part({"id": "strap", "visible_frac": 0.3, "islands": 1, "floaters": []}, self.th)
        self.assertFalse(e)
        self.assertTrue(any("mostly hidden" in x for x in w))
        w, e = self.r.evaluate_part({"id": "strap", "visible_frac": 0.9, "islands": 1, "floaters": []}, self.th)
        self.assertEqual((w, e), ([], []))

    def test_floating_and_embedded_pairs(self) -> None:
        pair = {"child": "c", "parent": "p", "surface_gap_m": 0.19, "penetration_max_m": 0.0}
        w, e = self.r.evaluate_pair(pair, 0.04, self.th)
        self.assertTrue(any("floating" in x for x in w))
        pair = {"child": "c", "parent": "p", "surface_gap_m": 0.0, "penetration_max_m": 0.2}
        w, e = self.r.evaluate_pair(pair, 0.04, self.th)
        self.assertTrue(any("embedded" in x for x in w))
        pair = {"child": "c", "parent": "p", "surface_gap_m": 0.01, "penetration_max_m": 0.01}
        self.assertEqual(self.r.evaluate_pair(pair, 0.04, self.th), ([], []))

    def test_fragmented_vs_floaters(self) -> None:
        w, _ = self.r.evaluate_part({"id": "cage", "visible_frac": 1.0, "islands": 387, "floaters": [3, 2], "floater_tris": 5}, self.th)
        self.assertTrue(any("fragmented" in x for x in w) and not any("floaters" in x for x in w))
        w, _ = self.r.evaluate_part({"id": "frame", "visible_frac": 1.0, "islands": 4, "floaters": [6, 4], "floater_tris": 10}, self.th)
        self.assertTrue(any("floaters" in x for x in w))

    def test_summarize_empty_and_full(self) -> None:
        self.assertEqual(self.r.summarize([], [])["min_visible_frac"], 1.0)
        s = self.r.summarize([{"surface_gap_m": 0.1, "penetration_max_m": 0.0}], [{"visible_frac": 0.4}])
        self.assertEqual((s["worst_gap_m"], s["min_visible_frac"]), (0.1, 0.4))


class CriticVisionTest(unittest.TestCase):
    """The advisory vision pass: parsing, prompt, warning mapping. No network."""

    def setUp(self) -> None:
        from part_crafter import critic_vision as cv
        self.cv = cv

    def test_parse_fenced_and_noisy_json(self) -> None:
        txt = 'Sure!\n```json\n{"observations":[{"id":"a","note":"touching"}],"overall":"issues","parts":[{"id":"a","issues":[{"type":"floating","severity":"warn","note":"gap"}]}]}\n```\nthanks'
        r = self.cv.parse_response(txt)
        self.assertEqual(r["overall"], "issues")
        self.assertEqual(r["parts"][0]["issues"][0]["type"], "floating")
        self.assertEqual(r["observations"][0]["id"], "a")

    def test_parse_sanitises_unknown_values_and_junk(self) -> None:
        r = self.cv.parse_response('{"parts":[{"id":"a","issues":[{"type":"weird","severity":"fatal","note":"x"},{"note":""}]},{"nope":1}]}')
        i = r["parts"][0]["issues"][0]
        self.assertEqual((i["type"], i["severity"]), ("other", "info"))
        self.assertEqual(len(r["parts"]), 1)

    def test_parse_failures_never_raise(self) -> None:
        for bad in ("", "no json here", "{not json}", "[1,2]"):
            r = self.cv.parse_response(bad)
            self.assertEqual(r["parts"], [])

    def test_only_warn_severity_becomes_a_report_warning(self) -> None:
        res = {"parts": [{"id": "a", "issues": [{"type": "floating", "severity": "warn", "note": "gap"},
                                                {"type": "other", "severity": "info", "note": "meh"}]}]}
        self.assertEqual(self.cv.to_warnings(res), ["[vision] a: floating: gap"])

    def test_prompt_lists_parts_and_geometry(self) -> None:
        spec = {"parts": [{"id": "post", "kind": "glb"}, {"id": "strap", "kind": "prim", "primitive": "box", "attach_to": "post", "anchor": "top"}]}
        rep = {"size_m": {"width": 1, "depth": 2, "height": 3},
               "critic": {"parts": [{"id": "strap", "visible_frac": 0.8}], "pairs": [{"child": "strap", "surface_gap_m": 0.012}]}}
        t = self.cv.build_prompt("thing", spec, rep, ["strap"])
        self.assertIn("strap: box; attached to post at its top; 80% of surface visible; surface gap to parent 0.012 m", t)
        self.assertIn("JSON only", t)

    def test_review_without_key_or_sheet_is_a_soft_error(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            r = self.cv.review(Path(td), "x", {}, {}, key="k")
            self.assertIn("no contact sheet", r["error"])
            self.assertEqual(r["parts"], [])


@unittest.skipUnless(shutil.which("blender"), "blender not installed")
class CriticGeometryTest(unittest.TestCase):
    """Seeded-failure assemblies: the critic must catch what the old bounding-box seam check let through."""

    def _build(self, parts: list[dict], **extra) -> dict:
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            spec = {"name": "critic_probe", "kind": "prop", "max_gap_m": 0.04,
                    "materials": {"m": {"color": [0.4, 0.3, 0.2], "metallic": 0.0, "roughness": 0.9}}, "parts": parts}
            spec.update(extra)
            (d / "a.json").write_text(json.dumps(spec), encoding="utf-8")
            rc, data, txt = _run_cli(["build", str(d / "a.json"), "--out", str(d / "out"), "--no-sheet"])
            rep = json.loads((d / "out" / "critic_probe_report.json").read_text(encoding="utf-8"))
            return rep

    BEAM = {"id": "beam", "kind": "prim", "primitive": "box", "size": [0.4, 0.2, 0.2], "material": "m"}

    def test_touching_child_is_clean(self) -> None:
        rep = self._build([self.BEAM, {"id": "c", "kind": "prim", "primitive": "box", "size": [0.1, 0.1, 0.1], "material": "m",
                                       "attach_to": "beam", "anchor": "top", "offset": [0, 0, 0.05]}])
        self.assertEqual((rep["warnings"], rep["errors"]), ([], []))
        pair = rep["critic"]["pairs"][0]
        self.assertEqual(pair["surface_gap_m"], 0.0)

    def test_floating_child_is_flagged_even_inside_parent_bbox(self) -> None:
        # Bounding boxes overlap (child centred inside the beam's box) but a hollow-ish gap exists: a ring around a thin post.
        rep = self._build([
            {"id": "post", "kind": "prim", "primitive": "cyl", "radius": 0.02, "height": 1.0, "material": "m"},
            {"id": "ring", "kind": "prim", "primitive": "ring", "radius": 0.15, "tube": 0.01, "material": "m",
             "attach_to": "post", "anchor": "center"}])
        pair = rep["critic"]["pairs"][0]
        self.assertGreater(pair["surface_gap_m"], 0.10)
        self.assertEqual(pair["surface_gap_m"], rep["seam_checks"][0]["gap_m"])
        self.assertEqual(rep["seam_checks"][0]["aabb_gap_m"], 0.0)   # what the old check saw
        self.assertTrue(any("floating" in w for w in rep["warnings"]))

    def test_buried_child_is_an_error(self) -> None:
        # Synthetic: a part smaller than the beam it is centred inside is swallowed whole. (The real draft strap on the
        # lantern turned out NOT to be buried: it poked out of the beam like a tab. Geometry cannot call that wrong.)
        rep = self._build([self.BEAM, {"id": "strap", "kind": "prim", "primitive": "box", "size": [0.06, 0.1, 0.1],
                                       "material": "m", "attach_to": "beam", "anchor": "center"}])
        strap = [p for p in rep["critic"]["parts"] if p["id"] == "strap"][0]
        self.assertLess(strap["visible_frac"], 0.15)
        self.assertFalse(rep["ok"])
        self.assertTrue(any("buried" in e for e in rep["errors"]))

    def test_wrapping_strap_larger_than_beam_is_fine(self) -> None:
        rep = self._build([self.BEAM, {"id": "strap", "kind": "prim", "primitive": "box", "size": [0.06, 0.26, 0.26],
                                       "material": "m", "attach_to": "beam", "anchor": "center"}])
        self.assertTrue(rep["ok"], rep["errors"])

    def test_prism_builds(self) -> None:
        rep = self._build([self.BEAM, {"id": "roof", "kind": "prim", "primitive": "prism", "size": [0.4, 0.3, 0.15],
                                       "material": "m", "attach_to": "beam", "anchor": "top", "offset": [0, 0, 0.075]}])
        roof = [p for p in rep["parts"] if p["id"] == "roof"][0]
        self.assertEqual(roof["tris"], 8)   # 2 triangles + 3 quads (6 tris) = 8
        self.assertTrue(rep["ok"], rep["errors"])


if __name__ == "__main__":
    unittest.main()
