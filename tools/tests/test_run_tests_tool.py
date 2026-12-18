#!/usr/bin/env python3
"""Tests for tools/run-tests save isolation (2026-12-18 save-clobber incident).

tools/run-tests is the thin wrapper around the GDScript unit-test suite: it runs
`godot --headless --path <repo> -s tests/run_tests.gd` with XDG_DATA_HOME set to
a fresh empty temp dir (removed afterwards), so tests can never read or write
the player's real save. It must pass TEST_ONLY / TEST_SKIP through, forward
godot's exit status, and forward godot's stdout/stderr.

These tests run tools/run-tests with a fake `godot` first on PATH that records
$XDG_DATA_HOME (and whether the dir was empty at launch), its argv, the
TEST_ONLY / TEST_SKIP env it received, and writes a marker file under its
XDG_DATA_HOME, then exits with $FAKE_GODOT_EXIT. They never touch the real
~/.local/share/godot app-data dir: a sentinel XDG_DATA_HOME (inside the test's
temp dir) is set in setUp so a run-tests that failed to override ambient XDG
data can never point the fake godot at the real ~/.local/share.

Currently these tests FAIL (tools/run-tests does not exist yet); that is the
point of the job.
"""

import os
import re
import shutil
import subprocess
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
RUN_TESTS = REPO / "tools" / "run-tests"
REAL_USER_DATA = Path.home() / ".local" / "share"

FAKE_GODOT = """#!/usr/bin/env bash
{
  echo "ARGV: $*"
  if [ -z "${XDG_DATA_HOME:-}" ]; then
    echo "XDG_DATA_HOME=UNSET"
  else
    echo "XDG_DATA_HOME=$XDG_DATA_HOME"
    if [ -d "$XDG_DATA_HOME" ]; then
      if [ -z "$(ls -A "$XDG_DATA_HOME" 2>/dev/null)" ]; then
        echo "DATA_DIR_EMPTY: yes"
      else
        echo "DATA_DIR_EMPTY: no"
      fi
    else
      echo "DATA_DIR_EMPTY: missing"
    fi
    # Marker: proves the fake godot really wrote under its data dir; the
    # wrapper must remove that dir after the run. MARKER_WRITTEN is logged
    # only if the redirection actually succeeded, so the cleanup test can
    # tell "written then removed" apart from "never written".
    if echo "written-by-fake-godot" > "$XDG_DATA_HOME/marker-from-fake-godot" 2>/dev/null; then
      echo "MARKER_WRITTEN: yes"
    else
      echo "MARKER_WRITTEN: no"
    fi
  fi
  echo "TEST_ONLY=${TEST_ONLY:-}"
  echo "TEST_SKIP=${TEST_SKIP:-}"
} >> "${FAKE_GODOT_LOG:?}"
# Output forwarding check: these go to the fake godot's REAL stdio (outside
# the log redirect), so a wrapper that swallows or rewrites godot's output
# fails the forwarding assertions.
echo "fake-godot stdout line"
echo "fake-godot stderr line" >&2
exit "${FAKE_GODOT_EXIT:-0}"
"""


class RunTestsToolTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="run-tests-iso-"))
        self.bindir = self.tmp / "bin"
        self.bindir.mkdir()
        fake = self.bindir / "godot"
        fake.write_text(FAKE_GODOT, encoding="utf-8")
        fake.chmod(0o755)
        self.log = self.tmp / "fake-godot.log"
        env = dict(os.environ)
        env["PATH"] = f"{self.bindir}{os.pathsep}{env['PATH']}"
        env["FAKE_GODOT_LOG"] = str(self.log)
        env.pop("TEST_ONLY", None)
        env.pop("TEST_SKIP", None)
        env.pop("FAKE_GODOT_EXIT", None)
        # Sentinel ambient XDG_DATA_HOME: inside the temp dir, never the real
        # tree, and pre-populated with a file so a wrapper that passes the
        # ambient value through cannot also satisfy the "fresh empty dir"
        # check below. run-tests must override it with a fresh temp dir.
        self.sentinel_xdg = self.tmp / "ambient-xdg-data"
        self.sentinel_xdg.mkdir()
        (self.sentinel_xdg / "planted-user-data").write_text("sentinel", encoding="utf-8")
        env["XDG_DATA_HOME"] = str(self.sentinel_xdg)
        self.env = env

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_tool(self, *args: str, env: dict | None = None) -> subprocess.CompletedProcess:
        # cwd is the temp dir on purpose: the wrapper must resolve the repo
        # from its own location, not from the caller's cwd.
        return subprocess.run(
            ["bash", str(RUN_TESTS), *args],
            capture_output=True, text=True, env=env or self.env,
            cwd=str(self.tmp), timeout=120,
        )

    def logged(self) -> str | None:
        if not self.log.is_file():
            return None
        return self.log.read_text(encoding="utf-8")

    def recorded_xdg(self) -> str | None:
        """The XDG_DATA_HOME value the fake godot saw, or None if it never ran."""
        text = self.logged()
        if text is None:
            return None
        m = re.search(r"^XDG_DATA_HOME=(.*)$", text, re.M)
        return m.group(1) if m else None

    def assert_isolated(self, seen: str | None) -> None:
        self.assertIsNotNone(seen, "fake godot never ran / log missing")
        self.assertNotEqual(seen, "UNSET", "run-tests must set XDG_DATA_HOME for godot")
        self.assertNotEqual(seen, str(self.sentinel_xdg),
                            "run-tests must override the ambient XDG_DATA_HOME, not pass it through")
        seen_path = Path(seen)
        try:
            seen_path.relative_to(REAL_USER_DATA)
            self.fail(
                f"run-tests data dir {seen_path} must not live inside the real "
                f"{REAL_USER_DATA} tree")
        except ValueError:
            pass  # not inside the real tree: good

    def test_data_home_is_isolated_and_fresh_empty(self):
        r = self.run_tool()
        self.assertEqual(r.returncode, 0, r.stderr)
        seen = self.recorded_xdg()
        self.assert_isolated(seen)
        text = self.logged()
        self.assertIn("DATA_DIR_EMPTY: yes", text,
                      "run-tests must hand godot a FRESH EMPTY XDG_DATA_HOME, "
                      "so tests cannot read or write the player's real save")
        self.assertIn("--headless", text, "run-tests must run godot headless")
        argv_line = next((ln for ln in text.splitlines() if ln.startswith("ARGV: ")), None)
        self.assertIsNotNone(argv_line, "fake godot logged no ARGV line")
        argv = argv_line[len("ARGV: "):]
        self.assertRegex(
            argv,
            rf"(?:^|\s)--path\s+{re.escape(str(REPO))}(?:\s|$)",
            "run-tests must pass --path <repo> (the resolved repo root) to "
            f"godot, not '.' or the caller's cwd; got argv: {argv!r}")
        self.assertRegex(
            argv,
            r"(?:^|\s)-s\s+tests/run_tests\.gd(?:\s|$)",
            "run-tests must run the GDScript suite via '-s tests/run_tests.gd'; "
            f"got argv: {argv!r}")

    def test_data_dir_and_marker_are_removed_after_run(self):
        r = self.run_tool()
        self.assertEqual(r.returncode, 0, r.stderr)
        seen = self.recorded_xdg()
        self.assert_isolated(seen)
        text = self.logged()
        self.assertIsNotNone(text, "fake godot never ran / log missing")
        self.assertIn("MARKER_WRITTEN: yes", text,
                      "the fake godot must have actually written the marker "
                      "file (data dir present and writable) before the "
                      "cleanup assertions below are meaningful")
        marker = Path(seen) / "marker-from-fake-godot"
        self.assertFalse(marker.exists(),
                         "the marker file the fake godot wrote under its "
                         "XDG_DATA_HOME must be gone after the run")
        self.assertFalse(Path(seen).exists(),
                         "the fresh XDG_DATA_HOME temp dir must be removed "
                         "after the run, not left behind")

    def test_test_only_and_test_skip_are_passed_through(self):
        env = dict(self.env, TEST_ONLY="test_x.gd", TEST_SKIP="test_y.gd")
        r = self.run_tool(env=env)
        self.assertEqual(r.returncode, 0, r.stderr)
        text = self.logged()
        self.assertIsNotNone(text, "fake godot never ran")
        self.assertIn("TEST_ONLY=test_x.gd", text,
                      "TEST_ONLY must reach godot so scoped runs work")
        self.assertIn("TEST_SKIP=test_y.gd", text,
                      "TEST_SKIP must reach godot so scoped runs work")

    def test_exit_status_and_output_are_forwarded(self):
        env = dict(self.env, FAKE_GODOT_EXIT="7")
        r = self.run_tool(env=env)
        self.assertEqual(r.returncode, 7,
                         f"run-tests must forward godot's exit status "
                         f"(got {r.returncode}, want 7); stderr: {r.stderr}")
        self.assertIn("fake-godot stdout line", r.stdout,
                      "godot's stdout must be forwarded")
        self.assertIn("fake-godot stderr line", r.stderr,
                      "godot's stderr must be forwarded")

    def test_nonzero_exit_still_cleans_data_dir(self):
        env = dict(self.env, FAKE_GODOT_EXIT="3")
        r = self.run_tool(env=env)
        self.assertEqual(r.returncode, 3, r.stderr)
        seen = self.recorded_xdg()
        self.assert_isolated(seen)
        self.assertFalse(Path(seen).exists(),
                         "the temp data dir must be removed even when godot "
                         "exits non-zero, so no real save dir can linger")


if __name__ == "__main__":
    unittest.main()
