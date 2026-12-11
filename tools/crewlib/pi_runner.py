"""Run one Pi agent turn non-interactively inside a worktree."""
from __future__ import annotations

import json
import os
import shutil
import re
import signal
import subprocess
from dataclasses import dataclass
from pathlib import Path

from .jobs import WORKERS, CLOUD_WORKERS

AGENT_DIR = Path(__file__).resolve().parent / "pi-agent"
GUARD = AGENT_DIR / "guard.ts"
AGENT_BIN = (AGENT_DIR / "bin").resolve()
OFFLINE_RE = re.compile(r"ECONNREFUSED|ECONNRESET|EHOSTUNREACH|ETIMEDOUT|fetch failed|socket hang up|Connection error", re.I)


_ACTIVE: set = set()
_ACTIVE_LOCK = __import__("threading").Lock()


def kill_all() -> None:
    """Stop every Pi this process started (they run in their own process groups, so Ctrl-C alone leaves them)."""
    with _ACTIVE_LOCK:
        procs = list(_ACTIVE)
    for p in procs:
        _kill(p)


@dataclass
class PiResult:
    exit: int
    timed_out: bool
    offline: bool
    final_text: str
    tokens_in: int | None
    tokens_out: int | None
    truncated: bool = False  # the last reply hit the model's output limit (no verdict can be trusted)


def openrouter_key() -> str | None:
    from .infra import openrouter_key as k
    return k()


def pi_args(worker: str, prompt: str, session: Path) -> list[str]:
    return [os.environ.get("CREW_PI_BIN", "pi"), "-p", "--mode", "json",
            "--agent-dir", str(AGENT_DIR), "--provider", worker, "--model", WORKERS[worker].model,
            "--no-extensions", "-e", str(GUARD), "--no-skills", "--no-mcp", "--no-prompt-templates",
            "--tools", "read,bash" if worker == "breaker" else "read,write,edit,bash", "--session", str(session), prompt]


def _parse(stdout: str):
    texts, tin, tout, seen, errored, stop = [], 0, 0, False, False, None
    for line in stdout.splitlines():
        try:
            ev = json.loads(line)
        except (json.JSONDecodeError, ValueError):
            continue
        if not isinstance(ev, dict) or ev.get("type") != "message_end":
            continue
        msg = ev.get("message") or {}
        if msg.get("role") != "assistant":
            continue
        seen = True
        stop = msg.get("stopReason")
        if stop == "error":
            errored = True
        u = msg.get("usage") or {}
        tin += int(u.get("input") or 0)
        tout += int(u.get("output") or 0)
        t = "".join(b.get("text", "") for b in msg.get("content") or [] if isinstance(b, dict) and b.get("type") == "text")
        if t.strip():
            texts.append(t)
    if not seen:
        return "\n".join(stdout.splitlines()[-40:]), None, None, False, False
    return (texts[-1] if texts else ""), tin, tout, errored, stop == "length"


def run_pi(worker: str, worktree: Path, prompt: str, run_dir: Path, limit_s: int, resume: bool = False,
           godot_limit_s: int | None = None) -> PiResult:
    """resume=True continues the same session file (the fix/review round of a job)."""
    run_dir = Path(run_dir)
    run_dir.mkdir(parents=True, exist_ok=True)
    n = len(list(run_dir.glob("pi-*.jsonl"))) + 1
    out_f, err_f = run_dir / f"pi-{n}.jsonl", run_dir / f"pi-{n}.err"
    env = dict(os.environ, CREW_GUARD_LOG=str(run_dir / "guard.log"), PI_SKIP_VERSION_CHECK="1")
    # Agents' `godot` is a wrapper with a time limit (pi-agent/bin/godot): a hung probe must not eat the job.
    real = shutil.which(os.environ.get("CREW_GODOT_BIN", "godot"))
    if real and Path(real).resolve().parent != AGENT_BIN:
        env["CREW_REAL_GODOT"] = real
    env["PATH"] = str(AGENT_BIN) + os.pathsep + env.get("PATH", "")
    if godot_limit_s:
        env["CREW_AGENT_GODOT_TIMEOUT"] = str(godot_limit_s)
    if worker in CLOUD_WORKERS:
        key = openrouter_key()
        if key:
            env["OPENROUTER_API_KEY"] = key
    (run_dir / f"prompt-{n}.md").write_text(prompt)
    with open(out_f, "w") as so, open(err_f, "w") as se:
        p = subprocess.Popen(pi_args(worker, prompt, run_dir / "session.jsonl"), cwd=worktree, stdout=so,
                             stderr=se, stdin=subprocess.DEVNULL, env=env, start_new_session=True)
        with _ACTIVE_LOCK:
            _ACTIVE.add(p)
        timed_out = False
        try:
            p.wait(timeout=limit_s)
        except subprocess.TimeoutExpired:
            timed_out = True
            _kill(p)
        finally:
            with _ACTIVE_LOCK:
                _ACTIVE.discard(p)
    stdout, stderr = out_f.read_text(errors="replace"), err_f.read_text(errors="replace")
    final, tin, tout, errored, truncated = _parse(stdout)
    offline = bool(OFFLINE_RE.search(stderr + "\n" + stdout)) and not final.strip() if not timed_out else False
    if OFFLINE_RE.search(stderr) and p.returncode not in (0, None) and not timed_out:
        offline = True
    if errored and not final.strip() and not timed_out:  # API error (no credits, 5xx, auth): no answer at all
        offline = True
    return PiResult(p.returncode if p.returncode is not None else -9, timed_out, offline, final, tin, tout,
                    truncated)


def _kill(p: subprocess.Popen) -> None:
    for sig, wait in ((signal.SIGTERM, 10), (signal.SIGKILL, 5)):
        try:
            os.killpg(p.pid, sig)
        except ProcessLookupError:
            return
        try:
            p.wait(timeout=wait)
            return
        except subprocess.TimeoutExpired:
            continue
