import json
import os
import stat
import sys
import tempfile
import time
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from crewlib import pi_runner, prompts  # noqa: E402
from crewlib.checks import CheckResult  # noqa: E402
from crewlib.jobs import Job  # noqa: E402


def job(**kw):
    d = dict(id="j1", title="Fill fact sheet", size="M", owns=["game/scripts/fact_sheet.gd"],
             brief="Make FactSheet.build() return the fields.", checks=["tools/crew-check gshot s.json"],
             context=["PROGRESS.md#R3"])
    d.update(kw)
    return Job(**d)


class TestPrompts(unittest.TestCase):
    def test_job_prompt_has_owns_checks_brief(self):
        p = prompts.build_job_prompt(job(), "msi")
        for s in ("game/scripts/fact_sheet.gd", "tools/crew-check gshot s.json", "FactSheet.build()", "PROGRESS.md#R3", "NEEDS:"):
            self.assertIn(s, p)

    def test_fix_prompt_has_tail(self):
        p = prompts.build_fix_prompt(CheckResult(False, "make test", "line1\nAssertion failed: x"))
        self.assertIn("make test", p)
        self.assertIn("Assertion failed: x", p)

    def test_review_prompt(self):
        p = prompts.build_review_prompt(job(), "diff --git a/x b/x\n+hello")
        self.assertIn("+hello", p)
        self.assertIn("APPROVE", p)
        self.assertIn("CHANGES:", p)

    def test_parse_review(self):
        self.assertEqual(prompts.parse_review("APPROVE\nlooks good")[0], "APPROVE")
        v, notes = prompts.parse_review("CHANGES:\n- x is wrong")
        self.assertEqual(v, "CHANGES")
        self.assertIn("x is wrong", notes)
        self.assertEqual(prompts.parse_review("looks fine to me")[0], "UNCLEAR")
        self.assertEqual(prompts.parse_review("\n\n**APPROVE**")[0], "APPROVE")

    def test_parse_review_verdict_at_end(self):
        self.assertEqual(prompts.parse_review("The diff matches.\nTests fail as required.\n\nAPPROVE")[0], "APPROVE")
        v, notes = prompts.parse_review("Looked at it.\n\nCHANGES:\n- rename x\n- add y")
        self.assertEqual(v, "CHANGES")
        self.assertIn("rename x", notes)
        self.assertEqual(prompts.parse_review("I would APPROVE this if x were fixed")[0], "UNCLEAR")

    def test_extract_needs(self):
        t = "did stuff\nNEEDS: game/x.gd: add signal foo\n  NEEDS: tests/y.gd: fixture\nok"
        self.assertEqual(prompts.extract_needs(t), ["game/x.gd: add signal foo", "tests/y.gd: fixture"])


