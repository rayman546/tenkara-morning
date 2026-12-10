"""Crew infrastructure: model servers, ssh tunnels, pause flags, the orchestrator lock, Beelink heat, laptop keep-awake.

Rule: `down` stops only what `up` started. Anything already running is left as found.
"""
from __future__ import annotations

import json
import os
import signal
import subprocess
import time
from datetime import datetime, timedelta
from pathlib import Path
from typing import Callable

from .jobs import CLOUD_WORKERS, WORKERS
from .state import is_paused, set_paused, state_dir

LOCK_STALE = timedelta(hours=12)
TOMATO_DEFAULT_UNIT = "strata-qwen4-256k.service"
REMOTE = {  # worker -> (ssh target, systemd user unit serving Qwen4)
    "msi": ("msilaptop", "llama-qwen4.service"),
    "beelink": ("toph@192.168.1.235", "llama-server-qwen4.service"),
}
SSH = ["ssh", "-o", "BatchMode=yes", "-o", "ConnectTimeout=10"]


def default_sh(cmd: list[str], timeout: int = 30):
    try:
        p = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return p.returncode, p.stdout + p.stderr
    except subprocess.TimeoutExpired:
        return 124, "timeout"


def default_kill(pid: int) -> None:
    try:
        os.killpg(pid, signal.SIGTERM)
    except (ProcessLookupError, PermissionError):
        pass


def _alive(pid) -> bool:
    if not pid:
        return False
    try:
        os.kill(pid, 0)
        return True
    except (ProcessLookupError, PermissionError):
        return False


# ---------- infra state ----------
def _infra_file(root: Path) -> Path:
    return state_dir(root) / "infra.json"


def load_infra(root: Path) -> dict:
    f = _infra_file(root)
    d = json.loads(f.read_text()) if f.exists() else {}
    d.setdefault("started", [])
    d.setdefault("tunnels", {})
    d.setdefault("inhibit", None)
    return d


def save_infra(root: Path, d: dict) -> None:
    f = _infra_file(root)
    f.parent.mkdir(parents=True, exist_ok=True)
    f.write_text(json.dumps(d, indent=2))


def openrouter_key() -> str | None:
    f = Path.home() / ".hermes" / ".env"
    if f.exists():
        for line in f.read_text().splitlines():
            if line.startswith("OPENROUTER_API_KEY="):
                return line.split("=", 1)[1].strip().strip('"').strip("'") or None
    return os.environ.get("OPENROUTER_API_KEY")


# ---------- lock ----------
def _lock_file(root: Path) -> Path:
    return Path(root) / "crew" / "ORCHESTRATOR"


def read_lock(root: Path):
    f = _lock_file(root)
    if not f.exists():
        return None
    try:
        d = json.loads(f.read_text())
        if datetime.now() - datetime.fromisoformat(d["since"]) > LOCK_STALE:
            return None
        return d
    except (ValueError, KeyError):
        return None


def acquire_lock(root: Path, who: str):
    held = read_lock(root)
    if held and held.get("who") != who:
        return False, held
    f = _lock_file(root)
    f.parent.mkdir(parents=True, exist_ok=True)
    d = {"who": who, "since": datetime.now().isoformat(timespec="seconds"), "pid": os.getpid()}
    f.write_text(json.dumps(d))
    return True, d


def release_lock(root: Path, who: str) -> None:
    held = read_lock(root)
    if held is None or held.get("who") == who:
        _lock_file(root).unlink(missing_ok=True)


# ---------- heat ----------
class TempGate:
    def __init__(self, hot: float = 95, cool: float = 85):
        self.hot, self.cool, self.paused = hot, cool, False

    def update(self, t) -> bool:
        if t is None:
            return self.paused
        if t > self.hot:
            self.paused = True
        elif t < self.cool:
            self.paused = False
        return self.paused


def beelink_temp_c(sh: Callable = default_sh):
    target = REMOTE["beelink"][0]
    script = ("bash -c 'for d in /sys/class/hwmon/hwmon*; do if [ \"$(cat $d/name)\" = k10temp ]; "
              "then cat $d/temp*_input; fi; done'")
    rc, out = sh(SSH + [target, script], timeout=20)
    vals = [int(x) for x in out.split() if x.isdigit()]
    if rc != 0 or not vals:
        return None
    return max(vals) / 1000.0


def make_paused(root: Path, temp: Callable = beelink_temp_c, every_s: float = 60):
    gate, last = TempGate(), {"t": 0.0}

    def paused(worker: str) -> bool:
        if is_paused(root, worker):
            return True
        if worker != "beelink":
            return False
        if time.time() - last["t"] >= every_s:
            last["t"] = time.time()
            gate.update(temp())
        return gate.paused

    return paused


