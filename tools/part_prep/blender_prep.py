"""Blender-side steps for tools/part-prep. Run: blender -b -P blender_prep.py -- <cmd> <args...>   (prints PART-PREP-BLENDER {json})

  measure <in.glb> <height_m>                          prop frame: scale factor + offset that put the whole prop at a real
                                                       height, centred on XY, base on Z=0 (Blender axes, Z up)
  split   <in.glb> <out_dir>                           one GLB per mesh object, all left in the shared frame
  bake    <in.glb> <out.glb> <target_tris> <bake_px>   decimate hard, fresh smart-UV, transfer base colour from the full mesh (nearest surface)
  finish  <in.glb> <out.glb> <factor> <ox> <oy> <oz>   p' = factor * p + offset, applied to the mesh data, re-exported

Notes: the bake-down is a deterministic nearest-surface colour transfer (numpy + mathutils BVH), NOT a Cycles bake: the Cycles
selected-to-active bake missed ~80% of texels on OmniPart's noisy meshes (isolated dots on black). CPU only.
"""
import json
import os
import sys
import tempfile

import bpy
from mathutils import Vector


def _import(path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=path)
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]


def _tris(o):
    return sum(len(p.vertices) - 2 for p in o.data.polygons)


def _bbox(objs):
    pts = [o.matrix_world @ Vector(c) for o in objs for c in o.bound_box]
    return (Vector((min(p.x for p in pts), min(p.y for p in pts), min(p.z for p in pts))),
            Vector((max(p.x for p in pts), max(p.y for p in pts), max(p.z for p in pts))))


def _join(objs):
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    return bpy.context.view_layer.objects.active


def cmd_measure(src, height):
    objs = _import(src)
    lo, hi = _bbox(objs)
    f = float(height) / max(hi.z - lo.z, 1e-9)
    c = (lo + hi) * 0.5
    return {"factor": f, "offset": [-f * c.x, -f * c.y, -f * lo.z], "raw_height": hi.z - lo.z,
            "raw_size": [hi.x - lo.x, hi.y - lo.y, hi.z - lo.z]}


def cmd_split(src, out_dir):
    objs = _import(src)
    os.makedirs(out_dir, exist_ok=True)
    parts = []
    for i, o in enumerate(objs):
        lo, hi = _bbox([o])
        bpy.ops.object.select_all(action="DESELECT")
        o.select_set(True)
        bpy.context.view_layer.objects.active = o
        path = os.path.join(out_dir, f"part_{i}.glb")
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True)
        parts.append({"file": path, "name": o.name, "tris": _tris(o), "raw_height": hi.z - lo.z,
                      "bbox_lo": list(lo), "bbox_hi": list(hi)})
    return {"parts": parts}


def _material_images(obj):
    """Base-colour image of each material slot as a float RGBA array (rows bottom-up, like bpy pixels), or None."""
    import numpy as np
    out = []
    for m in obj.data.materials:
        arr = None
        if m and m.node_tree:
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image:
                    w, h = n.image.size
                    arr = np.array(n.image.pixels[:], dtype=np.float32).reshape(h, w, 4)
                    break
        out.append(arr)
    return out


