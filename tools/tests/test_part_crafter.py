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


if __name__ == "__main__":
    unittest.main()
