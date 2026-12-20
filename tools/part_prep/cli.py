"""CLI for tools/part-prep."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
import shutil
import subprocess
import sys
import tempfile
from datetime import date
from pathlib import Path
from typing import Any

from . import glbio, lift

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
BLENDER_SCRIPT = Path(__file__).resolve().parent / "blender_prep.py"
PIXELIFY_DEFAULT = Path.home() / "Games/vibes/tenkara-reference/trellis-test/out/pixelify_test/pixelify.py"
PALETTE = REPO_ROOT / "data" / "palette_master.gpl"
DARK_MEAN = 0.22          # final mean luminance below this: warn
NEAR_BLACK_FRAC = 0.15    # more than this share of texels below 0.12: warn
MIN_PART_TRIS = 300


def _blender(*args: Any) -> dict[str, Any]:
    exe = shutil.which("blender")
    if not exe:
        raise RuntimeError("blender not found on PATH")
    p = subprocess.run([exe, "-b", "-P", str(BLENDER_SCRIPT), "--", *map(str, args)], capture_output=True, text=True)
    for line in reversed(p.stdout.splitlines()):
        if line.startswith("PART-PREP-BLENDER "):
            return json.loads(line[len("PART-PREP-BLENDER "):])
    raise RuntimeError(f"blender step {args[0]} failed:\n" + "\n".join((p.stderr or p.stdout).splitlines()[-12:]))


def _pixelify(src: Path, dst: Path, preview: Path, tris: int, height_m: float) -> None:
    script = Path(os.environ.get("PIXELIFY") or PIXELIFY_DEFAULT)
    if not script.is_file():
        raise RuntimeError(f"pixelify.py not found at {script} (set PIXELIFY=/path/to/pixelify.py)")
    if not PALETTE.is_file():
        raise RuntimeError(f"palette not found: {PALETTE}")
    env = dict(os.environ, PALETTE=str(PALETTE), TARGET_H=f"{height_m:.4f}")
    p = subprocess.run([shutil.which("blender") or "blender", "-b", "-P", str(script), "--", str(src), str(dst), str(preview),
                        str(tris), "auto", "32"], capture_output=True, text=True, env=env, cwd=REPO_ROOT)
    if not dst.is_file():
        raise RuntimeError("pixelify failed:\n" + "\n".join((p.stderr or p.stdout).splitlines()[-12:]))


def _final_stats(path: Path) -> dict[str, float]:
    j, b = glbio.read_glb(path)
    return glbio.texture_stats(glbio.load_textures(j, b))


def flags_for(final: dict[str, float], height_got: float, height_want: float | None, tris: int, tris_cap: int | None) -> list[str]:
    out = []
    if final["mean_lum"] < DARK_MEAN:
        out.append(f"dark: mean luminance {final['mean_lum']:.2f} < {DARK_MEAN} (pass --cutout or --target-mean to lift)")
    if final["near_black_frac"] > NEAR_BLACK_FRAC:
        out.append(f"near-black: {final['near_black_frac']*100:.0f}% of texels < 0.12 (unseen faces / bad bake)")
    if height_want is not None and abs(height_got - height_want) > 0.02 * height_want:
        out.append(f"height: {height_got:.3f} m, wanted {height_want:.3f} m")
    if tris_cap is not None and tris > tris_cap * 1.05:
        out.append(f"tris: {tris} over budget {tris_cap}")
    return out


def _process_one(src: Path, name: str, out_dir: Path, work: Path, *, gamma: float | None, target_mean: float | None, tris: int,
                 bake_down: bool, bake_px: int, part_height: float, frame: dict[str, Any]) -> dict[str, Any]:
    lifted = work / f"{name}_lift.glb"
    lres = lift.lift_glb(src, lifted, target_mean=target_mean, gamma=gamma)
    baked = work / f"{name}_bake.glb"
    if bake_down:
        bres = _blender("bake", lifted, baked, tris, bake_px)
        pix_tris = 10 ** 6            # already at budget: pixelify must not decimate again
    else:
        shutil.copy(lifted, baked)
        bres = {"tris_in": None, "tris_out": None, "baked": False}
        pix_tris = tris
    pix = work / f"{name}_pix.glb"
    preview = out_dir / f"{name}_preview.png"
    _pixelify(baked, pix, preview, pix_tris, part_height)
    final = out_dir / f"{name}_px.glb"
    fres = _blender("finish", pix, final, frame["factor"], *frame["offset"])
    stats = _final_stats(final)
    tri_count = fres["tris"]
    height_got = fres["size"][2]
    return {"file": str(final), "gamma": lres["gamma"], "lum_before": lres["before"]["mean_lum"], "lum_after_lift": lres["after"]["mean_lum"],
            "final": stats, "tris": tri_count, "baked_down": bres["baked"], "tris_in": bres.get("tris_in"),
            "size_m": [round(x, 4) for x in fres["size"]],
            "flags": flags_for(stats, height_got, part_height, tri_count, tris)}


def run(args: argparse.Namespace) -> int:
    src = Path(args.input).resolve()
    if not src.is_file():
        print(f"FAIL no such file {src}")
        return 1
    out_dir = Path(args.out).resolve() if args.out else src.parent / "prep"
    out_dir.mkdir(parents=True, exist_ok=True)
    name = args.name or src.stem
    if args.cutout:
        target_mean = lift.source_mean(Path(args.cutout))
    else:
        target_mean = args.target_mean
    results: list[dict[str, Any]] = []
    with tempfile.TemporaryDirectory(prefix="partprep_") as td:
        work = Path(td)
        frame = _blender("measure", src, args.height)
        if args.no_ground:
            frame["offset"] = [0.0, 0.0, 0.0]
        j, b = glbio.read_glb(src)
        pooled_gamma = lift.solve_gamma(glbio.load_textures(j, b), target_mean) if target_mean is not None else None
        if args.split:
            sp = _blender("split", src, work / "split")
            total_tris = sum(p["tris"] for p in sp["parts"]) or 1
            for i, part in enumerate(sp["parts"]):
                budget = max(MIN_PART_TRIS, round(args.tris * part["tris"] / total_tris)) if args.tris else part["tris"]
                res = _process_one(Path(part["file"]), f"{name}_part{i}", out_dir, work, gamma=pooled_gamma, target_mean=None,
                                   tris=budget, bake_down=not args.no_bake_down, bake_px=args.bake_px,
                                   part_height=part["raw_height"] * frame["factor"], frame=frame)
                res["part_name"] = part["name"]
                results.append(res)
        else:
            res = _process_one(src, name, out_dir, work, gamma=pooled_gamma, target_mean=None, tris=args.tris,
                               bake_down=not args.no_bake_down, bake_px=args.bake_px, part_height=args.height, frame=frame)
            results.append(res)
    sha = hashlib.sha256(src.read_bytes()).hexdigest()
    for r in results:
        side = Path(r["file"]).with_suffix(".source.json")
        side.write_text(json.dumps({
            "name": Path(r["file"]).stem, "origin": str(src), "sha256_input": sha, "tris": r["tris"], "kind": "prop-part",
            "target_height_m": args.height, "date": str(date.today()), "tool": "part-prep",
            "source": f"part-prep ({'split ' if args.split else ''}lift gamma {r['gamma']}, "
                      f"{'bake-down' if r['baked_down'] else 'no bake-down'}, pixelify) from {src.name}",
            "notes": "Part for tools/part-crafter; do not install directly to game/assets/models.",
        }, indent=1) + "\n", encoding="utf-8")
    flags = [f"{Path(r['file']).name}: {f}" for r in results for f in r["flags"]]
    report = {"ok": all(Path(r["file"]).is_file() for r in results), "name": name, "input": str(src), "split": args.split,
              "target_mean_lum": round(target_mean, 4) if target_mean is not None else None, "parts": results, "flags": flags}
    (out_dir / f"{name}_prep_report.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print("PART-PREP " + json.dumps(report))
    return 0 if report["ok"] else 1


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(prog="part-prep", description=__doc__)
    ap.add_argument("input")
    ap.add_argument("--name")
    ap.add_argument("--height", type=float, required=True, help="real height of the whole prop in metres")
    ap.add_argument("--cutout", help="source image (RGBA cutout or plain): its mean luminance is the lift target")
    ap.add_argument("--target-mean", type=float, help="lift target as a number instead of --cutout (e.g. 0.35)")
    ap.add_argument("--tris", type=int, default=5000, help="triangle budget for the whole prop (split across parts)")
    ap.add_argument("--split", action="store_true", help="one output GLB per mesh object (OmniPart parts)")
    ap.add_argument("--no-bake-down", action="store_true", help="skip the bake-down (pixelify decimates instead)")
    ap.add_argument("--no-ground", action="store_true", help="keep the input origin instead of centring and grounding")
    ap.add_argument("--bake-px", type=int, default=1024)
    ap.add_argument("--out")
    try:
        return run(ap.parse_args(argv))
    except RuntimeError as exc:
        print(f"FAIL {exc}")
        return 1
