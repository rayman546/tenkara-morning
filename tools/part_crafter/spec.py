"""Pure-Python schema validation, path/socket helpers, seam distance, GLB parsing, and provenance."""
from __future__ import annotations

import datetime as _dt
import hashlib
import json
import math
import re
import struct
from pathlib import Path
from typing import Any

ANCHORS = ("top", "bottom", "center", "front", "back", "left", "right")
PRIMITIVES = ("box", "cyl", "sphere", "ring", "plane", "prism")
TRI_BUDGET = {"prop": 60000, "building": 60000, "terrain": 150000}
MAX_BYTES = 24 * 1024 * 1024
_NAME_RE = re.compile(r"^[a-zA-Z0-9][a-zA-Z0-9_-]*$")


def sha256_file(path: Path) -> str:
    h = hashlib.sha256()
    with path.open("rb") as f:
        for chunk in iter(lambda: f.read(65536), b""):
            h.update(chunk)
    return h.hexdigest()


def glb_tris(path: Path) -> int:
    """Triangle count of a GLB 2.0 (matches tools/model-install), or raise ValueError."""
    data = path.read_bytes()
    if len(data) < 20 or data[:4] != b"glTF" or struct.unpack("<I", data[4:8])[0] != 2:
        raise ValueError(f"{path}: not a GLB 2.0 file")
    clen, ctype = struct.unpack("<II", data[12:20])
    if ctype != 0x4E4F534A:
        raise ValueError(f"{path}: first chunk is not JSON")
    j = json.loads(data[20:20 + clen])
    tris = 0
    for m in j.get("meshes", []):
        for pr in m.get("primitives", []):
            acc = pr.get("indices")
            if acc is not None:
                n = j["accessors"][acc]["count"]
            else:
                pos_acc = pr.get("attributes", {}).get("POSITION")
                if pos_acc is None:
                    continue
                n = j["accessors"][pos_acc]["count"]
            tris += n // 3
    return tris


def aabb_distance(a_min: tuple[float, float, float], a_max: tuple[float, float, float],
                  b_min: tuple[float, float, float], b_max: tuple[float, float, float]) -> float:
    """Euclidean minimum distance between two axis-aligned boxes (0.0 if touching/overlapping)."""
    sq = 0.0
    for i in range(3):
        if a_max[i] < b_min[i]:
            d = b_min[i] - a_max[i]
            sq += d * d
        elif b_max[i] < a_min[i]:
            d = a_min[i] - b_max[i]
            sq += d * d
    return round(math.sqrt(sq), 6)


def resolve_part_path(raw: str, spec_dir: Path, repo_root: Path | None = None) -> Path:
    """Resolve a path relative to the assembly JSON directory first, then repo root."""
    p = Path(raw).expanduser()
    if p.is_absolute():
        return p.resolve()
    cand = (spec_dir / p).resolve()
    if cand.exists() or repo_root is None:
        return cand
    root_cand = (repo_root / p).resolve()
    return root_cand if root_cand.exists() else cand


def _check_vec(val: Any, length: int, label: str, errors: list[str]) -> bool:
    if not isinstance(val, (list, tuple)) or len(val) != length:
        errors.append(f"{label}: expected array of length {length}")
        return False
    for x in val:
        if not isinstance(x, (int, float)) or isinstance(x, bool) or not math.isfinite(x):
            errors.append(f"{label}: all entries must be finite numbers")
            return False
    return True


def _check_range(val: Any, label: str, errors: list[str]) -> None:
    if not _check_vec(val, 2, label, errors):
        return
    if val[0] < 0 or val[1] < 0 or val[0] > val[1]:
        errors.append(f"{label}: invalid range [{val[0]}, {val[1]}] (need 0 <= min <= max)")


def _check_pos_num(val: Any, label: str, errors: list[str], allow_zero: bool = False) -> None:
    if not isinstance(val, (int, float)) or isinstance(val, bool) or not math.isfinite(val):
        errors.append(f"{label}: must be a finite number")
        return
    if (allow_zero and val < 0) or (not allow_zero and val <= 0):
        op = ">=" if allow_zero else ">"
        errors.append(f"{label}: must be {op} 0 (got {val})")


