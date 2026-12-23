"""Unit tests for tools/provenance (provenance list over git-tracked game/assets files).

The tool is run as a subprocess against a temporary git repo built inside the test, so
nothing here touches the real repo. Contract under test:
  1. every git-tracked file under game/assets (except .import sidecars and .json metadata)
     gets a row; numbered frames (<base>_<n>.<ext>) of one character group into one row;
  2. evidence comes only from the sibling <stem>.source.json (with the <base>_pixel_tex.png
     -> <base>.source.json fallback), assets-src/prompts/*.json metadata and human_edits;
     no evidence -> tool "-" and licence state "unknown" (never guessed);
  3. licence states: placeholder patterns (Qwen-Image-2.1, RMBG, FLUX.2-klein-9B) win over
     ok patterns (Blender, FLUX.2-klein-4B, Qwen-Image-2512, Qwen4, Godot, blendkit);
  3b. "repo script" evidence: when a listed generator script (tools/sfx-synth.py,
     tools/terraced_pool/make_tiles.py) names the output file — parsed from its source —
     the row's tool is "repo script: <script path>" and the state is ok; everything else
     (scripts absent from the repo, assets the scripts do not name) stays as before;
  4. dates come from git log (author date, YYYY-MM-DD); grouped rows take the newest;
  5. absolute paths and out-of-repo references are replaced with "private source";
  6. --check exits 1 when docs/provenance.md is out of date, 0 when up to date.
"""
from __future__ import annotations

import json
import os
import re
import subprocess
import tempfile
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parent.parent / "provenance"

GIT_ENV = {
    "GIT_AUTHOR_NAME": "Test", "GIT_AUTHOR_EMAIL": "test@example.invalid",
    "GIT_COMMITTER_NAME": "Test", "GIT_COMMITTER_EMAIL": "test@example.invalid",
    "GIT_AUTHOR_DATE": "2026-01-02T03:04:05+00:00",
    "GIT_COMMITTER_DATE": "2026-01-02T03:04:05+00:00",
}


def git(root: Path, *args: str) -> None:
    env = dict(os.environ, **GIT_ENV)
    subprocess.run(("git", "-C", str(root), *args), check=True, env=env,
                   capture_output=True, text=True)


def write(path: Path, text: str = "x") -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8")


# Fixture generator scripts for the "repo script" evidence type; the provenance tool
# parses their sources (dict keys + range-bound f-strings; KINDS tuple + f"{kind}.png").
SFX_FIXTURE = '''\
import os


def main():
    out = os.path.join("game", "assets", "audio")
    sounds = {"ping": 1, "dong": 2}
    sounds["hum"] = 3
    for i in range(2):
        sounds[f"step_{i}"] = i
    for k, v in sounds.items():
        os.path.join(out, k + ".wav")


main()
'''

TILES_FIXTURE = '''\
KINDS = ("test_tile", "test_wide")


def main():
    for kind in KINDS:
        print(f"{kind}.png")
'''