# ---------- model servers ----------
def _tomato_active_unit(sh) -> str | None:
    rc, out = sh(["systemctl", "--user", "list-units", "--state=active", "--no-legend", "--plain", "strata-qwen4*"])
    for line in out.splitlines():
        if line.strip().startswith("strata-qwen4"):
            return line.split()[0]
    return None


def _tomato_gpu_busy(sh) -> str | None:
    rc, _ = sh(["systemctl", "--user", "is-active", "comfyui.service"])
    if rc == 0:
        return "comfyui running"
    rc, out = sh(["pgrep", "-af", "godot|--alias npc"])
    for line in out.splitlines():
        if "--alias npc" in line:
            return "NPC model running"
        if "godot" in line and "--headless" not in line and "pgrep" not in line:
            return "the game is running"
    return None


def _wait_health(worker, health, wait_s, poll_s) -> bool:
    end = time.time() + wait_s
    while True:
        if health(worker):
            return True
        if time.time() >= end:
            return False
        time.sleep(poll_s)


def _tunnel(root, infra, worker, popen):
    target, lp, rp = WORKERS[worker].tunnel
    pid = infra["tunnels"].get(worker)
    if _alive(pid) and popen is subprocess.Popen:
        return
    cmd = SSH + ["-N", "-o", "ServerAliveInterval=30", "-o", "ExitOnForwardFailure=yes",
                 "-L", f"127.0.0.1:{lp}:127.0.0.1:{rp}", target]
    p = popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    infra["tunnels"][worker] = p.pid


def up(root: Path, workers, *, sh=default_sh, health=None, popen=subprocess.Popen, wait_s=600, poll_s=5) -> dict:
    if health is None:
        from .dispatcher import http_health
        health = http_health
    infra, result = load_infra(root), {}
    for w in workers:
        if w == "tomato":
            if not _tomato_active_unit(sh):
                busy = _tomato_gpu_busy(sh)
                if busy:
                    result[w] = f"offline: gpu busy ({busy})"
                    continue
                sh(["systemctl", "--user", "start", TOMATO_DEFAULT_UNIT], timeout=120)
                if w not in infra["started"]:
                    infra["started"].append(w)
        elif w in REMOTE:
            target, unit = REMOTE[w]
            rc, out = sh(SSH + [target, f"systemctl --user is-active {unit}"])
            if rc != 0:
                if out.strip() in ("", "timeout") and rc in (124, 255):
                    result[w] = f"offline: ssh to {target} failed"
                    continue
                sh(SSH + [target, f"systemctl --user start {unit}"], timeout=120)
                if w not in infra["started"]:
                    infra["started"].append(w)
            _tunnel(root, infra, w, popen)
        elif w in CLOUD_WORKERS:
            if not openrouter_key():
                result[w] = "offline: no OPENROUTER_API_KEY in ~/.hermes/.env"
                continue
        else:
            result[w] = "offline: unknown worker"
            continue
        save_infra(root, infra)
        result[w] = "ok" if _wait_health(w, health, wait_s, poll_s) else "offline: model not answering"
    save_infra(root, infra)
    return result


def down(root: Path, *, sh=default_sh, kill=default_kill) -> None:
    infra = load_infra(root)
    for w, pid in list(infra["tunnels"].items()):
        kill(pid)
    if infra.get("inhibit"):
        kill(infra["inhibit"])
    for w in infra["started"]:
        if w == "tomato":
            unit = _tomato_active_unit(sh) or TOMATO_DEFAULT_UNIT
            sh(["systemctl", "--user", "stop", unit], timeout=120)
        elif w in REMOTE:
            target, unit = REMOTE[w]
            sh(SSH + [target, f"systemctl --user stop {unit}"], timeout=120)
    save_infra(root, {"started": [], "tunnels": {}, "inhibit": None})


def keep_laptop_awake(root: Path, seconds: int, popen=subprocess.Popen) -> int:
    target = REMOTE["msi"][0]
    cmd = SSH + [target, f"systemd-inhibit --what=sleep:idle:handle-lid-switch --why=crew-run sleep {int(seconds)}"]
    p = popen(cmd, stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, start_new_session=True)
    infra = load_infra(root)
    infra["inhibit"] = p.pid
    save_infra(root, infra)
    return p.pid


# ---------- pause ----------
def pause(root: Path, worker: str) -> None:
    set_paused(root, worker, True)


def resume(root: Path, worker: str, *, sh=default_sh) -> None:
    set_paused(root, worker, False)
    if worker == "tomato" and read_lock(root) and not _tomato_active_unit(sh):
        f = state_dir(root) / "tomato-unit"
        unit = f.read_text().strip() if f.exists() and f.read_text().strip() else TOMATO_DEFAULT_UNIT
        sh(["systemctl", "--user", "start", unit], timeout=120)