def topo_order(parts: list[dict[str, Any]]) -> tuple[list[dict[str, Any]], list[str]]:
    """Return parts sorted so every parent precedes its children, plus any cycle errors."""
    by_id = {p["id"]: p for p in parts if isinstance(p, dict) and isinstance(p.get("id"), str)}
    state: dict[str, int] = {}  # 0=unvisited, 1=visiting, 2=done
    order: list[dict[str, Any]] = []
    errors: list[str] = []

    def visit(pid: str, stack: list[str]) -> None:
        st = state.get(pid, 0)
        if st == 2:
            return
        if st == 1:
            cyc = " -> ".join(stack[stack.index(pid):] + [pid])
            errors.append(f"attach_to cycle detected: {cyc}")
            return
        state[pid] = 1
        p = by_id[pid]
        parent = p.get("attach_to")
        if isinstance(parent, str) and parent in by_id:
            visit(parent, stack + [pid])
        state[pid] = 2
        order.append(p)

    for p in parts:
        pid = p.get("id") if isinstance(p, dict) else None
        if isinstance(pid, str) and pid in by_id:
            visit(pid, [])
    return order, errors


def _validate_prim(part: dict[str, Any], idx: str, spec_dir: Path, repo_root: Path | None,
                   errors: list[str]) -> None:
    prim = part.get("primitive")
    if prim not in PRIMITIVES:
        errors.append(f"{idx}: invalid primitive {prim!r} (allowed: {', '.join(PRIMITIVES)})")
        return
    if prim in ("box", "prism"):
        if _check_vec(part.get("size"), 3, f"{idx}.size", errors):
            for s in part["size"]:
                if s <= 0:
                    errors.append(f"{idx}.size: dimensions must be > 0")
                    break
    elif prim == "cyl":
        _check_pos_num(part.get("radius"), f"{idx}.radius", errors)
        _check_pos_num(part.get("height"), f"{idx}.height", errors)
        if "radius_top" in part:
            _check_pos_num(part["radius_top"], f"{idx}.radius_top", errors, allow_zero=True)
        if "verts" in part and (not isinstance(part["verts"], int) or part["verts"] < 3):
            errors.append(f"{idx}.verts: integer >= 3 required")
    elif prim == "sphere":
        _check_pos_num(part.get("radius"), f"{idx}.radius", errors)
        if "segments" in part and (not isinstance(part["segments"], int) or part["segments"] < 4):
            errors.append(f"{idx}.segments: integer >= 4 required")
    elif prim == "ring":
        _check_pos_num(part.get("radius"), f"{idx}.radius", errors)
        _check_pos_num(part.get("tube"), f"{idx}.tube", errors)
        if "segments" in part and (not isinstance(part["segments"], int) or part["segments"] < 6):
            errors.append(f"{idx}.segments: integer >= 6 required")
    elif prim == "plane":
        if _check_vec(part.get("size"), 2, f"{idx}.size", errors):
            for s in part["size"]:
                if s <= 0:
                    errors.append(f"{idx}.size: dimensions must be > 0")
                    break
        if "texture" in part and part["texture"] is not None:
            if not isinstance(part["texture"], str) or not part["texture"]:
                errors.append(f"{idx}.texture: must be a non-empty string path")
            else:
                tp = resolve_part_path(part["texture"], spec_dir, repo_root)
                if not tp.is_file():
                    errors.append(f"{idx}.texture: file not found: {part['texture']} (resolved {tp})")


