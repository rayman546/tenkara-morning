# stream_area_01_terrain (terrain_piece): BLOCKOUT of the stream2 ground at the exact SPEC heights. Metres, forward +Y, up +Z.
# Origin (0,0,0) = centre of the lower pool at the lower water surface. Neighbouring parts overlap by 0.1 m where they join.
import sys, os, math; sys.path.insert(0, os.path.dirname(os.environ["BK_KIT"]))
from blendkit import *
OUT = os.environ["BK_OUT"]
SPEC = dict()                                    # the "terrain_piece" preset sizes/budgets apply; narrowed below

b = Builder("stream_area_01_terrain")
G = b.mat_tex("grass",  "tex_stream_grass_bank", tile=2.0, fallback=(0.14, 0.20, 0.07))
V = b.mat_tex("gravel", "tex_stream_gravel_bar", tile=2.0, fallback=(0.24, 0.20, 0.13))
R = b.mat_tex("rock",   "tex_stream_cliff_rock", tile=2.0, fallback=(0.15, 0.14, 0.11))
C = b.mat_tex("bed",    "tex_stream_bed_cobble", tile=2.0, fallback=(0.05, 0.06, 0.06))

def slab(name, outline, z0, z1, m):
    b.prism(name, outline, z1 - z0, m, at=(0, 0, (z0 + z1) / 2), axis="z")

# --- trail terrace, top 1.10 (rock below 0.97, grass cap 0.95..1.10)
TRAIL = [(-18, -11.5), (18, -11.5), (18, -5.6), (11, -5.6), (11, -8.5), (-3, -8.5), (-3, -3.2), (-18, -3.2)]
slab("trail_rock", TRAIL, -1.5, 0.97, R)
slab("trail_cap", TRAIL, 0.95, 1.10, G)

# --- foreground lip: grass prism, top falls 1.10 (y -11.4) -> 0.90 (y -14); axis x, outline is (y, z)
b.prism("lip", [(-14.0, -1.5), (-11.4, -1.5), (-11.4, 1.10), (-14.0, 0.90)], 36, G, axis="x")

# --- gravel spit, top 0.25 (rock below 0.12, gravel cap 0.10..0.25)
SPIT = [(-3, -8.6), (11, -8.6), (11, -2.5), (-3, -2.5)]
slab("spit_rock", SPIT, -1.5, 0.12, R)
slab("spit_cap", SPIT, 0.10, 0.25, V)

# --- spit water edge: bevels from 0.25 (y -2.6) down to -0.25 (y -1.7) into the pool
b.prism("spit_edge", [(-2.6, -0.4), (-1.7, -0.4), (-1.7, -0.25), (-2.5, 0.25), (-2.6, 0.25)], 14, V, at=(4, 0, 0), axis="x")

# --- ramp: starts at the trail edge y -8.5 exactly (z 1.10) down to the spit (z 0.25) at y -5.5; x 4..7
b.prism("ramp", [(-8.5, 0.0), (-5.5, 0.0), (-5.5, 0.25), (-8.5, 1.10)], 3, V, at=(5.5, 0, 0), axis="x", bevel=0.03)

# --- upper run bed: x -18..-5, y -3.3..4.7, bed 0.35 at the sides / 0.15 in the middle
b.prism("upper_run", [(-3.3, -1.5), (4.7, -1.5), (4.7, 0.35), (0.7, 0.15), (-3.3, 0.35)], 13, C, at=(-11.5, 0, 0), axis="x")

# --- riffle: three shelves stepping down left to right, bed material, closed down to -1.5
slab("riffle_hi",  [(-5.0, -3.3), (-3.85, -3.3), (-3.85, 4.7), (-5.0, 4.7)], -1.5, 0.35, C)
slab("riffle_mid", [(-3.95, -3.3), (-2.8, -3.3), (-2.8, 4.7), (-3.95, 4.7)], -1.5, 0.10, C)
slab("riffle_lo",  [(-2.9, -3.3), (-1.75, -3.3), (-1.75, 4.7), (-2.9, 4.7)], -1.5, -0.15, C)

# --- lower pool bed: x -1.9..18, y -5.7..4.7, -0.20 at the sides / -0.95 in the middle
b.prism("lower_pool", [(-5.7, -1.5), (4.7, -1.5), (4.7, -0.2), (0, -0.95), (-5.7, -0.2)], 19.9, C, at=(8.05, 0, 0), axis="x")

# --- cut cliff: rock slab y 4.6..8.6, top 2.1
slab("cliff", [(-18, 4.6), (18, 4.6), (18, 8.6), (-18, 8.6)], -1.5, 2.1, R)

# --- tier 1: rock below 2.27 + grass cap 2.25..2.40, y 8.5..11.1
T1 = [(-18, 8.5), (18, 8.5), (18, 11.1), (-18, 11.1)]
slab("tier1_rock", T1, -1.5, 2.27, R)
slab("tier1_cap", T1, 2.25, 2.40, G)

# --- tier 2: rock below 4.37 + grass cap 4.35..4.5, y 11..14
T2 = [(-18, 11.0), (18, 11.0), (18, 14.0), (-18, 14.0)]
slab("tier2_rock", T2, -1.5, 4.37, R)
slab("tier2_cap", T2, 4.35, 4.50, G)

# --- sockets (exact, from SPEC)
b.socket("water_upper_plane", (-11.5, 1.0, 0.55), (0, 0, 1))
b.socket("water_riffle_cascade", (-3.4, 0.5, 0.28), (0, 0, 1))
b.socket("water_lower_plane", (8.0, 0.0, 0.0), (0, 0, 1))
b.socket("spawn_angler_spit", (2.5, -5.0, 0.25), (0, 1, 0))
b.socket("prop_zone_bench_sign", (-6.0, -8.5, 1.10), (0, 1, 0))
b.socket("exit_upstream", (-17.0, -8.5, 1.10), (-1, 0, 0))
b.socket("exit_downstream", (17.0, -8.5, 1.10), (1, 0, 0))
b.collider(False)
b.tags("terrain", "stream_area_01", "hd2d_diorama", "water_ready", "flow_left_to_right")

ob = b.finish(origin=(0, 0, 0))
verify(ob, dict(width=(35.9, 36.1), length=(27.9, 28.1), height=(5.6, 6.4), tris_max=3500, mats_max=4), preset="terrain_piece")
export_glb(ob, os.path.join(OUT, "stream_area_01_terrain.glb"))
contact_sheet(ob, os.path.join(OUT, "stream_area_01_terrain_sheet.png"))