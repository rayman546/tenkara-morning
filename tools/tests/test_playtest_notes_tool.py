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
        # queued/dup reject extra trailing arguments (and leave the note untouched).
        for status, target in (("queued", "job-9"), ("dup", ID_OTHER)):
            r3 = self.run_tool("mark", ID_NEW, status, target, "extra")
            self.assertNotEqual(r3.returncode, 0)
            self.assertNotIn("IndexError", r3.stderr)
        self.assertEqual(self.read_note(ID_NEW)["status"], "new")

    def test_scenario_output_parses_and_contains_teleport_and_clock(self):
        r = self.run_tool("scenario", ID_NEW)
        self.assertEqual(r.returncode, 0, r.stderr)
        path = Path(r.stdout.strip())
        self.assertTrue(path.is_file(), f"scenario not written: {r.stdout!r}")
        sc = json.loads(path.read_text(encoding="utf-8"))
        self.assertEqual(sc["scene"], "res://game/scenes/stream2.tscn")
        steps = sc["steps"]
        evals = [s["eval"] for s in steps if "eval" in s]
        self.assertTrue(any("Clock.set('hour'" in e for e in evals), evals)
        self.assertTrue(any("Clock.set('day'" in e for e in evals), evals)
        self.assertTrue(any("Clock.set('paused', true)" == e for e in evals), evals)
        self.assertTrue(any("Clock.set('season_index'" in e for e in evals), evals)
        # Teleport present.
        self.assertTrue(
            any("global_position" in e and "Vector3(" in e for e in evals), evals)
        # Semantic ordering checks (the old string-only checks let ineffective
        # camera steps through): index of the first step matching a predicate.
        def idx(pred: object) -> int:
            hits = [i for i, s in enumerate(steps) if "eval" in s and pred(s["eval"])]
            self.assertTrue(hits, f"no eval matches {pred}: {evals}")
            return hits[0]

        wait_idx = [i for i, s in enumerate(steps) if "wait" in s]
        self.assertTrue(wait_idx)
        last_wait = wait_idx[-1]

        # The area camera must be frozen after the wait and before the camera
        # is placed, or AreaBase._process lerps it back. Node has no 'paused'
        # property (only SceneTree does), so the ONLY valid freeze call on the
        # area root is set_process(false); a set('paused', ...) eval would
        # silently do nothing and must not pass.
        freeze_idx = idx(lambda e: e == "Stream2.set_process(false)")
        self.assertGreater(freeze_idx, last_wait)
        self.assertFalse(
            any("set('paused'" in e and e.startswith("Stream2.") for e in evals),
            evals)

        # Camera position + yaw from the note.
        cam_idx = idx(lambda e: "Camera3D" in e and "global_position" in e)
        self.assertGreater(cam_idx, freeze_idx, "camera placed before the area freeze")
        yaw_idx = idx(lambda e: "camera_yaw_rad" in e and "deg_to_rad" in e)
        self.assertGreater(yaw_idx, freeze_idx)
        # The camera is aimed at the angler once (AreaBase does it per frame).
        self.assertTrue(any("Camera3D" in e and "look_at" in e for e in evals), evals)

        # Facing: yaw must be applied first (or the facing refreshed with the
        # new yaw afterwards), because set_facing derives the sprite direction
        # from camera_yaw_rad.
        facing_idx = idx(lambda e: "set_facing(Vector2(" in e)
        self.assertLess(yaw_idx, facing_idx)
        self.assertTrue(
            any("refresh_facing_for_camera" in e for e in evals), evals)

        # The season must actually reach the palette: setting Clock.season_id
        # alone never emits season_changed, so an explicit emit must follow it.
        season_idx = idx(lambda e: "season_id" in e and "autumn" in e)
        emit_idx = idx(lambda e: "season_changed" in e and "autumn" in e)
        self.assertGreater(emit_idx, season_idx)

        # The shot is named note_<id> exactly once.
        shots = [s["shot"] for s in steps if "shot" in s]
        self.assertEqual(shots, [f"note_{ID_NEW}"])

    def test_show_prints_json_and_image_path(self):
        r = self.run_tool("show", ID_NEW)
        self.assertEqual(r.returncode, 0, r.stderr)
        doc = json.loads(r.stdout.split("image:")[0])
        self.assertEqual(doc["area_id"], "stream2")
        self.assertIn(str(self.notes / f"{ID_NEW}.png"), r.stdout)

    def test_scenario_reads_saved_camera_schema(self):
        # Fixtures use the schema DevNotes actually saves (top-level
        # camera_position + camera_yaw in radians); the repro scenario must
        # place the camera from those fields, not skip it.
        r = self.run_tool("scenario", ID_NEW)
        self.assertEqual(r.returncode, 0, r.stderr)
        steps = json.loads(Path(r.stdout.strip()).read_text(encoding="utf-8"))["steps"]
        evals = [s["eval"] for s in steps if "eval" in s]
        self.assertTrue(
            any("Camera3D" in e and "global_position" in e and "Vector3(-2.5, 6.4, 12.45)" in e
                for e in evals), evals)
        self.assertTrue(any("camera_yaw_rad" in e and "deg_to_rad" in e for e in evals), evals)

    def test_scenario_still_reads_old_camera_shape(self):
        # The old {"camera": {"position", "yaw_deg"}} shape must keep working.
        old = "2026-12-16_140512_oldcam"
        doc = json.loads((self.notes / f"{ID_NEW}.json").read_text(encoding="utf-8"))
        doc.pop("camera_position", None)
        doc.pop("camera_yaw", None)
        doc["camera"] = {"position": [1.0, 2.0, 3.0], "yaw_deg": 45.0}
        (self.notes / f"{old}.json").write_text(json.dumps(doc), encoding="utf-8")
        r = self.run_tool("scenario", old)
        self.assertEqual(r.returncode, 0, r.stderr)
        steps = json.loads(Path(r.stdout.strip()).read_text(encoding="utf-8"))["steps"]
        evals = [s["eval"] for s in steps if "eval" in s]
        self.assertTrue(
            any("Camera3D" in e and "Vector3(1.0, 2.0, 3.0)" in e for e in evals), evals)
        self.assertTrue(any("camera_yaw_rad" in e and "deg_to_rad(45.0)" in e for e in evals), evals)


