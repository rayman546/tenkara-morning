import os, sys, tempfile, unittest
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import numpy as np
from PIL import Image
import sprite_check as sc

W, H = 48, 64

def person(w=W, h=H, colors=3, soft=False, shifted=False, bg=True):
    a = np.zeros((h, w, 4), np.uint8)
    x0 = 30 if shifted else 16
    pal = [(200, 60, 40), (40, 80, 160), (230, 200, 120), (60, 140, 70), (90, 40, 110), (20, 20, 20)]
    ys, xs = np.mgrid[10:54, x0:x0 + 16]
    for i, (y, x) in enumerate(zip(ys.ravel(), xs.ravel())):
        c = pal[i % colors]
        a[y, x] = (c[0], c[1], c[2], 255)
    if soft:
        a[9, 20:28] = (255, 255, 255, 120)
    if not bg:
        a[0, 0] = (255, 0, 255, 255)
    return a

def save(arr, d, name):
    p = os.path.join(d, name); Image.fromarray(arr, "RGBA").save(p); return p

class T(unittest.TestCase):
    def setUp(self):
        self.d = tempfile.mkdtemp()
        self.ref = save(person(), self.d, "ref.png")
    def test_good_sprite_passes(self):
        r = sc.check(save(person(), self.d, "good.png"), ref=self.ref)
        self.assertEqual(r["failures"], []); self.assertTrue(r["pass"])
    def test_wrong_size_fails(self):
        r = sc.check(save(person(w=50, h=64), self.d, "size.png"))
        self.assertIn("size_not_cell_multiple", r["failures"])
    def test_too_many_colours_fails(self):
        a = np.zeros((H, W, 4), np.uint8)
        for i in range(40): a[10 + i // 8, 10 + (i % 8)] = (i * 6 % 256, 255 - i * 5, i * 3, 255)
        r = sc.check(save(a, self.d, "pal.png"))
        self.assertIn("palette_exceeds_24", r["failures"])
    def test_soft_alpha_fails(self):
        r = sc.check(save(person(soft=True), self.d, "soft.png"))
        self.assertIn("soft_alpha", r["failures"])
    def test_opaque_background_fails(self):
        r = sc.check(save(person(bg=False), self.d, "bg.png"))
        self.assertIn("background_not_transparent", r["failures"])
    def test_silhouette_mismatch_fails(self):
        r = sc.check(save(person(shifted=True), self.d, "sil.png"), ref=self.ref)
        self.assertIn("silhouette_mismatch", r["failures"])
    def test_directory_mode_reports_each_file(self):
        save(person(), self.d, "second.png")
        out = sc.check_path(self.d)
        self.assertEqual(sorted(r["file"] for r in out), ["ref.png", "second.png"])

if __name__ == "__main__": unittest.main()
