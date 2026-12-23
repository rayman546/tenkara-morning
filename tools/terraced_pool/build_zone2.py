"""blender -b -P tools/terraced_pool/build_zone2.py -- ZONE OUT.glb [--cell 0.0625]

Second-generation proof zones (2026-12-22), same recipe as build_zone.py (analytic heightfield -> one GLB with the
four material slots grass/shore/rock/bed, baked afterwards with tools/terrain-bake), different forms:

  cascade  "Cascade Steps": a gorge stream stepping down three stone ledges into a plunge pool; stepped mossy walls.
           Water levels: upper 1.65 (z < -10), mid 1.10 (-10..-6.5), low 0.55 (-6.5..-3.3), plunge pool 0.0.
  marsh    "Reed Marsh": an open shallow lake with a wide wading shelf, reed-mound islands, a stone-edged south bank
           in two low courses, a rocky headland and a gently rising back bank. Water level 0.0.

Godot axes: x right, z toward the camera, y up (Blender y = -z_godot). Camera looks north (-z).
"""
import bpy, bmesh, sys, os, math
import numpy as np

ZONE = sys.argv[sys.argv.index("--") + 1]
OUT = sys.argv[sys.argv.index("--") + 2]
CELL = float(sys.argv[sys.argv.index("--cell") + 1]) if "--cell" in sys.argv else 0.0625
X0, X1, Z0, Z1 = -16.0, 16.0, -14.0, 14.0
WATER, BED = 0.0, -0.5
RISE, RUN = 0.22, 0.14


def noise1(x, seed):
    return np.sin(x * 1.7 + seed) * 0.5 + np.sin(x * 4.1 + seed * 2.3) * 0.3 + np.sin(x * 9.3 + seed * 0.7) * 0.2


def courses(d, base, top):
    n = np.maximum(1, np.round(np.abs(top - base) / RISE))
    k = np.clip(np.floor(d / RUN), 0, n)
    return base + (top - base) * k / n


def _pool_height(x, z):
    """plunge pool + its 1.8 m wading shelf + bank (valid for any z; used at z=-3.3 as the strip's start height)."""
    er = np.sqrt(np.maximum((x / 6.2) ** 2 + ((z - 0.5) / 3.8) ** 2 + 0.003 * noise1(x * 2 + z, 4.0), 0.0))
    edge = BED + 0.3
    h = np.full_like(x, 0.55)
    h = np.where(er < 1.0, BED + 0.3 * np.clip(er, 0, 1) ** 2, h)
    sh = np.clip((er - 1.0) / (1.8 / 4.5), 0, 1)
    h = np.where((er >= 1.0) & (er < 1.0 + 1.8 / 4.5), edge + (0.55 - edge) * sh, h)
    return h


