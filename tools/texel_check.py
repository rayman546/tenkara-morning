"""Texel density check: texels per metre of a GLB's base-colour textures.

For every mesh primitive we read POSITION / TEXCOORD_0 / indices, compute per-triangle world area A and
uv area U, and take texels_per_m = texture_width * sqrt(U / A) (area-weighted mean). Primitives without
texcoords or without a texture are reported with texels_per_m = None and skipped by the check.
"""
from __future__ import annotations

import argparse
import io
import sys
from pathlib import Path

import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
from part_prep.glbio import read_glb  # noqa: E402

_COMPONENT_NP = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
_COMPONENT_SIZE = {5121: 1, 5123: 2, 5125: 4, 5126: 4}
_TYPE_COMPS = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def _read_accessor(j: dict, binc: bytes, idx: int) -> np.ndarray:
    acc = j["accessors"][idx]
    comp = acc["componentType"]
    comps = _TYPE_COMPS[acc["type"]]
    n = acc["count"] * comps
    view = j["bufferViews"][acc["bufferView"]]
    off = view.get("byteOffset", 0)
    length = view["byteLength"]
    flat = np.frombuffer(binc, dtype=_COMPONENT_NP[comp], count=n, offset=off)
    assert flat.size == n and n * _COMPONENT_SIZE[comp] <= length, f"accessor {idx} out of range"
    return flat


def _vec3(positions: np.ndarray, indices: np.ndarray) -> np.ndarray:
    return positions.reshape(-1, 3)[indices].reshape(-1, 3, 3).astype(np.float64)


def _vec2(uvs: np.ndarray, indices: np.ndarray) -> np.ndarray:
    return uvs.reshape(-1, 2)[indices].reshape(-1, 3, 2).astype(np.float64)


def _texture_width(j: dict, binc: bytes, prim: dict) -> float | None:
    mat = prim.get("material")
    if mat is None:
        return None
    pbr = j.get("materials", [])[mat].get("pbrMetallicRoughness", {})
    tex = pbr.get("baseColorTexture")
    if tex is None:
        return None
    img = j.get("textures", [])[tex["index"]]["source"]
    data = Image.open(io.BytesIO(_bin_slice(j, binc, img))).convert("RGB")
    return float(data.size[0])


def _bin_slice(j: dict, binc: bytes, img_idx: int) -> bytes:
    view = j["bufferViews"][j["images"][img_idx]["bufferView"]]
    off = view.get("byteOffset", 0)
    return binc[off:off + view["byteLength"]]


def texel_density(glb_path: str) -> list[dict]:
    """One dict per mesh primitive: {'name', 'texels_per_m', 'world_area_m2'}."""
    j, binc = read_glb(Path(glb_path))
    rows: list[dict] = []
    for mesh in j.get("meshes", []):
        for prim in mesh.get("primitives", []):
            name = mesh.get("name", "mesh")
            area = 0.0
            ppm_num = 0.0
            tw = _texture_width(j, binc, prim)
            if tw is None or "TEXCOORD_0" not in prim.get("attributes", {}):
                rows.append({"name": name, "texels_per_m": None, "world_area_m2": 0.0})
                continue
            pos = _read_accessor(j, binc, prim["attributes"]["POSITION"])
            uvs = _read_accessor(j, binc, prim["attributes"]["TEXCOORD_0"]).astype(np.float64)
            idx = _read_accessor(j, binc, prim["indices"]).astype(np.int64)
            tri = _vec3(pos, idx)
            uvtri = _vec2(uvs, idx)
            a = np.cross(tri[:, 1] - tri[:, 0], tri[:, 2] - tri[:, 0])
            areas = 0.5 * np.linalg.norm(a, axis=1)
            duv = uvtri[:, 1] - uvtri[:, 0]
            dv = uvtri[:, 2] - uvtri[:, 0]
            uv_areas = 0.5 * np.abs(duv[:, 0] * dv[:, 1] - dv[:, 0] * duv[:, 1])
            total = float(areas.sum())
            area += total
            ppm_num += float((tw * np.sqrt(uv_areas / areas) * areas).sum())
            rows.append({"name": name, "texels_per_m": ppm_num / total if total > 0 else None,
                         "world_area_m2": total})
    return rows


def main(argv: list[str] | None = None) -> int:
    ap = argparse.ArgumentParser(description="Texels per metre of a GLB's base-colour textures.")
    ap.add_argument("glb")
    ap.add_argument("--ppm", type=float, default=64.0, help="target texels per metre")
    ap.add_argument("--tol", type=float, default=0.35, help="relative tolerance")
    args = ap.parse_args(argv)
    bad = False
    for row in texel_density(args.glb):
        ppm, area = row["texels_per_m"], row["world_area_m2"]
        if ppm is None:
            print(f"{row['name']}: no base-colour texture (skipped)")
            continue
        ok = area <= 0.5 or (args.ppm * (1 - args.tol) <= ppm <= args.ppm * (1 + args.tol))
        print(f"{row['name']}: {ppm:.2f} texels/m over {area:.3f} m2 ({'ok' if ok else 'FAIL'})")
        bad = bad or not ok
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())