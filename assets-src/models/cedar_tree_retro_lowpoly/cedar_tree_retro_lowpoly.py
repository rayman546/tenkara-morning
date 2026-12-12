# cedar_tree_retro_lowpoly (foliage). Metres. Forward = +Y, up = +Z. Origin: trunk base centre on the ground (Z = 0).
# Retro low-poly cedar: 7.0 m, straight hex trunk, 3 root spurs, 6 crisp 12-point star tiers to a spire tip. 3 materials.
import sys, os, math; sys.path.insert(0, os.path.dirname(os.environ["BK_KIT"]))
from blendkit import *
OUT = os.environ["BK_OUT"]
SPEC = dict(longest=(6.8, 7.2))

b = Builder("cedar_tree_retro_lowpoly")
BARK = b.mat_tex("retro_bark", "cedar_retro_bark", tile=2.0, fallback=(0.32, 0.22, 0.14))
PINE = b.mat_tex("retro_pine_upper", "cedar_retro_pine", tile=1.5, fallback=(0.17, 0.36, 0.24))
SHADOW = b.mat("retro_pine_shadow", (0.09, 0.20, 0.15), 0, 0.9)

# root spurs: 3 triangular prisms at 0/120/240 deg; reach 0.39 m out at z=0, meet the trunk at z=0.45.
# axis="x": outline (u, v) = (y, z), extruded 0.14 m along x, so the triangle stands in the radial plane.
def root_spur(i, az_deg):
    outline = [(0.0, 0.0), (0.52, 0.0), (0.0, 0.55)]
    b.prism("root_spur_%d" % (i + 1), outline, 0.14, BARK, at=(0, 0, 0), axis="x",
            rot=(0, 0, az_deg))

root_spur(0, 0)
root_spur(1, 120)
root_spur(2, 240)

# trunk: straight 6-sided hex, 0.19 -> 0.04 over 5.8 m
b.cyl("trunk_hex", 0.19, 5.8, (0, 0, 2.9), BARK, axis="z", verts=6, r2=0.04)

# six star tiers: each is two 6-sided cones overlapping (rotZ and rotZ+30) = 12 points,
# with a dark 12-sided cone underneath for the underside shadow.
def star_tier(name, R, z0, H, rotZ_deg):
    b.cyl(name, R, H, (0, 0, z0 + H / 2), PINE, axis="z", verts=6, r2=R * 0.08,
          rot=(0, 0, rotZ_deg))
    b.cyl(name + "_half", R, H, (0, 0, z0 + H / 2), PINE, axis="z", verts=6, r2=R * 0.08,
          rot=(0, 0, rotZ_deg + 30))
    b.cyl(name + "_under", R * 0.78, H * 0.35, (0, 0, z0 + H * 0.15), SHADOW,
          axis="z", verts=8, r2=0.05)

star_tier("tier_star_1", 1.30, 1.50, 1.30, 0)
star_tier("tier_star_2", 1.12, 2.40, 1.25, 15)
star_tier("tier_star_3", 0.95, 3.25, 1.20, 0)
star_tier("tier_star_4", 0.75, 4.10, 1.15, 15)
star_tier("tier_star_5", 0.55, 4.95, 1.10, 0)

# spire tip: top of the tree = 7.00 m; base extended down to z=5.70 so it overlaps the trunk top (5.80)
# and the tier-5 skirt instead of touching the trunk on one exact plane.
b.cyl("spire_tip", 0.28, 1.30, (0, 0, 6.35), PINE, axis="z", verts=6, r2=0.005)

ob = b.finish(origin=(0, 0, 0))
wear(ob, 0.3, seed=4301, bottom_dirt=0.25, tint=(0.35, 0.30, 0.25))
verify(ob, SPEC, preset="foliage")
export_glb(ob, os.path.join(OUT, "cedar_tree_retro_lowpoly.glb"))
contact_sheet(ob, os.path.join(OUT, "cedar_tree_retro_lowpoly_sheet.png"))