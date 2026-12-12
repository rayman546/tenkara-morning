# cedar_tree_hd2d (foliage): hero cedar, HD-2D / Octopath option. Metres. Forward +Y, up +Z, origin at trunk base centre.
# 6.4 m tall, ragged drooping bough skirts, 1200-2200 tris, 3 materials. rot values are euler DEGREES (blendkit applies math.radians).
import sys, os, math, random; sys.path.insert(0, os.path.dirname(os.environ["BK_KIT"]))
from blendkit import *
OUT = os.environ["BK_OUT"]
# forward=False: the tree is radially symmetric; blade jitter makes ymax ~3 mm under |ymin| and a geometry nudge
# would only exist to fool the check. foliage preset + the job's budgets.
SPEC = dict(longest=(6.1, 6.7), tris_max=2200, mats_max=3, forward=False)

rng = random.Random(4101)

b = Builder("cedar_tree_hd2d")
BARK = b.mat_tex("cedar_bark", "cedar_bark_hd2d", tile=2.0, fallback=(0.36, 0.25, 0.16))
NEEDLE = b.mat_tex("cedar_needles", "cedar_needles_outer", tile=1.5, fallback=(0.18, 0.37, 0.23))
INNER = b.mat("cedar_inner", (0.11, 0.23, 0.16), 0, 0.9)

# --- root_flare: 4 buttress prisms (triangle, 0.12 m thick) at 0/90/180/270 +- 15 deg; 0.40-0.45 m out at z 0, meet the trunk at z 0.5
for k in range(4):
    azim = 90 * k + rng.uniform(-15, 15)
    reach = rng.uniform(0.40, 0.45)
    b.prism("root_flare_%d" % k, [(0.0, 0.0), (reach, 0.0), (0.0, 0.5)], 0.12, BARK, at=(0, 0, 0), axis="y", rot=(0, 0, azim))

# --- trunk_main: loft, 6 sections z 0 -> 5.30 (spire base is 5.25, so the trunk must overlap it), r 0.21 -> 0.05, gentle S wander <= 0.09 m
sections = []
for i in range(6):
    z = 5.30 * i / 5.0
    r = 0.21 + (0.05 - 0.21) * (z / 5.2)                      # 0.21 at 0, 0.05 at 5.2 (holds to the top)
    cx = 0.07 * math.sin(math.pi * z / 5.2)
    cy = 0.05 * math.sin(math.tau * z / 5.2 + 1.0)
    sections.append(((cx, cy, z), max(r, 0.045), max(r, 0.045), 0.0))
b.loft("trunk_main", sections, BARK, n=7, caps=True)

# --- lower_stubs: 3 five-sided stubs at z 1.2-1.7, pointing outward, 15-25 deg below horizontal, inner end inside the trunk.
# cyl REPLACES rotation_euler when rot is given (it discards the axis rotation), so compose it on axis "z":
# Rx(-(90+droop)) sends +Z to (0, cos d, -sin d), then Rz(azim) points it outward and below horizontal.
for k in range(3):
    azim = 35 + 118 * k + rng.uniform(-12, 12)
    zc = 1.30 + 0.16 * k + rng.uniform(-0.05, 0.05)
    droop = rng.uniform(15, 25)
    a = math.radians(azim)
    b.cyl("stub_%d" % k, 0.04, 0.45, (0.09 * math.cos(a), 0.09 * math.sin(a), zc), BARK,
          axis="z", verts=5, r2=0.02, rot=(-(90 + droop), 0, azim))

# --- bough tiers: drooping lathe skirt (NEEDLE) + dark INNER cone + 8 sawtooth blades each
TIERS = [(1.65, 3.00, 1.40, 0), (2.65, 3.95, 1.18, 25), (3.60, 4.80, 0.93, 50), (4.45, 5.50, 0.65, 75)]
# in units of R on x; review 1: deeper, uneven sawtooth notches (alternating deep/shallow) so the rim reads ragged from below
BLADE = [(0, 0.12), (1.05, -0.18), (0.86, 0.00), (0.74, -0.25), (0.62, 0.05), (0.50, -0.27), (0.37, 0.02), (0.25, -0.23), (0, -0.08)]
for t, (z0, z1, R, rot_z) in enumerate(TIERS):
    h = z1 - z0
    b.lathe("tier_%d_skirt" % t, [(0.0, h), (R * 0.5, h * 0.55), (R * 0.95, 0.18), (R * 0.85, 0.0)],
            NEEDLE, seg=8, rot=(0, 0, rot_z), at=(0, 0, z0))
    b.lathe("tier_%d_inner" % t, [(0.0, h * 0.45), (R * 0.80, 0.02), (0.0, 0.0)],
            INNER, seg=8, rot=(0, 0, rot_z), at=(0, 0, z0 + 0.02))
    for j in range(8):
        azim = rot_z + 45 * j + rng.uniform(-8, 8)
        droop = rng.uniform(10, 18)      # brief: 10-18 deg, so the tip reach 1.05R*cos(d) >= 0.998R clears the 0.95R rim
        tip = rng.uniform(1.00, 1.10)        # review 5: vary the tip length per blade (1.05R-1.16R)
        outline = [(x * R * tip if x > 0 else x * R, z) for x, z in BLADE]
        b.prism("tier_%d_blade_%d" % (t, j), outline, 0.10, NEEDLE, at=(0, 0, z0 + 0.15),
                axis="y", rot=(0, droop, azim))

# --- crown_spire: tilted 4 deg so the tip leans ~0.18 m off-axis; top of the tree = 6.40 m
b.lathe("crown_spire", [(0.0, 0.0), (0.375, 0.05), (0.18, 0.6), (0.0, 1.15)], NEEDLE, seg=6, at=(0.10, 0.06, 5.25), rot=(0, 4, 0))

ob = b.finish(origin=(0, 0, 0))
wear(ob, 0.3, seed=4101, bottom_dirt=0.3, tint=(0.35, 0.30, 0.25))
verify(ob, SPEC, preset="foliage")
export_glb(ob, os.path.join(OUT, "cedar_tree_hd2d.glb"))
contact_sheet(ob, os.path.join(OUT, "cedar_tree_hd2d_sheet.png"))