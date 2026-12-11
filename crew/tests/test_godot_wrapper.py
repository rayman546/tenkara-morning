"""crew/bin/godot: the Godot that crew agents get, under a time limit (no AI involved; runs the real script)."""
import os
import stat
import subprocess
import tempfile
import time
import unittest
from pathlib import Path

WRAPPER = Path(__file__).resolve().parents[1] / "bin" / "godot"


class TestGodotWrapper(unittest.TestCase):
    def setUp(self):
        self.d = Path(tempfile.mkdtemp())
        self.real = self.d / "realbin"
        self.real.mkdir()

    def fake_godot(self, body):
        g = self.real / "godot"
        g.write_text("#!/bin/sh\n" + body + "\n")
        g.chmod(g.stat().st_mode | stat.S_IEXEC)

    def run_wrapper(self, *args, **env):
        # the wrapper's own folder comes first on PATH, as run_pi puts it: it must skip itself
        path = f"{WRAPPER.parent}:{self.real}:{os.environ['PATH']}"
        e = {k: v for k, v in os.environ.items() if not k.startswith(("CREW_", "GSHOT_"))}
        e.update(PATH=path, **env)
        return subprocess.run(["godot", *args], env=e, capture_output=True, text=True, timeout=60)

    def test_hang_is_cut_off_with_a_reason(self):
        self.fake_godot("sleep 60")
        t = time.time()
        r = self.run_wrapper("--headless", "-s", "probe.gd", CREW_CMD_LIMIT_S="1")
        self.assertLess(time.time() - t, 20)
        self.assertEqual(r.returncode, 124)
        self.assertIn("quit()", r.stderr)

    def test_passes_args_and_exit_code(self):
        self.fake_godot(f'echo "$@" > {self.d}/args; exit 3')
        r = self.run_wrapper("--headless", "--path", ".", "-s", "a b.gd")
        self.assertEqual((self.d / "args").read_text().strip(), "--headless --path . -s a b.gd")
        self.assertEqual(r.returncode, 3)

    def test_limit_follows_role_and_covers_long_gshot(self):
        self.fake_godot(f"echo $CREW_GODOT_LIMIT_S >> {self.d}/limit")
        self.run_wrapper("-x", CREW_CMD_LIMIT_S="240")
        self.run_wrapper("-x")
        self.run_wrapper("-x", CREW_CMD_LIMIT_S="240", GSHOT_TIMEOUT="1200")
        self.run_wrapper("-x", CREW_CMD_LIMIT_S="240", CREW_AGENT_GODOT_TIMEOUT="30")
        self.assertEqual((self.d / "limit").read_text().split(), ["240", "600", "1260", "30"])


if __name__ == "__main__":
    unittest.main()
