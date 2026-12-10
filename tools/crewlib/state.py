"""Per-milestone run state (crew/state/<milestone>.json) and pause flags."""
from __future__ import annotations

import json
import os
import threading
from dataclasses import dataclass, field
from pathlib import Path


def state_dir(root: Path) -> Path:
    return Path(root) / "crew" / "state"


def is_paused(root: Path, worker: str) -> bool:
    return (state_dir(root) / f"paused-{worker}").exists()


def set_paused(root: Path, worker: str, paused: bool) -> None:
    f = state_dir(root) / f"paused-{worker}"
    if paused:
        f.parent.mkdir(parents=True, exist_ok=True)
        f.write_text("paused\n")
    else:
        f.unlink(missing_ok=True)


def new_job_state() -> dict:
    return {"status": "queued", "attempts": 0, "worker": None, "started": None, "ended": None,
            "run_dir": None, "tokens_in": 0, "tokens_out": 0, "note": "", "review": None,
            "reviewer": None, "needs": [], "requeues": 0, "files": []}


@dataclass
class State:
    milestone: str
    path: Path
    jobs: dict = field(default_factory=dict)
    workers: dict = field(default_factory=dict)
    started: str | None = None
    ended: str | None = None
    _lock: threading.RLock = field(default_factory=threading.RLock, repr=False)

    @classmethod
    def load(cls, milestone: str, root: Path) -> "State":
        p = state_dir(root) / f"{milestone}.json"
        st = cls(milestone, p)
        if p.exists():
            d = json.loads(p.read_text())
            st.jobs, st.workers = d.get("jobs", {}), d.get("workers", {})
            st.started, st.ended = d.get("started"), d.get("ended")
        return st

    def sync_jobs(self, job_ids) -> None:
        with self._lock:
            for j in job_ids:
                self.jobs.setdefault(j, new_job_state())

    def statuses(self) -> dict:
        with self._lock:
            return {k: v["status"] for k, v in self.jobs.items()}

    def update(self, job_id: str, **kw) -> None:
        with self._lock:
            self.jobs[job_id].update(kw)
            self.save()

    def set_worker(self, worker: str, status: str) -> None:
        with self._lock:
            self.workers[worker] = status
            self.save()

    def save(self) -> None:
        with self._lock:
            self.path.parent.mkdir(parents=True, exist_ok=True)
            tmp = self.path.with_suffix(".tmp")
            tmp.write_text(json.dumps({"milestone": self.milestone, "started": self.started, "ended": self.ended,
                                       "workers": self.workers, "jobs": self.jobs}, indent=2))
            os.replace(tmp, self.path)
