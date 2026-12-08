import os, sys, tempfile, unittest
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools", "sprite3d")); sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import numpy as np
from PIL import Image
import gate as G

def frame(path, top=8, bottom=61, color=(90, 110, 60)):
    a = np.zeros((64, 64, 4), np.uint8); a[top:bottom + 1, 26:38] = (*color, 255); Image.fromarray(a).save(path)
def sheet(d, anim, n, **kw):
    for v in ("front", "back", "side"):
        for f in range(n): frame(f"{d}/{anim}_{v}_{f}.png", **kw)
    s = Image.new("RGBA", (64 * n, 192), (0, 0, 0, 0))
    for r, v in enumerate(("front", "back", "side")):
        for f in range(n): s.alpha_composite(Image.open(f"{d}/{anim}_{v}_{f}.png"), (64 * f, 64 * r))
    s.save(f"{d}/{anim}.png")
SPEC = {"name": "t", "anims": ["idle"]}
MAN = {"anims": {"idle": {"frames": 2}}}

class T(unittest.TestCase):
    def run_gate(self, **kw):
        with tempfile.TemporaryDirectory() as d: sheet(d, "idle", 2, **kw); return G.gate(d, SPEC, MAN)
    def test_good_character_passes(self): r = self.run_gate(); self.assertEqual(r["failures"], [], r)
    def test_missing_frame_fails(self):
        with tempfile.TemporaryDirectory() as d:
            sheet(d, "idle", 2); os.remove(f"{d}/idle_side_1.png"); self.assertTrue(any("missing" in f for f in G.gate(d, SPEC, MAN)["failures"]))
    def test_blank_frame_fails(self):
        with tempfile.TemporaryDirectory() as d:
            sheet(d, "idle", 2); Image.new("RGBA", (64, 64), (0, 0, 0, 0)).save(f"{d}/idle_front_0.png"); self.assertTrue(any("blank" in f for f in G.gate(d, SPEC, MAN)["failures"]))
    def test_tiny_figure_fails(self): self.assertTrue(any("height" in f for f in self.run_gate(top=40)["failures"]))
    def test_floating_feet_fail(self): self.assertTrue(any("foot_row" in f for f in self.run_gate(top=8, bottom=50)["failures"]))
    def test_foot_jitter_fails(self):
        with tempfile.TemporaryDirectory() as d:
            sheet(d, "idle", 2); frame(f"{d}/idle_side_1.png", top=2, bottom=54)
            s = Image.new("RGBA", (128, 192), (0, 0, 0, 0))
            self.assertTrue(any("jitter" in f for f in G.gate(d, SPEC, MAN)["failures"]))
    def test_too_many_colours_fails(self):
        with tempfile.TemporaryDirectory() as d:
            sheet(d, "idle", 2); a = np.zeros((64, 64, 4), np.uint8)
            for i in range(60): a[8 + i % 50, 20 + i // 50 * 20: 21 + i // 50 * 20 + 1] = (i * 4, 255 - i * 4, i * 3 % 256, 255)
            Image.fromarray(a).save(f"{d}/idle.png"); self.assertTrue(any("palette" in f for f in G.gate(d, SPEC, MAN)["failures"]))

if __name__ == "__main__": unittest.main()
