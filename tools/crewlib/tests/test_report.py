import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from crewlib import report  # noqa: E402
from crewlib.state import State, new_job_state  # noqa: E402


class TestReport(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)
        run = self.root / "crew/runs/m1/j3/tomato-1"
        run.mkdir(parents=True)
        (run / "check-1.log").write_text("SHOT /x/shots/03_cast.png\nok\n")
        st = State("m1", self.root / "crew/state/m1.json", started="2026-12-09T20:00:00.000", ended="2026-12-09T23:30:00.000")
        for i in range(20):
            js = new_job_state()
            js.update(status="merged", worker="tomato" if i % 2 else "msi", attempts=1, tokens_in=1000, tokens_out=100,
                      files=[f"game/x{i}.gd"], review="APPROVE", started="2026-12-09T20:00:00.000", ended="2026-12-09T20:10:00.000")
            st.jobs[f"j{i}"] = js
        st.jobs["j1"].update(status="failed", note="check failed: make test\n" + "\n".join(f"line {n}" for n in range(40)))
        st.jobs["j2"].update(status="blocked", needs=["game/other.gd: add signal caught"])
        st.jobs["j3"].update(status="needs-orchestrator", note="reviewer still wants changes:\n- fix x", run_dir=str(run))
        self.st = st

    def tearDown(self):
        self.tmp.cleanup()

    def test_report_from_state(self):
        text = report.render(self.st)
        self.assertIn("# Crew report: m1", text)
        self.assertIn("merged 17", text)
        self.assertIn("failed 1", text)
        self.assertIn("blocked 1", text)
        self.assertIn("needs-orchestrator 1", text)
        self.assertIn("3h30", text)
        self.assertIn("line 39", text)
        self.assertNotIn("line 10\n", text)
        self.assertIn("game/other.gd: add signal caught", text)
        self.assertIn("/x/shots/03_cast.png", text)
        self.assertIn("## Needs orchestrator", text)
        self.assertIn("j3", text.split("## Needs orchestrator")[1])
        self.assertIn("tomato", text)
        self.assertLessEqual(len(text.splitlines()), 120)

    def test_write_report(self):
        p = report.write(self.st, self.root)
        self.assertEqual(p, self.root / "crew/reports/m1.md")
        self.assertTrue(p.read_text().startswith("# Crew report: m1"))


if __name__ == "__main__":
    unittest.main()
