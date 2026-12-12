# fern_clump (foliage). Metres. Forward = +Y, up = +Z. Origin: ground centre under the mound.
# Final reviewed build: temporary per-part AABB debug dump removed (geometry unchanged, sheet md5 identical).
# 6 serrated arching fronds + 8 grass blades on a soil-and-moss mound.
import sys, os, math, random; sys.path.insert(0, os.path.dirname(os.environ["BK_KIT"]))
from blendkit import *
OUT = os.environ["BK_OUT"]
SPEC = dict()  # the "foliage" preset applies; verify() below narrows width/length/height

b = Builder("fern_clump")
SOIL = b.mat_tex("mound_moss", "tex_stream_grass_bank", tile=1.0, fallback=(0.30, 0.24, 0.10))
FROND = b.mat("fern_frond", (0.05, 0.20, 0.08), 0, 0.8)
GRASS = b.mat("grass_blade", (0.22, 0.40, 0.07), 0, 0.8)


def dirv(p, a):
    # elevation p, yaw a (degrees in, radians inside trig): direction d = (cos p cos a, cos p sin a, sin p)
    rp, ra = math.radians(p), math.radians(a)
    return (math.cos(rp) * math.cos(ra), math.cos(rp) * math.sin(ra), math.sin(rp))


def add3(u, v, s=1.0):
    return (u[0] + s * v[0], u[1] + s * v[1], u[2] + s * v[2])


# --- mound ---
b.lathe("mound_base", [(0.32, 0.0), (0.29, 0.05), (0.18, 0.10), (0.0, 0.12)], SOIL, at=(0, 0, -0.02), seg=8)

# --- 6 fronds: 2 serrated prisms each, arching then drooping ---
rng = random.Random(4217)
YAW0 = -28.0  # rotate the whole star so its longest frond does not point at -Y (verify: forward_is_plus_y)
fronds = [(15.0, 0.54, 40.0, -12.0, 0.08), (135.0, 0.54, 40.0, -12.0, 0.08), (260.0, 0.54, 40.0, -12.0, 0.08),
          (75.0, 0.44, 60.0, 12.0, 0.04), (195.0, 0.44, 60.0, 12.0, 0.04), (315.0, 0.44, 60.0, 12.0, 0.04)]
for i, (yaw0, L, p1, p2, roff) in enumerate(fronds):
    roll = rng.uniform(-10.0, 10.0)
    yaw = yaw0 + YAW0
    ra = math.radians(yaw)
    root = (roff * math.cos(ra), roff * math.sin(ra), 0.06)
    L1, L2 = 0.55 * L, 0.50 * L
    d1 = dirv(p1, yaw)
    # fix-up: lobe/notch points alternate half-width 0.09/0.03 so every notch is a sharp V (depth 0.06 >= 0.04 rule)
    o1 = [(0, -0.02), (L1 * 0.3, -0.09), (L1 * 0.45, -0.03), (L1 * 0.7, -0.09),
          (L1 * 0.85, -0.03), (L1 + 0.03, -0.08), (L1 + 0.03, 0.08), (L1 * 0.85, 0.03),
          (L1 * 0.7, 0.09), (L1 * 0.45, 0.03), (L1 * 0.3, 0.09), (0, 0.02)]
    b.prism("frond%d_a" % i, o1, 0.035, FROND, at=root, axis="z", rot=(roll, -p1, yaw))
    root2 = add3(root, d1, L1)
    d2 = dirv(p2, yaw)
    # review 1: notches deepened so each cut is >= 0.04 m below its neighbouring lobe
    o2 = [(0, -0.08), (L2 * 0.3, -0.05), (L2 * 0.45, -0.095), (L2 * 0.7, -0.03),
          (L2 * 0.8, -0.075), (L2, 0), (L2 * 0.8, 0.075), (L2 * 0.7, 0.03),
          (L2 * 0.45, 0.095), (L2 * 0.3, 0.05), (0, 0.08)]
    b.prism("frond%d_b" % i, o2, 0.035, FROND, at=root2, axis="z", rot=(roll, -p2, yaw))

# --- 8 grass blades: 2 three-sided tapered cylinders each ---
def grass_blade(idx, yaw, roff, l1, p1, l2, p2):
    ra = math.radians(yaw)
    root = (roff * math.cos(ra), roff * math.sin(ra), 0.05)
    d1 = dirv(p1, yaw)
    b.cyl("grass%d_a" % idx, 0.025, l1, add3(root, d1, l1 / 2.0), GRASS,
          axis="z", verts=3, r2=0.018, rot=(0, 90.0 - p1, yaw))
    tip1 = add3(root, d1, l1)
    d2 = dirv(p2, yaw)
    b.cyl("grass%d_b" % idx, 0.018, l2, add3(tip1, d2, l2 / 2.0), GRASS,
          axis="z", verts=3, r2=0.006, rot=(0, 90.0 - p2, yaw))


tall = [(45.0,), (155.0,), (248.0,), (338.0,)]
for i, (yaw,) in enumerate(tall):
    grass_blade(i, yaw + YAW0, 0.05, 0.40, 80.0, 0.30, 55.0)
for i, yaw in enumerate([0.0, 98.0, 210.0, 292.0]):
    grass_blade(4 + i, yaw + YAW0, 0.10, 0.32, 70.0, 0.24, 35.0)

ob = b.finish(origin=(0, 0, 0))
wear(ob, 0.25, seed=4217, bottom_dirt=0.8, tint=(0.35, 0.27, 0.16))
verify(ob, dict(width=(0.7, 1.25), length=(0.7, 1.25), height=(0.55, 0.85)), preset="foliage")
export_glb(ob, os.path.join(OUT, "fern_clump.glb"))
contact_sheet(ob, os.path.join(OUT, "fern_clump_sheet.png"))