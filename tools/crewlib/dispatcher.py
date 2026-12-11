"""The crew dispatcher: hands queued jobs to idle workers, checks, reviews and merges. No AI here."""
from __future__ import annotations

import threading
import time
import urllib.request
from datetime import datetime
from pathlib import Path
from typing import Callable

from . import gitops, prompts
from .checks import run_checks
from .jobs import DEFAULT_WORKERS, LIMIT_S, WORKERS, Job, QueueError, fits, load_queue, ready_jobs
from .pi_runner import kill_all, run_pi
from .state import State, is_paused

REPO = Path(__file__).resolve().parents[2]
REVIEW_LIMIT_S = 20 * 60
REVIEW_PREFERENCE = ("cloud", "beelink", "msi", "tomato")
IN_FLIGHT = ("running", "checking", "waiting-review", "reviewing", "breaking")
REVIEW_GODOT_S = 240  # reviewers/breaker: Godot stopped after 4 min (Topher 2026-12-10); authors keep 10
_git_lock = threading.RLock()


def now() -> str:
    return datetime.now().isoformat(timespec="milliseconds")


def http_health(worker: str) -> bool:
    try:
        with urllib.request.urlopen(WORKERS[worker].base_url + "/models", timeout=5) as r:
            return r.status == 200
    except Exception:
        return False


