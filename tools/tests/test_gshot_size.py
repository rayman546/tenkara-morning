#!/usr/bin/env python3
"""Tests for tools/gshot shot sizing (job gshot-size).

Rule: every gshot shot is saved at exactly GSHOT_SIZE (default 1280x720), whatever
size the hidden Hyprland window is given. tools/gshot_driver.gd forces the root
content scale to that size before any scene loads (the perf_probe.gd pattern:
content_scale_mode VIEWPORT + aspect IGNORE + size = target) and exits 3 with an
ERROR line if a saved frame would not be the requested size — never a wrong-sized
frame silently. tools/gshot passes the same size as the --resolution window hint.
Normal play, save isolation, --autoplay and the hidden-window rule are untouched.

The tools/gshot side is tested behaviorally with a fake `godot` on PATH that
records its argv (same pattern as test_gshot_isolation.py). The GDScript driver
side cannot run headless here, so its enforcement (GSHOT_SIZE parse, content-scale
force, mismatch -> exit 3) is asserted from the source.
"""

import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
GSHOT = REPO / "tools" / "gshot"
DRIVER = REPO / "tools" / "gshot_driver.gd"

FAKE_GODOT = """#!/usr/bin/env bash
echo "ARGV: $*" >> "${FAKE_GODOT_LOG:?}"
exit 0
"""


class GshotSizeTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="gshot-size-"))
        self.bindir = self.tmp / "bin"
        self.bindir.mkdir()
        fake = self.bindir / "godot"
        fake.write_text(FAKE_GODOT, encoding="utf-8")
        fake.chmod(0o755)
        self.log = self.tmp / "fake-godot.log"
        env = dict(os.environ)
        env["PATH"] = f"{self.bindir}{os.pathsep}{env['PATH']}"
        env["FAKE_GODOT_LOG"] = str(self.log)
        env.pop("GSHOT_SIZE", None)
        self.env = env
        self.scenario = self.tmp / "tiny.json"
        self.scenario.write_text(
            '{"scene":"res://game/scenes/main.tscn","steps":[{"wait":0.1}]}',
            encoding="utf-8",
        )

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_gshot(self, *args: str, env: dict | None = None) -> subprocess.CompletedProcess:
        return subprocess.run(
            ["bash", str(GSHOT), *args],
            capture_output=True, text=True, env=env or self.env, timeout=60,
        )

    def argv_seen(self) -> str:
        self.assertTrue(self.log.is_file(), "fake godot never ran / log missing")
        return self.log.read_text(encoding="utf-8")

    def test_default_window_resolution_is_1280x720(self):
        r = self.run_gshot(str(self.scenario), str(self.tmp / "shots"))
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertRegex(self.argv_seen(), r"--resolution 1280x720\b")

    def test_gshot_size_overrides_window_resolution(self):
        env = dict(self.env, GSHOT_SIZE="640x360")
        r = self.run_gshot(str(self.scenario), str(self.tmp / "shots"), env=env)
        self.assertEqual(r.returncode, 0, r.stderr)
        seen = self.argv_seen()
        self.assertRegex(seen, r"--resolution 640x360\b")
        self.assertNotRegex(seen, r"--resolution 1280x720\b")

    def test_uppercase_gshot_size_accepted(self):
        env = dict(self.env, GSHOT_SIZE="640X360")
        r = self.run_gshot(str(self.scenario), str(self.tmp / "shots"), env=env)
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertRegex(self.argv_seen(), r"--resolution 640X360\b")

    def test_invalid_gshot_size_rejected_before_godot_launches(self):
        # An invalid GSHOT_SIZE must not reach Godot (--resolution would exit 1 with no
        # ERROR line): gshot itself rejects it with ERROR + exit 3. Empty/unset keeps the
        # 1280x720 default.
        for bad in ("bad", "0x720", "1280x", "1280x720x1"):
            env = dict(self.env, GSHOT_SIZE=bad)
            r = self.run_gshot(str(self.scenario), str(self.tmp / "shots"), env=env)
            self.assertEqual(r.returncode, 3, f"GSHOT_SIZE={bad!r}: {r.stdout}{r.stderr}")
            self.assertIn("ERROR", r.stdout + r.stderr, f"GSHOT_SIZE={bad!r}: no ERROR line")
        self.assertFalse(self.log.is_file(), "fake godot must never launch for a bad GSHOT_SIZE")
        env = dict(self.env)
        env.pop("GSHOT_SIZE", None)
        r = self.run_gshot(str(self.scenario), str(self.tmp / "shots"), env=env)
        self.assertEqual(r.returncode, 0, r.stderr)

    def test_driver_rejects_bad_gshot_size_headless(self):
        # Behavioral check of the driver's own GSHOT_SIZE validation: run the real
        # game headless (allowed for unit tests) with a bad size; the driver must
        # print GSHOT ERROR and exit 3 before any scene loads.
        if shutil.which("godot") is None:
            self.skipTest("godot not on PATH")
        sc = self.tmp / "tiny-driver.json"
        sc.write_text('{"scene":"res://game/scenes/main.tscn","steps":[{"wait":0.1}]}', encoding="utf-8")
        # Ambient PATH (not self.env): the fake-godot dir must not shadow the real one.
        env = dict(os.environ, GSHOT_SIZE="bad")
        p = subprocess.run(
            ["godot", "--headless", "--path", str(REPO), "--disable-vsync", "--",
             str(sc), str(self.tmp / "drvout")],
            capture_output=True, text=True, env=env, timeout=120,
        )
        self.assertEqual(p.returncode, 3, p.stdout + p.stderr)
        self.assertIn("GSHOT ERROR", p.stdout + p.stderr)

    def test_driver_forces_content_scale_and_validates_shot_size(self):
        src = DRIVER.read_text(encoding="utf-8")
        # GSHOT_SIZE is parsed with a 1280x720 default ...
        self.assertRegex(src, r'GSHOT_SIZE')
        self.assertIn('"1280x720"', src)
        # ... and forced on the root content scale before scenes load (perf_probe pattern).
        self.assertIn("Window.CONTENT_SCALE_MODE_VIEWPORT", src)
        self.assertIn("Window.CONTENT_SCALE_ASPECT_IGNORE", src)
        self.assertRegex(src, r"content_scale_size\s*=\s*_shot_size")
        # ... and a mismatch fails with ERROR + exit 3 instead of saving silently.
        self.assertRegex(src, r"got != _shot_size")
        self.assertRegex(src, r"GSHOT_SIZE\)")  # error message names the env var


if __name__ == "__main__":
    unittest.main()