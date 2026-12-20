"""Headless Blender 5.3 assembler & 6-view Workbench contact-sheet renderer for tools/part-crafter.

Invoked via:
    blender --background --python tools/part_crafter/blender_assemble.py -- <mode> <spec.json> <out_dir> <repo_root>

Modes: build | sheet | build_and_sheet
"""
from __future__ import annotations

import json
import math
import os
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

# Make sibling spec.py importable inside Blender's Python.
_HERE = Path(__file__).resolve().parent
if str(_HERE) not in sys.path:
    sys.path.insert(0, str(_HERE))

import spec as pc_spec  # noqa: E402
import critic as pc_critic  # noqa: E402


def _clear_scene() -> None:
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _world_bbox(objs: list[bpy.types.Object]) -> tuple[Vector, Vector]:
    xs, ys, zs = [], [], []
    bpy.context.view_layer.update()
    for ob in objs:
        if ob.type != "MESH":
            continue
        mw = ob.matrix_world
        for corner in ob.bound_box:
            wc = mw @ Vector(corner)
            xs.append(wc.x)
            ys.append(wc.y)
            zs.append(wc.z)
    if not xs:
        return Vector((0, 0, 0)), Vector((0, 0, 0))
    return Vector((min(xs), min(ys), min(zs))), Vector((max(xs), max(ys), max(zs)))


def _anchor_point(lo: Vector, hi: Vector, anchor: str) -> Vector:
    c = (lo + hi) * 0.5
    if anchor == "top":
        return Vector((c.x, c.y, hi.z))
    if anchor == "bottom":
        return Vector((c.x, c.y, lo.z))
    if anchor == "front":
        return Vector((c.x, lo.y, c.z))
    if anchor == "back":
        return Vector((c.x, hi.y, c.z))
    if anchor == "left":
        return Vector((lo.x, c.y, c.z))
    if anchor == "right":
        return Vector((hi.x, c.y, c.z))
    return c


def _apply_matrix_to_meshes(objs: list[bpy.types.Object], mat: Matrix) -> None:
    for ob in objs:
        ob.matrix_world = mat @ ob.matrix_world


def _tri_count(objs: list[bpy.types.Object]) -> int:
    total = 0
    for ob in objs:
        if ob.type != "MESH":
            continue
        me = ob.data
        for poly in me.polygons:
            if len(poly.vertices) >= 3:
                total += len(poly.vertices) - 2
    return total


def _make_material(name: str, mdef: dict, spec_dir: Path, repo_root: Path) -> bpy.types.Material:
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    col = mdef.get("color", [0.45, 0.40, 0.35])
    rough = float(mdef.get("roughness", 0.85))
    metal = float(mdef.get("metallic", 0.0))
    mat.diffuse_color = (float(col[0]), float(col[1]), float(col[2]), 1.0)
    if bsdf is not None:
        bsdf.inputs["Base Color"].default_value = (float(col[0]), float(col[1]), float(col[2]), 1.0)
        bsdf.inputs["Roughness"].default_value = rough
        bsdf.inputs["Metallic"].default_value = metal
    tex_raw = mdef.get("texture")
    if tex_raw:
        tp = pc_spec.resolve_part_path(tex_raw, spec_dir, repo_root)
        im = bpy.data.images.load(str(tp))
        im.colorspace_settings.name = "sRGB"
        im.pack()
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.image = im
        tex.interpolation = "Closest"
        if bsdf is not None:
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    return mat


def _set_box_uvs(me: bpy.types.Mesh, lo: Vector, hi: Vector) -> None:
    if not me.uv_layers:
        me.uv_layers.new(name="UVMap")
    uvl = me.uv_layers[0]
    span = hi - lo
    sx = span.x or 1.0
    sy = span.y or 1.0
    sz = span.z or 1.0
    for poly in me.polygons:
        n = poly.normal
        ax = 0 if abs(n.x) >= max(abs(n.y), abs(n.z)) else (1 if abs(n.y) >= abs(n.z) else 2)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            if ax == 0:
                u, v = (co.y - lo.y) / sy, (co.z - lo.z) / sz
            elif ax == 1:
                u, v = (co.x - lo.x) / sx, (co.z - lo.z) / sz
            else:
                u, v = (co.x - lo.x) / sx, (co.y - lo.y) / sy
            uvl.data[li].uv = (u, v)