def cascade(x, z):
    ax = np.abs(x)
    lw = np.where(z < -10.0, 1.65, np.where(z < -6.5, 1.10, np.where(z < -3.3, 0.55, WATER)))
    cw = 1.7 + 0.25 * noise1(z * 0.8, 2.0)                      # channel half width
    h = _pool_height(x, z)
    # --- channel segments north of the pool: bed shoals to the waterline at the edges (wadeable, no cliff)
    chan = (ax < cw) & (z < -3.3)
    h = np.where(chan, lw - 0.30 * (1.0 - (ax / cw) ** 2), h)
    # --- west WALKING STRIP beside the channel (1.5 m wide) climbing the ledges with steps of 0.11 m (geo_max_step 0.12):
    #     L1 0.61 (z -5.0..-5.4 flat ... ) -> stairs -> L2 1.16 -> stairs -> L3 1.71; first it ramps up from the pool bank
    strip = (x < -cw) & (x > -cw - 1.5) & (z < -3.3)
    pool_edge = _pool_height(x, np.full_like(x, -3.3))
    t0 = np.clip((-3.3 - z) / 1.8, 0, 1)                         # ramp from the pool shelf height at z=-3.3 up to L1 over 1.8 m
    l1 = 0.61
    sz = np.where(z > -5.1, pool_edge + (l1 - pool_edge) * t0, l1)
    # stairs L1 -> L2 between z -5.4 and -6.9 (5 steps x 0.3 m), flat L2 to -8.9, stairs L2 -> L3 -8.9 .. -10.4, flat L3 beyond
    k1 = np.clip(np.floor((-5.4 - z) / 0.3) + 1, 0, 5)
    k2 = np.clip(np.floor((-8.9 - z) / 0.3) + 1, 0, 5)
    sz = np.where(z <= -5.4, l1 + 0.11 * k1, sz)
    sz = np.where(z <= -8.9, 1.16 + 0.11 * k2, sz)
    h = np.where(strip, sz, h)
    # --- east bank: decorative ledge at lw + 0.12 (not a walking route)
    ledge_e = lw + 0.12
    # --- walls rise from the strip edge (west, 1.5 m) / east ledge (1.4 m) up to 3.2 in stone courses
    ledge_w = np.where(z > -5.1, 0.61, np.where(z > -8.9, 1.16 + 0.0, 1.71))
    dw = (-x) - cw - 1.5
    de = x - cw - 1.4
    wall_w = np.where(dw <= 0, ledge_w, courses(dw, ledge_w, 3.2))
    wall_e = np.where(de <= 0, ledge_e, courses(de, ledge_e, 3.2))
    bank = (ax >= cw) & (z < -3.3) & (~strip)
    h = np.where(bank & (x < 0), wall_w, h)
    h = np.where(bank & (x >= 0), wall_e, h)
    # --- gorge walls also around the pool region beyond the shelf
    dpw = ax - 8.2
    h = np.where((z >= -3.3) & (dpw > 0), np.maximum(h, courses(dpw, 0.55, 3.2)), h)
    # --- south hedge rim (hide the edge)
    rim_s = np.clip((z - 7.8) / 4.2, 0, 1)
    h = np.where(z >= 7.8, np.maximum(h, 0.55 + rim_s * rim_s * 2.6), h)
    # --- back wall: past z=-12.2 rise to 4.5 so the cascade is enclosed
    rim_n = np.clip((-12.2 - z) / 1.8, 0, 1)
    h = np.maximum(h, np.where(rim_n > 0, 1.83 + rim_n * rim_n * (4.5 - 1.8), -9.0))
    ex = np.clip((ax - 12.5) / 3.5, 0, 1)
    h = np.maximum(h, np.where(ex > 0, 3.2 + ex * ex * 1.3, -9.0))
    return h


def marsh(x, z):
    ax = np.abs(x)
    h = np.full_like(x, 0.55)
    # lake: noisy ellipse centred (0, -3.5), radii (12.5 x 7.0)
    er = np.sqrt(np.maximum((x / 12.5) ** 2 + ((z + 3.5) / 7.0) ** 2 + 0.01 * noise1(x * 1.1 + z * 0.7, 3.0), 0.0))
    lake = er < 1.0
    # wide wading shelf: depth grows from 0.1 at the shore to 0.45 over 3.2 m, then dish to the BED
    t = np.clip((1.0 - er) / (3.2 / 9.0), 0, 1)
    bed = np.where(t < 1, -0.10 - 0.35 * t, -0.45 - (BED - 0.0 + 0.0) * 0 - 0.05 * np.clip((1.0 - er - 3.2 / 9.0) * 4, 0, 1))
    h = np.where(lake, bed, h)
    # shore: a short ramp from the waterline up to the bank over 1.4 m
    ring = (er >= 1.0) & (er < 1.0 + 1.4 / 9.0)
    sh = np.clip((er - 1.0) / (1.4 / 9.0), 0, 1)
    h = np.where(ring, -0.10 + 0.65 * sh, h)
    # reed mounds (islands): gaussians peaking +0.22 above the water
    for (cx, cz, r) in ((-6.5, -5.0, 1.5), (-2.5, -7.8, 1.2), (3.8, -4.2, 1.8), (7.5, -7.0, 1.3), (0.5, -2.0, 1.0)):
        g = np.exp(-(((x - cx) / r) ** 2 + ((z - cz) / (r * 0.8)) ** 2))
        h = np.where(lake, np.maximum(h, -0.45 + g * 0.70), h)
    # stone-edged south bank: two low courses at z ~ 3.0..3.6 on the east half
    edge_z = 3.4 + 0.25 * noise1(x * 1.3, 5.0)
    south = (z > edge_z) & (x > -3.0) & (er > 1.0)
    # (ramp amount is zero at x=-3 and grows eastward)
    # gentle ramp (10 deg) up to 0.99 over 2.4 m: walkable under geo_max_step 0.12 / 30 deg (was two 0.22 m courses)
    # blend in x too: the old hard boundary at x=-3 was a 0.2-0.4 m vertical wall right beside the spawn
    h = np.where(south, 0.55 + 0.44 * np.clip((z - edge_z) / 2.4, 0, 1) * np.clip((x + 3.0) / 2.4, 0, 1), h)
    # rocky headland on the west: stepped blocks rising to 1.45
    dx = -10.0 - 0.4 * noise1(z * 1.2, 6.0) - x
    head = (dx > -0.001) & (z > -1.0) & (z < 6.0)
    h = np.where(head, np.maximum(h, courses(dx, 0.55, 1.45)), h)
    # back bank rises gently from z=-12 to a forest rim
    rim_n = np.clip((-11.5 - z) / 2.5, 0, 1)
    h = np.maximum(h, np.where(rim_n > 0, 0.55 + rim_n * rim_n * 2.4, -9.0))
    ex = np.clip((ax - 13.0) / 3.0, 0, 1)
    h = np.maximum(h, np.where(ex > 0, 0.55 + ex * ex * 2.8, -9.0))
    rim_s = np.clip((z - 7.8) / 4.2, 0, 1)
    h = np.where(z >= 7.8, np.maximum(h, 0.55 + rim_s * rim_s * 2.4), h)
    return h


