import os
import stat
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

TOOLS = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(TOOLS))
from crewlib.checks import run_checks  # noqa: E402

CREW_CHECK = TOOLS / "crew-check"


class TestRunChecks(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.wt = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def test_all_pass(self):
        r = run_checks(self.wt, ["true", "echo hi"])
        self.assertTrue(r.ok)
        self.assertIsNone(r.failed_cmd)

    def test_stops_at_first_failure(self):
        r = run_checks(self.wt, ["true", "echo boom; exit 3", "touch never"])
        self.assertFalse(r.ok)
        self.assertEqual(r.failed_cmd, "echo boom; exit 3")
        self.assertIn("boom", r.tail)
        self.assertFalse((self.wt / "never").exists())

    def test_runs_in_worktree(self):
        run_checks(self.wt, ["touch here"])
        self.assertTrue((self.wt / "here").exists())

    def test_tail_is_last_80_lines(self):
        r = run_checks(self.wt, ["seq 1 200; exit 1"])
        lines = r.tail.strip().splitlines()
        self.assertEqual(len(lines), 80)
        self.assertEqual(lines[-1], "200")

    def test_timeout_fails(self):
        r = run_checks(self.wt, ["sleep 5"], timeout_s=1)
        self.assertFalse(r.ok)
        self.assertIn("timed out", r.tail)


class TestCrewCheck(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.fake = Path(self.tmp.name) / "fake-gshot"

    def tearDown(self):
        self.tmp.cleanup()

    def fake_gshot(self, out: str, code: int = 0):
        self.fake.write_text(f"#!/bin/sh\ncat <<'EOF'\n{out}\nEOF\nexit {code}\n")
        self.fake.chmod(self.fake.stat().st_mode | stat.S_IEXEC)

    def run_cc(self, *args):
        env = dict(os.environ, CREW_GSHOT_BIN=str(self.fake))
        return subprocess.run([str(CREW_CHECK), *args], env=env, capture_output=True, text=True)

    def test_expect_match(self):
        self.fake_gshot('SHOT /x/1.png\nEVAL {"done": true, "money": 78}')
        self.assertEqual(self.run_cc("gshot", "s.json", "--expect", "done:true").returncode, 0)
        self.assertNotEqual(self.run_cc("gshot", "s.json", "--expect", "done:false").returncode, 0)

    def test_expect_ge(self):
        self.fake_gshot('{"catches": 12, "finished": true}')
        self.assertEqual(self.run_cc("autoplay", "campaign", "--seed", "1", "--expect", "catches:>=10",
                                     "--expect", "finished:true").returncode, 0)
        self.assertNotEqual(self.run_cc("autoplay", "campaign", "--seed", "1", "--expect", "catches:>=20").returncode, 0)

    def test_script_error_fails(self):
        self.fake_gshot('SCRIPT ERROR: bad thing\nEVAL {"done": true}')
        r = self.run_cc("gshot", "s.json", "--expect", "done:true")
        self.assertNotEqual(r.returncode, 0)
        self.assertIn("ERROR", r.stdout + r.stderr)

    def test_gshot_nonzero_fails(self):
        self.fake_gshot('EVAL {"done": true}', code=2)
        self.assertNotEqual(self.run_cc("gshot", "s.json", "--expect", "done:true").returncode, 0)

    def test_no_json_fails(self):
        self.fake_gshot("nothing useful")
        self.assertNotEqual(self.run_cc("gshot", "s.json", "--expect", "done:true").returncode, 0)


if __name__ == "__main__":
    unittest.main()
