"""Git worktrees, ownership checks, commits and merges for crew jobs."""
from __future__ import annotations

import fnmatch
import subprocess
from pathlib import Path

DEFAULT_CREW_ROOT = Path.home() / "Games" / "vibes" / "tm-crew"
COAUTHOR = "Co-Authored-By: Qwen4 ({worker}) <crew@tomato.local>"


def _git(cwd: Path, *args: str, check: bool = True) -> subprocess.CompletedProcess:
    return subprocess.run(["git", *args], cwd=cwd, check=check, capture_output=True, text=True)


def _registered(repo: Path, path: Path) -> bool:
    out = _git(repo, "worktree", "list", "--porcelain").stdout
    return any(line == f"worktree {path.resolve()}" for line in out.splitlines())


def ensure_worktree(repo: Path, path: Path, branch: str, start: str) -> None:
    """Create (or reset) the worktree at `path` onto a fresh `branch` cut from `start`."""
    path = Path(path)
    if path.exists() and not _registered(repo, path):
        raise RuntimeError(f"{path} exists and is not a worktree of {repo}")
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        _git(repo, "worktree", "add", "-q", "--detach", str(path), start)
    _git(path, "reset", "-q", "--hard")
    _git(path, "clean", "-qfd")
    _git(path, "checkout", "-q", "-B", branch, start)


def integration_branch(milestone: str) -> str:
    return f"crew/{milestone}/integration"


def ensure_integration(repo: Path, milestone: str, crew_root: Path = DEFAULT_CREW_ROOT) -> Path:
    branch = integration_branch(milestone)
    if _git(repo, "rev-parse", "--verify", "-q", branch, check=False).returncode != 0:
        _git(repo, "branch", branch, "main")
    path = Path(crew_root) / "_integration"
    if not path.exists():
        path.parent.mkdir(parents=True, exist_ok=True)
        _git(repo, "worktree", "add", "-q", str(path), branch)
    elif _git(path, "branch", "--show-current").stdout.strip() != branch:
        _git(path, "reset", "-q", "--hard")
        _git(path, "checkout", "-q", branch)
    return path


def changed_files(worktree: Path, base: str) -> list[str]:
    tracked = _git(worktree, "diff", "--name-only", base).stdout.split()
    untracked = _git(worktree, "ls-files", "--others", "--exclude-standard").stdout.split()
    return sorted(set(tracked) | set(untracked))


def _match(path: str, pattern: str) -> bool:
    if pattern.endswith("/**"):
        return path.startswith(pattern[:-2])
    return fnmatch.fnmatchcase(path, pattern)


def ownership_violations(changed: list[str], owns: list[str]) -> list[str]:
    return [c for c in changed if not any(_match(c, o) for o in owns)]


def diff_problems(changed: list[str], owns: list[str]) -> list[str]:
    if not changed:
        return ["no changes"]
    bad = ownership_violations(changed, owns)
    return [f"changed a file it does not own: {b}" for b in bad]


def commit_job(worktree: Path, job, worker: str) -> str:
    _git(worktree, "add", "-A")
    msg = f"crew({worker}): {job.title}\n\nCrew-Job: {job.id}\n{COAUTHOR.format(worker=worker)}"
    _git(worktree, "commit", "-q", "-m", msg)
    return _git(worktree, "rev-parse", "HEAD").stdout.strip()


def merge_into_integration(repo: Path, milestone: str, job_branch: str, crew_root: Path = DEFAULT_CREW_ROOT) -> str:
    integ = ensure_integration(repo, milestone, crew_root)
    r = _git(integ, "merge", "-q", "--no-ff", "--no-edit", job_branch, check=False)
    if r.returncode != 0:
        _git(integ, "merge", "--abort", check=False)
        _git(integ, "reset", "-q", "--hard")
        return "conflict"
    return "merged"


def diff_text(worktree: Path, base: str, limit: int = 60000) -> str:
    _git(worktree, "add", "-A", "-N")
    d = _git(worktree, "diff", base).stdout
    return d if len(d) <= limit else d[:limit] + "\n[diff truncated]\n"
