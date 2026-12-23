"""blender -b -P tools/terraced_pool/build_zone.py -- OUT.glb [--cell 0.0625]

Terraced Pool zone terrain (2026-12-21, docs/superpowers/specs/2026-12-21-octopath-proof-zone-design.md).

An analytic heightfield, like the pond terrain, so tools/terrain-bake reads it unchanged. The stepped look comes from
the heightfield itself: stone-face "courses" are riser/tread staircases (0.22 m rise, 0.14 m run), terrace lips are
jagged, stairs are real steps, and a one-cell-wide jump is a near-vertical wall (terrain-bake sees it as a cliff).

Godot axes: x right, z toward the camera, y up. Blender (x, y, z) = Godot (x, -z, y), exported with +Y up.
Materials (slots 0..3, names the area json tiles map): grass, shore, rock, bed.
Level plan (Godot y): water 0.0, bed -0.5, near bank 0.55, west terrace 1.10, far terrace 1.65, back rim 3.0.
"""
import bpy, bmesh, sys, os, math, json
import numpy as np

argv = sys.argv[sys.argv.index("--") + 1:]
OUT = argv[0]
CELL = float(argv[argv.index("--cell") + 1]) if "--cell" in argv else 0.0625

X0, X1, Z0, Z1 = -16.0, 16.0, -14.0, 10.0       # Godot x, z extent
WATER, BED, BANK, MID, FAR, RIM = 0.0, -0.5, 0.55, 1.10, 1.65, 3.0
RISE, RUN = 0.22, 0.14                           # one stone course


def noise1(x, seed):
    """cheap deterministic 1-D value noise in [-1, 1]"""
    return (np.sin(x * 1.7 + seed) * 0.5 + np.sin(x * 4.1 + seed * 2.3) * 0.3 + np.sin(x * 9.3 + seed * 0.7) * 0.2)


def centre_z(x):                                  # river centre line (one bend)
    return -2.4 + 1.9 * np.sin(x * 0.21 + 0.6)


def half_w(x):                                    # river half width, wider at the bend = the focal pocket
    return 3.0 + 0.9 * np.exp(-((x - 2.0) / 4.0) ** 2)


def courses(d, base, top, flip=False):
    """Stone face: distance d (m) from the wall foot, rising base->top in RISE/RUN steps; clamps at both ends."""
    n = max(1, int(round((top - base) / RISE)))
    k = np.clip(np.floor(d / RUN), 0, n)
    return base + (top - base) * k / n


def height(x, z):
    zc, hw = centre_z(x), half_w(x)
    dz = z - zc                                   # >0 south (camera side), <0 north (far)
    h = np.full_like(x, BANK)

    # --- river: bed with a gentle dish, banks one course up
    r = np.abs(dz) / hw                           # 0 centre .. 1 shoreline
    bed = BED + 0.28 * np.clip(r, 0, 1) ** 2
    inwater = r < 1.0
    h = np.where(inwater, bed, h)
    # shore shelf: 0.5 m ring just inside and outside the waterline rises 0..0.10 (readable wet edge)
    lip_noise = 0.18 * noise1(x * 1.3, 1.0)
    # --- near (south) bank: flat BANK, west terrace block at MID, east raised step
    south = dz >= hw
    west_edge = -8.5 + 0.35 * noise1(z * 1.1, 3.0)
    dwest = x - west_edge                          # >0 east of the west terrace edge
    # walkable descent: 5 steps of 0.11 m (geo_max_step is 0.12 m), 0.4 m treads
    kw = np.clip(np.floor(dwest / 0.4), 0, 5)
    west_h = np.where(dwest <= 0, MID, MID - 0.11 * kw)
    h = np.where(south, west_h, h)
    # south bank outer hedge rim (hide the edge): rises past z = 7.5
    rim_s = np.clip((z - 7.6) / 2.4, 0, 1)
    h = np.where(south, np.maximum(h, BANK + rim_s * rim_s * 1.4), h)
    # shore shelf: the south bank ramps into the water over 1.8 m so the angler can wade in (wade contract:
    # bank-connected shallows, depth 0 < d <= 0.55)
    edge = BED + 0.28
    sh = np.clip((dz - hw) / 1.8, 0, 1)
    h = np.where(south & (dz < hw + 1.8), np.minimum(h, edge + (BANK - edge) * sh), h)

    # --- far (north) side: shore strip at BANK, then a stepped stone wall up to FAR with a jagged lip,
    #     a 5-step stair at x 4.4..6.0, far terrace flat at FAR, back rim rising at the north edge
    north = dz <= -hw
    strip = 1.5 + 0.35 * noise1(x * 1.9, 5.0)     # strip width in front of the wall (jagged)
    dn = (-dz - hw)                               # distance north of the waterline
    dwall = dn - strip                            # distance past the wall foot
    far_h = np.where(dwall <= 0, BANK, courses(dwall, BANK, FAR))
    # stair: x in [4.4, 6.0]: treads 0.5 m, rises RISE
    on_stair = (x >= 4.4) & (x <= 6.0)
    # walkable stair: 11 steps of 0.10 m with 0.4 m treads (0.55 -> 1.65); geo_max_step is 0.12 m
    stair_h = BANK + 0.10 * np.clip(np.floor(np.maximum(dn - 0.4, 0) / 0.4) + (dn > 0.4), 0, 11)
    far_h = np.where(on_stair, np.minimum(stair_h, FAR), far_h)
    rim_n = np.clip((-9.8 - z) / 4.2, 0, 1)
    far_h = np.maximum(far_h, np.where(dwall > 1.0, FAR + rim_n * rim_n * (RIM - FAR), 0))
    h = np.where(north, far_h, h)

    # --- island: ellipse centred (-1.6, centre line), top at BANK with a rock rim course
    ix, iz = (x + 1.6) / 2.7, (z - centre_z(np.float64(-1.6))) / 1.15
    ir = np.sqrt(ix * ix + iz * iz + 0.04 * noise1(x * 3.0 + z, 7.0))
    isl = np.where(ir < 0.82, BANK, np.where(ir < 0.9, BANK - 0.12, np.where(ir < 1.0, BANK - 0.3, -9.0)))
    h = np.where(ir < 1.0, np.maximum(h, isl), h)

    # --- map edge: x ends rise into hills so the slab does not end bare
    ex = np.clip((np.abs(x) - 12.5) / 3.5, 0, 1)
    # the river keeps flowing out to the map edge: no rim across the water (Topher 2026-12-22)
    h = np.maximum(h, np.where((ex > 0) & (~inwater), BANK + ex * ex * (RIM - BANK), -9.0))
    return h


