"""Prompts sent to crew agents, and parsing of their replies."""
from __future__ import annotations

import re


def build_job_prompt(job, worker: str) -> str:
    owns = "\n".join(f"- {o}" for o in job.owns)
    checks = "\n".join(f"- `{c}`" for c in job.checks)
    ctx = "\n".join(f"- {c}" for c in job.context) or "- (none: read only what you need)"
    return f"""# Crew job {job.id}: {job.title}

You are crew agent `{worker}` working in a private copy of the Tenkara Morning repo (Godot 4.7.2, GDScript).

## Task
{job.brief}

## Files you may change (and only these)
{owns}

## Read first (pointers, open only what helps)
{ctx}

## Done means these commands pass (run them yourself before you finish)
{checks}

## Rules
- Change only the files listed above. Do not edit tests you were not given to make them pass.
- Do not commit, push or switch branches; the dispatcher does that.
- If you need a file outside your list changed, write one line `NEEDS: <file>: <what and why>` and stop.
- Finish with a 3-line summary: what you changed, what the checks printed, anything left undone.
"""


def build_fix_prompt(check) -> str:
    return f"""The check `{check.failed_cmd}` failed. Last lines of its output:

```
{check.tail}
```

Find the cause and fix it in the files you own, then run all the job's checks again.
Do not weaken or edit the checks. If the failure is outside your files, write `NEEDS: <file>: <what>` and stop."""


def build_needs_review_fix_prompt(notes: str) -> str:
    return f"""A reviewer asked for changes:

{notes}

Make those changes in the files you own, run the job's checks again, and finish with your 3-line summary."""


def build_review_prompt(job, diff: str) -> str:
    owns = ", ".join(job.owns)
    return f"""# Review crew job {job.id}: {job.title}

Brief the author was given:
{job.brief}

Files it owns: {owns}. The checks already pass; judge whether the change actually does what the brief asks,
without shortcuts (hard-coded answers, skipped logic, tests bent to pass, dead code).

```diff
{diff}
```

Reply with exactly one of these as your FIRST line:
APPROVE
CHANGES:
then, after CHANGES:, a short bullet list of concrete fixes. Do not edit any files."""


_VERDICT = re.compile(r"^[\s*_#>`]*(?:(APPROVE)[\s*_`.!]*$|(CHANGES)\b\s*:?)", re.I)


def parse_review(text: str):
    """The verdict is the first line, or else the last line that is only a verdict (models often conclude with it)."""
    lines = [l for l in (text or "").splitlines() if l.strip()]
    if not lines:
        return "UNCLEAR", ""
    hits = [i for i, l in enumerate(lines) if _VERDICT.match(l)]
    if not hits:
        return "UNCLEAR", text.strip()
    i = 0 if 0 in hits else hits[-1]
    m = _VERDICT.match(lines[i])
    verdict = "APPROVE" if m.group(1) else "CHANGES"
    return verdict, "\n".join(lines[i + 1:]).strip()


def extract_needs(text: str) -> list[str]:
    return [m.group(1).strip() for m in re.finditer(r"^\s*NEEDS:\s*(.+)$", text or "", re.M)]