def validate_spec(spec: dict[str, Any], spec_dir: Path, repo_root: Path | None = None) -> tuple[list[str], list[str]]:
    """Validate an assembly.json dict. Returns (errors, warnings)."""
    errors: list[str] = []
    warnings: list[str] = []
    if not isinstance(spec, dict):
        return (["assembly spec must be a JSON object"], warnings)

    name = spec.get("name")
    if not isinstance(name, str) or not _NAME_RE.match(name):
        errors.append(f"name: invalid asset name {name!r} (use [a-zA-Z0-9_-])")

    kind = spec.get("kind", "prop")
    if kind not in TRI_BUDGET:
        errors.append(f"kind: unknown kind {kind!r} (allowed: {', '.join(TRI_BUDGET)})")

    if "max_gap_m" in spec:
        _check_pos_num(spec["max_gap_m"], "max_gap_m", errors, allow_zero=True)

    budgets = spec.get("budgets", {})
    if not isinstance(budgets, dict):
        errors.append("budgets: must be an object")
    else:
        for k in ("tris_max", "mats_max"):
            if k in budgets and (not isinstance(budgets[k], int) or isinstance(budgets[k], bool) or budgets[k] <= 0):
                errors.append(f"budgets.{k}: must be a positive integer")
        for k in ("width", "depth", "height"):
            if k in budgets:
                _check_range(budgets[k], f"budgets.{k}", errors)

    materials = spec.get("materials", {})
    if not isinstance(materials, dict):
        errors.append("materials: must be an object")
        materials = {}
    else:
        for mname, mdef in materials.items():
            if not isinstance(mdef, dict):
                errors.append(f"materials.{mname}: must be an object")
                continue
            if "color" in mdef:
                _check_vec(mdef["color"], 3, f"materials.{mname}.color", errors)
            for k in ("metallic", "roughness"):
                if k in mdef:
                    v = mdef[k]
                    if not isinstance(v, (int, float)) or isinstance(v, bool) or not (0.0 <= v <= 1.0):
                        errors.append(f"materials.{mname}.{k}: must be in [0.0, 1.0]")
            if "texture" in mdef and mdef["texture"] is not None:
                if not isinstance(mdef["texture"], str) or not mdef["texture"]:
                    errors.append(f"materials.{mname}.texture: must be a non-empty string path")
                else:
                    tp = resolve_part_path(mdef["texture"], spec_dir, repo_root)
                    if not tp.is_file():
                        errors.append(f"materials.{mname}.texture: file not found: {mdef['texture']} (resolved {tp})")

    parts = spec.get("parts")
    if not isinstance(parts, list) or not parts:
        errors.append("parts: must be a non-empty array")
        return errors, warnings

    seen: set[str] = set()
    for i, part in enumerate(parts):
        idx = f"parts[{i}]"
        if not isinstance(part, dict):
            errors.append(f"{idx}: must be an object")
            continue
        pid = part.get("id")
        if not isinstance(pid, str) or not _NAME_RE.match(pid):
            errors.append(f"{idx}.id: invalid part id {pid!r}")
            continue
        if pid in seen:
            errors.append(f"{idx}.id: duplicate part id {pid!r}")
            continue
        seen.add(pid)
        idx = f"part {pid!r}"

        pkind = part.get("kind")
        if pkind == "glb":
            raw_path = part.get("path")
            if not isinstance(raw_path, str) or not raw_path:
                errors.append(f"{idx}.path: required non-empty string for kind='glb'")
            else:
                gp = resolve_part_path(raw_path, spec_dir, repo_root)
                if not gp.is_file():
                    errors.append(f"{idx}.path: .glb not found: {raw_path} (resolved {gp})")
                else:
                    try:
                        glb_tris(gp)
                    except Exception as exc:
                        errors.append(f"{idx}.path: invalid GLB 2.0 ({exc})")
        elif pkind == "prim":
            _validate_prim(part, idx, spec_dir, repo_root, errors)
            mat_name = part.get("material")
            if mat_name is not None and mat_name not in materials:
                errors.append(f"{idx}.material: unknown material {mat_name!r}")
        else:
            errors.append(f"{idx}.kind: must be 'glb' or 'prim' (got {pkind!r})")

        if "scale" in part:
            sc = part["scale"]
            if isinstance(sc, (int, float)) and not isinstance(sc, bool):
                if sc <= 0:
                    errors.append(f"{idx}.scale: must be > 0")
            elif _check_vec(sc, 3, f"{idx}.scale", errors):
                if any(v <= 0 for v in sc):
                    errors.append(f"{idx}.scale: all components must be > 0")
            else:
                pass
        if "rot_deg" in part:
            _check_vec(part["rot_deg"], 3, f"{idx}.rot_deg", errors)
        if "pos" in part:
            _check_vec(part["pos"], 3, f"{idx}.pos", errors)
        if "offset" in part:
            _check_vec(part["offset"], 3, f"{idx}.offset", errors)
        if "pivot" in part:
            _check_vec(part["pivot"], 3, f"{idx}.pivot", errors)
        if "anchor" in part and part["anchor"] not in ANCHORS:
            errors.append(f"{idx}.anchor: invalid anchor {part['anchor']!r} (allowed: {', '.join(ANCHORS)})")
        if "pivot_anchor" in part and part["pivot_anchor"] not in ANCHORS:
            errors.append(f"{idx}.pivot_anchor: invalid pivot_anchor {part['pivot_anchor']!r} (allowed: {', '.join(ANCHORS)})")

    for part in parts:
        if not isinstance(part, dict) or not isinstance(part.get("id"), str):
            continue
        parent = part.get("attach_to")
        if parent is not None:
            if not isinstance(parent, str) or parent not in seen:
                errors.append(f"part {part['id']!r}.attach_to: unknown parent part {parent!r}")
            elif parent == part["id"]:
                errors.append(f"part {part['id']!r}.attach_to: part cannot attach to itself")

    _, cyc_errors = topo_order(parts)
    errors.extend(cyc_errors)

    sockets = spec.get("sockets", {})
    if not isinstance(sockets, dict):
        errors.append("sockets: must be an object")
    else:
        for sname, sdef in sockets.items():
            if not isinstance(sdef, dict):
                errors.append(f"sockets.{sname}: must be an object")
                continue
            parent = sdef.get("attach_to")
            if parent is not None and parent not in seen:
                errors.append(f"sockets.{sname}.attach_to: unknown part {parent!r}")
            if "anchor" in sdef and sdef["anchor"] not in ANCHORS:
                errors.append(f"sockets.{sname}.anchor: invalid anchor {sdef['anchor']!r}")
            if "offset" in sdef:
                _check_vec(sdef["offset"], 3, f"sockets.{sname}.offset", errors)
            if "pos" in sdef:
                _check_vec(sdef["pos"], 3, f"sockets.{sname}.pos", errors)

    return errors, warnings


