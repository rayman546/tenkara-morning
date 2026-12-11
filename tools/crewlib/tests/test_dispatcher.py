import json
import os
import stat
import subprocess
import sys
import tempfile
import unittest
from datetime import datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from crewlib import dispatcher  # noqa: E402
from crewlib.state import State  # noqa: E402

# A fake `pi`: reads FAKE_PI_CFG (json) and keeps call counts in FAKE_PI_COUNTS.
FAKE_PI = r'''#!/usr/bin/env python3
import json, os, sys
cfg = json.load(open(os.environ["FAKE_PI_CFG"]))
counts_f = os.environ["FAKE_PI_COUNTS"]
counts = json.load(open(counts_f)) if os.path.exists(counts_f) else {}
args = sys.argv[1:]
worker = args[args.index("--provider") + 1]
prompt = args[-1]
def say(text, stop="stop"):
    print(json.dumps({"type": "message_end", "message": {"role": "assistant", "stopReason": stop,
          "content": [{"type": "text", "text": text}], "usage": {"input": 10, "output": 5}}}))
def bump(k):
    counts[k] = counts.get(k, 0) + 1
    json.dump(counts, open(counts_f, "w"))
    return counts[k]
if worker in cfg.get("offline", []):
    bump("offline:" + worker)
    sys.stderr.write("Error: connect ECONNREFUSED 127.0.0.1:18083\n"); sys.exit(1)
if prompt.startswith("# Review crew job"):
    n = bump("review")
    open(os.environ["FAKE_PI_COUNTS"] + ".reviewers", "a").write(worker + "\n")
    open(os.environ["FAKE_PI_COUNTS"] + ".review_godot", "a").write(os.environ.get("CREW_AGENT_GODOT_TIMEOUT", "") + "\n")
    seq = cfg.get("reviews", ["APPROVE"])
    r = seq[min(n, len(seq)) - 1]
    if r == "CUT":  # reply cut off at the model's output limit before any verdict
        say("Godot Engine v4.7.2\nFAIL test_x.gd::test_y\n" + "output " * 50, stop="length"); sys.exit(0)
    say(r); sys.exit(0)
if prompt.startswith("# Break crew job"):
    n = bump("break")
    seq = cfg.get("breaks", ["SOUND"])
    r = seq[min(n, len(seq)) - 1]
    if r == "CUT":
        say("running tests " * 50, stop="length"); sys.exit(0)
    say(r); sys.exit(0)
n = bump("work")
open(os.environ["FAKE_PI_COUNTS"] + ".work_godot", "a").write(os.environ.get("CREW_AGENT_GODOT_TIMEOUT", "") + "\n")
if cfg.get("sleep"):
    import time; time.sleep(cfg["sleep"])
if cfg.get("needs"):
    say("NEEDS: game/other.gd: add a signal"); sys.exit(0)
import re
jid = (re.search(r"# Crew job (\S+):", " ".join(args)) or [None, "?"])[1]
for path, line in cfg.get("write_by_job", {}).get(jid, cfg.get("write", {})).items():
    with open(path, "a") as f:
        f.write(line + " " + jid + "\n")
say("changed things")
'''


