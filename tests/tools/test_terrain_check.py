import json
import struct
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

import numpy as np

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "tools" / "terrain-check"


def write_glb(path: Path, tris_blender, translation=(0.0, 0.0, 0.0)):
    """A minimal glb: one mesh node, positions given in Blender axes (converted to glTF y-up)."""
    t = np.asarray(tris_blender, np.float32).reshape(-1, 3)
    pos = np.stack([t[:, 0], t[:, 2], -t[:, 1]], axis=1).astype(np.float32)  # Blender -> glTF
    idx = np.arange(len(pos), dtype=np.uint32)
    binc = pos.tobytes() + idx.tobytes()
    gj = {"asset": {"version": "2.0"}, "scene": 0, "scenes": [{"nodes": [0]}],
          "nodes": [{"mesh": 0, "translation": list(translation)}],
          "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}],
          "buffers": [{"byteLength": len(binc)}],
          "bufferViews": [{"buffer": 0, "byteOffset": 0, "byteLength": pos.nbytes},
                          {"buffer": 0, "byteOffset": pos.nbytes, "byteLength": idx.nbytes}],
          "accessors": [{"bufferView": 0, "componentType": 5126, "count": len(pos), "type": "VEC3",
                         "min": pos.min(0).tolist(), "max": pos.max(0).tolist()},
                        {"bufferView": 1, "componentType": 5125, "count": len(idx), "type": "SCALAR"}]}
    js = json.dumps(gj).encode()
    js += b" " * (-len(js) % 4)
    binc += b"\0" * (-len(binc) % 4)
    body = struct.pack("<II", len(js), 0x4E4F534A) + js + struct.pack("<II", len(binc), 0x004E4942) + binc
    path.write_bytes(b"glTF" + struct.pack("<II", 2, 12 + len(body)) + body)


def quad(x0, y0, x1, y1, z0, z1=None):
    """Two triangles covering [x0,x1]x[y0,y1]; z rises linearly from z0 at y0 to z1 at y1."""
    z1 = z0 if z1 is None else z1
    a, b, c, d = (x0, y0, z0), (x1, y0, z0), (x1, y1, z1), (x0, y1, z1)
    return [a, b, c, a, c, d]


class TerrainCheckTest(unittest.TestCase):
    def run_check(self, tris, checks, translation=(0.0, 0.0, 0.0), sockets=None):
        with tempfile.TemporaryDirectory() as d:
            glb, cj = Path(d) / "t.glb", Path(d) / "c.json"
            write_glb(glb, tris, translation)
            if sockets is not None:
                (Path(d) / "t.kit.json").write_text(json.dumps({"sockets": sockets}))
            cj.write_text(json.dumps(checks))
            p = subprocess.run([sys.executable, str(SCRIPT), str(glb), str(cj)], capture_output=True, text=True)
        last = [ln for ln in p.stdout.splitlines() if ln.startswith("TERRAIN-CHECK ")][-1]
        return p.returncode, json.loads(last[len("TERRAIN-CHECK "):]), p.stdout

    def test_heights_top_surface_and_holes(self):
        # low floor at z -1 over y -2..2, and a raised shelf at z +1.1 over y -2..0 (top surface wins)
        tris = quad(-2, -2, 2, 2, -1.0) + quad(-2, -2, 2, 0, 1.1)
        code, res, out = self.run_check(tris, {"points": [
            {"name": "shelf", "at": [0, -1], "z": 1.1},
            {"name": "floor", "at": [0, 1], "min": -1.05, "max": -0.95},
            {"name": "beyond", "at": [0, 5], "none": True},
            {"name": "hole", "at": [5, 0], "z": 0.0}]})
        self.assertEqual(code, 1, out)
        self.assertEqual(res["failed"], ["hole"], out)
        self.assertIn("HOLE", out)

    def test_wrong_height_fails(self):
        code, res, out = self.run_check(quad(-1, -1, 1, 1, 0.9), {"points": [{"name": "trail", "at": [0, 0], "z": 1.1}]})
        self.assertEqual((code, res["failed"]), (1, ["trail"]), out)

    def test_axes_and_node_translation(self):
        # Blender +y (away from camera) must stay +y: a slab only at y 3..5, node moved +2 m in glTF y (= Blender z)
        code, res, out = self.run_check(quad(-1, 3, 1, 5, 0.0), {"points": [
            {"name": "far", "at": [0, 4], "z": 2.0}, {"name": "near", "at": [0, -4], "none": True}]},
            translation=(0.0, 2.0, 0.0))
        self.assertEqual(code, 0, out)

    def test_slope(self):
        ramp = quad(-1, 0, 1, 3, 0.0, 0.85)  # 0.85 m over 3 m = 15.8 deg
        code, _, out = self.run_check(ramp, {"slopes": [{"name": "ramp", "from": [0, 0], "to": [0, 3], "max_deg": 20}]})
        self.assertEqual(code, 0, out)
        code, res, out = self.run_check(ramp, {"slopes": [{"name": "ramp", "from": [0, 0], "to": [0, 3], "max_deg": 12}]})
        self.assertEqual((code, res["failed"]), (1, ["ramp"]), out)

    def test_sockets(self):
        tris = quad(-2, -2, 2, 2, 0.25)
        socks = {"spawn": {"at": [0, 0, 0.25], "dir": [0, 1, 0]}, "floating": {"at": [1, 1, 0.9], "dir": [0, 1, 0]}}
        code, res, out = self.run_check(tris, {"sockets": [
            {"name": "spawn", "at": [0, 0, 0.25], "on_surface": True},
            {"name": "floating", "at": [1, 1, 0.9], "on_surface": True},
            {"name": "moved", "at": [0, 0, 0]}]}, sockets=socks)
        self.assertEqual((code, res["failed"]), (1, ["floating", "moved"]), out)


if __name__ == "__main__":
    unittest.main()


class TerrainBakeTest(unittest.TestCase):
    def test_godot_axes_and_check(self):
        bake = REPO_ROOT / "tools" / "terrain-bake"
        with tempfile.TemporaryDirectory() as d:
            glb, out = Path(d) / "t.glb", Path(d) / "t_height.json"
            # Blender: a 1.0 m slab at y 3..5 (away from the camera), ground at 0 for y -5..3
            write_glb(glb, quad(-2, -5, 2, 3, 0.0) + quad(-2, 3, 2, 5, 1.0))
            p = subprocess.run([sys.executable, str(bake), str(glb), str(out), "--cell", "0.5"], capture_output=True, text=True)
            self.assertEqual(p.returncode, 0, p.stdout + p.stderr)
            h = json.loads(out.read_text())

            def at(x, z):
                return h["h"][round((z - h["z0"]) / h["cell"])][round((x - h["x0"]) / h["cell"])]
            self.assertEqual(at(0, -4.0), 1.0)   # Blender y +4 -> Godot z -4 (away from the camera)
            self.assertEqual(at(0, 4.0), 0.0)
            self.assertEqual((h["nx"], h["nz"]), (9, 21))
            ok = subprocess.run([sys.executable, str(bake), "--check", str(out)], capture_output=True, text=True)
            self.assertEqual(ok.returncode, 0, ok.stdout)
            write_glb(glb, quad(-2, -5, 2, 5, 0.5))  # model changed, not re-baked
            stale = subprocess.run([sys.executable, str(bake), "--check", str(out)], capture_output=True, text=True)
            self.assertEqual(stale.returncode, 1, stale.stdout)
            self.assertIn("stale", stale.stdout)
