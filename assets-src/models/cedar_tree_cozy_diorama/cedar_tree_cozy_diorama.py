# cedar_tree_cozy_diorama (foliage). Metres. Forward = +Y, up = +Z. Origin: trunk base centre on the ground (Z = 0).
# Cozy diorama cedar: 5.2 m, 4 puffy faceted cushions, stout trunk, moss collar. 4 flat materials.
import sys, os, math; sys.path.insert(0, os.path.dirname(os.environ["BK_KIT"]))
from blendkit import *
OUT = os.environ["BK_OUT"]
SPEC = dict(longest=(5.0, 5.4), mats_max=4)

b = Builder("cedar_tree_cozy_diorama")
BARK = b.mat("diorama_bark", (0.42, 0.27, 0.16), 0, 0.9)
MOSS = b.mat("diorama_moss", (0.35, 0.49, 0.23), 0, 0.9)
PINE = b.mat("diorama_pine_mid", (0.20, 0.40, 0.25), 0, 0.85)
SUN = b.mat("diorama_pine_sunlit", (0.27, 0.50, 0.29), 0, 0.85)

# moss collar: low rounded mound around the trunk base
b.lathe("moss_collar", [(0.0, 0.0), (0.55, 0.0), (0.50, 0.12), (0.30, 0.28), (0.0, 0.28)],
        MOSS, at=(0, 0, 0), seg=7)

# stout trunk: 7-sided, tapers 0.26 -> 0.12, slight 3 deg lean; base (z=0) sits inside the collar
b.cyl("trunk_stout", 0.26, 2.6, (0.0, 0.0, 1.3), BARK, axis="z", verts=7, r2=0.12,
      rot=(math.radians(3), 0, 0))

# four puffy stepped cushions (rounded rim then cone), seg <= 8 so facets stay flat
def cushion(name, mat, seg, R, z0, H, rotZ_deg, off_x, tilt_deg):
    profile = [(0.0, 0.0), (R * 0.72, 0.0), (R * 0.94, H * 0.05), (R, H * 0.16),
               (R * 0.99, H * 0.20), (R * 0.96, H * 0.26), (R * 0.90, H * 0.33),
               (R * 0.84, H * 0.38), (R * 0.78, H * 0.42), (R * 0.62, H * 0.48),
               (R * 0.55, H * 0.62), (R * 0.35, H * 0.85), (0.0, H)]
    b.lathe(name, profile, mat, at=(off_x, 0, z0), seg=seg,
            rot=(math.radians(tilt_deg), 0, math.radians(rotZ_deg)))

cushion("bough_cushion_1", PINE, 8, 1.50, 1.35, 1.25, 0, 0, 0)
cushion("bough_cushion_2", PINE, 8, 1.20, 2.25, 1.15, 22.5, 0.08, 3)
cushion("bough_cushion_3", SUN, 7, 0.88, 3.10, 1.05, 45, -0.05, -4)
cushion("bough_cap", SUN, 6, 0.55, 4.00, 1.20, 10, 0.03, 2)   # top = 5.20 m

ob = b.finish(origin=(0, 0, 0))
wear(ob, 0.25, seed=4201, bottom_dirt=0.2, tint=(0.35, 0.30, 0.25))
verify(ob, dict(longest=(5.0, 5.4), mats_max=4), preset="foliage")
export_glb(ob, os.path.join(OUT, "cedar_tree_cozy_diorama.glb"))
contact_sheet(ob, os.path.join(OUT, "cedar_tree_cozy_diorama_sheet.png"))