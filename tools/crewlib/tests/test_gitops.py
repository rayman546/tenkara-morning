import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from crewlib import gitops  # noqa: E402
from crewlib.jobs import Job  # noqa: E402


def git(cwd, *a):
    return subprocess.run(["git", *a], cwd=cwd, check=True, capture_output=True, text=True).stdout.strip()


class TestGitops(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        base = Path(self.tmp.name)
        self.repo = base / "repo"
        self.repo.mkdir()
        git(self.repo, "init", "-q", "-b", "main")
        git(self.repo, "config", "user.email", "t@t")
        git(self.repo, "config", "user.name", "t")
        (self.repo / "a.gd").write_text("one\n")
        (self.repo / ".gitignore").write_text("*.log\n")
        git(self.repo, "add", ".")
        git(self.repo, "commit", "-qm", "init")
        self.crew_root = base / "tm-crew"
        self.wt = self.crew_root / "tomato"

    def tearDown(self):
        self.tmp.cleanup()

    def job(self, owns=("a.gd",)):
        return Job(id="j1", title="Do a", size="S", owns=list(owns), brief="b", checks=["true"])

    def test_worktree_fresh_branch(self):
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "main")
        self.assertEqual(git(self.wt, "branch", "--show-current"), "crew/m1/j1")
        (self.wt / "junk.txt").write_text("x")
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j2", "main")
        self.assertEqual(git(self.wt, "branch", "--show-current"), "crew/m1/j2")
        self.assertFalse((self.wt / "junk.txt").exists())

    def test_branch_moves_between_worktrees(self):
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "main")
        other = self.crew_root / "msi"
        gitops.ensure_worktree(self.repo, other, "crew/m1/j1", "main")
        self.assertEqual(git(other, "branch", "--show-current"), "crew/m1/j1")
        self.assertEqual(git(self.wt, "branch", "--show-current"), "")

    def test_changed_files_includes_untracked(self):
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "main")
        (self.wt / "a.gd").write_text("two\n")
        (self.wt / "new.gd").write_text("n\n")
        (self.wt / "x.log").write_text("ignored\n")
        self.assertEqual(sorted(gitops.changed_files(self.wt, "main")), ["a.gd", "new.gd"])

    def test_scratch_folder_ignored_and_never_committed(self):
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "main")
        (self.wt / "a.gd").write_text("changed\n")
        (self.wt / ".crew-scratch").mkdir()
        (self.wt / ".crew-scratch" / "apicheck.gd").write_text("extends SceneTree\n")
        (self.wt / ".crew-scratch" / "apicheck.gd.uid").write_text("uid://z\n")
        self.assertEqual(gitops.changed_files(self.wt, "main"), ["a.gd"])

    def test_review_diff_shows_only_the_jobs_changes(self):
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "main")
        (self.wt / "a.gd").write_text("changed\n")
        (self.wt / "new.gd").write_text("brand new\n")
        (self.wt / ".crew-scratch").mkdir()
        (self.wt / ".crew-scratch" / "backup.gd").write_text("scratch copy\n")
        (self.wt / "other.gd.uid").write_text("uid://x\n")
        d = gitops.diff_text(self.wt, "main")
        self.assertIn("changed", d)
        self.assertIn("brand new", d)
        self.assertNotIn("scratch copy", d)
        self.assertNotIn("other.gd.uid", d)
        status = git(self.wt, "status", "--short")
        self.assertNotIn("A .crew-scratch", status)  # never staged, not even as intent-to-add

    def test_owning_a_script_owns_its_uid(self):
        self.assertEqual(gitops.ownership_violations(["tests/t.gd", "tests/t.gd.uid"], ["tests/t.gd"]), [])
        self.assertEqual(gitops.ownership_violations(["game/a.gd.uid"], ["game/b.gd"]), ["game/a.gd.uid"])
        self.assertEqual(gitops.ownership_violations(["game/x/a.gd", "game/x/a.gd.uid"], ["game/x/**"]), [])

    def test_stray_uid_files_ignored(self):
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "main")
        (self.wt / "other.gd.uid").write_text("uid://x\n")
        (self.wt / "a.gd").write_text("two\n")
        (self.wt / "a.gd.uid").write_text("uid://y\n")
        self.assertEqual(gitops.changed_files(self.wt, "main"), ["a.gd", "a.gd.uid"])
        gitops.commit_job(self.wt, self.job(), "tomato")
        self.assertNotIn("other.gd.uid", git(self.wt, "show", "--name-only", "--format=", "HEAD"))

    def test_python_cache_ignored(self):
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "main")
        (self.wt / "tests" / "__pycache__").mkdir(parents=True)
        (self.wt / "tests" / "__pycache__" / "t.cpython-314.pyc").write_bytes(b"x")
        (self.wt / "a.gd").write_text("two\n")
        self.assertEqual(gitops.changed_files(self.wt, "main"), ["a.gd"])

    def test_ownership_violation_detected(self):
        self.assertEqual(gitops.ownership_violations(["a.gd", "tests/x.gd"], ["a.gd"]), ["tests/x.gd"])

    def test_glob_owns(self):
        self.assertEqual(gitops.ownership_violations(["game/scripts/a/b.gd"], ["game/scripts/**"]), [])
        self.assertEqual(gitops.ownership_violations(["game/x.gd"], ["game/scripts/**"]), ["game/x.gd"])

    def test_empty_diff_is_failure(self):
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "main")
        self.assertEqual(gitops.changed_files(self.wt, "main"), [])
        self.assertEqual(gitops.diff_problems([], ["a.gd"]), ["no changes"])

    def test_commit_and_merge_clean(self):
        integ = gitops.ensure_integration(self.repo, "m1", self.crew_root)
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "crew/m1/integration")
        (self.wt / "a.gd").write_text("two\n")
        sha = gitops.commit_job(self.wt, self.job(), "tomato")
        msg = git(self.wt, "log", "-1", "--format=%B")
        self.assertIn("crew(tomato): Do a", msg)
        self.assertIn("Crew-Job: j1", msg)
        self.assertTrue(sha)
        self.assertEqual(gitops.merge_into_integration(self.repo, "m1", "crew/m1/j1", self.crew_root), "merged")
        self.assertEqual((integ / "a.gd").read_text(), "two\n")

    def test_merge_conflict_aborts(self):
        integ = gitops.ensure_integration(self.repo, "m1", self.crew_root)
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "crew/m1/integration")
        (self.wt / "a.gd").write_text("mine\n")
        gitops.commit_job(self.wt, self.job(), "tomato")
        (integ / "a.gd").write_text("theirs\n")
        git(integ, "commit", "-qam", "other")
        self.assertEqual(gitops.merge_into_integration(self.repo, "m1", "crew/m1/j1", self.crew_root), "conflict")
        self.assertEqual(git(integ, "status", "--porcelain"), "")

    def test_prepare_godot_imports_once(self):
        import os, stat
        fake = Path(self.tmp.name) / "fake-godot"
        log = Path(self.tmp.name) / "calls"
        fake.write_text(f"#!/bin/sh\necho \"$@\" >> {log}\nmkdir -p .godot/imported\n")
        fake.chmod(fake.stat().st_mode | stat.S_IEXEC)
        os.environ["CREW_GODOT_BIN"] = str(fake)
        try:
            gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "main")
            gitops.prepare_godot(self.wt)
            gitops.prepare_godot(self.wt)
        finally:
            del os.environ["CREW_GODOT_BIN"]
        self.assertEqual(log.read_text().count("--import"), 1)

    def test_prepare_godot_copies_main_import_settings(self):
        # *.import is gitignored, so a fresh worktree would regenerate defaults (amb_*.wav lost loop_mode=2)
        import os, stat
        fake = Path(self.tmp.name) / "fake-godot"
        log = Path(self.tmp.name) / "calls"
        fake.write_text(f"#!/bin/sh\necho \"$@\" >> {log}\nmkdir -p .godot/imported\n")
        fake.chmod(fake.stat().st_mode | stat.S_IEXEC)
        (self.repo / "audio").mkdir()
        (self.repo / "audio" / "amb.wav").write_text("RIFF\n")
        git(self.repo, "add", "audio/amb.wav")
        git(self.repo, "commit", "-qm", "sound")
        (self.repo / "audio" / "amb.wav.import").write_text("edit/loop_mode=2\n")  # untracked, like *.import
        (self.repo / ".godot").mkdir()
        (self.repo / ".godot" / "x.import").write_text("cache, not settings\n")
        os.environ["CREW_GODOT_BIN"] = str(fake)
        try:
            gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "main")
            gitops.prepare_godot(self.wt, self.repo)
            self.assertEqual((self.wt / "audio" / "amb.wav.import").read_text(), "edit/loop_mode=2\n")
            self.assertFalse((self.wt / ".godot" / "x.import").exists())
            gitops.prepare_godot(self.wt, self.repo)  # nothing changed: no second import
            self.assertEqual(log.read_text().count("--import"), 1)
            (self.wt / "audio" / "amb.wav.import").write_text("edit/loop_mode=0\n")  # an old worktree's defaults
            gitops.prepare_godot(self.wt, self.repo)
        finally:
            del os.environ["CREW_GODOT_BIN"]
        self.assertEqual((self.wt / "audio" / "amb.wav.import").read_text(), "edit/loop_mode=2\n")
        self.assertEqual(log.read_text().count("--import"), 2)  # settings changed: re-import


if __name__ == "__main__":
    unittest.main()
