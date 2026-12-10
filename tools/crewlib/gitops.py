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
    _release_branch(repo, branch, keep=path)
    _git(path, "reset", "-q", "--hard")
    _git(path, "clean", "-qfd")
    _git(path, "checkout", "-q", "-B", branch, start)


def _release_branch(repo: Path, branch: str, keep: Path) -> None:
    """Detach any other worktree that has `branch` checked out (a job can move between workers)."""
    out = _git(repo, "worktree", "list", "--porcelain").stdout
    cur = None
    for line in out.splitlines():
        if line.startswith("worktree "):
            cur = Path(line[9:])
        elif line == f"branch refs/heads/{branch}" and cur and cur.resolve() != Path(keep).resolve():
            _git(cur, "checkout", "-q", "--detach")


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


SCRATCH = ".crew-scratch"  # agents' scratch space: never counted, never committed, wiped with the worktree


def changed_files(worktree: Path, base: str) -> list[str]:
    tracked = _git(worktree, "diff", "--name-only", base).stdout.split()
    untracked = _git(worktree, "ls-files", "--others", "--exclude-standard").stdout.split()
    files = {f for f in set(tracked) | set(untracked)
             if "__pycache__/" not in f and not f.endswith(".pyc") and not f.startswith(SCRATCH + "/")}
    # Godot's import writes <script>.uid next to every script; keep one only if its script changed.
    return sorted(f for f in files if not f.endswith(".uid") or f[:-4] in files)


def _match(path: str, pattern: str) -> bool:
    if pattern.endswith("/**"):
        return path.startswith(pattern[:-2])
    return fnmatch.fnmatchcase(path, pattern)


def ownership_violations(changed: list[str], owns: list[str]) -> list[str]:
    def owned(path: str) -> bool:
        return any(_match(path, o) for o in owns)
    # Godot writes <script>.uid next to each script: owning the script owns its .uid.
    return [c for c in changed if not owned(c) and not (c.endswith(".uid") and owned(c[:-4]))]


def diff_problems(changed: list[str], owns: list[str]) -> list[str]:
    if not changed:
        return ["no changes"]
    bad = ownership_violations(changed, owns)
    return [f"changed a file it does not own: {b}" for b in bad]


def commit_job(worktree: Path, job, worker: str, base: str = "HEAD") -> str:
    files = changed_files(worktree, base)
    if files:
        _git(worktree, "add", "-A", "--", *files)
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
    # Exactly the files the dispatcher counts as the job's changes: no scratch, stray .uid or pycache.
    files = changed_files(worktree, base)
    if not files:
        return ""
    untracked = set(_git(worktree, "ls-files", "--others", "--exclude-standard").stdout.split())
    new = [f for f in files if f in untracked]
    if new:
        _git(worktree, "add", "-N", "--", *new)  # so brand-new files show up in the diff
    d = _git(worktree, "diff", base, "--", *files).stdout
    return d if len(d) <= limit else d[:limit] + "\n[diff truncated]\n"


def sync_import_settings(worktree: Path, root: Path) -> int:
    """Copy the main checkout's *.import files into the worktree. They are gitignored, so a fresh worktree
    would regenerate them with defaults (e.g. the ambience .wav files lost loop_mode=2). Returns how many changed."""
    import shutil
    worktree, root = Path(worktree), Path(root)
    changed = 0
    for src in root.rglob("*.import"):
        rel = src.relative_to(root)
        if rel.parts[0] in (".godot", ".git") or "tm-crew" in rel.parts:
            continue
        dst = worktree / rel
        if not dst.parent.is_dir():
            continue  # the asset is not in this worktree's branch
        if dst.exists() and dst.read_bytes() == src.read_bytes():
            continue
        shutil.copy2(src, dst)
        changed += 1
    return changed


def prepare_godot(worktree: Path, root: Path | None = None, timeout_s: int = 900) -> None:
    """Build the .godot import cache once per worktree (gitignored, survives `git clean -fd`), using the
    main checkout's import settings; re-import when those settings changed."""
    import os
    changed = sync_import_settings(worktree, root) if root is not None else 0
    if (Path(worktree) / ".godot" / "imported").is_dir() and not changed:
        return
    godot = os.environ.get("CREW_GODOT_BIN", "godot")
    subprocess.run([godot, "--headless", "--path", ".", "--import"], cwd=worktree,
                   capture_output=True, text=True, timeout=timeout_s)