def cmd_bake(src, dst, target, px):
    """Bake-down by NEAREST-SURFACE TRANSFER (deterministic; replaces a Cycles selected-to-active bake that missed ~80% of
    texels on OmniPart's bumpy meshes): every texel of the low-poly UV -> its 3D point on the low surface -> nearest point
    on the full-res surface (BVH) -> that triangle's UV (barycentric) -> copy the colour."""
    import numpy as np
    from mathutils.bvhtree import BVHTree
    from mathutils.geometry import barycentric_transform
    target, px = int(target), int(px)
    objs = _import(src)
    high = _join(objs)
    tris0 = _tris(high)
    if tris0 <= target:          # nothing to bake down: keep the original UVs and texture
        bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB")
        return {"tris_in": tris0, "tris_out": tris0, "baked": False}
    hme = high.data
    hme.calc_loop_triangles()
    mw = high.matrix_world
    hverts = [mw @ v.co for v in hme.vertices]
    htri = [tuple(t.vertices) for t in hme.loop_triangles]
    huvl = hme.uv_layers.active.data
    huv = [tuple(Vector((*huvl[li].uv, 0.0)) for li in t.loops) for t in hme.loop_triangles]
    hmat = [t.material_index for t in hme.loop_triangles]
    imgs = _material_images(high)
    bvh = BVHTree.FromPolygons(hverts, htri, all_triangles=True)

    low = high.copy()
    low.data = high.data.copy()
    low.name = "low"
    bpy.context.collection.objects.link(low)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = low
    low.select_set(True)
    # glTF import splits vertices at UV seams / flat-shaded edges, so triangles share no vertices and smart_project
    # would see one island per triangle (a lattice of 1-texel dots). Weld the LOW copy first (the high mesh keeps its UVs).
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.remove_doubles(threshold=1e-5)
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    mod = low.modifiers.new("dec", "DECIMATE")
    mod.ratio = min(1.0, target / max(_tris(low), 1))
    bpy.ops.object.modifier_apply(modifier="dec")
    low.data.materials.clear()
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.uv.smart_project(angle_limit=1.15, island_margin=0.004)
    bpy.ops.object.mode_set(mode="OBJECT")
    lme = low.data
    lme.calc_loop_triangles()
    lw = low.matrix_world
    lverts = [lw @ v.co for v in lme.vertices]
    luvl = lme.uv_layers.active.data
    atlas = np.zeros((px, px, 4), dtype=np.float32)
    atlas[..., 3] = 1.0
    filled = np.zeros((px, px), dtype=bool)
    for t in lme.loop_triangles:
        uv = np.array([luvl[li].uv for li in t.loops], dtype=np.float64) * px           # texel coords, origin bottom-left
        x0, x1 = max(int(np.floor(uv[:, 0].min())), 0), min(int(np.ceil(uv[:, 0].max())), px - 1)
        y0, y1 = max(int(np.floor(uv[:, 1].min())), 0), min(int(np.ceil(uv[:, 1].max())), px - 1)
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        cx, cy = gx + 0.5, gy + 0.5
        d = (uv[1, 1] - uv[2, 1]) * (uv[0, 0] - uv[2, 0]) + (uv[2, 0] - uv[1, 0]) * (uv[0, 1] - uv[2, 1])
        if abs(d) < 1e-12:
            continue
        w0 = ((uv[1, 1] - uv[2, 1]) * (cx - uv[2, 0]) + (uv[2, 0] - uv[1, 0]) * (cy - uv[2, 1])) / d
        w1 = ((uv[2, 1] - uv[0, 1]) * (cx - uv[2, 0]) + (uv[0, 0] - uv[2, 0]) * (cy - uv[2, 1])) / d
        w2 = 1.0 - w0 - w1
        inside = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
        a, b, c = (lverts[i] for i in t.vertices)
        for yy, xx, ww0, ww1, ww2 in zip(gy[inside], gx[inside], w0[inside], w1[inside], w2[inside]):
            p = a * ww0 + b * ww1 + c * ww2
            loc, _nrm, idx, _dist = bvh.find_nearest(p)
            if loc is None:
                continue
            ta, tb, tc = (hverts[i] for i in htri[idx])
            uvp = barycentric_transform(loc, ta, tb, tc, *huv[idx])
            img = imgs[min(hmat[idx], len(imgs) - 1)] if imgs else None
            if img is None:
                continue
            h_, w_ = img.shape[:2]
            atlas[yy, xx, :3] = img[min(max(int(uvp.y * h_), 0), h_ - 1), min(max(int(uvp.x * w_), 0), w_ - 1), :3]
            filled[yy, xx] = True
    for _ in range(16):           # margin: bleed colour well into the padding (pixelify shrinks the atlas 8-16x by averaging)
        grow = ~filled
        acc = np.zeros_like(atlas[..., :3])
        cnt = np.zeros((px, px), dtype=np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            sh_f = np.roll(filled, (dy, dx), (0, 1))
            acc += np.where(sh_f[..., None], np.roll(atlas[..., :3], (dy, dx), (0, 1)), 0.0)
            cnt += sh_f
        sel = grow & (cnt > 0)
        atlas[..., :3][sel] = acc[sel] / cnt[sel][:, None]
        filled = filled | sel
    if filled.any() and not filled.all():          # whatever padding is left: the atlas mean, so no black survives the shrink
        atlas[..., :3][~filled] = atlas[..., :3][filled].mean(0)
    out_img = bpy.data.images.new("baked_tex", px, px, alpha=False)
    out_img.pixels = atlas.ravel().tolist()
    tmp = os.path.join(tempfile.gettempdir(), f"partprep_bake_{os.getpid()}.png")
    out_img.filepath_raw = tmp
    out_img.file_format = "PNG"
    out_img.save()
    bpy.data.objects.remove(high, do_unlink=True)
    mat2 = bpy.data.materials.new("baked")
    mat2.use_nodes = True
    bsdf = mat2.node_tree.nodes["Principled BSDF"]
    t2 = mat2.node_tree.nodes.new("ShaderNodeTexImage")
    t2.image = bpy.data.images.load(tmp)
    t2.interpolation = "Closest"
    mat2.node_tree.links.new(t2.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.9
    bsdf.inputs["Metallic"].default_value = 0.0
    low.data.materials.clear()
    low.data.materials.append(mat2)
    bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB")
    os.unlink(tmp)
    return {"tris_in": tris0, "tris_out": _tris(low), "baked": True, "uv_coverage": round(float(filled.mean()), 3)}


def cmd_finish(src, dst, factor, ox, oy, oz):
    f, off = float(factor), Vector((float(ox), float(oy), float(oz)))
    objs = _import(src)
    o = _join(objs)
    me = o.data
    for v in me.vertices:
        v.co = (o.matrix_world @ v.co) * f + off
    o.matrix_world.identity()
    me.update()
    bpy.context.view_layer.update()        # bound_box is cached: without this the reported size is the PRE-scale size
    lo, hi = _bbox([o])
    bpy.ops.export_scene.gltf(filepath=dst, export_format="GLB")
    return {"tris": _tris(o), "size": [hi.x - lo.x, hi.y - lo.y, hi.z - lo.z], "bbox_lo": list(lo), "bbox_hi": list(hi)}


if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]
    fn = {"measure": cmd_measure, "split": cmd_split, "bake": cmd_bake, "finish": cmd_finish}[a[0]]
    print("PART-PREP-BLENDER " + json.dumps(fn(*a[1:])))
