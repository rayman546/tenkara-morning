"""Job model, queue loading and readiness for the crew dispatcher."""
from __future__ import annotations

import json
from dataclasses import dataclass, field
from pathlib import Path

STATUSES = ("queued", "running", "checking", "waiting-review", "reviewing", "breaking", "merged", "failed", "blocked", "needs-orchestrator")
SIZES = ("S", "M", "L")


@dataclass(frozen=True)
class WorkerSpec:
    name: str
    base_url: str
    ctx: int
    sizes: frozenset
    tunnel: tuple | None = None  # (ssh_target, local_port, remote_port)
    reviewer: bool = False
    model: str = "qwen4-35b-a3b-iq3_xxs"


WORKERS: dict[str, WorkerSpec] = {
    "tomato": WorkerSpec("tomato", "http://127.0.0.1:8083/v1", 262144, frozenset("LMS")),
    "msi": WorkerSpec("msi", "http://127.0.0.1:18083/v1", 65536, frozenset("S"), ("msilaptop", 18083, 8083)),  # S only: slow (Topher 2026-12-10)
    "beelink": WorkerSpec("beelink", "http://127.0.0.1:18087/v1", 131072, frozenset("S"),
                          ("toph@192.168.1.235", 18087, 8087), reviewer=True),
    # Cloud reviewer (OpenRouter, key read from ~/.hermes/.env at run time). Reviews only, never codes.
    "cloud": WorkerSpec("cloud", "https://openrouter.ai/api/v1", 131072, frozenset(), reviewer=True,
                        model="deepseek/deepseek-v4.1-flash-1017"),
    # Breaker (same OpenRouter model): after a review approves, hunts for code that passes the checks by
    # cheating and for cases the tests miss. Never codes or reviews; has read and bash only.
    "breaker": WorkerSpec("breaker", "https://openrouter.ai/api/v1", 131072, frozenset(),
                          model="deepseek/deepseek-v4.1-flash-1017"),
}
DEFAULT_WORKERS = ("tomato", "msi", "cloud")  # add "breaker" with --workers when stuck (costs OpenRouter credits)
CLOUD_WORKERS = ("cloud", "breaker")  # OpenRouter: no GPU to share, key injected from ~/.hermes/.env
MODEL_ID = "qwen4-35b-a3b-iq3_xxs"
LIMIT_S = {"S": 20 * 60, "M": 45 * 60, "L": 90 * 60}


class QueueError(ValueError):
    pass


@dataclass
class Job:
    id: str
    title: str
    size: str
    owns: list[str]
    brief: str
    checks: list[str]
    worker: str = "any"
    deps: list[str] = field(default_factory=list)
    context: list[str] = field(default_factory=list)
    review: bool = True
    max_attempts: int = 3
    gpu: bool = False


_FIELDS = set(Job.__dataclass_fields__)


def _problems(raw: dict, name: str) -> list[str]:
    p = []
    jid = raw.get("id", name)
    for req in ("id", "title", "size", "owns", "brief", "checks"):
        if not raw.get(req):
            p.append(f"{jid}: missing or empty '{req}'")
    if raw.get("size") and raw["size"] not in SIZES:
        p.append(f"{jid}: size must be S/M/L, got {raw['size']!r}")
    w = raw.get("worker", "any")
    if w != "any" and w not in WORKERS:
        p.append(f"{jid}: unknown worker {w!r}")
    extra = set(raw) - _FIELDS
    if extra:
        p.append(f"{jid}: unknown fields {sorted(extra)}")
    return p


def load_queue(milestone: str, root: Path) -> list[Job]:
    qdir = Path(root) / "crew" / "queue" / milestone
    if not qdir.is_dir():
        raise QueueError(f"no queue folder {qdir}")
    errors, jobs = [], []
    for f in sorted(qdir.glob("*.json")):
        try:
            raw = json.loads(f.read_text())
        except json.JSONDecodeError as e:
            errors.append(f"{f.name}: bad JSON ({e})")
            continue
        pr = _problems(raw, f.name)
        if pr:
            errors += pr
            continue
        jobs.append(Job(**raw))
    ids = [j.id for j in jobs]
    for d in {i for i in ids if ids.count(i) > 1}:
        errors.append(f"{d}: duplicate id")
    known = set(ids)
    for j in jobs:
        for d in j.deps:
            if d not in known:
                errors.append(f"{j.id}: unknown dep {d!r}")
    if not errors:
        errors += _cycles(jobs)
    if errors:
        raise QueueError("queue " + milestone + " invalid:\n  " + "\n  ".join(errors))
    return jobs


def _cycles(jobs: list[Job]) -> list[str]:
    deps = {j.id: j.deps for j in jobs}
    state: dict[str, int] = {}

    def visit(n, path):
        if state.get(n) == 1:
            return path[path.index(n):] + [n]
        if state.get(n) == 2:
            return None
        state[n] = 1
        for d in deps[n]:
            c = visit(d, path + [n])
            if c:
                return c
        state[n] = 2
        return None

    for j in jobs:
        c = visit(j.id, [])
        if c:
            return ["dependency cycle: " + " -> ".join(c)]
    return []


def ready_jobs(jobs: list[Job], state: dict[str, str]) -> list[Job]:
    return [j for j in jobs if state.get(j.id, "queued") == "queued"
            and all(state.get(d) == "merged" for d in j.deps)]


def fits(job: Job, worker: str) -> bool:
    if job.worker != "any":
        return job.worker == worker
    spec = WORKERS.get(worker)
    return bool(spec) and job.size in spec.sizes
