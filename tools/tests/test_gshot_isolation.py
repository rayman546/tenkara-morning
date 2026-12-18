#!/usr/bin/env python3
"""Tests for tools/gshot save isolation (2026-12-18 save-clobber incident).

A gshot scenario that pressed Space/Continue on the title and then traveled
autosaved over the player's real save, because gshot ran Godot with the user's
real app data dir. Rule: gshot (scenario AND --autoplay paths) must run Godot
with XDG_DATA_HOME pointing at a gshot-only data dir — $GSHOT_DATA_HOME when
set, else <repo>/.gshot-data — and delete every save_*.json under it before
launching, so each run starts with no save. There is NO opt-out to the real
data dir.

These tests run tools/gshot with a fake `godot` first on PATH that records
$XDG_DATA_HOME (and whether any save_*.json was present at launch) and exits 0.
They never touch the real ~/.local/share/godot app-data dir: if XDG_DATA_HOME
is unset the fake godot does not go looking for anything.

Currently these tests FAIL (tools/gshot does not isolate yet); that is the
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
GSHOT = REPO / "tools" / "gshot"
REAL_USER_DATA = Path.home() / ".local" / "share"

FAKE_GODOT = """#!/usr/bin/env bash
{
  if [ -z "${XDG_DATA_HOME:-}" ]; then
    echo "XDG_DATA_HOME=UNSET"
  else
    echo "XDG_DATA_HOME=$XDG_DATA_HOME"
  fi
  echo "ARGV: $*"
  if [ -n "${XDG_DATA_HOME:-}" ] && [ -d "$XDG_DATA_HOME" ]; then
    # Godot's real user:// path is nested: $XDG_DATA_HOME/godot/app_userdata/<game>/save_*.json.
    # Detect saves anywhere under the data dir, not just at the top level.
    while IFS= read -r f; do
      echo "SAVE_AT_LAUNCH: $f"
    done < <(find "$XDG_DATA_HOME" -name 'save_*.json' -type f 2>/dev/null)
  fi
} >> "${FAKE_GODOT_LOG:?}"
exit 0
"""

APP_USERDATA = Path("godot") / "app_userdata" / "Tenkara Morning"


class GshotIsolationTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="gshot-iso-"))
        self.bindir = self.tmp / "bin"
        self.bindir.mkdir()
        fake = self.bindir / "godot"
        fake.write_text(FAKE_GODOT, encoding="utf-8")
        fake.chmod(0o755)
        self.log = self.tmp / "fake-godot.log"
        env = dict(os.environ)
        env["PATH"] = f"{self.bindir}{os.pathsep}{env['PATH']}"
        env["FAKE_GODOT_LOG"] = str(self.log)
        env.pop("GSHOT_DATA_HOME", None)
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

    def recorded(self) -> str | None:
        """The XDG_DATA_HOME value the fake godot saw, or None if it never ran."""
        if not self.log.is_file():
            return None
        m = re.search(r"^XDG_DATA_HOME=(.*)$", self.log.read_text(encoding="utf-8"), re.M)
        return m.group(1) if m else None

    def saves_seen_at_launch(self) -> list[str]:
        if not self.log.is_file():
            return []
        return re.findall(r"^SAVE_AT_LAUNCH: (\S+)$", self.log.read_text(encoding="utf-8"), re.M)

    def assert_isolated(self, seen: str | None) -> None:
        self.assertIsNotNone(seen, "fake godot never ran / log missing")
        self.assertNotEqual(seen, "UNSET", "gshot must set XDG_DATA_HOME for godot")
        seen_path = Path(seen)
        try:
            seen_path.relative_to(REAL_USER_DATA)
            self.fail(
                f"gshot data dir {seen_path} must not live inside the real "
                f"{REAL_USER_DATA} tree")
        except ValueError:
            pass  # not inside the real tree: good

    def test_scenario_run_defaults_to_repo_gshot_data_dir(self):
        r = self.run_gshot(str(self.scenario), str(self.tmp / "shots"))
        self.assertEqual(r.returncode, 0, r.stderr)
        seen = self.recorded()
        self.assert_isolated(seen)
        self.assertEqual(
            Path(seen), REPO / ".gshot-data",
            "default gshot data dir must be <repo>/.gshot-data",
        )

    def test_gshot_data_home_override_is_honored(self):
        override = self.tmp / "override-data"
        planted = override / APP_USERDATA / "save_0.json"
        planted.parent.mkdir(parents=True)
        planted.write_text('{"planted": true}', encoding="utf-8")
        cache = override / "godot" / "shader_cache" / "bin"
        cache.mkdir(parents=True)
        (cache / "shader.bin").write_bytes(b"\x00shader-cache\x00")
        env = dict(self.env, GSHOT_DATA_HOME=str(override))
        r = self.run_gshot(str(self.scenario), str(self.tmp / "shots"), env=env)
        self.assertEqual(r.returncode, 0, r.stderr)
        seen = self.recorded()
        self.assert_isolated(seen)
        self.assertEqual(Path(seen), override, "GSHOT_DATA_HOME must be used verbatim")
        # The planted save (at Godot's real nested user:// path) must be gone
        # before godot launches, and gone on disk after the run.
        self.assertEqual(self.saves_seen_at_launch(), [],
                         "planted save must be deleted before launch")
        self.assertFalse(planted.exists(), "planted save must be deleted")
        # A non-save cache file must survive: gshot wipes saves, not the dir.
        self.assertTrue(cache.exists(), "shader cache must survive between runs")

    def test_planted_save_in_default_dir_is_removed_before_launch(self):
        data = REPO / ".gshot-data"
        save = data / APP_USERDATA / "save_0.json"
        save.parent.mkdir(parents=True, exist_ok=True)
        save.write_text('{"planted": true}', encoding="utf-8")
        try:
            r = self.run_gshot(str(self.scenario), str(self.tmp / "shots"))
            self.assertEqual(r.returncode, 0, r.stderr)
            self.assert_isolated(self.recorded())
            self.assertEqual(
                self.saves_seen_at_launch(), [],
                "gshot must delete save_*.json under the data dir (recursively) "
                "before launching godot",
            )
            self.assertFalse(save.exists(), "planted save must be deleted")
        finally:
            save.unlink(missing_ok=True)

    def test_autoplay_path_is_isolated_and_planted_save_removed(self):
        data = REPO / ".gshot-data"
        save = data / APP_USERDATA / "save_0.json"
        save.parent.mkdir(parents=True, exist_ok=True)
        save.write_text('{"planted": true}', encoding="utf-8")
        try:
            r = self.run_gshot("--autoplay", "pond", "--seed", "1")
            self.assertEqual(r.returncode, 0, r.stderr)
            seen = self.recorded()
            self.assert_isolated(seen)
            self.assertEqual(
                Path(seen), REPO / ".gshot-data",
                "--autoplay must isolate to <repo>/.gshot-data as well",
            )
            self.assertEqual(
                self.saves_seen_at_launch(), [],
                "--autoplay must also delete planted saves before launch",
            )
            self.assertFalse(save.exists(), "planted save must be deleted")
            # The fake godot log shows it really ran the scenario path.
            argv = self.log.read_text(encoding="utf-8")
            self.assertIn("Game.autoplay(", argv)
        finally:
            save.unlink(missing_ok=True)


if __name__ == "__main__":
    unittest.main()