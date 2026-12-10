import json
import sys
import tempfile
import unittest
from datetime import datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from crewlib import infra  # noqa: E402
from crewlib.state import is_paused  # noqa: E402


class FakeShell:
    """Records commands; answers from a dict of substring -> (rc, out)."""

    def __init__(self, answers):
        self.answers, self.calls = answers, []

    def __call__(self, cmd, timeout=30):
        s = " ".join(cmd)
        self.calls.append(s)
        for k, v in self.answers.items():
            if k in s:
                return v
        return (0, "")

    def ran(self, sub):
        return any(sub in c for c in self.calls)


class FakePopen:
    n = 1000

    def __init__(self, cmd, **kw):
        FakePopen.n += 1
        self.pid, self.cmd = FakePopen.n, cmd


class InfraCase(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()


class TestLock(InfraCase):
    def test_fresh_lock_blocks_other(self):
        self.assertTrue(infra.acquire_lock(self.root, "claude")[0])
        ok, holder = infra.acquire_lock(self.root, "gemini")
        self.assertFalse(ok)
        self.assertEqual(holder["who"], "claude")

    def test_same_orchestrator_reacquires(self):
        infra.acquire_lock(self.root, "claude")
        self.assertTrue(infra.acquire_lock(self.root, "claude")[0])

    def test_stale_lock_taken_over(self):
        (self.root / "crew").mkdir()
        old = (datetime.now() - timedelta(hours=13)).isoformat()
        (self.root / "crew" / "ORCHESTRATOR").write_text(json.dumps({"who": "gemini", "since": old}))
        self.assertTrue(infra.acquire_lock(self.root, "claude")[0])

    def test_release_only_own(self):
        infra.acquire_lock(self.root, "claude")
        infra.release_lock(self.root, "gemini")
        self.assertTrue((self.root / "crew" / "ORCHESTRATOR").exists())
        infra.release_lock(self.root, "claude")
        self.assertFalse((self.root / "crew" / "ORCHESTRATOR").exists())


class TestTemp(unittest.TestCase):
    def test_hysteresis(self):
        g = infra.TempGate(hot=95, cool=85)
        self.assertFalse(g.update(80))
        self.assertTrue(g.update(96))
        self.assertTrue(g.update(90))
        self.assertFalse(g.update(84))
        self.assertFalse(g.update(None))

    def test_parse_temp(self):
        sh = FakeShell({"k10temp": (0, "71250\n68000\n")})
        self.assertEqual(infra.beelink_temp_c(sh), 71.25)
        self.assertIsNone(infra.beelink_temp_c(FakeShell({"k10temp": (255, "")})))


class TestUpDown(InfraCase):
    def up(self, answers, workers=("tomato",), health=lambda w: True):
        self.sh = FakeShell(answers)
        return infra.up(self.root, list(workers), sh=self.sh, health=health, popen=FakePopen, wait_s=0, poll_s=0)

    def test_tomato_uses_running_model(self):
        r = self.up({"list-units": (0, "strata-qwen4-256k-vision.service loaded active running")})
        self.assertEqual(r["tomato"], "ok")
        self.assertFalse(self.sh.ran("start strata"))

    def test_tomato_gpu_busy(self):
        r = self.up({"list-units": (0, ""), "is-active comfyui": (0, "active")})
        self.assertTrue(r["tomato"].startswith("offline: gpu busy"))
        self.assertFalse(self.sh.ran("start strata"))

    def test_tomato_starts_model_when_free(self):
        r = self.up({"list-units": (0, ""), "is-active comfyui": (3, "inactive"), "pgrep": (1, "")})
        self.assertEqual(r["tomato"], "ok")
        self.assertTrue(self.sh.ran("start strata-qwen4-256k.service"))
        self.assertEqual(json.loads((self.root / "crew/state/infra.json").read_text())["started"], ["tomato"])

    def test_beelink_started_and_tunneled(self):
        r = self.up({"is-active llama-server-qwen4": (3, "inactive")}, workers=("beelink",))
        self.assertEqual(r["beelink"], "ok")
        self.assertTrue(self.sh.ran("start llama-server-qwen4.service"))
        st = json.loads((self.root / "crew/state/infra.json").read_text())
        self.assertIn("beelink", st["started"])
        self.assertIn("beelink", st["tunnels"])

    def test_remote_already_running_not_recorded(self):
        self.up({"is-active llama-qwen4": (0, "active")}, workers=("msi",))
        self.assertFalse(self.sh.ran("start llama-qwen4"))
        st = json.loads((self.root / "crew/state/infra.json").read_text())
        self.assertNotIn("msi", st["started"])

    def test_offline_when_health_fails(self):
        r = self.up({"is-active llama-qwen4": (0, "active")}, workers=("msi",), health=lambda w: False)
        self.assertTrue(r["msi"].startswith("offline"))

    def test_down_stops_only_what_up_started(self):
        self.up({"is-active llama-server-qwen4": (3, "inactive"), "is-active llama-qwen4": (0, "active")},
                workers=("msi", "beelink"))
        sh = FakeShell({})
        infra.down(self.root, sh=sh, kill=lambda pid: None)
        self.assertTrue(sh.ran("stop llama-server-qwen4.service"))
        self.assertFalse(sh.ran("stop llama-qwen4.service"))
        st = json.loads((self.root / "crew/state/infra.json").read_text())
        self.assertEqual(st["started"], [])
        self.assertEqual(st["tunnels"], {})


class TestPause(InfraCase):
    def test_pause_flags(self):
        infra.pause(self.root, "tomato")
        self.assertTrue(is_paused(self.root, "tomato"))
        infra.resume(self.root, "tomato", sh=FakeShell({}))
        self.assertFalse(is_paused(self.root, "tomato"))

    def test_resume_tomato_restarts_model_during_run(self):
        infra.acquire_lock(self.root, "claude")
        (self.root / "crew/state").mkdir(parents=True, exist_ok=True)
        (self.root / "crew/state/tomato-unit").write_text("strata-qwen4-256k-vision.service\n")
        sh = FakeShell({"list-units": (0, "")})
        infra.resume(self.root, "tomato", sh=sh)
        self.assertTrue(sh.ran("start strata-qwen4-256k-vision.service"))

    def test_resume_tomato_no_run_leaves_gpu(self):
        sh = FakeShell({"list-units": (0, "")})
        infra.resume(self.root, "tomato", sh=sh)
        self.assertFalse(sh.ran("start"))

    def test_paused_fn_combines_flag_and_heat(self):
        temps = iter([97.0, 90.0, 80.0])
        fn = infra.make_paused(self.root, temp=lambda: next(temps), every_s=0)
        self.assertTrue(fn("beelink"))
        self.assertTrue(fn("beelink"))
        self.assertFalse(fn("beelink"))
        self.assertFalse(fn("msi"))
        infra.pause(self.root, "msi")
        self.assertTrue(fn("msi"))


if __name__ == "__main__":
    unittest.main()
