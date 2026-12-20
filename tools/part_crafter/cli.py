"""CLI entry point for tools/part-crafter."""
from __future__ import annotations

import argparse
import json
import os
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Any

from . import critic_vision
from .spec import MAX_BYTES, TRI_BUDGET, glb_tris, load_and_validate, sha256_file

REPO_ROOT = Path(__file__).resolve().parent.parent.parent
BLENDER_SCRIPT = Path(__file__).resolve().parent / "blender_assemble.py"


def _emit(payload: dict[str, Any]) -> None:
    print("PART-CRAFTER " + json.dumps(payload))


def _default_out(spec_path: Path) -> Path:
    return spec_path.resolve().parent / "out"


def _run_blender(mode: str, spec_path: Path, out_dir: Path) -> tuple[int, dict[str, Any]]:
    blender = shutil.which("blender")
    if not blender:
        return 1, {"ok": False, "stage": mode, "errors": ["blender binary not found on PATH"]}
    cmd = [
        blender,
        "--background",
        "--python-exit-code", "1",
        "--python", str(BLENDER_SCRIPT),
        "--", mode, str(spec_path.resolve()), str(out_dir.resolve()), str(REPO_ROOT),
    ]
    proc = subprocess.run(cmd, capture_output=True, text=True)
    marker = "PART-CRAFTER-BLENDER "
    parsed: dict[str, Any] | None = None
    for line in reversed(proc.stdout.splitlines()):
        if line.startswith(marker):
            parsed = json.loads(line[len(marker):])
            break
    if parsed is None:
        tail = (proc.stderr or proc.stdout).splitlines()[-25:]
        return 1, {"ok": False, "stage": mode, "errors": ["blender did not emit summary"], "log_tail": tail}
    parsed["stage"] = mode
    return (0 if proc.returncode == 0 and parsed.get("ok", False) else 1), parsed


def _install(spec: dict[str, Any], spec_path: Path, out_dir: Path,
             replace: bool = False, dry_run: bool = False) -> tuple[int, dict[str, Any]]:
    name = spec["name"]
    kind = spec.get("kind", "prop")
    install_root = Path(os.environ.get("MODEL_INSTALL_ROOT") or REPO_ROOT).resolve()
    dst_dir = install_root / "game" / "assets" / "models"
    glb_src = out_dir / f"{name}.glb"
    kit_src = out_dir / f"{name}.kit.json"
    prov_src = out_dir / f"{name}.source.json"
    rep_src = out_dir / f"{name}_report.json"

    errors: list[str] = []
    for p in (glb_src, kit_src, prov_src):
        if not p.is_file():
            errors.append(f"missing built artifact: {p}")
    if errors:
        return 1, {"ok": False, "stage": "install", "name": name, "errors": errors}

    if rep_src.is_file():
        rep = json.loads(rep_src.read_text(encoding="utf-8"))
        if not rep.get("ok", False):
            errors.append(f"report failed checks: {rep.get('errors', [])}")

    size = glb_src.stat().st_size
    if size > MAX_BYTES:
        errors.append(f"{glb_src}: {size} bytes > max {MAX_BYTES}")
    try:
        tris = glb_tris(glb_src)
    except Exception as exc:
        return 1, {"ok": False, "stage": "install", "name": name, "errors": [str(exc)]}
    budget = TRI_BUDGET[kind]
    if tris > budget:
        errors.append(f"tris {tris} > {kind} budget {budget}")
    if errors:
        return 1, {"ok": False, "stage": "install", "name": name, "errors": errors}

    glb_dst = dst_dir / f"{name}.glb"
    kit_dst = dst_dir / f"{name}.kit.json"
    prov_dst = dst_dir / f"{name}.source.json"
    if glb_dst.exists() and not replace:
        if sha256_file(glb_dst) != sha256_file(glb_src):
            return 1, {
                "ok": False,
                "stage": "install",
                "name": name,
                "errors": [f"{glb_dst} already exists with different content (pass --replace)"],
            }

    if not dry_run:
        dst_dir.mkdir(parents=True, exist_ok=True)
        shutil.copy2(glb_src, glb_dst)
        shutil.copy2(kit_src, kit_dst)
        shutil.copy2(prov_src, prov_dst)

    return 0, {
        "ok": True,
        "stage": "install",
        "name": name,
        "kind": kind,
        "tris": tris,
        "bytes": size,
        "dry_run": dry_run,
        "dest": str(glb_dst),
    }