class Dispatcher:
    def __init__(self, milestone, workers, root, crew_root, health, paused, poll_s, probe_s, idle_wait_s, deadline, log):
        self.m, self.workers, self.root, self.crew_root = milestone, list(workers), Path(root), Path(crew_root)
        self.health, self.paused_fn, self.poll_s, self.probe_s = health, paused, poll_s, probe_s
        self.idle_wait_s, self.deadline, self.log = idle_wait_s, deadline, log
        self.jobs = {j.id: j for j in load_queue(milestone, self.root)}
        self.order = list(self.jobs)
        self.st = State.load(milestone, self.root)
        self.st.sync_jobs(self.order)
        # We hold the orchestrator lock, so nothing else is running: a job still mid-flight was left by a run
        # that died without cleaning up (SIGKILL, crash). Put it back in the queue.
        for jid, js in self.st.jobs.items():
            if js["status"] in IN_FLIGHT:
                self.st.update(jid, status="queued", worker=None, ended=None,
                               note="previous run stopped without cleaning up; re-queued")
        for w in list(self.st.workers):
            if self.st.workers[w] == "busy":
                self.st.set_worker(w, "idle")
        self.busy: set[str] = set()
        self.waiting_review: set[str] = set()  # busy workers that are only waiting for their own reviewer
        self.offline_since: dict[str, float] = {}
        self.lock = threading.RLock()
        self.threads: list[threading.Thread] = []

    # ---------- worker bookkeeping ----------
    def online(self, w: str) -> bool:
        return self.st.workers.get(w) != "offline"

    def paused(self, w: str) -> bool:
        return bool(self.paused_fn(w))

    def mark_offline(self, w: str) -> None:
        self.offline_since[w] = time.time()
        self.st.set_worker(w, "offline")
        self.log(f"{w}: offline")

    def probe_offline(self) -> None:
        for w in self.workers:
            if not self.online(w) and time.time() - self.offline_since.get(w, 0) >= self.probe_s:
                self.offline_since[w] = time.time()
                if self.health(w):
                    self.st.set_worker(w, "idle")
                    self.log(f"{w}: back online")

    def acquire(self, w: str) -> bool:
        with self.lock:
            if w in self.busy or not self.online(w) or self.paused(w):
                return False
            self.busy.add(w)
            self.st.set_worker(w, "busy")
            return True

    def release(self, w: str) -> None:
        with self.lock:
            self.busy.discard(w)
            if self.online(w):
                self.st.set_worker(w, "idle")

    def reload_queue(self) -> None:
        """Pick up jobs the orchestrator adds (or edits while still queued) during a run. A file that does not
        parse yet (half written) is ignored until the next poll; jobs already started keep their brief."""
        try:
            fresh = {j.id: j for j in load_queue(self.m, self.root)}
        except (QueueError, ValueError, OSError):
            return
        with self.lock:
            statuses = self.st.statuses()
            for jid, job in fresh.items():
                if jid not in self.jobs:
                    self.order.append(jid)
                    self.log(f"{jid}: new job picked up")
                if statuses.get(jid, "queued") == "queued":
                    self.jobs[jid] = job
            self.st.sync_jobs(self.order)

    # ---------- main loop ----------
    def past_deadline(self) -> bool:
        return self.deadline is not None and datetime.now() >= self.deadline

    def assign(self) -> bool:
        started = False
        statuses = self.st.statuses()
        # Biggest jobs first (only the big workers can take them), and each job tries the
        # smallest worker that fits first, so S jobs land on msi and tomato stays free for M/L.
        # Queue order still breaks ties (sorted is stable).
        size_rank = {"L": 0, "M": 1, "S": 2}
        ready = sorted(ready_jobs([self.jobs[i] for i in self.order], statuses),
                       key=lambda j: size_rank.get(j.size, 3))
        by_smallest = sorted(self.workers, key=lambda w: len(WORKERS[w].sizes) if w in WORKERS else 99)
        for job in ready:
            for w in by_smallest:
                if fits(job, w) and self.acquire(w):
                    self.st.update(job.id, status="running", worker=w, started=now(), ended=None)
                    t = threading.Thread(target=self.run_job_safe, args=(job, w), daemon=True)
                    self.threads.append(t)
                    t.start()
                    started = True
                    break
        return started

    def could_run_later(self) -> bool:
        statuses = self.st.statuses()
        for job in ready_jobs([self.jobs[i] for i in self.order], statuses):
            if any(fits(job, w) for w in self.workers):
                return True
        return False

    def loop(self) -> State:
        try:
            return self._loop()
        except BaseException:
            # Ctrl-C or a crash: stop every Pi, and put unfinished jobs back in the queue for the next run.
            kill_all()
            for jid, js in self.st.jobs.items():
                if js["status"] in IN_FLIGHT:
                    self.st.update(jid, status="queued", worker=None, ended=None, note="run interrupted; re-queued")
            for w in self.workers:
                if self.st.workers.get(w) == "busy":
                    self.st.set_worker(w, "idle")
            raise

    def _loop(self) -> State:
        self.st.started = self.st.started or now()
        with _git_lock:
            gitops.ensure_integration(self.root, self.m, self.crew_root)
        idle_since = None
        while True:
            self.threads = [t for t in self.threads if t.is_alive()]
            self.reload_queue()
            self.probe_offline()
            if not self.past_deadline():
                self.assign()
            self.threads = [t for t in self.threads if t.is_alive()]
            if not self.threads:
                if self.past_deadline() or not self.could_run_later():
                    break
                idle_since = idle_since or time.time()
                if time.time() - idle_since > self.idle_wait_s:
                    self.log("ready jobs remain but no worker can take them; stopping")
                    break
            else:
                idle_since = None
            time.sleep(self.poll_s)
        self.st.ended = now()
        self.st.save()
        return self.st

    # ---------- one job ----------
    def run_job_safe(self, job: Job, w: str) -> None:
        try:
            self.run_job(job, w)
        except Exception as e:  # never let one job kill the run
            self.st.update(job.id, status="needs-orchestrator", ended=now(), note=f"dispatcher error: {e!r}")
            self.log(f"{job.id}: dispatcher error {e!r}")
        finally:
            self.release(w)

    def run_job(self, job: Job, w: str) -> None:
        js = self.st.jobs[job.id]
        run_dir = self.root / "crew" / "runs" / self.m / job.id / f"{w}-{int(time.time())}"
        wt = self.crew_root / w
        integ = gitops.integration_branch(self.m)
        with _git_lock:
            gitops.ensure_worktree(self.root, wt, f"crew/{self.m}/{job.id}", integ)
            base = gitops._git(wt, "rev-parse", "HEAD").stdout.strip()
        gitops.prepare_godot(wt, self.root)
        self.st.update(job.id, run_dir=str(run_dir), note="")
        self.log(f"{job.id}: start on {w}")

        prompt, resume = prompts.build_job_prompt(job, w), False
        while True:
            r = run_pi(w, wt, prompt, run_dir, LIMIT_S[job.size], resume=resume)
            self.add_tokens(job.id, r)
            if r.offline:
                self.st.update(job.id, status="queued", worker=None, note=f"{w} went offline; re-queued")
                self.mark_offline(w)
                return
            attempts = js["attempts"] + 1
            self.st.update(job.id, attempts=attempts)
            resume = True
            needs = prompts.extract_needs(r.final_text)
            if needs:
                return self.finish(job, "blocked", needs=needs, note="agent asked for changes outside its files")
            if r.timed_out:
                feedback = f"You ran out of time ({LIMIT_S[job.size] // 60} min). Finish the job now, smaller steps."
                if attempts >= job.max_attempts:
                    return self.finish(job, "failed", note="timed out")
                prompt = feedback
                continue
            changed = gitops.changed_files(wt, base)
            problems = gitops.diff_problems(changed, job.owns)
            if problems and problems != ["no changes"]:
                return self.finish(job, "failed", note="; ".join(problems), files=changed)
            if problems == ["no changes"]:
                if attempts >= job.max_attempts:
                    return self.finish(job, "failed", note="no changes")
                prompt = "You changed no files. The job is not done until the files listed change and the checks pass."
                continue
            self.st.update(job.id, status="checking", files=changed)
            cr = run_checks(wt, job.checks)
            if cr.ok:
                break
            (run_dir / f"check-{attempts}.log").write_text(f"$ {cr.failed_cmd}\n{cr.tail}\n")
            if attempts >= job.max_attempts:
                return self.finish(job, "failed", note=f"check failed: {cr.failed_cmd}\n{cr.tail[-1500:]}")
            prompt = prompts.build_fix_prompt(cr)
            self.st.update(job.id, status="running")

        if job.review:
            verdict = self.review_round(job, w, wt, base, run_dir)
            if verdict != "APPROVE":
                return
            if "breaker" in self.workers and not self.break_round(job, w, wt, base, run_dir):
                return
        with _git_lock:
            gitops.commit_job(wt, job, w, base)
            res = gitops.merge_into_integration(self.root, self.m, f"crew/{self.m}/{job.id}", self.crew_root)
        if res == "merged":
            return self.finish(job, "merged")
        if js["requeues"] < 1:
            self.st.update(job.id, status="queued", worker=None, requeues=js["requeues"] + 1,
                           note="merge conflict; re-queued on the new integration head")
            self.log(f"{job.id}: merge conflict, re-queued")
            return
        return self.finish(job, "needs-orchestrator", note="merge conflict twice")

    def review_round(self, job: Job, author: str, wt: Path, base: str, run_dir: Path) -> str:
        for rnd in (1, 2):
            rr = None
            for _try in range(3):  # an unreachable reviewer is not a verdict: try another one
                self.st.update(job.id, status="waiting-review")
                with self.lock:
                    self.waiting_review.add(author)
                try:
                    reviewer, borrowed = self.get_reviewer(author)
                finally:
                    with self.lock:
                        self.waiting_review.discard(author)
                if reviewer is None:
                    break
                self.st.update(job.id, status="reviewing", reviewer=reviewer)
                try:
                    diff = gitops.diff_text(wt, base)
                    rr = run_pi(reviewer, wt, prompts.build_review_prompt(job, diff), run_dir / f"review-{rnd}-{reviewer}", REVIEW_LIMIT_S,
                               godot_limit_s=REVIEW_GODOT_S)
                    self.add_tokens(job.id, rr)
                finally:
                    if not borrowed:
                        self.release(reviewer)
                if rr.truncated and not rr.offline:  # cut off at its output limit: not a verdict, ask again
                    self.log(f"{job.id}: review by {reviewer} was cut off before a verdict; asking again")
                    rr = None
                    continue
                if not rr.offline:
                    break
                self.mark_offline(reviewer)
                self.log(f"{job.id}: reviewer {reviewer} unreachable; finding another")
                rr = None
            if rr is None:
                self.finish(job, "needs-orchestrator", note="no reviewer available or reachable (needs a second worker)")
                return "NONE"
            verdict, notes = prompts.parse_review(rr.final_text)
            self.st.update(job.id, review=verdict)
            self.log(f"{job.id}: review {rnd} by {reviewer}: {verdict}")
            if verdict == "APPROVE":
                return "APPROVE"
            if rnd == 2:
                self.finish(job, "needs-orchestrator", note=f"reviewer still wants changes:\n{notes or rr.final_text}")
                return verdict
            if not self.author_fix(job, author, wt, base, run_dir,
                                   prompts.build_needs_review_fix_prompt(notes or rr.final_text), "review"):
                return "FAILED"
        return "UNCLEAR"

    def author_fix(self, job: Job, author: str, wt: Path, base: str, run_dir: Path, prompt: str, by: str,
                   notes: str = "") -> bool:
        """One fix round in the author's own session; the job's checks must pass again afterwards."""
        self.st.update(job.id, status="running")
        r = run_pi(author, wt, prompt, run_dir, LIMIT_S[job.size], resume=True)
        self.add_tokens(job.id, r)
        needs = [] if r.offline else prompts.extract_needs(r.final_text)
        changed = gitops.changed_files(wt, base)
        problems = gitops.diff_problems(changed, job.owns)
        cr = run_checks(wt, job.checks) if not (problems or needs or r.offline) else None
        if r.offline or needs or problems or not cr.ok:
            why = ("author offline" if r.offline else "author needs files it does not own: " + "; ".join(needs) if needs
                   else "; ".join(problems) if problems else f"check failed: {cr.failed_cmd}")
            self.finish(job, "needs-orchestrator", note=f"after {by} fixes: {why}" + (f"\n{notes}" if notes else ""))
            return False
        self.st.update(job.id, files=changed)
        return True

    def break_round(self, job: Job, author: str, wt: Path, base: str, run_dir: Path) -> bool:
        """After the review approves, the breaker hunts for cheating and test gaps. It runs on OpenRouter (no GPU
        to share), so it is never acquired and can check several jobs at once. Unreachable = skipped, not a verdict."""
        previous = None
        for rnd in (1, 2):
            self.st.update(job.id, status="breaking")
            for _try in range(2):  # a reply cut off at the output limit is asked again once
                br = run_pi("breaker", wt, prompts.build_break_prompt(job, gitops.diff_text(wt, base), previous),
                            run_dir / (f"break-{rnd}" if _try == 0 else f"break-{rnd}-retry"), REVIEW_LIMIT_S,
                            godot_limit_s=REVIEW_GODOT_S)
                self.add_tokens(job.id, br)
                if not br.truncated:
                    break
                self.log(f"{job.id}: breaker reply cut off before a verdict; asking again")
            if br.truncated:
                self.st.update(job.id, breaker="skipped", note="breaker replies cut off twice; merged on the review alone")
                return True
            if br.offline:
                self.st.update(job.id, breaker="skipped", note="breaker unreachable; merged on the review alone")
                self.log(f"{job.id}: breaker unreachable, skipped")
                return True
            verdict, notes = prompts.parse_break(br.final_text)
            self.st.update(job.id, breaker=verdict)
            self.log(f"{job.id}: breaker {rnd}: {verdict}")
            if verdict == "UNCLEAR":
                self.st.update(job.id, note="breaker reply unclear; merged on the review alone")
                return True
            if verdict == "SOUND":
                return True
            if rnd == 2:
                self.finish(job, "needs-orchestrator", note=f"breaker still finds gaps:\n{notes}")
                return False
            if not self.author_fix(job, author, wt, base, run_dir, prompts.build_break_fix_prompt(notes),
                                   "breaker", notes):
                return False
            previous = notes
        return True

    def get_reviewer(self, author: str):
        """Returns (worker, borrowed). A worker that is only waiting for its own reviewer is idle,
        so it may be borrowed (not acquired) to review someone else: this prevents a review deadlock."""
        candidates = [w for w in REVIEW_PREFERENCE if w in self.workers and w != author]
        if not candidates:
            return None, False
        waited = time.time()
        while True:
            for w in candidates:
                if self.acquire(w):
                    return w, False
            with self.lock:
                for w in candidates:
                    if w in self.waiting_review and self.online(w) and not self.paused(w):
                        return w, True
            if time.time() - waited > self.idle_wait_s:
                return None, False
            time.sleep(self.poll_s)

    def add_tokens(self, job_id: str, r) -> None:
        js = self.st.jobs[job_id]
        self.st.update(job_id, tokens_in=js["tokens_in"] + (r.tokens_in or 0), tokens_out=js["tokens_out"] + (r.tokens_out or 0))

    def finish(self, job: Job, status: str, **kw) -> None:
        self.st.update(job.id, status=status, ended=now(), **kw)
        self.log(f"{job.id}: {status}" + (f" ({kw.get('note')})" if kw.get("note") else ""))