class DispatcherCase(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        base = Path(self.tmp.name)
        self.repo = base / "repo"
        self.repo.mkdir()
        g = lambda *a: subprocess.run(["git", *a], cwd=self.repo, check=True, capture_output=True)
        g("init", "-q", "-b", "main")
        g("config", "user.email", "t@t")
        g("config", "user.name", "t")
        (self.repo / "a.gd").write_text("base\n")
        (self.repo / "b.gd").write_text("base\n")
        (self.repo / ".gitignore").write_text("crew/state/\ncrew/runs/\n.godot/\n")
        g("add", ".")
        g("commit", "-qm", "init")
        self.crew_root = base / "tm-crew"
        fake = base / "fake-pi"
        fake.write_text(FAKE_PI)
        fake.chmod(fake.stat().st_mode | stat.S_IEXEC)
        godot = base / "fake-godot"
        godot.write_text("#!/bin/sh\nmkdir -p .godot/imported\n")
        godot.chmod(godot.stat().st_mode | stat.S_IEXEC)
        self.cfg = base / "cfg.json"
        self.counts = base / "counts.json"
        self.env = {"CREW_PI_BIN": str(fake), "CREW_GODOT_BIN": str(godot),
                    "FAKE_PI_CFG": str(self.cfg), "FAKE_PI_COUNTS": str(self.counts)}
        self.old_env = {k: os.environ.get(k) for k in self.env}
        os.environ.update(self.env)
        self.health = {"tomato": True, "msi": True, "beelink": True}

    def tearDown(self):
        for k, v in self.old_env.items():
            if v is None:
                os.environ.pop(k, None)
            else:
                os.environ[k] = v
        self.tmp.cleanup()

    def config(self, **cfg):
        self.cfg.write_text(json.dumps(cfg))

    def queue(self, *jobs):
        d = self.repo / "crew" / "queue" / "m1"
        d.mkdir(parents=True, exist_ok=True)
        for i, j in enumerate(jobs):
            base = {"title": j["id"], "size": "S", "owns": ["a.gd"], "brief": "do", "checks": ["true"], "review": False}
            base.update(j)
            (d / f"{i:02d}-{j['id']}.json").write_text(json.dumps(base))

    def run_m1(self, workers=("tomato",), **kw):
        kw.setdefault("health", lambda w: self.health[w])
        kw.setdefault("paused", lambda w: False)
        return dispatcher.run("m1", overnight=False, deadline=kw.pop("deadline", None), workers=list(workers),
                              root=self.repo, crew_root=self.crew_root, poll_s=0.05, probe_s=0.1, idle_wait_s=3, **kw)

    def integ_file(self, name):
        return subprocess.run(["git", "show", f"crew/m1/integration:{name}"], cwd=self.repo,
                              capture_output=True, text=True).stdout

    def counts_get(self, k):
        return json.loads(self.counts.read_text()).get(k, 0) if self.counts.exists() else 0


class TestDispatcher(DispatcherCase):
    def test_happy_path_merges(self):
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1"})
        st = self.run_m1()
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertEqual(st.jobs["j1"]["attempts"], 1)
        self.assertIn("agent", self.integ_file("a.gd"))
        log = subprocess.run(["git", "log", "-3", "--format=%B", "crew/m1/integration"], cwd=self.repo,
                             capture_output=True, text=True).stdout
        self.assertIn("Crew-Job: j1", log)
        self.assertEqual(State.load("m1", self.repo).jobs["j1"]["status"], "merged")

    def test_retry_then_pass(self):
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1", "checks": ["test $(grep -c agent a.gd) -ge 2"]})
        st = self.run_m1()
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertEqual(st.jobs["j1"]["attempts"], 2)

    def test_max_attempts_fails(self):
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1", "checks": ["echo nope; false"], "max_attempts": 2})
        st = self.run_m1()
        self.assertEqual(st.jobs["j1"]["status"], "failed")
        self.assertEqual(st.jobs["j1"]["attempts"], 2)
        self.assertIn("nope", st.jobs["j1"]["note"])
        self.assertEqual(self.integ_file("a.gd"), "base\n")

    def test_ownership_violation_fails(self):
        self.config(write={"a.gd": "agent", "b.gd": "sneaky"})
        self.queue({"id": "j1"})
        st = self.run_m1()
        self.assertEqual(st.jobs["j1"]["status"], "failed")
        self.assertIn("b.gd", st.jobs["j1"]["note"])

    def test_empty_diff_fails(self):
        self.config(write={})
        self.queue({"id": "j1"})
        st = self.run_m1()
        self.assertEqual(st.jobs["j1"]["status"], "failed")
        self.assertIn("no changes", st.jobs["j1"]["note"])

    def test_offline_requeues_without_attempt(self):
        self.config(write={"a.gd": "agent"}, offline=["msi"])
        self.queue({"id": "j1"})
        self.health["msi"] = False
        st = self.run_m1(workers=("msi", "tomato"))
        self.assertEqual(self.counts_get("offline:msi"), 1)
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertEqual(st.jobs["j1"]["worker"], "tomato")
        self.assertEqual(st.jobs["j1"]["attempts"], 1)
        self.assertEqual(st.workers["msi"], "offline")

    def test_review_changes_then_approve(self):
        self.config(write={"a.gd": "agent"}, reviews=["CHANGES:\n- do more", "APPROVE"])
        self.queue({"id": "j1", "review": True, "worker": "tomato"})
        st = self.run_m1(workers=("tomato", "beelink"))
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertEqual(self.counts_get("review"), 2)
        self.assertEqual(self.counts_get("work"), 2)
        self.assertEqual(st.jobs["j1"]["review"], "APPROVE")

    def test_second_changes_needs_orchestrator(self):
        self.config(write={"a.gd": "agent"}, reviews=["CHANGES:\n- a", "CHANGES:\n- b"])
        self.queue({"id": "j1", "review": True, "worker": "tomato"})
        st = self.run_m1(workers=("tomato", "beelink"))
        self.assertEqual(st.jobs["j1"]["status"], "needs-orchestrator")
        self.assertIn("b", st.jobs["j1"]["note"])

    def test_never_self_review(self):
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1", "review": True, "worker": "beelink"})
        st = self.run_m1(workers=("tomato", "beelink"))
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        reviewers = Path(str(self.counts) + ".reviewers").read_text().split()
        self.assertEqual(reviewers, ["tomato"])

    def test_reviews_do_not_deadlock(self):
        # all three workers finish at once and each needs a reviewer: a worker that is only
        # waiting for its own review must be able to review someone else's job
        self.queue({"id": "j1", "review": True, "worker": "tomato"}, {"id": "j2", "review": True, "worker": "msi", "owns": ["b.gd"]},
                   {"id": "j3", "review": True, "worker": "beelink", "owns": ["c.gd"]})
        self.config(write_by_job={"j1": {"a.gd": "agent"}, "j2": {"b.gd": "agent"}, "j3": {"c.gd": "agent"}})
        st = self.run_m1(workers=("tomato", "msi", "beelink"))
        for j in ("j1", "j2", "j3"):
            self.assertNotIn("no reviewer", st.jobs[j].get("note", ""), j)
            self.assertIsNotNone(st.jobs[j]["reviewer"], j)
            self.assertEqual(st.jobs[j]["status"], "merged", j)

    def test_offline_reviewer_is_not_a_verdict(self):
        # a reviewer whose model is unreachable must not count as "CHANGES": find another reviewer
        self.config(write={"a.gd": "agent"}, offline=["beelink"])
        self.health["beelink"] = False
        self.queue({"id": "j1", "review": True, "worker": "tomato"})
        st = self.run_m1(workers=("tomato", "msi", "beelink"))
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertEqual(st.jobs["j1"]["review"], "APPROVE")
        self.assertEqual(self.counts_get("work"), 1)
        self.assertEqual(st.jobs["j1"]["reviewer"], "msi")

    def test_cloud_is_preferred_reviewer_and_never_codes(self):
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1", "review": True}, {"id": "j2", "review": True, "owns": ["b.gd"]})
        self.config(write_by_job={"j1": {"a.gd": "agent"}, "j2": {"b.gd": "agent"}})
        self.health["cloud"] = True
        st = self.run_m1(workers=("tomato", "msi", "cloud"))
        for j in ("j1", "j2"):
            self.assertEqual(st.jobs[j]["status"], "merged", j)
            self.assertIn(st.jobs[j]["worker"], ("tomato", "msi"), j)
        self.assertIn("cloud", Path(str(self.counts) + ".reviewers").read_text().split())

    def counts_of(self, k):
        return json.loads(self.counts.read_text()).get(k, 0) if self.counts.exists() else 0

    def test_breaker_gaps_go_back_to_author_then_merge(self):
        self.queue({"id": "j1", "review": True})
        self.config(write={"a.gd": "agent"}, breaks=["GAPS:\n- returns a hard-coded value", "SOUND"])
        st = self.run_m1(workers=("tomato", "cloud", "breaker"))
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertEqual(st.jobs["j1"]["breaker"], "SOUND")
        self.assertEqual(self.counts_of("break"), 2)
        self.assertEqual(self.counts_of("work"), 2)  # the job, then the fix for the breaker's gaps
        prompts = " ".join(p.read_text() for p in (self.repo / "crew" / "runs").rglob("prompt-*.md"))
        self.assertIn("hard-coded value", prompts)

    def test_breaker_gaps_twice_needs_orchestrator(self):
        self.queue({"id": "j1", "review": True})
        self.config(write={"a.gd": "agent"}, breaks=["GAPS:\n- x", "GAPS:\n- still x"])
        st = self.run_m1(workers=("tomato", "cloud", "breaker"))
        self.assertEqual(st.jobs["j1"]["status"], "needs-orchestrator")
        self.assertIn("still x", st.jobs["j1"]["note"])

    def test_unreachable_breaker_does_not_block(self):
        self.queue({"id": "j1", "review": True})
        self.config(write={"a.gd": "agent"}, offline=["breaker"])
        st = self.run_m1(workers=("tomato", "cloud", "breaker"))
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertIn("breaker", st.jobs["j1"]["note"])

    def test_breaker_only_runs_when_in_crew_and_never_reviews_or_codes(self):
        self.queue({"id": "j1", "review": True})
        self.config(write={"a.gd": "agent"})
        st = self.run_m1(workers=("tomato", "cloud"))
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertEqual(self.counts_of("break"), 0)
        self.queue({"id": "j2", "review": True, "owns": ["b.gd"]})
        self.config(write={"b.gd": "agent"})
        st = self.run_m1(workers=("tomato", "breaker"))
        self.assertEqual(st.jobs["j2"]["status"], "needs-orchestrator")  # the breaker is not a reviewer
        self.assertNotIn("breaker", Path(str(self.counts) + ".reviewers").read_text().split())

    def add_job_later(self, delay, name, body):
        import threading
        p = self.repo / "crew" / "queue" / "m1" / name
        t = threading.Timer(delay, lambda: p.write_text(body))
        t.start()
        self.addCleanup(t.cancel)

    def test_job_added_mid_run_starts_in_parallel(self):
        self.queue({"id": "j1"})
        self.config(write_by_job={"j1": {"a.gd": "agent"}, "j2": {"b.gd": "agent"}}, sleep=3)
        j2 = {"id": "j2", "title": "j2", "size": "S", "owns": ["b.gd"], "brief": "do", "checks": ["true"], "review": False}
        self.add_job_later(0.5, "01-j2.json", json.dumps(j2))
        t0 = __import__("time").time()
        st = self.run_m1(workers=("tomato", "msi"))
        self.assertEqual(st.jobs["j2"]["status"], "merged")
        self.assertEqual({st.jobs["j1"]["worker"], st.jobs["j2"]["worker"]}, {"tomato", "msi"})
        self.assertLess(__import__("time").time() - t0, 6.5)  # ran side by side, not one after the other

    def test_small_job_goes_to_small_worker_big_job_to_tomato(self):
        # Topher 2026-12-10: msi sat idle because tomato grabbed the first-listed S job,
        # leaving an M job that only tomato may take.
        self.config(write_by_job={"s1": {"a.gd": "agent"}, "m1": {"b.gd": "agent"}}, sleep=1)
        self.queue({"id": "s1", "size": "S"}, {"id": "m1", "size": "M", "owns": ["b.gd"]})
        st = self.run_m1(workers=("tomato", "msi"))
        self.assertEqual(st.jobs["s1"]["worker"], "msi")
        self.assertEqual(st.jobs["m1"]["worker"], "tomato")

    def test_tomato_still_takes_small_jobs_when_msi_is_busy(self):
        self.config(write_by_job={"s1": {"a.gd": "agent"}, "s2": {"b.gd": "agent"}}, sleep=1)
        self.queue({"id": "s1", "size": "S"}, {"id": "s2", "size": "S", "owns": ["b.gd"]})
        st = self.run_m1(workers=("tomato", "msi"))
        self.assertEqual({st.jobs["s1"]["worker"], st.jobs["s2"]["worker"]}, {"tomato", "msi"})

    def test_reviewer_godot_is_capped_at_4_minutes_author_is_not(self):
        # Topher 2026-12-10: a reviewer's never-quitting Godot probe held the only reviewer for 10 min.
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1", "review": True})
        st = self.run_m1(workers=("tomato", "msi"))
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        rg = Path(str(self.counts) + ".review_godot").read_text().split()
        wg = Path(str(self.counts) + ".work_godot").read_text().split("\n")
        self.assertEqual(rg, ["240"])
        self.assertEqual(wg[0], "")  # authors keep the wrapper's default (600 s)

    def test_job_waiting_for_a_reviewer_says_so(self):
        import threading, time as _t
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1", "review": True})
        seen, done = set(), threading.Event()
        def watch():
            while not done.is_set():
                try:
                    seen.add(State.load("m1", self.repo).jobs.get("j1", {}).get("status"))
                except Exception:
                    pass
                _t.sleep(0.02)
        th = threading.Thread(target=watch, daemon=True); th.start()
        from unittest import mock
        def busy_reviewer(_self, author):  # the only reviewer is busy for a while, then never frees up
            _t.sleep(0.5)
            return None, False
        with mock.patch.object(dispatcher.Dispatcher, "get_reviewer", busy_reviewer):
            st = self.run_m1(workers=("tomato", "msi"))
        done.set(); th.join(1)
        self.assertIn("waiting-review", seen)
        self.assertEqual(st.jobs["j1"]["status"], "needs-orchestrator")

    def test_half_written_job_file_does_not_crash_the_run(self):
        self.queue({"id": "j1"})
        self.config(write={"a.gd": "agent"}, sleep=2)
        self.add_job_later(0.3, "01-j2.json", '{"id": "j2", "tit')
        st = self.run_m1()
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertNotIn("j2", st.jobs)

    def test_cut_off_review_is_retried_not_a_verdict(self):
        self.queue({"id": "j1", "review": True})
        self.config(write={"a.gd": "agent"}, reviews=["CUT", "APPROVE"])
        st = self.run_m1(workers=("tomato", "cloud"))
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertEqual(self.counts_of("review"), 2)
        self.assertEqual(self.counts_of("work"), 1)  # no pointless fix round for the author

    def test_cut_off_breaker_is_retried(self):
        self.queue({"id": "j1", "review": True})
        self.config(write={"a.gd": "agent"}, breaks=["CUT", "SOUND"])
        st = self.run_m1(workers=("tomato", "cloud", "breaker"))
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertEqual(st.jobs["j1"]["breaker"], "SOUND")
        self.assertEqual(self.counts_of("break"), 2)

    def test_breaker_round_two_sees_its_round_one_notes(self):
        self.queue({"id": "j1", "review": True})
        self.config(write={"a.gd": "agent"}, breaks=["GAPS:\n- the lane test checks a comment", "SOUND"])
        self.run_m1(workers=("tomato", "cloud", "breaker"))
        p2 = next((self.repo / "crew" / "runs").rglob("break-2/prompt-1.md")).read_text()
        self.assertIn("the lane test checks a comment", p2)

    def test_jobs_left_mid_flight_by_a_dead_run_are_requeued(self):
        self.queue({"id": "j1", "review": True})
        self.config(write={"a.gd": "agent"})
        st = State.load("m1", self.repo)
        st.sync_jobs(["j1"])
        st.update("j1", status="reviewing", worker="tomato", reviewer="cloud")  # a run killed with SIGKILL
        st.save()
        st = self.run_m1(workers=("tomato", "cloud"))
        self.assertEqual(st.jobs["j1"]["status"], "merged")

    def test_sigterm_stops_pi_and_requeues(self):
        import signal, textwrap, time as _t
        self.queue({"id": "j1"})
        self.config(write={"a.gd": "agent"}, sleep=60)
        script = textwrap.dedent(f"""
            import sys
            sys.path.insert(0, {str(Path(dispatcher.__file__).resolve().parents[1])!r})
            from pathlib import Path
            from crewlib import dispatcher
            dispatcher.run("m1", workers=["tomato"], root=Path({str(self.repo)!r}), crew_root=Path({str(self.crew_root)!r}),
                           health=lambda w: True, paused=lambda w: False, poll_s=0.05, idle_wait_s=3, handle_signals=True)
        """)
        p = subprocess.Popen([sys.executable, "-c", script], env=os.environ.copy(),
                             stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        for _ in range(100):
            if self.counts_of("work"):
                break
            _t.sleep(0.1)
        _t.sleep(0.5)
        p.send_signal(signal.SIGTERM)
        p.wait(timeout=20)
        st = State.load("m1", self.repo)
        self.assertEqual(st.jobs["j1"]["status"], "queued")
        left = subprocess.run(["pgrep", "-f", "fake-pi"], capture_output=True, text=True).stdout.split()
        self.assertEqual(left, [])

    def test_retried_job_gets_fresh_times(self):
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1"})
        st = State.load("m1", self.repo)
        st.sync_jobs(["j1"])
        st.update("j1", started="2000-01-01T00:00:00.000", ended="2000-01-01T00:05:00.000")
        d = dispatcher.Dispatcher("m1", ["tomato"], self.repo, self.crew_root, lambda w: True, lambda w: False,
                                  0.05, 0.1, 3, None, lambda s: None)
        d.run_job_safe = lambda job, w: None  # only the hand-out step
        d.assign()
        for t in d.threads:
            t.join()
        self.assertIsNone(d.st.jobs["j1"]["ended"])
        self.assertGreater(d.st.jobs["j1"]["started"], "2001")

    def test_interrupt_requeues_and_stops_pi(self):
        self.config(write={"a.gd": "agent"}, sleep=30)
        self.queue({"id": "j1"}, {"id": "j2", "owns": ["b.gd"]})
        calls = {"n": 0}

        def paused(w):
            calls["n"] += 1
            if calls["n"] >= 2:
                import time; time.sleep(0.5)
                raise KeyboardInterrupt
            return False
        t0 = __import__("time").time()
        with self.assertRaises(KeyboardInterrupt):
            self.run_m1(workers=("tomato", "msi"), paused=paused)
        self.assertLess(__import__("time").time() - t0, 20)
        st = State.load("m1", self.repo)
        self.assertEqual(st.jobs["j1"]["status"], "queued")
        self.assertIn("interrupted", st.jobs["j1"]["note"])

    def test_no_reviewer_available(self):
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1", "review": True})
        st = self.run_m1(workers=("tomato",))
        self.assertEqual(st.jobs["j1"]["status"], "needs-orchestrator")
        self.assertIn("reviewer", st.jobs["j1"]["note"])

    def test_needs_blocks(self):
        self.config(needs=True)
        self.queue({"id": "j1"})
        st = self.run_m1()
        self.assertEqual(st.jobs["j1"]["status"], "blocked")
        self.assertEqual(st.jobs["j1"]["needs"], ["game/other.gd: add a signal"])

    def test_deadline_stops_new_jobs(self):
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1"})
        st = self.run_m1(deadline=datetime.now() - timedelta(minutes=1))
        self.assertEqual(st.jobs["j1"]["status"], "queued")
        self.assertEqual(self.counts_get("work"), 0)

    def test_dependency_order(self):
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j2", "deps": ["j1"]}, {"id": "j1"})
        st = self.run_m1(workers=("tomato", "msi"))
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertEqual(st.jobs["j2"]["status"], "merged")
        self.assertLess(st.jobs["j1"]["ended"], st.jobs["j2"]["started"])

    def test_paused_worker_gets_nothing(self):
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1"})
        st = self.run_m1(workers=("tomato", "msi"), paused=lambda w: w == "tomato")
        self.assertEqual(st.jobs["j1"]["worker"], "msi")

    def test_conflict_requeues_once(self):
        self.config(write={"a.gd": "agent"})
        self.queue({"id": "j1"}, {"id": "j2"})
        st = self.run_m1(workers=("tomato", "msi"))
        # both append to a.gd from the same base: second merge conflicts, is re-run on the new head, merges
        self.assertEqual(st.jobs["j1"]["status"], "merged")
        self.assertEqual(st.jobs["j2"]["status"], "merged")
        self.assertEqual(self.integ_file("a.gd").count("agent"), 2)


if __name__ == "__main__":
    unittest.main()
