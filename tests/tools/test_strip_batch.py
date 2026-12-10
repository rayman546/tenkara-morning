import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

from PIL import Image

REPO_ROOT = Path(__file__).resolve().parents[2]
SCRIPT = REPO_ROOT / "tools" / "strip-batch"

MAGENTA = (255, 0, 255)


def make_frame(src: Path, anim: str, view: str, index: int, color):
    im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
    im.paste(color, (0, 0, 16, 16))  # opaque block in the top-left corner
    path = src / f"{anim}_{view}_{index}.png"
    im.save(path)
    return path


class StripBatchTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp())
        self.src = self.tmp / "src"
        self.src.mkdir()
        self.out = self.tmp / "out"

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def run_tool(self, *args):
        return subprocess.run(
            [sys.executable, str(SCRIPT), *args],
            capture_output=True,
            text=True,
        )

    def test_four_frames_grid(self):
        colors = [(255, 0, 0, 255), (0, 255, 0, 255), (0, 0, 255, 255), (255, 255, 0, 255)]
        for i, c in enumerate(colors):
            make_frame(self.src, "cast", "front", i, c)

        result = self.run_tool(
            "--anims", "cast", "--views", "front",
            "--src", str(self.src), "--out", str(self.out),
        )
        self.assertEqual(result.returncode, 0, result.stderr)

        sheet_path = self.out / "cast_front.png"
        self.assertTrue(sheet_path.exists())
        with Image.open(sheet_path) as im:
            self.assertEqual(im.mode, "RGB")
            self.assertEqual(im.size, (1024, 1024))
            # each frame scales to 512x512; the opaque block lands in the top-left
            # 128x128 of each 512x512 cell
            for i, c in enumerate(colors):
                col, row = i % 2, i // 2
                px = im.load()
                self.assertEqual(px[col * 512 + 10, row * 512 + 10], c[:3])
                self.assertEqual(px[col * 512 + 300, row * 512 + 300], MAGENTA)

    def test_three_frames_last_cell_magenta(self):
        for i in range(3):
            make_frame(self.src, "net", "side", i, (10, 20, 30, 255))

        result = self.run_tool(
            "--anims", "net", "--views", "side",
            "--src", str(self.src), "--out", str(self.out),
        )
        self.assertEqual(result.returncode, 0, result.stderr)

        with Image.open(self.out / "net_side.png") as im:
            self.assertEqual(im.size, (1024, 1024))
            px = im.load()
            # 4th cell (row 1, col 1) is entirely magenta
            for y in range(512, 1024, 64):
                for x in range(512, 1024, 64):
                    self.assertEqual(px[x, y], MAGENTA)

    def test_missing_anim_exits_1(self):
        result = self.run_tool(
            "--anims", "fight", "--views", "front",
            "--src", str(self.src), "--out", str(self.out),
        )
        self.assertEqual(result.returncode, 1)
        self.assertIn("fight", result.stderr)
        self.assertFalse((self.out / "fight_front.png").exists())


if __name__ == "__main__":
    unittest.main()
