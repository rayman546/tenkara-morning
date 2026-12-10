"""One-page milestone report (crew/reports/<milestone>.md) for the orchestrator's morning read."""
from __future__ import annotations

import re
from collections import Counter, defaultdict
from datetime import datetime
from pathlib import Path

from .jobs import STATUSES

NOTE_LINES = 8


def _dur(a, b) -> str:
    try:
        s = int((datetime.fromisoformat(b) - datetime.fromisoformat(a)).total_seconds())
    except (TypeError, ValueError):
        return "?"
    return f"{s // 3600}h{(s % 3600) // 60:02d}" if s >= 3600 else f"{s // 60}m"


def _shots(run_dir) -> list[str]:
    if not run_dir or not Path(run_dir).is_dir():
        return []
    found = []
    for f in sorted(Path(run_dir).rglob("*")):
        if f.is_file() and f.suffix in (".log", ".jsonl", ".err"):
            found += re.findall(r"SHOT (\S+\.png)", f.read_text(errors="replace"))
    return list(dict.fromkeys(found))[:6]


def render(st) -> str:
    jobs = st.jobs
    counts = Counter(j["status"] for j in jobs.values())
    tok = defaultdict(lambda: [0, 0])
    for j in jobs.values():
        if j.get("worker"):
            tok[j["worker"]][0] += j.get("tokens_in", 0)
            tok[j["worker"]][1] += j.get("tokens_out", 0)
    out = [f"# Crew report: {st.milestone}", "",
           f"Run {st.started or '?'} to {st.ended or 'still running'} ({_dur(st.started, st.ended)}). "
           + ", ".join(f"{s} {counts[s]}" for s in STATUSES if counts[s]) + ".",
           "Tokens (in/out) by worker: " + (", ".join(f"{w} {a:,}/{b:,}" for w, (a, b) in sorted(tok.items())) or "none") + ".",
           "", "## Jobs", ""]
    for jid, j in jobs.items():
        files = ", ".join(j.get("files") or []) or "-"
        head = f"- **{jid}** {j['status']} | {j.get('worker') or '-'} | attempts {j.get('attempts', 0)} | {_dur(j.get('started'), j.get('ended'))}"
        if j["status"] == "merged":
            out.append(f"{head} | review {j.get('review') or 'skipped'} | {files}")
            continue
        out.append(f"{head} | files {files}")
        if j.get("review"):
            out.append(f"  - review: {j['review']}" + (f" by {j['reviewer']}" if j.get("reviewer") else ""))
        for n in j.get("needs") or []:
            out.append(f"  - NEEDS: {n}")
        note = (j.get("note") or "").strip().splitlines()
        if note:
            if len(note) > NOTE_LINES:
                note = [note[0], "..."] + note[-(NOTE_LINES - 2):]
            out.append("  ```")
            out += [f"  {l}" for l in note]
            out.append("  ```")
        shots = _shots(j.get("run_dir"))
        if shots:
            out.append("  - frames: " + ", ".join(shots))
        if j.get("run_dir"):
            out.append(f"  - logs: {j['run_dir']}")
    waiting = [jid for jid, j in jobs.items() if j["status"] in ("needs-orchestrator", "blocked", "failed")]
    out += ["", "## Needs orchestrator", ""]
    out += [f"- {jid}: {jobs[jid]['status']}" for jid in waiting] or ["- nothing"]
    return "\n".join(out) + "\n"


def write(st, root: Path) -> Path:
    p = Path(root) / "crew" / "reports" / f"{st.milestone}.md"
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text(render(st))
    return p
