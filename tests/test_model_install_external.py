"""tools/model-install --external: allow-list, GLB check, budget, kit.json, source.json, --replace. Run: python3 -I tests/test_model_install_external.py"""
import json, os, struct, subprocess, sys, tempfile
from pathlib import Path

TOOL = Path(__file__).resolve().parent.parent / "tools" / "model-install"


def make_glb(path: Path, tris: int):
    j = {"asset": {"version": "2.0"}, "meshes": [{"primitives": [{"attributes": {"POSITION": 0}, "indices": 1}]}],
         "accessors": [{"count": 3 * tris}, {"count": 3 * tris}]}
    b = json.dumps(j).encode(); b += b" " * (-len(b) % 4)
    path.write_bytes(b"glTF" + struct.pack("<II", 2, 12 + 8 + len(b)) + struct.pack("<II", len(b), 0x4E4F534A) + b)


def run(env, *args):
    r = subprocess.run([sys.executable, "-I", str(TOOL), "--external", *args], capture_output=True, text=True, env={**os.environ, **env})
    return r.returncode, r.stdout


with tempfile.TemporaryDirectory() as t:
    t = Path(t); ext = t / "ext"; root = t / "root"; ext.mkdir(); root.mkdir()
    env = {"MODEL_INSTALL_ROOT": str(root), "MODEL_INSTALL_EXTERNAL_ROOT": str(ext)}
    make_glb(ext / "b_inn_px.glb", 5000); (ext / "b_inn.kit.json").write_text("{}")
    rc, out = run(env, str(ext / "b_inn_px.glb"), "--dry-run")
    assert rc == 0 and "DRY-RUN" in out and not (root / "game").exists(), out
    rc, out = run(env, str(ext / "b_inn_px.glb"), "--source", "SDXL+TRELLIS")
    assert rc == 0, out
    m = root / "game/assets/models"
    assert (m / "b_inn.glb").is_file() and (m / "b_inn.kit.json").is_file(), out
    assert json.loads((m / "b_inn.source.json").read_text())["source"] == "SDXL+TRELLIS"
    make_glb(ext / "b_inn_px.glb", 5001)                     # same name, different content
    rc, out = run(env, str(ext / "b_inn_px.glb")); assert rc == 1 and "--replace" in out, out
    rc, out = run(env, str(ext / "b_inn_px.glb"), "--replace"); assert rc == 0, out
    make_glb(ext / "huge.glb", 70000)
    rc, out = run(env, str(ext / "huge.glb")); assert rc == 1 and "budget" in out, out
    rc, out = run(env, str(ext / "huge.glb"), "--kind", "terrain"); assert rc == 0, out
    outside = t / "evil.glb"; make_glb(outside, 10)
    rc, out = run(env, str(outside)); assert rc == 1 and "must live under" in out, out
    (ext / "junk.glb").write_bytes(b"not a glb at all, just bytes " * 3)
    rc, out = run(env, str(ext / "junk.glb")); assert rc == 1 and "not a GLB" in out, out
    rc, out = run(env, str(ext / "b_inn_px.glb"), "--name", "Bad Name"); assert rc == 1, out
print("test_model_install_external: OK")
