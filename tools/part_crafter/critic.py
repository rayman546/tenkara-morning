"""part-crafter critic, Blender side: measure real mesh geometry (not bounding boxes) for every part.

Runs inside headless Blender from blender_assemble.run_build, after all parts are placed and before they are joined.
Per attachment (child -> parent):
  surface_gap_m       true distance between the two surfaces (0.0 when triangles intersect). The old seam check used
                      bounding boxes, which read 0.0 for any child that sat inside its parent's box, however far from
                      real surface. Vertex-to-surface distance, both directions (misses only edge-crossing-edge cases).
  penetration_max_m   how deep child vertices sink inside the parent (6-ray majority parity, robust to open meshes).
Per part:
  visible_frac        fraction of surface points (triangle centroids + vertices) that some outside viewpoint can see
                      (26 directions, rays against ALL parts), so a strap swallowed by the beam it wraps reads ~0.
  floaters            small detached mesh islands (TRELLIS leftovers).
critic_rules.py turns the numbers into warnings/errors.
"""
from __future__ import annotations

import math
import sys
from pathlib import Path

import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

_HERE = Path(__file__).resolve().parent
if str(_HERE) not in sys.path:
    sys.path.insert(0, str(_HERE))

import critic_rules as rules  # noqa: E402

_AXES = [Vector(d) for d in ((1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))]
_VIEW_DIRS = [Vector(d).normalized() for d in
              ((x, y, z) for x in (-1, 0, 1) for y in (-1, 0, 1) for z in (-1, 0, 1) if (x, y, z) != (0, 0, 0))]


def _geometry(objs):
    """World-space verts, triangles and triangle centroids of a set of mesh objects."""
    verts: list[Vector] = []
    tris: list[tuple[int, int, int]] = []
    for ob in objs:
        if ob.type != "MESH":
            continue
        me = ob.data
        me.calc_loop_triangles()
        mw = ob.matrix_world
        base = len(verts)
        verts.extend(mw @ v.co for v in me.vertices)
        tris.extend((base + t.vertices[0], base + t.vertices[1], base + t.vertices[2]) for t in me.loop_triangles)
    return verts, tris


def _bvh(verts, tris):
    return BVHTree.FromPolygons(verts, tris, all_triangles=True)


def _stride(seq, n):
    if len(seq) <= n:
        return list(seq)
    step = len(seq) / n
    return [seq[int(i * step)] for i in range(n)]


def _centroids(verts, tris):
    return [(verts[a] + verts[b] + verts[c]) / 3.0 for a, b, c in tris]


def surface_gap(cv, ct, pv, pt, max_samples) -> float:
    """Distance between two triangle meshes; 0.0 if any triangles intersect."""
    if not cv or not pv or not ct or not pt:
        return 99.0
    cb, pb = _bvh(cv, ct), _bvh(pv, pt)
    if cb.overlap(pb):
        return 0.0
    best = float("inf")
    for p in _stride(cv, max_samples):
        loc, _n, _i, d = pb.find_nearest(p)
        if loc is not None and d < best:
            best = d
    for p in _stride(pv, max_samples):
        loc, _n, _i, d = cb.find_nearest(p)
        if loc is not None and d < best:
            best = d
    return min(best, 99.0)


def _crossings(bvh, p: Vector, d: Vector, cap: int = 64) -> int:
    n, o = 0, p + d * 1e-5
    while n < cap:
        loc, _nrm, _idx, _dist = bvh.ray_cast(o, d)
        if loc is None:
            break
        n += 1
        o = loc + d * 1e-5
    return n


def inside(bvh, p: Vector) -> bool:
    """Point-in-mesh by majority parity over the 6 axis rays (open/non-watertight meshes still vote sanely)."""
    return sum(1 for d in _AXES if _crossings(bvh, p, d) % 2 == 1) >= 4


def penetration(child_pts, parent_bvh, max_samples) -> float:
    deepest = 0.0
    for p in _stride(child_pts, max_samples):
        if inside(parent_bvh, p):
            loc, _n, _i, d = parent_bvh.find_nearest(p)
            if loc is not None and d > deepest:
                deepest = d
    return deepest