def _create_primitive(part: dict, materials: dict[str, bpy.types.Material],
                      spec_dir: Path, repo_root: Path) -> bpy.types.Object:
    pid = part["id"]
    prim = part["primitive"]
    me = bpy.data.meshes.new(pid)
    bm = bmesh.new()
    if prim == "box":
        sx, sy, sz = (float(v) for v in part["size"])
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Diagonal((sx, sy, sz, 1.0)))
    elif prim == "prism":
        # Triangular prism: triangle in the XZ plane (apex at +Z, base along X), extruded along Y. Gable roofs, arrowheads
        # (rotate about Y to aim the apex), wedges.
        sx, sy, sz = (float(v) for v in part["size"])
        v = [bm.verts.new(c) for c in ((-sx / 2, -sy / 2, -sz / 2), (sx / 2, -sy / 2, -sz / 2), (0.0, -sy / 2, sz / 2),
                                       (-sx / 2, sy / 2, -sz / 2), (sx / 2, sy / 2, -sz / 2), (0.0, sy / 2, sz / 2))]
        for idx in ((0, 2, 1), (3, 4, 5), (0, 1, 4, 3), (1, 2, 5, 4), (2, 0, 3, 5)):
            bm.faces.new([v[i] for i in idx])
    elif prim == "cyl":
        r = float(part["radius"])
        r2 = float(part.get("radius_top", r))
        h = float(part["height"])
        verts = int(part.get("verts", 12))
        bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=verts,
            radius1=r, radius2=r2, depth=h,
        )
    elif prim == "sphere":
        r = float(part["radius"])
        seg = int(part.get("segments", 12))
        bmesh.ops.create_uvsphere(bm, u_segments=seg, v_segments=max(6, seg // 2), radius=r)
    elif prim == "ring":
        # Torus loop in XY plane centered at origin.
        maj = float(part["radius"])
        minr = float(part["tube"])
        seg = int(part.get("segments", 16))
        tseg = max(6, seg // 2)
        rings = []
        for i in range(seg):
            a = 2.0 * math.pi * i / seg
            ca, sa = math.cos(a), math.sin(a)
            ring_v = []
            for j in range(tseg):
                b = 2.0 * math.pi * j / tseg
                cb, sb = math.cos(b), math.sin(b)
                rr = maj + minr * cb
                ring_v.append(bm.verts.new((rr * ca, rr * sa, minr * sb)))
            rings.append(ring_v)
        for i in range(seg):
            ni = (i + 1) % seg
            for j in range(tseg):
                nj = (j + 1) % tseg
                bm.faces.new((rings[i][j], rings[ni][j], rings[ni][nj], rings[i][nj]))
    elif prim == "plane":
        # Vertical plane facing -Y (Godot +Z front) with clean 0..1 UVs.
        w, h = (float(v) for v in part["size"])
        v0 = bm.verts.new((-w * 0.5, 0.0, -h * 0.5))
        v1 = bm.verts.new((w * 0.5, 0.0, -h * 0.5))
        v2 = bm.verts.new((w * 0.5, 0.0, h * 0.5))
        v3 = bm.verts.new((-w * 0.5, 0.0, h * 0.5))
        f = bm.faces.new((v0, v1, v2, v3))
        uv_layer = bm.loops.layers.uv.new("UVMap")
        for loop, uv in zip(f.loops, ((0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0))):
            loop[uv_layer].uv = uv
    bm.to_mesh(me)
    bm.free()
    if prim != "plane":
        lo = Vector((min(v.co.x for v in me.vertices), min(v.co.y for v in me.vertices), min(v.co.z for v in me.vertices)))
        hi = Vector((max(v.co.x for v in me.vertices), max(v.co.y for v in me.vertices), max(v.co.z for v in me.vertices)))
        _set_box_uvs(me, lo, hi)
    for p in me.polygons:
        p.use_smooth = False

    ob = bpy.data.objects.new(pid, me)
    bpy.context.scene.collection.objects.link(ob)

    mat_name = part.get("material")
    if mat_name and mat_name in materials:
        ob.data.materials.append(materials[mat_name])
    elif part.get("texture"):
        pm = _make_material(f"{pid}_tex_mat", {"color": [1.0, 1.0, 1.0], "roughness": 0.9, "texture": part["texture"]}, spec_dir, repo_root)
        ob.data.materials.append(pm)
    elif prim == "plane":
        pm = _make_material(f"{pid}_mat", {"color": [0.75, 0.72, 0.65], "roughness": 0.9}, spec_dir, repo_root)
        ob.data.materials.append(pm)
    return ob


def _import_glb_part(part: dict, spec_dir: Path, repo_root: Path) -> tuple[list[bpy.types.Object], dict[str, list[float]]]:
    gp = pc_spec.resolve_part_path(part["path"], spec_dir, repo_root)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(gp))
    new_objs = [ob for ob in bpy.data.objects if ob not in before]
    # Unparent while keeping world transforms so transforms/joins behave cleanly.
    bpy.context.view_layer.update()
    meshes: list[bpy.types.Object] = []
    empties: list[bpy.types.Object] = []
    for ob in new_objs:
        mw = ob.matrix_world.copy()
        ob.parent = None
        ob.matrix_world = mw
        if ob.type == "MESH":
            ob.name = f"{part['id']}_{ob.name}" if len([o for o in new_objs if o.type == "MESH"]) > 1 else part["id"]
            meshes.append(ob)
        else:
            empties.append(ob)
    for e in empties:
        bpy.data.objects.remove(e, do_unlink=True)
    # Read optional sibling .kit.json sockets (stored in Blender metres).
    sockets: dict[str, list[float]] = {}
    sib_kit = gp.with_suffix(".kit.json")
    if sib_kit.is_file():
        try:
            kd = json.loads(sib_kit.read_text(encoding="utf-8"))
            raw_s = kd.get("sockets", {})
            if isinstance(raw_s, dict):
                for sname, spos in raw_s.items():
                    if isinstance(spos, list) and len(spos) == 3:
                        sockets[sname] = [float(x) for x in spos]
        except Exception:
            pass
    return meshes, sockets


def _join_meshes(objs: list[bpy.types.Object], name: str) -> bpy.types.Object:
    if len(objs) == 1:
        objs[0].name = name
        return objs[0]
    bpy.ops.object.select_all(action="DESELECT")
    for ob in objs:
        ob.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = name
    return joined


def _set_object_origin_world(ob: bpy.types.Object, pivot_world: Vector) -> None:
    """Shift object origin to pivot_world without moving its geometry in world space."""
    inv = ob.matrix_world.inverted()
    local_shift = inv @ pivot_world
    t_mat = Matrix.Translation(-local_shift)
    ob.data.transform(t_mat)
    ob.matrix_world = ob.matrix_world @ Matrix.Translation(local_shift)


def _render_sheet(sheet_path: Path, size: tuple[int, int] = (360, 270)) -> None:
    import numpy as np

    objs = [ob for ob in bpy.data.objects if ob.type == "MESH"]
    if not objs:
        raise RuntimeError("No mesh objects to render contact sheet")
    lo, hi = _world_bbox(objs)
    c = (lo + hi) * 0.5
    corners = [Vector((x, y, z)) for x in (lo.x, hi.x) for y in (lo.y, hi.y) for z in (lo.z, hi.z)]

    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = False
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.display.shading.show_cavity = True

    w = sc.world or bpy.data.worlds.new("pc_world")
    w.color = (0.55, 0.57, 0.60)
    sc.world = w

    cam_data = bpy.data.cameras.new("pc_cam")
    cam_data.lens = 70
    cam_data.sensor_fit = "VERTICAL"
    cam = bpy.data.objects.new("pc_cam", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam

    tv = math.tan(cam.data.angle_y / 2.0)
    th = tv * size[0] / size[1]
    # Top row: right (+X), back (+Y), top (+Z). Bottom row: 3/4, front (-Y), bottom (-Z).
    dirs = [
        Vector((1, 0, 0)),
        Vector((0, 1, 0)),
        Vector((0, -0.001, 1)),
        Vector((0.8, -0.8, 0.5)).normalized(),
        Vector((0, -1, 0)),
        Vector((0, 0.001, -1)),
    ]
    tmp_dir = sheet_path.parent
    tmp_dir.mkdir(parents=True, exist_ok=True)
    tiles = []
    for i, dv in enumerate(dirs):
        q = (-dv).to_track_quat("-Z", "Y")
        right, up = q @ Vector((1, 0, 0)), q @ Vector((0, 1, 0))
        eh = max(abs((p - c).dot(right)) for p in corners)
        ev = max(abs((p - c).dot(up)) for p in corners)
        depth = max((p - c).dot(dv) for p in corners)
        dist = max(eh / th, ev / tv) * 1.15 + depth
        cam.location = c + dv * max(dist, 0.05)
        cam.rotation_euler = q.to_euler()
        tmp = tmp_dir / f"_pc_tile_{i}.png"
        sc.render.filepath = str(tmp)
        bpy.ops.render.render(write_still=True)
        im = bpy.data.images.load(str(tmp))
        arr = np.array(im.pixels[:], dtype=np.float32).reshape(size[1], size[0], 4)
        tiles.append(arr)
        bpy.data.images.remove(im)
        tmp.unlink(missing_ok=True)

    # Blender pixel rows run bottom-up, so bottom row goes first in vstack.
    sheet = np.vstack([np.hstack(tiles[3:]), np.hstack(tiles[:3])])
    out = bpy.data.images.new("pc_sheet", sheet.shape[1], sheet.shape[0])
    out.pixels = sheet.ravel().tolist()
    out.filepath_raw = str(sheet_path)
    out.file_format = "PNG"
    out.save()
    bpy.data.images.remove(out)
    bpy.data.objects.remove(cam, do_unlink=True)
    bpy.data.cameras.remove(cam_data)


def _render_crops(crops_dir: Path, ordered: list[dict], part_bboxes: dict, size: tuple[int, int] = (384, 288)) -> list[str]:
    """One zoomed strip per attached child (3/4, front, right; orthographic, framed on the child with context) for the
    vision critic. Returns the written file paths."""
    import numpy as np

    kids = [p for p in ordered if p.get("attach_to") and p["id"] in part_bboxes]
    if not kids:
        return []
    crops_dir.mkdir(parents=True, exist_ok=True)
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_WORKBENCH"
    sc.render.resolution_x, sc.render.resolution_y = size
    sc.render.resolution_percentage = 100
    sc.render.film_transparent = False
    sc.display.shading.light = "STUDIO"
    sc.display.shading.color_type = "TEXTURE"
    sc.display.shading.show_cavity = True
    w = sc.world or bpy.data.worlds.new("pc_world")
    w.color = (0.55, 0.57, 0.60)
    sc.world = w
    cam_data = bpy.data.cameras.new("pc_crop_cam")
    cam_data.type = "ORTHO"
    cam_data.clip_end = 80.0
    cam = bpy.data.objects.new("pc_crop_cam", cam_data)
    sc.collection.objects.link(cam)
    sc.camera = cam
    views = [Vector((0.8, -0.8, 0.5)).normalized(), Vector((0, -1, 0)), Vector((1, 0, 0))]
    written: list[str] = []
    for part in kids:
        pid = part["id"]
        lo, hi = part_bboxes[pid]
        c = (lo + hi) * 0.5
        ext = max(hi.x - lo.x, hi.y - lo.y, hi.z - lo.z)
        cam_data.ortho_scale = max(ext * 2.6 + 0.08, 0.30)
        tiles = []
        for dv in views:
            q = (-dv).to_track_quat("-Z", "Y")
            cam.location = c + dv * 10.0
            cam.rotation_euler = q.to_euler()
            tmp = crops_dir / "_tile.png"
            sc.render.filepath = str(tmp)
            bpy.ops.render.render(write_still=True)
            im = bpy.data.images.load(str(tmp))
            tiles.append(np.array(im.pixels[:], dtype=np.float32).reshape(size[1], size[0], 4))
            bpy.data.images.remove(im)
            tmp.unlink(missing_ok=True)
        strip = np.hstack(tiles)
        outp = crops_dir / f"{pid}.png"
        img = bpy.data.images.new("pc_crop", strip.shape[1], strip.shape[0])
        img.pixels = strip.ravel().tolist()
        img.filepath_raw = str(outp)
        img.file_format = "PNG"
        img.save()
        bpy.data.images.remove(img)
        written.append(str(outp))
    bpy.data.objects.remove(cam, do_unlink=True)
    bpy.data.cameras.remove(cam_data)
    return written


def run_build(spec_path: Path, out_dir: Path, repo_root: Path, render_sheet: bool) -> dict:
    spec_data = json.loads(spec_path.read_text(encoding="utf-8"))
    spec_dir = spec_path.parent.resolve()
    name = spec_data["name"]
    out_dir.mkdir(parents=True, exist_ok=True)
    _clear_scene()

    materials: dict[str, bpy.types.Material] = {}
    for mname, mdef in spec_data.get("materials", {}).items():
        materials[mname] = _make_material(mname, mdef, spec_dir, repo_root)

    ordered, cyc_errors = pc_spec.topo_order(spec_data["parts"])
    if cyc_errors:
        raise RuntimeError("; ".join(cyc_errors))

    part_objs: dict[str, list[bpy.types.Object]] = {}
    part_bboxes: dict[str, tuple[Vector, Vector]] = {}
    part_sockets: dict[str, dict[str, Vector]] = {}
    part_meta: dict[str, dict] = {}
    per_part_report: list[dict] = []

    for part in ordered:
        pid = part["id"]
        part_meta[pid] = part
        if part["kind"] == "glb":
            objs, raw_sockets = _import_glb_part(part, spec_dir, repo_root)
        else:
            objs = [_create_primitive(part, materials, spec_dir, repo_root)]
            raw_sockets = {}

        # Scale + rotation in local frame.
        sc_raw = part.get("scale", 1.0)
        sx, sy, sz = (float(sc_raw),) * 3 if isinstance(sc_raw, (int, float)) else (float(sc_raw[0]), float(sc_raw[1]), float(sc_raw[2]))
        rx, ry, rz = (math.radians(float(a)) for a in part.get("rot_deg", [0.0, 0.0, 0.0]))
        xform = Euler((rx, ry, rz), "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((sx, sy, sz, 1.0))
        _apply_matrix_to_meshes(objs, xform)

        # Transform sibling sockets through the same local matrix.
        sock_vecs: dict[str, Vector] = {sn: (xform @ Vector(sp)) for sn, sp in raw_sockets.items()}

        # Optional per-part grounding before placement (handy for centered TRELLIS GLBs).
        if part.get("ground", False):
            plo, phi = _world_bbox(objs)
            gshift = Vector((0.0, 0.0, -plo.z))
            _apply_matrix_to_meshes(objs, Matrix.Translation(gshift))
            sock_vecs = {sn: sv + gshift for sn, sv in sock_vecs.items()}

        # Placement: attach_to parent bbox anchor / socket + offset, OR explicit pos.
        offset = Vector(part.get("offset", [0.0, 0.0, 0.0]))
        attach_to = part.get("attach_to")
        if attach_to:
            anchor = part.get("anchor", "top")
            psocks = part_sockets.get(attach_to, {})
            if anchor in psocks:
                target = psocks[anchor]
            else:
                pl, ph = part_bboxes[attach_to]
                target = _anchor_point(pl, ph, anchor)
            move = target + offset
        else:
            move = Vector(part.get("pos", [0.0, 0.0, 0.0])) + offset

        _apply_matrix_to_meshes(objs, Matrix.Translation(move))
        sock_vecs = {sn: sv + move for sn, sv in sock_vecs.items()}

        lo, hi = _world_bbox(objs)
        part_objs[pid] = objs
        part_bboxes[pid] = (lo, hi)
        part_sockets[pid] = sock_vecs
        per_part_report.append({
            "id": pid,
            "kind": part["kind"],
            "tris": _tri_count(objs),
            "merge": bool(part.get("merge", True)),
            "attach_to": attach_to,
            "anchor": part.get("anchor") if attach_to else None,
            "bbox_min": [round(lo.x, 4), round(lo.y, 4), round(lo.z, 4)],
            "bbox_max": [round(hi.x, 4), round(hi.y, 4), round(hi.z, 4)],
        })

    # Seam/contact checks before merging/root shift. REAL mesh distances (critic.py), not bounding boxes:
    # the old AABB test read 0.0 for any child inside its parent's box, however far from actual surface.
    max_gap_m = float(spec_data.get("max_gap_m", 0.02))
    strict_seams = bool(spec_data.get("strict_seams", False))
    seam_checks: list[dict] = []
    warnings: list[str] = []
    critic_res = pc_critic.run(part_objs, ordered, spec_data, max_gap_m)
    pair_by_child = {pr["child"]: pr for pr in critic_res["critic"]["pairs"]}
    for part in ordered:
        parent = part.get("attach_to")
        if not parent:
            continue
        pid = part["id"]
        clo, chi = part_bboxes[pid]
        plo, phi = part_bboxes[parent]
        aabb_gap = pc_spec.aabb_distance((clo.x, clo.y, clo.z), (chi.x, chi.y, chi.z),
                                         (plo.x, plo.y, plo.z), (phi.x, phi.y, phi.z))
        pair = pair_by_child.get(pid)
        gap = pair["surface_gap_m"] if pair else aabb_gap
        seam_checks.append({
            "child": pid,
            "parent": parent,
            "gap_m": gap,
            "aabb_gap_m": aabb_gap,
            "penetration_max_m": pair["penetration_max_m"] if pair else None,
            "max_gap_m": max_gap_m,
            "ok": gap <= max_gap_m,
        })
    warnings += critic_res["warnings"]

    # Root grounding (lowest point sits at z=0, XY centered on bbox center unless origin == "keep").
    all_objs = [ob for grp in part_objs.values() for ob in grp]
    root_shift = Vector((0.0, 0.0, 0.0))
    if spec_data.get("ground_root", True) and spec_data.get("origin", "floor_center") != "keep":
        rlo, rhi = _world_bbox(all_objs)
        root_shift = Vector((-(rlo.x + rhi.x) * 0.5, -(rlo.y + rhi.y) * 0.5, -rlo.z))
        _apply_matrix_to_meshes(all_objs, Matrix.Translation(root_shift))
        for pid in list(part_bboxes.keys()):
            lo, hi = part_bboxes[pid]
            part_bboxes[pid] = (lo + root_shift, hi + root_shift)
            part_sockets[pid] = {sn: sv + root_shift for sn, sv in part_sockets[pid].items()}

    # Named sockets output.
    out_sockets: dict[str, list[float]] = {}
    for sname, sdef in spec_data.get("sockets", {}).items():
        if sdef.get("attach_to"):
            pid = sdef["attach_to"]
            lo, hi = part_bboxes[pid]
            anchor = sdef.get("anchor", "center")
            pt = part_sockets.get(pid, {}).get(anchor, _anchor_point(lo, hi, anchor))
            pt = pt + Vector(sdef.get("offset", [0.0, 0.0, 0.0]))
        else:
            pt = Vector(sdef.get("pos", [0.0, 0.0, 0.0])) + Vector(sdef.get("offset", [0.0, 0.0, 0.0])) + root_shift
        out_sockets[sname] = [round(pt.x, 4), round(pt.y, 4), round(pt.z, 4)]

    # Group static vs pivot (unmerged) objects.
    preserve_hierarchy = bool(spec_data.get("preserve_hierarchy", False))
    static_meshes: list[bpy.types.Object] = []
    pivots: dict[str, list[float]] = {}
    export_roots: list[bpy.types.Object] = []

    for part in ordered:
        pid = part["id"]
        objs = part_objs[pid]
        merge = bool(part.get("merge", True))
        if not merge or preserve_hierarchy or "pivot" in part or "pivot_anchor" in part:
            ob = _join_meshes(objs, pid)
            lo, hi = part_bboxes[pid]
            if "pivot" in part:
                pv = Vector(part["pivot"]) + root_shift
            elif "pivot_anchor" in part:
                pv = _anchor_point(lo, hi, part["pivot_anchor"])
            else:
                pv = _anchor_point(lo, hi, "bottom")
            _set_object_origin_world(ob, pv)
            pivots[pid] = [round(pv.x, 4), round(pv.y, 4), round(pv.z, 4)]
            export_roots.append(ob)
        else:
            static_meshes.extend(objs)

    if static_meshes:
        static_ob = _join_meshes(static_meshes, f"{name}_static")
        export_roots.append(static_ob)

    # Parent all exported meshes under one root Empty named <name> when multiple objects exist.
    final_objs = [ob for ob in bpy.data.objects if ob.type == "MESH"]
    total_tris = _tri_count(final_objs)
    used_mats = set()
    for ob in final_objs:
        for slot in ob.material_slots:
            if slot.material is not None:
                used_mats.add(slot.material.name)
    mat_count = len(used_mats)
    flo, fhi = _world_bbox(final_objs)
    dims = (round(fhi.x - flo.x, 4), round(fhi.y - flo.y, 4), round(fhi.z - flo.z, 4))

    # Budgets.
    budgets = spec_data.get("budgets", {})
    budget_failures: list[str] = list(critic_res["errors"])
    if "tris_max" in budgets and total_tris > budgets["tris_max"]:
        budget_failures.append(f"tris {total_tris} > tris_max {budgets['tris_max']}")
    if "mats_max" in budgets and mat_count > budgets["mats_max"]:
        budget_failures.append(f"mats {mat_count} > mats_max {budgets['mats_max']}")
    for label, val in zip(("width", "depth", "height"), dims):
        if label in budgets:
            lo_b, hi_b = budgets[label]
            if val < lo_b or val > hi_b:
                budget_failures.append(f"{label} {val:.4f} m outside [{lo_b}, {hi_b}]")
    if strict_seams:
        for sc in seam_checks:
            if not sc["ok"]:
                budget_failures.append(f"seam {sc['child']}->{sc['parent']} gap {sc['gap_m']:.4f} m > {sc['max_gap_m']:.4f} m")

    # Save .blend first (keeps full assembly).
    blend_path = out_dir / f"{name}.blend"
    bpy.ops.wm.save_as_mainfile(filepath=str(blend_path))

    # Export GLB 2.0 (Y-up for Godot; do NOT apply transforms away from pivot origins!).
    glb_path = out_dir / f"{name}.glb"
    bpy.ops.object.select_all(action="DESELECT")
    for ob in final_objs:
        ob.select_set(True)
    bpy.ops.export_scene.gltf(
        filepath=str(glb_path),
        export_format="GLB",
        export_yup=True,
        use_selection=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
    )

    # Render contact sheet if requested.
    sheet_path = out_dir / f"{name}_sheet.png"
    crop_files: list[str] = []
    if render_sheet:
        _render_sheet(sheet_path)
        crop_files = _render_crops(out_dir / f"{name}_crops", ordered, part_bboxes)

    kit_data = {
        "name": name,
        "kind": spec_data.get("kind", "prop"),
        "tris": total_tris,
        "mats": mat_count,
        "size_m": {"width": dims[0], "depth": dims[1], "height": dims[2]},
        "bbox_min": [round(flo.x, 4), round(flo.y, 4), round(flo.z, 4)],
        "bbox_max": [round(fhi.x, 4), round(fhi.y, 4), round(fhi.z, 4)],
        "parts": [p["id"] for p in ordered],
        "pivots": pivots,
        "sockets": out_sockets,
        "materials": sorted(used_mats),
    }
    kit_path = out_dir / f"{name}.kit.json"
    kit_path.write_text(json.dumps(kit_data, indent=2) + "\n", encoding="utf-8")

    prov = pc_spec.build_provenance(spec_data, spec_path, repo_root=repo_root)
    src_path = out_dir / f"{name}.source.json"
    src_path.write_text(json.dumps(prov, indent=2) + "\n", encoding="utf-8")

    report = {
        "name": name,
        "ok": len(budget_failures) == 0,
        "tris": total_tris,
        "mats": mat_count,
        "size_m": {"width": dims[0], "depth": dims[1], "height": dims[2]},
        "parts": per_part_report,
        "seam_checks": seam_checks,
        "critic": critic_res["critic"],
        "pivots": pivots,
        "sockets": out_sockets,
        "warnings": warnings,
        "errors": budget_failures,
        "outputs": {
            "glb": str(glb_path),
            "blend": str(blend_path),
            "kit": str(kit_path),
            "source": str(src_path),
            "sheet": str(sheet_path) if render_sheet else None,
            "crops": crop_files,
        },
    }
    report_path = out_dir / f"{name}_report.json"
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def main() -> int:
    argv = sys.argv
    if "--" not in argv:
        print("PART-CRAFTER-ERR missing -- separator", file=sys.stderr)
        return 1
    args = argv[argv.index("--") + 1:]
    if len(args) < 4:
        print("PART-CRAFTER-ERR expected: <mode> <spec.json> <out_dir> <repo_root>", file=sys.stderr)
        return 1
    mode, spec_arg, out_arg, root_arg = args[0], Path(args[1]).resolve(), Path(args[2]).resolve(), Path(args[3]).resolve()
    spec_data = json.loads(spec_arg.read_text(encoding="utf-8"))
    name = spec_data["name"]

    if mode == "sheet":
        blend_path = out_arg / f"{name}.blend"
        if not blend_path.is_file():
            result = run_build(spec_arg, out_arg, root_arg, render_sheet=True)
        else:
            bpy.ops.wm.open_mainfile(filepath=str(blend_path))
            sheet_path = out_arg / f"{name}_sheet.png"
            _render_sheet(sheet_path)
            result = {"ok": True, "name": name, "sheet": str(sheet_path)}
    elif mode == "build":
        result = run_build(spec_arg, out_arg, root_arg, render_sheet=False)
    elif mode == "build_and_sheet":
        result = run_build(spec_arg, out_arg, root_arg, render_sheet=True)
    else:
        print(f"PART-CRAFTER-ERR unknown mode {mode}", file=sys.stderr)
        return 1

    print("PART-CRAFTER-BLENDER " + json.dumps(result))
    return 0 if result.get("ok", False) else 1


if __name__ == "__main__":
    raise SystemExit(main())
