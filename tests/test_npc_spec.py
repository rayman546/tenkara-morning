import os, sys, unittest
sys.path.insert(0, os.path.join(os.path.dirname(__file__), "..", "tools", "sprite3d"))
import spec as S

class T(unittest.TestCase):
    def ok(self, d): c, e = S.validate(d); self.assertEqual(e, [], e); return c
    def bad(self, d, frag):
        c, e = S.validate(d); self.assertTrue(any(frag in x for x in e), (frag, e)); return e
    def test_minimal_gets_defaults(self):
        c = self.ok({"name": "old_ranger"})
        self.assertEqual(c["anims"], ["idle", "walk"]); self.assertEqual(c["hat"], "straw"); self.assertTrue(c["colors"]["vest"].startswith("#"))
    def test_name_must_be_safe(self):
        self.bad({"name": "../evil"}, "name"); self.bad({"name": ""}, "name"); self.bad({}, "name")
    def test_unknown_key_rejected(self):
        self.bad({"name": "x", "hatt": "straw"}, "unknown key")
    def test_unknown_asset_lists_choices(self):
        e = self.bad({"name": "x", "assets": {"hair": "nope"}}, "hair"); self.assertIn("short02", " ".join(e))
    def test_slot_is_checked_not_just_existence(self):
        self.bad({"name": "x", "assets": {"boots": "toigo_fisherman_sweater"}}, "boots")
    def test_bad_colour(self):
        self.bad({"name": "x", "colors": {"hat": "red"}}, "colour"); self.bad({"name": "x", "colors": {"cape": "#ffffff"}}, "unknown colour")
    def test_anim_names_and_scale(self):
        self.bad({"name": "x", "anims": ["moonwalk"]}, "anim"); self.bad({"name": "x", "scale": 2.0}, "scale"); self.ok({"name": "x", "scale": 0.95, "anims": ["idle", "wade", "net"]})
    def test_hat_choice(self):
        self.bad({"name": "x", "hat": "crown"}, "hat"); self.ok({"name": "x", "hat": "none"})
    def test_types(self):
        self.bad({"name": "x", "vest": "yes"}, "vest"); self.bad({"name": "x", "props": {"rod": 1}}, "props")
    def test_ramp_is_hue_shifted(self):
        sh, base, li = S.ramp("#808040"); self.assertEqual(base, (128, 128, 64)); self.assertLess(sum(sh), sum(base)); self.assertGreater(sum(li), sum(base)); self.assertGreater(sh[2] / max(1, sh[0]), base[2] / base[0])

if __name__ == "__main__": unittest.main()