def _apply_vision(spec: dict[str, Any], out_dir: Path, report: dict[str, Any]) -> dict[str, Any]:
    """Run the advisory vision pass on an existing build and fold its findings into the report (warnings only)."""
    name = spec["name"]
    block = critic_vision.review(out_dir, name, spec, report)
    report.setdefault("critic", {})["vision"] = block
    if not block.get("error"):
        report.setdefault("warnings", [])
        report["warnings"] = [w for w in report["warnings"] if not w.startswith("[vision]")] + critic_vision.to_warnings(block)
    rp = out_dir / f"{name}_report.json"
    if rp.is_file():
        rp.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return block


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(
        prog="part-crafter",
        description=(
            "Multi-part 3D prop assembly crew tool (CPU + headless Blender 5.3). "
            "Combines Colab TRELLIS .glb bases with crisp procedural primitives/panels, "
            "checks real mesh seam gaps + a geometric critic (buried, floating, embedded; optional --vision advisory review), preserves animation pivots, merges .source.json provenance, "
            "renders 6-view contact sheets, and installs to game/assets/models/. "
            "Characters stay 2D Sprite3D via tools/char-build."
        ),
    )
    sub = ap.add_subparsers(dest="cmd", required=True)

    p_val = sub.add_parser("validate", help="Validate assembly.json without running Blender")
    p_val.add_argument("assembly")

    p_bld = sub.add_parser("build", help="Assemble GLB/blend/kit/source/report in headless Blender 5.3")
    p_bld.add_argument("assembly")
    p_bld.add_argument("--out", default=None)
    p_bld.add_argument("--no-sheet", action="store_true")
    p_bld.add_argument("--vision", action="store_true", help="advisory vision-model review of the sheet + part crops")

    p_sh = sub.add_parser("sheet", help="Render 6-view contact sheet (_sheet.png)")
    p_sh.add_argument("assembly")
    p_sh.add_argument("--out", default=None)

    p_cr = sub.add_parser("critic", help="Print the geometric critic of an existing build; --vision adds the advisory vision pass")
    p_cr.add_argument("assembly")
    p_cr.add_argument("--out", default=None)
    p_cr.add_argument("--vision", action="store_true")

    p_ins = sub.add_parser("install", help="Install assembled GLB + kit.json + source.json to game/assets/models/")
    p_ins.add_argument("assembly")
    p_ins.add_argument("--out", default=None)
    p_ins.add_argument("--replace", action="store_true")
    p_ins.add_argument("--dry-run", action="store_true")

    p_all = sub.add_parser("all", help="validate -> build -> sheet -> optional install")
    p_all.add_argument("assembly")
    p_all.add_argument("--out", default=None)
    p_all.add_argument("--no-sheet", action="store_true")
    p_all.add_argument("--vision", action="store_true", help="advisory vision-model review of the sheet + part crops")
    p_all.add_argument("--install", action="store_true")
    p_all.add_argument("--replace", action="store_true")
    p_all.add_argument("--dry-run", action="store_true")

    args = ap.parse_args(argv)
    spec_path = Path(args.assembly).resolve()
    spec, errors, warnings = load_and_validate(spec_path, repo_root=REPO_ROOT)

    if args.cmd == "validate":
        ok = len(errors) == 0
        _emit({
            "ok": ok,
            "stage": "validate",
            "name": spec.get("name"),
            "parts": len(spec.get("parts", [])) if isinstance(spec.get("parts"), list) else 0,
            "warnings": warnings,
            "errors": errors,
        })
        return 0 if ok else 1

    if errors:
        _emit({"ok": False, "stage": args.cmd, "name": spec.get("name"), "warnings": warnings, "errors": errors})
        return 1

    out_dir = Path(args.out).resolve() if getattr(args, "out", None) else _default_out(spec_path)

    if args.cmd == "build":
        mode = "build" if args.no_sheet else "build_and_sheet"
        rc, res = _run_blender(mode, spec_path, out_dir)
        if rc == 0 and args.vision:
            _apply_vision(spec, out_dir, res)
        _emit(res)
        return rc

    if args.cmd == "critic":
        rp = out_dir / f"{spec['name']}_report.json"
        if not rp.is_file():
            _emit({"ok": False, "stage": "critic", "errors": [f"no report at {rp}; run build first"]})
            return 1
        rep = json.loads(rp.read_text(encoding="utf-8"))
        if args.vision:
            _apply_vision(spec, out_dir, rep)
        _emit({"ok": rep.get("ok", False), "stage": "critic", "name": spec["name"], "summary": (rep.get("critic") or {}).get("summary"),
               "warnings": rep.get("warnings", []), "errors": rep.get("errors", []),
               "vision": (rep.get("critic") or {}).get("vision")})
        return 0 if rep.get("ok", False) else 1

    if args.cmd == "sheet":
        rc, res = _run_blender("sheet", spec_path, out_dir)
        _emit(res)
        return rc

    if args.cmd == "install":
        rc, res = _install(spec, spec_path, out_dir, replace=args.replace, dry_run=args.dry_run)
        _emit(res)
        return rc

    if args.cmd == "all":
        mode = "build" if args.no_sheet else "build_and_sheet"
        rc, res = _run_blender(mode, spec_path, out_dir)
        if rc != 0:
            _emit(res)
            return rc
        if args.vision:
            _apply_vision(spec, out_dir, res)
        if args.install:
            irc, ires = _install(spec, spec_path, out_dir, replace=args.replace, dry_run=args.dry_run)
            res["install"] = ires
            res["ok"] = irc == 0
            _emit(res)
            return irc
        _emit(res)
        return 0

    return 1
