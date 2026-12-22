"""Tests for tools/texel_check.py: texel density on synthetic quads and the texel-check CLI exit codes.

The test GLBs are built here with a tiny self-contained helper (struct + PIL only): one mesh primitive
of a flat quad with POSITION and TEXCOORD_0, and one embedded PNG texture.
"""
from __future__ import annotations

import io
import json
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools"))

import texel_check  # noqa: E402

CLI = ROOT / "tools" / "texel-check"


def _png_bytes(px: int) -> bytes:
    """A solid-colour square PNG of the given size (texture content is irrelevant to density)."""
    buf = io.BytesIO()
    Image.new("RGB", (px, px), (110, 80, 55)).save(buf, "PNG")
    return buf.getvalue()


def _make_quad_glb(path: Path, world_m: float, tex_px: int, name: str = "quad") -> Path:
    """Minimal valid GLB: one flat quad world_m x world_m metres at y=0, UV 0..1, one embedded PNG texture."""
    h = world_m / 2.0
    chunks = [
        struct.pack("<12f", -h, 0, -h, h, 0, -h, h, 0, h, -h, 0, h),  # POSITION (4 corners)
        struct.pack("<8f", 0, 0, 1, 0, 1, 1, 0, 1),                    # TEXCOORD_0 (full 0..1)
        struct.pack("<6H", 0, 1, 2, 0, 2, 3),                          # indices: two triangles
        _png_bytes(tex_px),
    ]
    binc = bytearray()
    bvs: list[dict[str, int]] = []
    for data in chunks:
        while len(binc) % 4:
            binc += b"\0"
        bvs.append({"buffer": 0, "byteOffset": len(binc), "byteLength": len(data)})
        binc += data
    while len(binc) % 4:
        binc += b"\0"
    j = {
        "asset": {"version": "2.0"},
        "buffers": [{"byteLength": len(binc)}],
        "bufferViews": bvs,
        "accessors": [
            {"bufferView": 0, "componentType": 5126, "count": 4, "type": "VEC3",
             "min": [-h, 0, -h], "max": [h, 0, h]},
            {"bufferView": 1, "componentType": 5126, "count": 4, "type": "VEC2"},
            {"bufferView": 2, "componentType": 5123, "count": 6, "type": "SCALAR"},
        ],
        "materials": [{"name": name + "_mat", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}}}],
        "textures": [{"source": 0}],
        "images": [{"bufferView": 3, "mimeType": "image/png"}],
        "meshes": [{"name": name, "primitives": [{"attributes": {"POSITION": 0, "TEXCOORD_0": 1},
                                                  "indices": 2, "material": 0, "mode": 4}]}],
        "nodes": [{"mesh": 0, "name": name}],
        "scenes": [{"nodes": [0]}],
        "scene": 0,
    }
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    total = 12 + 8 + len(js) + 8 + len(binc)
    out = bytearray(b"glTF" + struct.pack("<II", 2, total) + struct.pack("<I", len(js)) + b"JSON" + js)
    out += struct.pack("<I", len(binc)) + b"BIN\0" + bytes(binc)
    path.write_bytes(bytes(out))
    return path


def _run_cli(*args: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run([sys.executable, str(CLI), *args],
                          capture_output=True, text=True, timeout=120, cwd=str(ROOT))


class TexelDensityTest(unittest.TestCase):
    def test_density_on_synthetic_quad(self):
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            # 2 m x 2 m quad, UV 0..1, 128x128 texture -> 128 texels / 2 m = 64 texels per m
            rows = texel_check.texel_density(str(_make_quad_glb(d / "q128.glb", 2.0, 128)))
            self.assertEqual(len(rows), 1)
            self.assertAlmostEqual(rows[0]["texels_per_m"], 64.0, delta=0.64)      # within 1%
            self.assertAlmostEqual(rows[0]["world_area_m2"], 4.0, delta=0.05)
            # same quad with a 256x256 texture -> 128 texels per m
            rows2 = texel_check.texel_density(str(_make_quad_glb(d / "q256.glb", 2.0, 256)))
            self.assertAlmostEqual(rows2[0]["texels_per_m"], 128.0, delta=1.28)    # within 1%


class TexelCheckCliTest(unittest.TestCase):
    def test_cli_exit_codes(self):
        with tempfile.TemporaryDirectory() as td:
            d = Path(td)
            good = _make_quad_glb(d / "good.glb", 2.0, 128)                        # exactly --ppm 64 -> ok
            r = _run_cli(str(good), "--ppm", "64")
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)
            bad = _make_quad_glb(d / "bad.glb", 2.0, 256)                          # 128 ppm at --ppm 64 -> fail
            r2 = _run_cli(str(bad), "--ppm", "64")
            self.assertEqual(r2.returncode, 1, r2.stdout + r2.stderr)
            self.assertIn("quad", r2.stdout + r2.stderr)                           # names the failing primitive

    def test_small_primitives_ignored(self):
        with tempfile.TemporaryDirectory() as td:
            # 0.2 m x 0.2 m quad: area 0.04 m2, under the 0.5 m2 floor; density wildly wrong
            # (4096 px over a 0.2 m edge = 20480 texels/m) but must not fail the check.
            small = _make_quad_glb(Path(td) / "small.glb", 0.2, 4096, name="speck")
            r = _run_cli(str(small), "--ppm", "64")
            self.assertEqual(r.returncode, 0, r.stdout + r.stderr)


if __name__ == "__main__":
    unittest.main()