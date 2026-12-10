"""Runs the real guard logic (pi-agent/guard_core.mjs) through node."""
import json
import subprocess
import unittest
from pathlib import Path

CORE = Path(__file__).resolve().parents[1] / "pi-agent" / "guard_core.mjs"
CWD = "/home/x/tm-crew/tomato"

HARNESS = """
import { check } from %s;
const cases = JSON.parse(process.argv[1]);
console.log(JSON.stringify(cases.map(([tool, input]) => check(tool, input, %s))));
"""


def decide(cases):
    js = HARNESS % (json.dumps(str(CORE)), json.dumps(CWD))
    out = subprocess.run(["node", "--input-type=module", "-e", js, json.dumps(cases)],
                         capture_output=True, text=True, check=True).stdout
    return json.loads(out)


BLOCKED_BASH = [
    "rm -rf x", "rm game/a.gd", "rmdir foo", "unlink a", "shred a", "find . -name '*.tmp' -delete",
    "git push", "git push origin main", "git reset --hard", "git checkout main", "git switch x",
    "git rebase main", "git commit -m x", "git rm a", "git branch -D x", "git clean -fd", "git stash",
    "git merge x", "git tag v1", "sudo ls", "ssh msilaptop", "scp a b:", "systemctl --user stop x",
    "pacman -S x", "pip install x", "npm install", "curl http://x", "wget http://x",
    "cd .. && mv a /tmp", "mv a /tmp/a", "cp a ../b", "echo x > /etc/passwd", "echo x > ../out",
    "cd /home", "ls; rm a", "echo hi && git push",
]
ALLOWED_BASH = [
    "godot --headless --path . -s tests/run_tests.gd", "python3 tools/x.py", "git diff", "git status",
    "git log --oneline", "ls", "cat game/a.gd", "grep -rn foo game/", "echo x > out.txt",
    "mv a.gd b.gd", "tools/gshot tests/scenarios/b9_full_loop.json", "echo ok 2>/dev/null",
    "tools/crew-check gshot s.json --expect done:true", "mkdir -p game/x",
]


class TestGuard(unittest.TestCase):
    def test_blocked_bash(self):
        res = decide([["bash", {"command": c}] for c in BLOCKED_BASH])
        for cmd, r in zip(BLOCKED_BASH, res):
            self.assertTrue(r and r.get("block"), f"should block: {cmd}")
            self.assertTrue(r.get("reason"), cmd)

    def test_allowed_bash(self):
        res = decide([["bash", {"command": c}] for c in ALLOWED_BASH])
        for cmd, r in zip(ALLOWED_BASH, res):
            self.assertFalse(r and r.get("block"), f"should allow: {cmd} -> {r}")

    def test_write_paths(self):
        res = decide([["write", {"path": "game/a.gd"}], ["write", {"path": CWD + "/b.gd"}],
                      ["write", {"path": "/tmp/x"}], ["edit", {"path": "../other/a.gd"}],
                      ["write", {"path": "~/.bashrc"}], ["read", {"path": "/etc/hostname"}]])
        self.assertEqual([bool(r and r.get("block")) for r in res], [False, False, True, True, True, False])


if __name__ == "__main__":
    unittest.main()