class TestRunPi(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.d = Path(self.tmp.name)
        self.fake = self.d / "fake-pi"

    def tearDown(self):
        os.environ.pop("CREW_PI_BIN", None)
        self.tmp.cleanup()

    def fake_pi(self, body):
        self.fake.write_text("#!/bin/sh\n" + body + "\n")
        self.fake.chmod(self.fake.stat().st_mode | stat.S_IEXEC)
        os.environ["CREW_PI_BIN"] = str(self.fake)

    def fake_godot(self, body):
        g = self.d / "real-godot"
        g.write_text("#!/bin/sh\n" + body + "\n")
        g.chmod(g.stat().st_mode | stat.S_IEXEC)
        os.environ["CREW_GODOT_BIN"] = str(g)
        self.addCleanup(os.environ.pop, "CREW_GODOT_BIN", None)

    def test_agent_godot_hang_is_cut_off(self):
        # a probe script with an error never reaches quit(): headless Godot hangs forever
        self.fake_godot("sleep 60")
        os.environ["CREW_AGENT_GODOT_TIMEOUT"] = "1"
        self.addCleanup(os.environ.pop, "CREW_AGENT_GODOT_TIMEOUT", None)
        self.fake_pi(f"godot --headless -s probe.gd > {self.d}/out 2>&1; echo $? > {self.d}/rc")
        t = time.time()
        pi_runner.run_pi("tomato", self.d, "hi", self.d / "run", limit_s=60)
        self.assertLess(time.time() - t, 20)
        self.assertEqual((self.d / "rc").read_text().strip(), "124")
        self.assertIn("quit()", (self.d / "out").read_text())

    def test_agent_godot_passes_args_and_exit_code(self):
        self.fake_godot(f'echo "$@" > {self.d}/args; exit 3')
        self.fake_pi(f"godot --headless --path . -s 'a b.gd'; echo $? > {self.d}/rc")
        pi_runner.run_pi("tomato", self.d, "hi", self.d / "run", limit_s=60)
        self.assertEqual((self.d / "args").read_text().strip(), "--headless --path . -s a b.gd")
        self.assertEqual((self.d / "rc").read_text().strip(), "3")

    def test_agent_godot_limit_covers_long_gshot(self):
        self.fake_godot(f"echo $CREW_GODOT_LIMIT_S > {self.d}/limit")
        self.fake_pi(f"GSHOT_TIMEOUT=1200 godot -x")
        pi_runner.run_pi("tomato", self.d, "hi", self.d / "run", limit_s=60)
        self.assertEqual((self.d / "limit").read_text().strip(), "1260")

    def test_timeout_kills(self):
        self.fake_pi(f"echo $$ > {self.d}/pid\nsleep 30 & wait")
        t = time.time()
        r = pi_runner.run_pi("tomato", self.d, "hi", self.d / "run", limit_s=1)
        self.assertTrue(r.timed_out)
        self.assertLess(time.time() - t, 15)
        pid = int((self.d / "pid").read_text())
        self.assertFalse(Path(f"/proc/{pid}").exists())

    def test_kill_all_stops_running_pi(self):
        import threading
        self.fake_pi(f"echo $$ > {self.d}/pid\nsleep 30 & wait")
        t = threading.Thread(target=pi_runner.run_pi, args=("tomato", self.d, "hi", self.d / "run", 60))
        t.start()
        for _ in range(50):
            if (self.d / "pid").exists():
                break
            time.sleep(0.1)
        pi_runner.kill_all()
        t.join(timeout=20)
        self.assertFalse(t.is_alive())
        pid = int((self.d / "pid").read_text())
        self.assertFalse(Path(f"/proc/{pid}").exists())

    def test_offline_detected(self):
        self.fake_pi("echo 'Error: connect ECONNREFUSED 127.0.0.1:18083' >&2; exit 1")
        r = pi_runner.run_pi("msi", self.d, "hi", self.d / "run", limit_s=10)
        self.assertTrue(r.offline)

    def test_api_error_counts_as_offline(self):
        ev = {"type": "message_end", "message": {"role": "assistant", "content": [], "stopReason": "error",
                                                 "errorMessage": "402 Insufficient credits"}}
        self.fake_pi("echo '" + json.dumps(ev) + "'")
        r = pi_runner.run_pi("cloud", self.d, "hi", self.d / "run", limit_s=10)
        self.assertTrue(r.offline)

    def test_cloud_uses_its_own_model(self):
        self.fake_pi(f'printf "%s\\n" "$@" > {self.d}/args')
        pi_runner.run_pi("cloud", self.d, "hi", self.d / "run", limit_s=10)
        args = (self.d / "args").read_text().splitlines()
        self.assertEqual(args[args.index("--model") + 1], "deepseek/deepseek-v4.1-flash-1017")

    def test_reply_cut_off_at_output_limit_is_flagged(self):
        ev = {"type": "message_end", "message": {"role": "assistant", "stopReason": "length",
              "content": [{"type": "text", "text": "Godot Engine v4.7.2 ..."}], "usage": {"input": 5, "output": 8192}}}
        self.fake_pi("echo '" + json.dumps(ev) + "'")
        r = pi_runner.run_pi("cloud", self.d, "hi", self.d / "run", limit_s=10)
        self.assertTrue(r.truncated)
        self.assertFalse(r.offline)

    def test_breaker_prompt_is_proportionate(self):
        from types import SimpleNamespace
        job = SimpleNamespace(id="j", title="t", brief="b", owns=["a.gd"], checks=["true"])
        p1 = prompts.build_break_prompt(job, "diff")
        self.assertIn("at most 3", p1)
        self.assertIn("Do not paste", p1)
        p2 = prompts.build_break_prompt(job, "diff", previous="- gap one")
        self.assertIn("- gap one", p2)
        self.assertIn("Do not paste", prompts.build_review_prompt(job, "diff"))

    def test_parse_break(self):
        self.assertEqual(prompts.parse_break("SOUND\nno gaps")[0], "SOUND")
        v, notes = prompts.parse_break("I read the tests.\n**GAPS:**\n- only checks one lane")
        self.assertEqual((v, notes), ("GAPS", "- only checks one lane"))
        self.assertEqual(prompts.parse_break("hmm")[0], "UNCLEAR")
        self.assertEqual(prompts.parse_review("SOUND")[0], "UNCLEAR")

    def test_breaker_gets_key_and_no_edit_tools(self):
        from unittest import mock
        self.fake_pi(f'echo "$OPENROUTER_API_KEY" > {self.d}/key; printf "%s\\n" "$@" > {self.d}/args')
        with mock.patch("crewlib.pi_runner.openrouter_key", return_value="sk-test-123"):
            pi_runner.run_pi("breaker", self.d, "hi", self.d / "run", limit_s=10)
        self.assertEqual((self.d / "key").read_text().strip(), "sk-test-123")
        args = (self.d / "args").read_text().splitlines()
        self.assertEqual(args[args.index("--tools") + 1], "read,bash")
        self.assertEqual(args[args.index("--provider") + 1], "breaker")

    def test_cloud_gets_openrouter_key_in_env(self):
        from unittest import mock
        self.fake_pi(f'echo "$OPENROUTER_API_KEY" > {self.d}/key')
        with mock.patch("crewlib.pi_runner.openrouter_key", return_value="sk-test-123"):
            pi_runner.run_pi("cloud", self.d, "hi", self.d / "run", limit_s=10)
        self.assertEqual((self.d / "key").read_text().strip(), "sk-test-123")

    def test_json_final_text_and_tokens(self):
        ev = [{"type": "message_end", "message": {"role": "assistant", "content": [{"type": "text", "text": "first"}],
                                                  "usage": {"input": 100, "output": 10}}},
              {"type": "message_end", "message": {"role": "assistant", "content": [{"type": "text", "text": "done\nNEEDS: a: b"}],
                                                  "usage": {"input": 200, "output": 20}}}]
        lines = "\n".join("echo '" + json.dumps(e) + "'" for e in ev)
        self.fake_pi(lines)
        r = pi_runner.run_pi("tomato", self.d, "hi", self.d / "run", limit_s=10)
        self.assertEqual(r.exit, 0)
        self.assertFalse(r.offline or r.timed_out)
        self.assertEqual(r.final_text, "done\nNEEDS: a: b")
        self.assertEqual((r.tokens_in, r.tokens_out), (300, 30))

    def test_args_include_profile_and_resume(self):
        self.fake_pi(f'printf "%s\\n" "$@" > {self.d}/args')
        pi_runner.run_pi("beelink", self.d, "hi", self.d / "run", limit_s=10, resume=True)
        args = (self.d / "args").read_text().splitlines()
        for a in ("-p", "--agent-dir", "--provider", "beelink", "--no-extensions", "-e", "--no-skills", "--no-mcp",
                  "--session", "--mode", "json"):
            self.assertIn(a, args)
        self.assertTrue(args[args.index("-e") + 1].endswith("guard.ts"))
        self.assertTrue(args[args.index("--session") + 1].endswith("session.jsonl"))
