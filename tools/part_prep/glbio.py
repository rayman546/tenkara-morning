"""Minimal GLB 2.0 reader/writer for the base-colour textures (pure Python + PIL/numpy; no Blender)."""
from __future__ import annotations

import io
import json
import struct
from pathlib import Path
from typing import Any

import numpy as np
from PIL import Image


def read_glb(path: Path) -> tuple[dict[str, Any], bytes]:
    b = Path(path).read_bytes()
    if b[:4] != b"glTF":
        raise ValueError(f"{path}: not a GLB")
    jl = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + jl])
    binc = b[20 + jl + 8:] if len(b) > 20 + jl + 8 else b""
    return j, binc


def write_glb(path: Path, j: dict[str, Any], binc: bytes) -> None:
    js = json.dumps(j, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    binc = binc + b"\0" * ((4 - len(binc) % 4) % 4)
    total = 12 + 8 + len(js) + (8 + len(binc) if binc else 0)
    out = b"glTF" + struct.pack("<II", 2, total) + struct.pack("<I", len(js)) + b"JSON" + js
    if binc:
        out += struct.pack("<I", len(binc)) + b"BIN\0" + binc
    Path(path).write_bytes(out)


def image_bytes(j: dict[str, Any], binc: bytes) -> list[bytes]:
    out = []
    for im in j.get("images", []):
        v = j["bufferViews"][im["bufferView"]]
        o = v.get("byteOffset", 0)
        out.append(binc[o:o + v["byteLength"]])
    return out


def load_textures(j: dict[str, Any], binc: bytes) -> list[np.ndarray]:
    """Every embedded image as float RGB in 0..1."""
    return [np.asarray(Image.open(io.BytesIO(b)).convert("RGB")).astype(np.float64) / 255.0 for b in image_bytes(j, binc)]


def replace_images(j: dict[str, Any], binc: bytes, new_pngs: dict[int, bytes]) -> tuple[dict[str, Any], bytes]:
    """Swap embedded images (by images[] index) and rebuild the binary chunk with consistent bufferView offsets."""
    bvs = j["bufferViews"]
    target = {j["images"][i]["bufferView"]: png for i, png in new_pngs.items()}
    order = sorted(range(len(bvs)), key=lambda i: bvs[i].get("byteOffset", 0))
    out = bytearray()
    for i in order:
        o = bvs[i].get("byteOffset", 0)
        data = target.get(i, binc[o:o + bvs[i]["byteLength"]])
        while len(out) % 4:
            out += b"\0"
        bvs[i]["byteOffset"] = len(out)
        bvs[i]["byteLength"] = len(data)
        out += data
    while len(out) % 4:
        out += b"\0"
    j["buffers"][0]["byteLength"] = len(out)
    return j, bytes(out)


def png_bytes(rgb01: np.ndarray) -> bytes:
    buf = io.BytesIO()
    Image.fromarray((np.clip(rgb01, 0, 1) * 255 + 0.5).astype(np.uint8)).save(buf, "PNG")
    return buf.getvalue()


def texture_stats(textures: list[np.ndarray]) -> dict[str, float]:
    """Mean luminance and near-black share over USED texels. Pure-black atlas padding is ignored, and so are the texels
    that touch it (shrinking/filtering blends padding into the edge texels, which would read as 'dark' content)."""
    if not textures:
        return {"mean_lum": 0.0, "near_black_frac": 0.0, "images": 0}
    means, interior = [], []
    for t in textures:
        lum = t.mean(2)
        used = lum > 0.02
        pad = np.pad(used, 1, constant_values=False)
        inner = used & pad[:-2, 1:-1] & pad[2:, 1:-1] & pad[1:-1, :-2] & pad[1:-1, 2:]
        means.append(lum[used])
        interior.append(lum[inner] if inner.any() else lum[used])
    m, i = np.concatenate(means), np.concatenate(interior)
    if m.size == 0:
        return {"mean_lum": 0.0, "near_black_frac": 1.0, "images": len(textures)}
    return {"mean_lum": round(float(m.mean()), 4), "near_black_frac": round(float((i < 0.12).mean()), 4), "images": len(textures)}