HEIGHT = {"cascade": cascade, "marsh": marsh}[ZONE]


def main():
    xs = np.arange(X0, X1 + 1e-9, CELL)
    zs = np.arange(Z0, Z1 + 1e-9, CELL)
    nx, nz = len(xs), len(zs)
    XX, ZZ = np.meshgrid(xs, zs)
    H = HEIGHT(XX, ZZ)
    gy, gx = np.gradient(H, CELL)
    slope = np.sqrt(gx * gx + gy * gy)
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = bpy.data.meshes.new(ZONE + "_terrain")
    verts = [(float(XX[j, i]), float(-ZZ[j, i]), float(H[j, i])) for j in range(nz) for i in range(nx)]
    faces, fmat = [], []
    for j in range(nz - 1):
        for i in range(nx - 1):
            a, b, c, d = j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i
            faces.append((a, d, c, b))
            hh = max(H[j, i], H[j, i + 1], H[j + 1, i], H[j + 1, i + 1])
            sl = max(slope[j, i], slope[j, i + 1], slope[j + 1, i], slope[j + 1, i + 1])
            lo = min(H[j, i], H[j, i + 1], H[j + 1, i], H[j + 1, i + 1])
            if sl > 0.55 and hh > BED + 0.05:
                m = 2
            elif hh < 0.0:
                m = 3
            elif hh < 0.22:
                m = 1
            else:
                m = 0
            fmat.append(m)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(ZONE + "_terrain", mesh)
    bpy.context.collection.objects.link(obj)
    for name, col in (("grass", (0.35, 0.5, 0.2, 1)), ("shore", (0.45, 0.36, 0.22, 1)), ("rock", (0.45, 0.43, 0.4, 1)), ("bed", (0.2, 0.22, 0.2, 1))):
        mat = bpy.data.materials.new(name)
        mat.diffuse_color = col
        obj.data.materials.append(mat)
    for p, mi in zip(mesh.polygons, fmat):
        p.material_index = mi
    # orient explicitly: an open heightfield has no "outside", so recalc_face_normals picks an arbitrary side
    # (it flipped the first two new zones). Flip all faces when the mean up-facing (Blender +Z) normal is negative.
    bm = bmesh.new(); bm.from_mesh(mesh); bm.faces.ensure_lookup_table()
    up = sum(f.normal.z * f.calc_area() for f in bm.faces)
    if up < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bm.to_mesh(mesh); bm.free()
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
    print("WROTE", OUT, ZONE, "hmin", float(H.min()), "hmax", float(H.max()))


main()
