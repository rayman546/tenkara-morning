"""Tests for tools/part-prep: GLB texture IO, pooled gamma lift, flag rules, and a Blender end-to-end on a synthetic mesh."""
from __future__ import annotations

import io
import json
import shutil
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent.parent
sys.path.insert(0, str(ROOT / "tools"))

from part_prep import cli, glbio, lift  # noqa: E402


def _png(arr01: np.ndarray) -> bytes:
    return glbio.png_bytes(arr01)


def _make_glb(path: Path, images: list[np.ndarray]) -> None:
    """A tiny valid GLB: one triangle plus the given RGB float images embedded as PNG bufferViews."""
    verts = struct.pack("<9f", 0, 0, 0, 1, 0, 0, 0, 1, 0)
    chunks = [verts] + [_png(a) for a in images]
    binc = bytearray()
    bvs = []
    for c in chunks:
        while len(binc) % 4:
            binc += b"\0"
        bvs.append({"buffer": 0, "byteOffset": len(binc), "byteLength": len(c)})
        binc += c
    j = {"asset": {"version": "2.0"}, "buffers": [{"byteLength": len(binc)}], "bufferViews": bvs,
         "accessors": [{"bufferView": 0, "componentType": 5126, "count": 3, "type": "VEC3", "min": [0, 0, 0], "max": [1, 1, 0]}],
         "meshes": [{"primitives": [{"attributes": {"POSITION": 0}}]}], "nodes": [{"mesh": 0}], "scenes": [{"nodes": [0]}], "scene": 0,
         "images": [{"bufferView": i + 1, "mimeType": "image/png"} for i in range(len(images))]}
    glbio.write_glb(path, j, bytes(binc))