class PlaytestNotesResolveTest(unittest.TestCase):
    """tools/playtest-notes must find the notes dir the way dev_notes.gd does,
    from a tm-crew worktree: <tmp>/vibes/tm-crew/_integration -> the game's
    <tmp>/vibes/tenkara-reference/playtest-notes, not tm-crew's own sibling."""

    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="tenkara-resolve-"))
        self.repo = self.tmp / "vibes" / "tm-crew" / "_integration"
        (self.repo / "tools").mkdir(parents=True)
        shutil.copy2(TOOL, self.repo / "tools" / "playtest-notes")
        self.notes = self.tmp / "vibes" / "tenkara-reference" / "playtest-notes"

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_tool(self, *args: str) -> subprocess.CompletedProcess:
        env = {k: v for k, v in os.environ.items() if k != "TENKARA_NOTES_DIR"}
        return subprocess.run(
            [sys.executable, str(self.repo / "tools" / "playtest-notes"), *args],
            capture_output=True, text=True, env=env, timeout=60,
        )

    def test_worktree_resolves_sibling_notes_dir(self):
        # The notes dir exists one level above the worktree root (the game's
        # save location), while the repo-sibling default (tm-crew/tenkara-
        # reference/playtest-notes) does not.
        self.notes.mkdir(parents=True)
        (self.notes / "2026-12-17_101112.json").write_text(
            json.dumps({"note": "hi from the worktree", "status": "new", "area_id": "stream2"}),
            encoding="utf-8",
        )
        r = self.run_tool("notes-dir")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(Path(r.stdout.strip()), self.notes)
        # And the note actually shows up in list from the worktree.
        r2 = self.run_tool("list")
        self.assertEqual(r2.returncode, 0, r2.stderr)
        self.assertIn("2026-12-17_101112", r2.stdout)

    def test_missing_dir_falls_back_to_repo_sibling_default(self):
        # Nothing exists anywhere: the default is the repo-sibling candidate
        # (vibes/tenkara-reference/playtest-notes), never tm-crew's own path.
        r = self.run_tool("notes-dir")
        self.assertEqual(r.returncode, 0, r.stderr)
        self.assertEqual(Path(r.stdout.strip()), self.tmp / "vibes" / "tenkara-reference" / "playtest-notes")


if __name__ == "__main__":
    unittest.main()
