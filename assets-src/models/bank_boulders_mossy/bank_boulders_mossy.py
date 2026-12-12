# bank_boulders_mossy (large_prop). Metres. Forward = +Y, up = +Z. Origin at ground centre, Z = 0.
# Three stepped faceted boulders (tall-mid-low, left to right) with moss caps and dark base stones.
import sys, os, math; sys.path.insert(0, os.path.dirname(os.environ["BK_KIT"]))
from blendkit import *
OUT = os.environ["BK_OUT"]
SPEC = dict()  # the "large_prop" preset applies; narrowed by verify() below

b = Builder("bank_boulders_mossy")
ROCK = b.mat_tex("boulder_rock", "boulder_granite", tile=1.0, fallback=(0.32, 0.32, 0.33))
MOSS = b.mat_tex("moss", "tex_stream_grass_bank", tile=0.8, fallback=(0.42, 0.52, 0.16))
DARK = b.mat("base_stone", (0.08, 0.085, 0.09), 0, 0.9)

# Boulders: each sunk 0.15 m below Z 0 (centre z = height/2 - 0.15).
b.rock("boulder_tall", (1.25, 1.15, 1.55), (-0.45, -0.10, 0.625), ROCK, seed=4108, points=20, rot=(8, -6, 18))
b.rock("boulder_mid", (1.05, 0.95, 1.00), (0.38, 0.08, 0.35), ROCK, seed=4109, points=18, rot=(-5, 10, -25))
b.rock("boulder_low", (0.85, 0.75, 0.65), (0.78, 0.35, 0.195), ROCK, seed=4110, points=16, rot=(6, 8, 32))

# Moss skins: full-size copies of each boulder rock (same seed/points/rot), scaled 1.02x in all
# axes and lifted 0.03 m, so the moss surface hugs the boulder within 1-2 cm everywhere; the part
# below an irregular cut line (world z, the transform is already baked by b.rock) is deleted,
# leaving an open shell = the moss cap. (A squat 0.45x-tall
# cap can never hug: the boulder tops taper to a spike, so any squat cap overhung the rock by
# 14-26 cm per side in cross-section slices - that overhang was the "mushroom hat" the review saw.)
import bmesh as _bm
def moss_skin(name, seed, points, size, at, rot, cut, amp, freq, lift):
    ob = b.rock(name, (size[0] * 1.02, size[1] * 1.02, size[2] * 1.02),
                (at[0], at[1], at[2] + lift), MOSS, seed=seed, points=points, rot=rot)
    bm = _bm.new(); bm.from_mesh(ob.data)  # verts are already in world coords (transform baked)
    def edge(x, y):
        return cut + amp * math.sin(freq * x + 0.7) + amp * 0.8 * math.cos(freq * 1.7 * y + 1.9)
    kill = [f for f in bm.faces if f.calc_center_median().z < edge(f.calc_center_median().x, f.calc_center_median().y)]
    _bm.ops.delete(bm, geom=kill, context="FACES")
    loose = [v for v in bm.verts if not v.link_faces]
    if loose: _bm.ops.delete(bm, geom=loose, context="VERTS")
    # taper the remaining shell inward near the cut line (up to 2.5 % at the line, past the 2 % bulge)
    # so the moss edge sinks INTO the rock instead of floating 1-2 cm off it (no rim sliver)
    for v in bm.verts:
        dz = v.co.z - cut
        if 0.0 <= dz < 0.18:
            k = 1.0 - 0.025 * (1.0 - dz / 0.18)
            v.co.x = at[0] + (v.co.x - at[0]) * k
            v.co.y = at[1] + (v.co.y - at[1]) * k
    bm.to_mesh(ob.data); bm.free()
    return ob

# cut = world z where the moss starts (ref: moss covers the top 25-40 % of each boulder);
# lift compensates the 1.02x z-scale so the cap top lands ~0.03 m above the boulder top.
moss_skin("moss_cap_tall", 4108, 20, (1.25, 1.15, 1.55), (-0.45, -0.10, 0.625), (8, -6, 18), 1.00, 0.06, 2.5, 0.014)
moss_skin("moss_cap_mid", 4109, 18, (1.05, 0.95, 1.00), (0.38, 0.08, 0.35), (-5, 10, -25), 0.63, 0.05, 3.0, 0.020)
moss_skin("moss_cap_low", 4110, 16, (0.85, 0.75, 0.65), (0.78, 0.35, 0.195), (6, 8, 32), 0.37, 0.035, 4.0, 0.024)

# Base stones: dark wedges, points=10, pushed 0.15-0.18 m into their boulder (~1/3 hidden).
b.rock("stone_base_1", (0.36, 0.30, 0.24), (-0.755, 0.167, 0.08), DARK, seed=4111, points=10, rot=(4, -12, 40))
b.rock("stone_base_2", (0.32, 0.28, 0.22), (0.176, 0.355, 0.07), DARK, seed=4112, points=10, rot=(-8, 5, -15))
b.rock("stone_base_3", (0.28, 0.24, 0.18), (0.945, 0.012, 0.06), DARK, seed=4113, points=10, rot=(10, 6, 65))

ob = b.finish(origin=(0, 0, 0))
wear(ob, 0.35, seed=4108, bottom_dirt=0.7, tint=(0.30, 0.28, 0.25))
verify(ob, dict(width=(2.0, 2.8), length=(1.2, 2.0), height=(1.25, 1.6)), preset="large_prop")
export_glb(ob, os.path.join(OUT, "bank_boulders_mossy.glb"))
contact_sheet(ob, os.path.join(OUT, "bank_boulders_mossy_sheet.png"))