def run_tool(root: Path, out: Path, *extra: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(("python3", str(TOOL), "--root", str(root), "--out", str(out), *extra),
                          capture_output=True, text=True)


class ProvenanceTest(unittest.TestCase):
    def setUp(self) -> None:
        self._tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self._tmp.cleanup)
        self.root = Path(self._tmp.name)
        self.out = self.root / "docs" / "provenance.md"
        git(self.root, "init", "-q")
        # Characters: numbered frames grouped; placeholder evidence; human edits recorded.
        for i in range(3):
            write(self.root / f"game/assets/characters/hero/idle_{i}.png")
        write(self.root / "game/assets/characters/hero/idle.source.json", json.dumps({
            "name": "hero",
            "source": "Qwen-Image-2.1 batch, RMBG-2.0 cutout",
            "human_edits": "Topher recoloured frame 2",
        }))
        # A lone numbered frame stays its own row (nothing to group with).
        write(self.root / "game/assets/characters/solo/run_0.png")
        # Models: ok (Blender), placeholder (FLUX.2-klein-9B), pixel-tex fallback, mixed.
        write(self.root / "game/assets/models/box.glb")
        write(self.root / "game/assets/models/box.source.json",
              json.dumps({"name": "box", "source": "Blender build"}))
        write(self.root / "game/assets/models/lamp.glb")
        write(self.root / "game/assets/models/lamp.source.json",
              json.dumps({"name": "lamp", "source": "FLUX.2-klein-9B texture"}))
        write(self.root / "game/assets/models/lamp_pixel_tex.png")  # no sibling of its own
        write(self.root / "game/assets/models/mix.glb")
        write(self.root / "game/assets/models/mix.source.json",
              json.dumps({"name": "mix", "source": "RMBG cleanup of Blender output"}))
        # Privacy: an absolute out-of-repo path must never reach the document.
        write(self.root / "game/assets/models/secret.glb")
        write(self.root / "game/assets/models/secret.source.json",
              json.dumps({"name": "secret",
                          "source": "made at /home/alice/private/secret.glb (Claude)"}))
        # Audio/UI: no evidence -> unknown; the .import sidecar is not an asset.
        # beep.wav is NOT named by the fixture sfx-synth.py below, so it stays unknown.
        write(self.root / "game/assets/audio/beep.wav")
        write(self.root / "game/assets/ui/icon.png")
        write(self.root / "game/assets/ui/icon.png.import", "[params]\n")
        # Texture provenance lives in assets-src/prompts metadata (commercial 4B -> ok).
        write(self.root / "game/assets/textures/tex_grass.png")
        write(self.root / "assets-src/prompts/tex_batch.json", json.dumps([
            {"name": "tex_grass", "model": "FLUX.2-klein-4B", "desc": "grass turf"},
        ]))
        # Repo-script evidence: scripts in the repo that name their own outputs.
        write(self.root / "tools" / "sfx-synth.py", SFX_FIXTURE)
        write(self.root / "game/assets/audio/ping.wav")   # named -> ok
        write(self.root / "tools" / "terraced_pool" / "make_tiles.py", TILES_FIXTURE)
        write(self.root / "game/assets/textures/tiles/tp_test_tile.png")  # suffix match -> ok
        git(self.root, "add", "-A")
        git(self.root, "commit", "-q", "-m", "fixture")

    def rows(self, text: str) -> list[str]:
        return [ln for ln in text.splitlines() if ln.startswith("|") and "---" not in ln
                and not ln.startswith("| file") and not ln.startswith("| licence")]

    def test_rows_summary_grouping_evidence_and_privacy(self) -> None:
        proc = run_tool(self.root, self.out)
        self.assertEqual(proc.returncode, 0, proc.stderr)
        text = self.out.read_text(encoding="utf-8")

        # Summary: ok 4 rows / 4 files (box, tex_grass, ping, tp_test_tile); placeholder
        # 4 rows / 6 files (hero x3, lamp, lamp_pixel_tex, mix); unknown 4 rows / 4 files
        # (run_0, beep, icon, secret); 12 rows / 14 files total. .import and .json files
        # are not rows.
        self.assertIn("| ok | 4 | 4 |", text)
        self.assertIn("| placeholder | 4 | 6 |", text)
        self.assertIn("| unknown | 4 | 4 |", text)
        self.assertIn("| **total** | 12 | 14 |", text)

        # Grouped character frames: one row, newest date, placeholder wins, edits shown.
        hero = [ln for ln in self.rows(text) if ln.startswith("| idle_*.png")][0]
        self.assertIn("(3 frames)", hero)
        self.assertIn("Qwen-Image-2.1 batch, RMBG-2.0 cutout", hero)
        self.assertIn("placeholder", hero)
        self.assertIn("2026-01-02", hero)
        self.assertIn("Topher recoloured frame 2", hero)
        # Lone numbered frame is NOT grouped.
        self.assertTrue(any(ln.startswith("| run_0.png |") for ln in self.rows(text)))
        # _pixel_tex fallback inherits the model's evidence.
        lamp_tex = [ln for ln in self.rows(text) if ln.startswith("| lamp_pixel_tex.png")][0]
        self.assertIn("FLUX.2-klein-9B texture", lamp_tex)
        self.assertIn("placeholder", lamp_tex)
        # Placeholder pattern beats the ok pattern in the same string.
        mix = [ln for ln in self.rows(text) if ln.startswith("| mix.glb")][0]
        self.assertIn("| placeholder |", mix)
        # Prompt metadata feeds both tool and state.
        tex = [ln for ln in self.rows(text) if ln.startswith("| tex_grass.png")][0]
        self.assertIn("FLUX.2-klein-4B", tex)
        self.assertIn("| ok |", tex)
        # No evidence -> "-" tool and unknown state (beep.wav is not named by the
        # fixture sfx-synth.py, so the repo-script rule does not reach it).
        beep = [ln for ln in self.rows(text) if ln.startswith("| beep.wav")][0]
        self.assertIn("| - | unknown |", beep)
        # Repo script that names the output file -> ok, tool = the script path.
        ping = [ln for ln in self.rows(text) if ln.startswith("| ping.wav")][0]
        self.assertIn("repo script: tools/sfx-synth.py", ping)
        self.assertIn("| ok |", ping)
        tp = [ln for ln in self.rows(text) if ln.startswith("| tp_test_tile.png")][0]
        self.assertIn("repo script: tools/terraced_pool/make_tiles.py", tp)
        self.assertIn("| ok |", tp)
        # Privacy: no absolute path or username; replaced with "private source".
        self.assertNotIn("/home/", text)
        self.assertNotIn("alice", text)
        self.assertNotIn("tenkara-reference", text)
        secret = [ln for ln in self.rows(text) if ln.startswith("| secret.glb")][0]
        self.assertIn("private source", secret)
        # Metadata files never appear as rows.
        self.assertNotIn("box.source.json", text)
        self.assertNotIn("icon.png.import", text)

    def test_check_exit_codes(self) -> None:
        run_tool(self.root, self.out)
        proc = run_tool(self.root, self.out, "--check")
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)
        # Stale: a newly committed asset changes the expected document.
        write(self.root / "game/assets/ui/icon_coin.png")
        git(self.root, "add", "-A")
        git(self.root, "commit", "-q", "-m", "add coin icon")
        proc = run_tool(self.root, self.out, "--check")
        self.assertEqual(proc.returncode, 1)
        self.assertIn("OUT OF DATE", proc.stdout)
        # Regenerating makes it current again.
        run_tool(self.root, self.out)
        proc = run_tool(self.root, self.out, "--check")
        self.assertEqual(proc.returncode, 0, proc.stdout + proc.stderr)

    def test_check_missing_file_exits_1(self) -> None:
        proc = run_tool(self.root, self.out, "--check")
        self.assertEqual(proc.returncode, 1)


if __name__ == "__main__":
    unittest.main()