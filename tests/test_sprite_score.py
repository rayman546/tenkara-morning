import os, sys, unittest
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools"))
import numpy as np
from PIL import Image
import sprite_score as ss

BG = (176, 18, 132)
def canvas(w=240, h=420): return np.full((h, w, 3), BG, np.uint8)
def person(arr, x0=90, hat=(200, 160, 80), vest=(70, 90, 50), legs_spread=10):
    arr[40:70, x0+5:x0+45] = hat; arr[70:140, x0+10:x0+40] = vest; arr[140:260, x0+10:x0+22-legs_spread//2] = (90, 100, 60)
    arr[140:260, x0+28+legs_spread//2:x0+40] = (90, 100, 60); arr[260:275, x0-legs_spread:x0+25] = (80, 50, 30); arr[260:275, x0+25:x0+55+legs_spread] = (80, 50, 30)
    return arr
def img(a): return Image.fromarray(a)

class T(unittest.TestCase):
    def setUp(self): self.anchor = img(person(canvas()))
    def test_same_pose_has_no_change(self):
        s = ss.score(img(person(canvas())), self.anchor); self.assertLess(s["change"], 0.05); self.assertFalse(s["ok"])
    def test_new_pose_same_character_passes(self):
        s = ss.score(img(person(canvas(), legs_spread=14)), self.anchor)
        self.assertTrue(s["area_ok"]); self.assertGreater(s["identity"], 0.8); self.assertGreater(s["change"], 0.04)
    def test_ghost_duplicate_fails_area(self):
        a = person(canvas()); a = person(a, x0=125, hat=(200, 160, 80))   # a second person overlapping = ghost
        s = ss.score(img(a), self.anchor); self.assertFalse(s["area_ok"]); self.assertFalse(s["ok"])
    def test_different_outfit_fails_identity(self):
        s = ss.score(img(person(canvas(), hat=(90, 60, 30), vest=(60, 30, 20), legs_spread=14)), self.anchor)
        self.assertLess(s["identity"], 0.6); self.assertFalse(s["ok"])
    def test_background_shade_does_not_matter(self):
        # edits come back with a different magenta (and noise); the scorer must still find the same figure
        a = person(np.full((420, 240, 3), (140, 30, 150), np.uint8)); rng = np.random.default_rng(1)
        a = np.clip(a.astype(int) + rng.integers(-6, 7, a.shape), 0, 255).astype(np.uint8)
        s = ss.score(img(a), self.anchor); self.assertTrue(s["area_ok"], s); self.assertAlmostEqual(s["area_ratio"], 1.0, delta=0.12)
    def test_losing_the_rod_fails_height(self):
        with_rod = person(canvas()); with_rod[5:60, 160:164] = (60, 40, 20)       # a long thin rod reaching above the head
        anchor = img(with_rod); s = ss.score(img(person(canvas(), legs_spread=14)), anchor)
        self.assertFalse(s["height_ok"]); self.assertFalse(s["ok"])
        s2 = ss.score(img(person(with_rod.copy(), legs_spread=14)), anchor); self.assertTrue(s2["height_ok"])
    def test_pick_best_prefers_ok_candidate(self):
        good = ss.score(img(person(canvas(), legs_spread=14)), self.anchor); bad = ss.score(img(person(canvas())), self.anchor)
        self.assertEqual(ss.pick_best([bad, good]), 1)

if __name__ == "__main__": unittest.main()
