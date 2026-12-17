#!/usr/bin/env python3
"""Tests for tools/playtest-notes (the orchestrator-side CLI).

Runs the CLI via subprocess against a temp copy of the fixture notes
(TENKARA_NOTES_DIR), per docs/design/2026-12-16-playtest-notes.md.
"""

import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent.parent
TOOL = REPO / "tools" / "playtest-notes"
FIXTURES = Path(__file__).resolve().parent / "fixtures" / "playtest-notes"
ID_NEW = "2026-12-16_140512"
ID_OTHER = "2026-12-16_141003"


class PlaytestNotesToolTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="tenkara-notes-"))
        self.notes = self.tmp / "notes"
        shutil.copytree(FIXTURES, self.notes)
        self.env = dict(os.environ, TENKARA_NOTES_DIR=str(self.notes))

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_tool(self, *args: str) -> subprocess.CompletedProcess:
        return subprocess.run(
            [sys.executable, str(TOOL), *args],
            capture_output=True, text=True, env=self.env, timeout=60,
        )

    def read_note(self, nid: str) -> dict:
        return json.loads((self.notes / f"{nid}.json").read_text(encoding="utf-8"))

    def test_list_shows_only_status_new(self):
        r = self.run_tool("list")
        self.assertEqual(r.returncode, 0, r.stderr)
        lines = [ln for ln in r.stdout.splitlines() if ln.strip()]
        listed_ids = [ln.split()[0] for ln in lines]
        self.assertIn(ID_NEW, listed_ids)
        self.assertIn(ID_OTHER, listed_ids)
        # Once one note is marked it must drop out of the list.
        mark = self.run_tool("mark", ID_NEW, "triaged")
        self.assertEqual(mark.returncode, 0, mark.stderr)
        r2 = self.run_tool("list")
        self.assertEqual(r2.returncode, 0, r2.stderr)
        listed_ids2 = [ln.split()[0] for ln in r2.stdout.splitlines() if ln.strip()]
        self.assertNotIn(ID_NEW, listed_ids2)
        self.assertIn(ID_OTHER, listed_ids2)
        # The listed line carries area + first line of the note.
        other_line = next(ln for ln in r2.stdout.splitlines() if ln.startswith(ID_OTHER))
        self.assertIn("town", other_line)
        self.assertIn("flicker", other_line)

    def test_mark_changes_status_and_is_idempotent(self):
        r = self.run_tool("mark", ID_NEW, "queued", "job-42")
        self.assertEqual(r.returncode, 0, r.stderr)
        doc = self.read_note(ID_NEW)
        self.assertEqual(doc["status"], "queued")
        self.assertEqual(doc["job"], "job-42")
        # Running it again leaves the note in the same state (idempotent).
        before = (self.notes / f"{ID_NEW}.json").read_text(encoding="utf-8")
        r2 = self.run_tool("mark", ID_NEW, "queued", "job-42")
        self.assertEqual(r2.returncode, 0, r2.stderr)
        self.assertEqual(before, (self.notes / f"{ID_NEW}.json").read_text(encoding="utf-8"))
        self.assertEqual(self.read_note(ID_NEW)["status"], "queued")
        # dup carries the target id.
        r3 = self.run_tool("mark", ID_OTHER, "dup", ID_NEW)
        self.assertEqual(r3.returncode, 0, r3.stderr)
        doc2 = self.read_note(ID_OTHER)
        self.assertEqual(doc2["status"], "dup")
        self.assertEqual(doc2["dup_of"], ID_NEW)

    def test_mark_arg_errors(self):
        # mark <id> with no status: usage error, not a crash (no traceback).
        r = self.run_tool("mark", ID_NEW)
        self.assertNotEqual(r.returncode, 0)
        self.assertNotIn("IndexError", r.stderr)
        self.assertIn("usage", (r.stderr + r.stdout).lower())
        # triaged/wontfix reject a stray target argument.
        for status in ("triaged", "wontfix"):
            r2 = self.run_tool("mark", ID_NEW, status, "extra")
            self.assertNotEqual(r2.returncode, 0)
            self.assertNotIn("IndexError", r2.stderr)
        self.assertEqual(self.read_note(ID_NEW)["status"], "new")

    def test_scenario_output_parses_and_contains_teleport_and_clock(self):
        r = self.run_tool("scenario", ID_NEW)
        self.assertEqual(r.returncode, 0, r.stderr)
        path = Path(r.stdout.strip())
        self.assertTrue(path.is_file(), f"scenario not written: {r.stdout!r}")
        sc = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(sc["scene"], "res://game/scenes/stream2.tscn")
        evals = [s["eval"] for s in sc["steps"] if "eval" in s]
        self.assertTrue(any("Clock.set('hour'" in e for e in evals), evals)
        self.assertTrue(any("Clock.set('day'" in e for e in evals), evals)
        self.assertTrue(any("Clock.set('paused', true)" == e for e in evals), evals)
        self.assertTrue(any("Clock.set('season_index'" in e for e in evals), evals)
        self.assertTrue(any('season_id' in e and "autumn" in e for e in evals), evals)
        self.assertTrue(
            any("global_position" in e and "Vector3(" in e for e in evals), evals)
        # Camera position + yaw from the note.
        self.assertTrue(
            any("Camera3D" in e and "global_position" in e for e in evals), evals)
        self.assertTrue(
            any("camera_yaw_rad" in e and "deg_to_rad" in e for e in evals), evals)
        # The shot is named note_<id> exactly once.
        shots = [s["shot"] for s in sc["steps"] if "shot" in s]
        self.assertEqual(shots, [f"note_{ID_NEW}"])

    def test_show_prints_json_and_image_path(self):
        r = self.run_tool("show", ID_NEW)
        self.assertEqual(r.returncode, 0, r.stderr)
        doc = json.loads(r.stdout.split("image:")[0])
        self.assertEqual(doc["area_id"], "stream2")
        self.assertIn(str(self.notes / f"{ID_NEW}.png"), r.stdout)


if __name__ == "__main__":
    unittest.main()