def run(milestone: str, *, overnight: bool = False, deadline: datetime | None = None, workers=DEFAULT_WORKERS,
        once: bool = False, root: Path = REPO, crew_root: Path = gitops.DEFAULT_CREW_ROOT,
        health: Callable[[str], bool] = http_health, paused: Callable[[str], bool] | None = None,
        poll_s: float = 2.0, probe_s: float = 60.0, idle_wait_s: float = 1800.0, handle_signals: bool = False,
        log: Callable[[str], None] = lambda s: print(f"[{now()}] {s}", flush=True)) -> State:
    if paused is None:
        paused = lambda w: is_paused(root, w)  # noqa: E731
    d = Dispatcher(milestone, workers, root, crew_root, health, paused, poll_s, probe_s, idle_wait_s, deadline, log)
    if not handle_signals:
        return d.loop()
    # A plain kill (SIGTERM, what agent tools send) or a closed terminal (SIGHUP) cleans up like Ctrl-C.
    import signal

    def stop(signum, frame):
        raise KeyboardInterrupt(f"signal {signum}")
    old_h = {s: signal.signal(s, stop) for s in (signal.SIGTERM, signal.SIGHUP)}
    try:
        return d.loop()
    finally:
        for s, h in old_h.items():
            signal.signal(s, h)
