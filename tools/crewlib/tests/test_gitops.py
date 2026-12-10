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

    def test_changed_files_includes_untracked(self):
        gitops.ensure_worktree(self.repo, self.wt, "crew/m1/j1", "main")
        (self.wt / "a.gd").write_text("two\n")
        (self.wt / "new.gd").write_text("n\n")
        (self.wt / "x.log").write_text("ignored\n")
        self.assertEqual(sorted(gitops.changed_files(self.wt, "main")), ["a.gd", "new.gd"])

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


if __name__ == "__main__":
    unittest.main()
