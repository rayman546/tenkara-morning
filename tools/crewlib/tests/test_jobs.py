import json
import sys
import tempfile
import unittest
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from crewlib.jobs import QueueError, fits, load_queue, ready_jobs  # noqa: E402


def job(id, size="S", deps=(), checks=("true",), worker="any", owns=("a.gd",)):
    return {"id": id, "title": id, "size": size, "worker": worker, "deps": list(deps),
            "owns": list(owns), "brief": "do it", "checks": list(checks)}


class QueueCase(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.root = Path(self.tmp.name)

    def tearDown(self):
        self.tmp.cleanup()

    def write(self, *jobs):
        d = self.root / "crew" / "queue" / "m1"
        d.mkdir(parents=True, exist_ok=True)
        for i, j in enumerate(jobs):
            (d / f"{i:02d}-{j['id']}.json").write_text(json.dumps(j))


class TestJobs(QueueCase):
    def test_load_valid_queue(self):
        self.write(job("a"), job("b", deps=["a"]))
        jobs = load_queue("m1", self.root)
        self.assertEqual([j.id for j in jobs], ["a", "b"])
        self.assertTrue(jobs[0].review)
        self.assertEqual(jobs[0].max_attempts, 3)
        self.assertFalse(jobs[0].gpu)

    def test_rejects_missing_checks(self):
        self.write(job("a", checks=[]))
        with self.assertRaises(QueueError) as e:
            load_queue("m1", self.root)
        self.assertIn("a", str(e.exception))

    def test_rejects_unknown_dep(self):
        self.write(job("a", deps=["zzz"]))
        with self.assertRaises(QueueError) as e:
            load_queue("m1", self.root)
        self.assertIn("zzz", str(e.exception))

    def test_rejects_dep_cycle(self):
        self.write(job("a", deps=["b"]), job("b", deps=["a"]))
        with self.assertRaises(QueueError) as e:
            load_queue("m1", self.root)
        self.assertIn("cycle", str(e.exception))

    def test_collects_all_errors(self):
        self.write(job("a", checks=[]), job("b", size="XL"))
        with self.assertRaises(QueueError) as e:
            load_queue("m1", self.root)
        self.assertIn("a", str(e.exception))
        self.assertIn("b", str(e.exception))

    def test_ready_respects_deps(self):
        self.write(job("a"), job("b", deps=["a"]), job("c"))
        jobs = load_queue("m1", self.root)
        st = {"a": "queued", "b": "queued", "c": "queued"}
        self.assertEqual([j.id for j in ready_jobs(jobs, st)], ["a", "c"])
        st["a"] = "merged"
        self.assertEqual([j.id for j in ready_jobs(jobs, st)], ["b", "c"])
        st["c"] = "running"
        self.assertEqual([j.id for j in ready_jobs(jobs, st)], ["b"])

    def test_fits(self):
        self.write(job("m", size="M"), job("s", size="S"), job("l", size="L"), job("p", size="S", worker="msi"))
        j = {x.id: x for x in load_queue("m1", self.root)}
        self.assertFalse(fits(j["m"], "beelink"))
        self.assertTrue(fits(j["s"], "beelink"))
        self.assertFalse(fits(j["l"], "msi"))
        self.assertFalse(fits(j["m"], "msi"))  # Topher 2026-12-10: msi is slow, S jobs only
        self.assertTrue(fits(j["s"], "msi"))
        self.assertTrue(fits(j["l"], "tomato"))
        self.assertTrue(fits(j["p"], "msi"))
        self.assertFalse(fits(j["p"], "tomato"))

    def test_cloud_reviews_only(self):
        from crewlib.jobs import DEFAULT_WORKERS, WORKERS
        self.write(job("s", size="S"), job("m", size="M"))
        for j in load_queue("m1", self.root):
            self.assertFalse(fits(j, "cloud"), j.id)
        self.assertTrue(WORKERS["cloud"].reviewer)
        self.assertNotEqual(WORKERS["cloud"].model, "qwen4-35b-a3b-iq3_xxs")
        self.assertEqual(DEFAULT_WORKERS, ("tomato", "msi", "cloud"))  # breaker is opt-in (OpenRouter cost)
        for j in load_queue("m1", self.root):
            self.assertFalse(fits(j, "breaker"), j.id)
        self.assertFalse(WORKERS["breaker"].reviewer)
        self.assertEqual(WORKERS["breaker"].model, WORKERS["cloud"].model)


if __name__ == "__main__":
    unittest.main()
