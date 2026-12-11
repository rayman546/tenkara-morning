"""crew/setup.sh: per-worktree Godot import cache, using the main checkout's import settings."""
import os
import stat
import subprocess
import tempfile
import unittest
from pathlib import Path

SETUP = Path(__file__).resolve().parents[1] / "setup.sh"


class TestSetup(unittest.TestCase):
    def setUp(self):
        self.d = Path(tempfile.mkdtemp())
        self.repo, self.wt = self.d / "repo", self.d / "wt"
        for p in (self.repo / "audio", self.wt / "audio", self.repo / ".godot"):
            p.mkdir(parents=True)
        self.log = self.d / "log"
        fake = self.d / "bin" / "godot"
        fake.parent.mkdir()
        fake.write_text(f"#!/bin/sh\necho \"$@\" >> {self.log}\nmkdir -p .godot/imported\n")
        fake.chmod(fake.stat().st_mode | stat.S_IEXEC)
        self.env = dict(os.environ, PATH=f"{fake.parent}:{os.environ['PATH']}", CREW_REPO=str(self.repo))

    def setup_run(self):
        r = subprocess.run(["bash", str(SETUP)], cwd=self.wt, env=self.env, capture_output=True, text=True, timeout=60)
        self.assertEqual(r.returncode, 0, r.stderr)

    def imports(self):
        return self.log.read_text().count("--import") if self.log.exists() else 0

    def test_imports_once(self):
        self.setup_run()
        self.setup_run()
        self.assertEqual(self.imports(), 1)

    def test_copies_main_import_settings_and_reimports_on_change(self):
        # *.import is gitignored, so a fresh worktree would regenerate defaults (amb_*.wav lost loop_mode=2)
        (self.repo / "audio" / "amb.wav.import").write_text("edit/loop_mode=2\n")
        (self.repo / ".godot" / "x.import").write_text("cache, not settings\n")
        self.setup_run()
        self.assertEqual((self.wt / "audio" / "amb.wav.import").read_text(), "edit/loop_mode=2\n")
        self.assertFalse((self.wt / ".godot" / "x.import").exists())
        self.setup_run()  # nothing changed: no second import
        self.assertEqual(self.imports(), 1)
        (self.wt / "audio" / "amb.wav.import").write_text("edit/loop_mode=0\n")  # an old worktree's defaults
        self.setup_run()
        self.assertEqual(self.imports(), 2)
        self.assertEqual((self.wt / "audio" / "amb.wav.import").read_text(), "edit/loop_mode=2\n")


if __name__ == "__main__":
    unittest.main()
