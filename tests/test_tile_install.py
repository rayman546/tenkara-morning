"""tools/tile-install: allow-list, 64x64, opaque, palette-only, dir install, --name, --replace, --dry-run, source.json. Run: python3 -I tests/test_tile_install.py"""
import json, os, subprocess, sys, tempfile
from pathlib import Path
from PIL import Image

TOOL = Path(__file__).resolve().parent.parent / "tools" / "tile-install"
PAL = [(10, 20, 30), (200, 150, 100), (50, 120, 60)]


def run(env, *args):
    r = subprocess.run([sys.executable, "-I", str(TOOL), *args], capture_output=True, text=True, env={**os.environ, **env})
    return r.returncode, r.stdout


def tile(path, colours=PAL, size=(64, 64), alpha=255):
    im = Image.new("RGBA", size)
    im.putdata([(*colours[i % len(colours)], alpha) for i in range(size[0] * size[1])])
    im.save(path)


with tempfile.TemporaryDirectory() as t:
    t = Path(t); ext = t / "ext"; root = t / "root"; (root / "data").mkdir(parents=True); ext.mkdir()
    (root / "data/palette_master.gpl").write_text("GIMP Palette\nName: test\n#c\n" + "".join(f"{r:3d} {g:3d} {b:3d} c{i}\n" for i, (r, g, b) in enumerate(PAL)))
    env = {"MODEL_INSTALL_ROOT": str(root), "MODEL_INSTALL_EXTERNAL_ROOT": str(ext)}
    dest = root / "game/assets/textures/tiles"

    tile(ext / "grass_a.png")
    rc, out = run(env, str(ext / "grass_a.png"), "--dry-run")
    assert rc == 0 and "DRY-RUN" in out and not dest.exists(), out
    rc, out = run(env, str(ext / "grass_a.png"), "--source", "unit test")
    assert rc == 0 and (dest / "grass_a.png").is_file(), out
    assert json.loads((dest / "grass_a.source.json").read_text())["source"] == "unit test"
    assert '"ok": true' in out

    tile(ext / "grass_a.png", PAL[:2])                      # same name, different content
    rc, out = run(env, str(ext / "grass_a.png")); assert rc == 1 and "--replace" in out, out
    rc, out = run(env, str(ext / "grass_a.png"), "--replace"); assert rc == 0, out
    rc, out = run(env, str(ext / "grass_a.png")); assert rc == 0, out       # identical re-install is fine

    tile(ext / "wrongsize.png", size=(32, 32))
    rc, out = run(env, str(ext / "wrongsize.png")); assert rc == 1 and "64x64" in out, out
    tile(ext / "clear.png", alpha=128)
    rc, out = run(env, str(ext / "clear.png")); assert rc == 1 and "transparent" in out, out
    tile(ext / "offpal.png", PAL + [(1, 2, 3)])
    rc, out = run(env, str(ext / "offpal.png")); assert rc == 1 and "palette_master" in out, out
    outside = t / "evil.png"; tile(outside)
    rc, out = run(env, str(outside)); assert rc == 1 and "must be a .png under" in out, out
    rc, out = run(env, str(ext / "grass_a.png"), "--name", "Bad Name"); assert rc == 1, out
    rc, out = run(env, str(ext / "grass_a.png"), "--name", "grass_z"); assert rc == 0 and (dest / "grass_z.png").is_file(), out

    d = ext / "set"; d.mkdir(); tile(d / "road_a.png"); tile(d / "road_b.png", PAL[:2]); (d / "README.md").write_text("x")
    rc, out = run(env, str(d)); assert rc == 0 and (dest / "road_a.png").is_file() and (dest / "road_b.png").is_file(), out
    assert '"count": 2' in out, out
    rc, out = run(env, str(d), "--name", "x"); assert rc == 1 and "exactly one" in out, out
    tile(d / "road_c.png", PAL + [(9, 9, 9)])               # one bad tile fails the batch rc but others still install
    rc, out = run(env, str(d)); assert rc == 1 and '"ok": false' in out, out
print("test_tile_install: OK")