def material(x, z, h, slope):
    m = np.zeros(h.shape, dtype=int)             # 0 grass
    wl = np.abs(h - WATER)
    m = np.where(h > WATER - 0.0, m, 3)          # bed below water
    m = np.where((h >= WATER) & (h < WATER + 0.22), 1, m)          # shore band
    m = np.where((slope > 0.55) & (h > WATER + 0.05), 2, m)        # steep = rock
    return m


def main():
    xs = np.arange(X0, X1 + 1e-9, CELL)
    zs = np.arange(Z0, Z1 + 1e-9, CELL)
    nx, nz = len(xs), len(zs)
    XX, ZZ = np.meshgrid(xs, zs)
    H = height(XX, ZZ)
    gy, gx = np.gradient(H, CELL)
    slope = np.sqrt(gx * gx + gy * gy)
    # one-cell jumps are walls: classify faces by the max gradient of their corners
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mesh = bpy.data.meshes.new("terraced_pool_terrain")
    verts = [(float(XX[j, i]), float(-ZZ[j, i]), float(H[j, i])) for j in range(nz) for i in range(nx)]   # Blender: y = -z_godot
    faces = []
    fmat = []
    M = material(XX, ZZ, H, slope)
    for j in range(nz - 1):
        for i in range(nx - 1):
            a, b, c, d = j * nx + i, j * nx + i + 1, (j + 1) * nx + i + 1, (j + 1) * nx + i
            faces.append((a, d, c, b))           # winding so the normal points up in Blender
            fmat.append(int(np.max([M[j, i], M[j, i + 1], M[j + 1, i], M[j + 1, i + 1]]) if False else
                            2 if max(slope[j, i], slope[j, i + 1], slope[j + 1, i], slope[j + 1, i + 1]) > 0.55 and H[j, i] > WATER + 0.05
                            else M[j, i]))
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new("terraced_pool_terrain", mesh)
    bpy.context.collection.objects.link(obj)
    for name, col in (("grass", (0.35, 0.5, 0.2, 1)), ("shore", (0.45, 0.36, 0.22, 1)), ("rock", (0.45, 0.43, 0.4, 1)), ("bed", (0.2, 0.22, 0.2, 1))):
        mat = bpy.data.materials.new(name)
        mat.diffuse_color = col
        obj.data.materials.append(mat)
    for p, mi in zip(mesh.polygons, fmat):
        p.material_index = mi
    bm = bmesh.new(); bm.from_mesh(mesh); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(mesh); bm.free()
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    os.makedirs(os.path.dirname(os.path.abspath(OUT)), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", use_selection=True, export_apply=True, export_yup=True)
    print("WROTE", OUT, "verts", len(verts), "faces", len(faces), "hmin", float(H.min()), "hmax", float(H.max()))


main()
