"""Run a job's check commands in its worktree."""
from __future__ import annotations

import os
import signal
import subprocess
from dataclasses import dataclass
from pathlib import Path

TAIL_LINES = 80


@dataclass
class CheckResult:
    ok: bool
    failed_cmd: str | None
    tail: str


def _tail(text: str, n: int = TAIL_LINES) -> str:
    return "\n".join(text.splitlines()[-n:])


def run_checks(worktree: Path, checks: list[str], timeout_s: int = 1800) -> CheckResult:
    for cmd in checks:
        p = subprocess.Popen(["bash", "-lc", cmd], cwd=worktree, stdout=subprocess.PIPE,
                             stderr=subprocess.STDOUT, text=True, start_new_session=True)
        try:
            out, _ = p.communicate(timeout=timeout_s)
        except subprocess.TimeoutExpired:
            os.killpg(p.pid, signal.SIGKILL)
            out, _ = p.communicate()
            return CheckResult(False, cmd, _tail((out or "") + f"\n[check timed out after {timeout_s}s]"))
        if p.returncode != 0:
            return CheckResult(False, cmd, _tail(out))
    return CheckResult(True, None, "")
