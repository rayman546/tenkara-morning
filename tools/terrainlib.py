"""Shared terrain geometry for tools/terrain-check and tools/terrain-bake: read a .glb's triangles (Blender axes) and
find the top surface height at a point."""
import json
import struct
from pathlib import Path

import numpy as np

COMP = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
NCOMP = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def load_glb(path: Path) -> np.ndarray:
    """All triangles of the glb as an (N, 3, 3) array in Blender axes (x, y forward, z up). Node transforms applied."""
    b = path.read_bytes()
    if b[:4] != b"glTF":
        raise SystemExit(f"FAIL {path}: not a .glb")
    jlen = struct.unpack("<I", b[12:16])[0]
    gj = json.loads(b[20:20 + jlen])
    off = 20 + jlen
    blen = struct.unpack("<I", b[off:off + 4])[0]
    binc = b[off + 8: off + 8 + blen]

    def acc(i):
        a = gj["accessors"][i]
        bv = gj["bufferViews"][a["bufferView"]]
        n, k, dt = a["count"], NCOMP[a["type"]], COMP[a["componentType"]]
        start = bv.get("byteOffset", 0) + a.get("byteOffset", 0)
        stride = bv.get("byteStride", 0)
        item = np.dtype(dt).itemsize * k
        if stride and stride != item:
            raw = np.frombuffer(binc, np.uint8, count=stride * (n - 1) + item, offset=start)
            rows = np.lib.stride_tricks.as_strided(raw, (n, item), (stride, 1))
            return np.frombuffer(rows.copy().tobytes(), dt).reshape(n, k)
        return np.frombuffer(binc, dt, count=n * k, offset=start).reshape(n, k)

    def mat(node):
        if "matrix" in node:
            return np.array(node["matrix"], float).reshape(4, 4).T
        t = np.array(node.get("translation", [0, 0, 0]), float)
        x, y, z, w = node.get("rotation", [0, 0, 0, 1])
        r = np.array([[1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)],
                      [2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)],
                      [2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)]])
        m = np.eye(4)
        m[:3, :3] = r * np.array(node.get("scale", [1, 1, 1]), float)
        m[:3, 3] = t
        return m

    tris = []

    def walk(ni, parent):
        node = gj["nodes"][ni]
        m = parent @ mat(node)
        if "mesh" in node:
            for prim in gj["meshes"][node["mesh"]]["primitives"]:
                if prim.get("mode", 4) != 4:
                    continue
                p = acc(prim["attributes"]["POSITION"]).astype(float)
                p = (np.c_[p, np.ones(len(p))] @ m.T)[:, :3]
                idx = acc(prim["indices"]).reshape(-1) if "indices" in prim else np.arange(len(p))
                tris.append(p[idx.reshape(-1, 3)])
        for c in node.get("children", []):
            walk(c, m)

    scene = gj["scenes"][gj.get("scene", 0)]
    for ni in scene["nodes"]:
        walk(ni, np.eye(4))
    if not tris:
        raise SystemExit(f"FAIL {path}: no triangles")
    t = np.concatenate(tris)
    return np.stack([t[..., 0], -t[..., 2], t[..., 1]], axis=-1)  # glTF (x, y up, z toward viewer) -> Blender


def top_z(tris: np.ndarray, x: float, y: float):
    """Highest surface z at (x, y), or None when nothing is under/over it."""
    a, b, c = tris[:, 0], tris[:, 1], tris[:, 2]
    v0, v1 = b[:, :2] - a[:, :2], c[:, :2] - a[:, :2]
    v2 = np.array([x, y]) - a[:, :2]
    den = v0[:, 0] * v1[:, 1] - v1[:, 0] * v0[:, 1]
    ok = np.abs(den) > 1e-12  # vertical faces have no area seen from above
    den = np.where(ok, den, 1.0)
    u = (v2[:, 0] * v1[:, 1] - v1[:, 0] * v2[:, 1]) / den
    v = (v0[:, 0] * v2[:, 1] - v2[:, 0] * v0[:, 1]) / den
    e = 1e-7
    hit = ok & (u >= -e) & (v >= -e) & (u + v <= 1 + e)
    if not hit.any():
        return None
    z = a[:, 2] + u * (b[:, 2] - a[:, 2]) + v * (c[:, 2] - a[:, 2])
    return float(z[hit].max())