def _components(verts, tris) -> list[int]:
    """Triangle count of every connected island. Vertices are welded by position first: glTF splits vertices at UV
    seams and flat-shaded edges, so triangles that share a corner visually often share no vertex index."""
    weld: dict[tuple[int, int, int], int] = {}
    rep = []
    for v in verts:
        key = (round(v.x * 1e4), round(v.y * 1e4), round(v.z * 1e4))
        rep.append(weld.setdefault(key, len(weld)))
    parent = list(range(len(weld)))

    def find(x):
        while parent[x] != x:
            parent[x] = parent[parent[x]]
            x = parent[x]
        return x

    for a_, b_, c_ in tris:
        ra, rb, rc = find(rep[a_]), find(rep[b_]), find(rep[c_])
        parent[rb] = ra
        parent[find(rc)] = find(ra)
    counts: dict[int, int] = {}
    for a_, _b, _c in tris:
        r = find(rep[a_])
        counts[r] = counts.get(r, 0) + 1
    return sorted(counts.values(), reverse=True)


def run(part_objs: dict, ordered: list[dict], spec_data: dict, max_gap_m: float) -> dict:
    """Measure everything and apply the rules. Returns the report block plus warnings/errors lists."""
    th = rules.thresholds(spec_data)
    geo = {pid: _geometry(objs) for pid, objs in part_objs.items()}

    # One scene-wide BVH, with each triangle tagged by owning part, for the visibility rays.
    all_v: list[Vector] = []
    all_t: list[tuple[int, int, int]] = []
    owner: list[str] = []
    for pid, (v, t) in geo.items():
        base = len(all_v)
        all_v.extend(v)
        all_t.extend((a + base, b + base, c + base) for a, b, c in t)
        owner.extend([pid] * len(t))
    scene_bvh = _bvh(all_v, all_t)
    diag = max(((max(p[i] for p in all_v) - min(p[i] for p in all_v)) for i in range(3)), default=1.0)
    far = max(2.0, diag * 2.0)

    warnings: list[str] = []
    errors: list[str] = []
    pair_reports: list[dict] = []
    part_reports: list[dict] = []

    for part in ordered:
        pid = part["id"]
        v, t = geo[pid]
        if not t:
            continue
        # --- visibility
        pts = _stride(_centroids(v, t) + list(v), th["vis_samples"])
        seen = 0
        for p in pts:
            for d in _VIEW_DIRS:
                origin = p + d * far
                loc, _n, idx, _dist = scene_bvh.ray_cast(origin, -d)
                if loc is not None and owner[idx] == pid and (loc - p).length < 0.01 + 1e-3 * far:
                    seen += 1
                    break
        vis = seen / max(len(pts), 1)
        # --- floaters (only meaningful for imported meshes, but harmless for primitives)
        comps = _components(v, t)
        floaters = [c for c in comps[1:] if c < th["floater_frac"] * len(t)] if len(comps) > 1 else []
        pr = {"id": pid, "tris": len(t), "visible_frac": round(vis, 3), "islands": len(comps), "floaters": floaters[:8], "floater_tris": sum(floaters)}
        w, e = rules.evaluate_part(pr, th)
        warnings += w
        errors += e
        part_reports.append(pr)

        # --- attachment
        parent = part.get("attach_to")
        if parent and parent in geo and geo[parent][1]:
            pv, pt = geo[parent]
            gap = surface_gap(v, t, pv, pt, int(th["max_samples"]))
            pen = penetration(v, _bvh(pv, pt), int(th["max_samples"])) if gap == 0.0 else 0.0
            pair = {"child": pid, "parent": parent, "surface_gap_m": round(gap, 4), "penetration_max_m": round(pen, 4)}
            w, e = rules.evaluate_pair(pair, max_gap_m, th)
            warnings += w
            errors += e
            pair_reports.append(pair)

    return {
        "critic": {"version": 1, "thresholds": th, "summary": rules.summarize(pair_reports, part_reports),
                   "pairs": pair_reports, "parts": part_reports},
        "warnings": warnings,
        "errors": errors,
    }
