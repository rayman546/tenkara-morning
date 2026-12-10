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


def build_break_fix_prompt(notes: str) -> str:
    return f"""The breaker (a second checker) says your change passes its checks without fully doing the job:

{notes}

Close those gaps in the files you own, run the job's checks again, and finish with your 3-line summary.
If a gap is in a file you do not own (for example a test written by another job), write `NEEDS: <file>: <what>` and stop."""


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
then, after CHANGES:, a short bullet list of concrete fixes. Do not edit any files.
Do not paste tool output (test runs, file contents) into your reply; keep it under 40 lines."""


def _verdict_re(ok: str, bad: str):
    return re.compile(rf"^[\s*_#>`]*(?:({ok})[\s*_`.!]*$|({bad})\b[\s*_`]*:?)", re.I)


_VERDICT = _verdict_re("APPROVE", "CHANGES")
_BREAK = _verdict_re("SOUND", "GAPS")


def _parse_verdict(text: str, rx, ok: str, bad: str):
    """The verdict is the first line, or else the last line that is only a verdict (models often conclude with it)."""
    lines = [l for l in (text or "").splitlines() if l.strip()]
    if not lines:
        return "UNCLEAR", ""
    hits = [i for i, l in enumerate(lines) if rx.match(l)]
    if not hits:
        return "UNCLEAR", text.strip()
    i = 0 if 0 in hits else hits[-1]
    m = rx.match(lines[i])
    return (ok if m.group(1) else bad), "\n".join(lines[i + 1:]).strip()


def parse_review(text: str):
    return _parse_verdict(text, _VERDICT, "APPROVE", "CHANGES")


def parse_break(text: str):
    return _parse_verdict(text, _BREAK, "SOUND", "GAPS")


def build_break_prompt(job, diff: str, previous: str | None = None) -> str:
    owns = ", ".join(job.owns)
    checks = "\n".join(f"  {c}" for c in job.checks)
    if previous:
        task = f"""This is your SECOND look. Last time you reported:

{previous}

The author has since changed the code. Check whether THOSE gaps are closed. Report a new gap only if it is as
serious as those (wrong behaviour could pass); do not re-audit from scratch or contradict your earlier advice."""
    else:
        task = """Read the test files those checks run (use the read tool; you may run the checks with bash). Look for:
- values hard-coded to match what a test expects, or logic skipped when a test-only flag is set
- tests that assert too little, or call a code path the game never uses, so WRONG behaviour the brief asks for could pass
- a requirement the brief states that no test covers"""
    return f"""# Break crew job {job.id}: {job.title}

You are the breaker. A local model wrote this change; its checks pass and a reviewer approved it.
Your only question: does it pass by CHEATING, or could the behaviour the brief asks for be wrong and still pass?

Brief the author was given:
{job.brief}

Files it owns: {owns}
Checks that passed:
{checks}

```diff
{diff}
```

{task}

Be proportionate. Report at most 3 gaps, the most serious first. A gap counts only if wrong player-visible or
brief-required behaviour could pass. Internal details (caching, counters, performance, style, test tidiness) are not
gaps unless they are the main point of the brief. If what remains is minor, reply SOUND.
Do not edit any files. Do not paste tool output (test runs, file contents) into your reply; keep it under 40 lines.

Reply with exactly one of these as your FIRST line:
SOUND
GAPS:
then, after GAPS:, a short bullet list: each gap and the concrete fix (code or test) that closes it."""


def extract_needs(text: str) -> list[str]:
    return [m.group(1).strip() for m in re.finditer(r"^\s*NEEDS:\s*(.+)$", text or "", re.M)]