class GlbIoTest(unittest.TestCase):
    def test_roundtrip_replace_images_keeps_other_data(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            p = Path(td) / "a.glb"
            a = np.full((8, 8, 3), 0.2)
            b = np.full((8, 8, 3), 0.6)
            _make_glb(p, [a, b])
            j, binc = glbio.read_glb(p)
            j2, b2 = glbio.replace_images(j, binc, {0: _png(np.full((8, 8, 3), 0.9))})
            q = Path(td) / "b.glb"
            glbio.write_glb(q, j2, b2)
            tex = glbio.load_textures(*glbio.read_glb(q))
            self.assertAlmostEqual(tex[0].mean(), 0.9, delta=0.01)
            self.assertAlmostEqual(tex[1].mean(), 0.6, delta=0.01)          # untouched image survives the rebuild
            self.assertEqual(struct.unpack("<9f", b2[j2["bufferViews"][0]["byteOffset"]:][:36])[3], 1.0)  # vertex data intact

    def test_texture_stats_ignore_padding_and_its_edge(self) -> None:
        t = np.zeros((20, 20, 3))
        t[5:15, 5:15] = 0.5
        t[5, 5:15] = 0.05                      # a dark edge row touching the padding: must not count as near-black content
        s = glbio.texture_stats([t])
        self.assertAlmostEqual(s["mean_lum"], (0.5 * 90 + 0.05 * 10) / 100, places=2)
        self.assertEqual(s["near_black_frac"], 0.0)

    def test_texture_stats_empty_and_all_black(self) -> None:
        self.assertEqual(glbio.texture_stats([])["images"], 0)
        self.assertEqual(glbio.texture_stats([np.zeros((4, 4, 3))])["near_black_frac"], 1.0)


class LiftTest(unittest.TestCase):
    def test_pooled_gamma_hits_target_and_keeps_relative_contrast(self) -> None:
        wood, iron = np.full((16, 16, 3), 0.30), np.full((16, 16, 3), 0.10)
        g = lift.solve_gamma([wood, iron], 0.35)
        self.assertLess(g, 1.0)
        pooled = np.concatenate([wood.ravel(), iron.ravel()])
        self.assertAlmostEqual((pooled ** g).mean(), 0.35, delta=0.01)
        self.assertLess(iron[0, 0, 0] ** g, wood[0, 0, 0] ** g)           # iron stays darker than wood

    def test_never_darkens_and_leaves_padding_black(self) -> None:
        self.assertEqual(lift.solve_gamma([np.full((4, 4, 3), 0.8)], 0.3), 1.0)
        with tempfile.TemporaryDirectory() as td:
            src, dst = Path(td) / "s.glb", Path(td) / "d.glb"
            t = np.zeros((10, 10, 3))
            t[2:8, 2:8] = 0.2
            _make_glb(src, [t])
            res = lift.lift_glb(src, dst, target_mean=0.4)
            out = glbio.load_textures(*glbio.read_glb(dst))[0]
            self.assertEqual(out[0, 0].sum(), 0.0)                         # padding untouched
            self.assertAlmostEqual(res["after"]["mean_lum"], 0.4, delta=0.02)

    def test_all_images_are_lifted(self) -> None:
        """Regression 2026-12-19: only images[0] was lifted, leaving an OmniPart rack's rods dark."""
        with tempfile.TemporaryDirectory() as td:
            src, dst = Path(td) / "s.glb", Path(td) / "d.glb"
            _make_glb(src, [np.full((8, 8, 3), 0.2), np.full((8, 8, 3), 0.2), np.full((8, 8, 3), 0.2)])
            lift.lift_glb(src, dst, target_mean=0.4)
            means = [t.mean() for t in glbio.load_textures(*glbio.read_glb(dst))]
            self.assertTrue(all(m > 0.3 for m in means), means)

    def test_source_mean_uses_only_opaque_pixels(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            im = np.zeros((4, 4, 4), dtype=np.uint8)
            im[..., 3] = 0
            im[:2, :, :3] = 100
            im[:2, :, 3] = 255
            Image.fromarray(im, "RGBA").save(Path(td) / "c.png")
            self.assertAlmostEqual(lift.source_mean(Path(td) / "c.png"), 100 / 255, places=3)


class FlagsTest(unittest.TestCase):
    def test_flags(self) -> None:
        ok = {"mean_lum": 0.3, "near_black_frac": 0.02}
        self.assertEqual(cli.flags_for(ok, 2.1, 2.1, 4000, 5000), [])
        f = cli.flags_for({"mean_lum": 0.1, "near_black_frac": 0.5}, 1.0, 2.1, 9000, 5000)
        self.assertEqual(len(f), 4)
        self.assertTrue(any(x.startswith("dark") for x in f) and any(x.startswith("height") for x in f))


@unittest.skipUnless(shutil.which("blender") and cli.PIXELIFY_DEFAULT.is_file(), "needs blender and pixelify.py")
class EndToEndTest(unittest.TestCase):
    SNIPPET = """
import bpy
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.mesh.primitive_uv_sphere_add(segments=64, ring_count=32, radius=0.5, location=(0, 0, 0.5))
o = bpy.context.active_object
img = bpy.data.images.new("t", 256, 256)
px = []
for y in range(256):
    for x in range(256):
        px += [0.3 + 0.2 * ((x // 16 + y // 16) % 2), 0.2, 0.1, 1.0]
img.pixels = px
m = bpy.data.materials.new("m"); m.use_nodes = True
t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = img
m.node_tree.links.new(t.outputs["Color"], m.node_tree.nodes["Principled BSDF"].inputs["Base Color"])
o.data.materials.append(m)
bpy.ops.export_scene.gltf(filepath=r"@@OUT@@", export_format="GLB")
"""

    def test_real_height_grounded_and_budget(self) -> None:
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            src = d / "ball.glb"
            subprocess.run(["blender", "-b", "--python-expr", self.SNIPPET.replace("@@OUT@@", str(src))], capture_output=True, check=True)
            rc = cli.main([str(src), "--name", "ball", "--height", "0.8", "--target-mean", "0.35", "--tris", "800", "--out", str(d / "o")])
            self.assertEqual(rc, 0)
            rep = json.loads((d / "o" / "ball_prep_report.json").read_text())
            part = rep["parts"][0]
            self.assertAlmostEqual(part["size_m"][2], 0.8, delta=0.02)
            self.assertLessEqual(part["tris"], 840)
            self.assertTrue(part["baked_down"])
            j, _ = glbio.read_glb(d / "o" / "ball_px.glb")
            acc = [a for a in j["accessors"] if a["type"] == "VEC3" and "min" in a][0]
            self.assertAlmostEqual(acc["min"][1], 0.0, delta=0.01)          # glTF Y-up: base on the floor
            self.assertTrue((d / "o" / "ball_px.source.json").is_file())


if __name__ == "__main__":
    unittest.main()