def load_and_validate(spec_path: Path, repo_root: Path | None = None) -> tuple[dict[str, Any], list[str], list[str]]:
    if not spec_path.is_file():
        return ({}, [f"assembly file not found: {spec_path}"], [])
    try:
        spec = json.loads(spec_path.read_text(encoding="utf-8"))
    except Exception as exc:
        return ({}, [f"failed to parse {spec_path}: {exc}"], [])
    errs, warns = validate_spec(spec, spec_path.parent.resolve(), repo_root=repo_root)
    return spec, errs, warns


def build_provenance(spec: dict[str, Any], spec_path: Path, repo_root: Path | None = None) -> dict[str, Any]:
    """Build merged .source.json provenance record from all input GLBs (and sibling .source.json files)."""
    entries: list[dict[str, Any]] = []
    spec_dir = spec_path.parent.resolve()
    for part in spec.get("parts", []):
        if part.get("kind") != "glb":
            continue
        gp = resolve_part_path(part["path"], spec_dir, repo_root)
        item: dict[str, Any] = {
            "id": part["id"],
            "origin": str(gp),
            "sha256": sha256_file(gp),
            "tris": glb_tris(gp),
        }
        sib = gp.with_suffix(".source.json")
        if sib.is_file():
            try:
                meta = json.loads(sib.read_text(encoding="utf-8"))
                if isinstance(meta, dict):
                    for k in ("source", "license", "installed_by", "notes"):
                        if k in meta:
                            item[k] = meta[k]
            except Exception:
                pass
        entries.append(item)
    return {
        "name": spec["name"],
        "kind": spec.get("kind", "prop"),
        "tool": "part-crafter",
        "date": _dt.date.today().isoformat(),
        "assembly_spec": str(spec_path.resolve()),
        "parts": entries,
    }
