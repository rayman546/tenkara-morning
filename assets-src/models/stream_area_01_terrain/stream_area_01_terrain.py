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
# job 2 step C: water-side edges get 6 outline points each, moved at most 0.5 m TOWARD the
# water (north edge -> +y over the upper run, pool-side edge -> +y over the lower pool);
# the y -8.5 edge (ramp/spit side, x -3..11) and the ramp stay untouched. Rock and cap share it.
TRAIL = [(-18, -11.5), (18, -11.5), (18, -5.25), (15.5, -5.45), (13, -5.10), (11, -5.60),
         (11, -8.5), (-3, -8.5), (-3, -3.2), (-6, -2.90), (-9, -3.15), (-12, -2.75),
         (-15, -3.05), (-18, -2.90)]
slab("trail_rock", TRAIL, -1.5, 0.97, R)
slab("trail_cap", TRAIL, 0.95, 1.10, G)

# --- foreground lip: grass prism, top falls 1.10 (y -11.4) -> 0.90 (y -14); axis x, outline is (y, z)
b.prism("lip", [(-14.0, -1.5), (-11.4, -1.5), (-11.4, 1.10), (-14.0, 0.90)], 36, G, axis="x")

# --- gravel spit, top 0.25 (rock below 0.12, gravel cap 0.10..0.25)
# job 2 step C: 6 points on the water edge (y -2.5), each moved at most 0.45 m toward the pool;
# spit_edge bevel and both ramp joins unchanged. Rock and cap share it.
SPIT = [(-3, -8.6), (11, -8.6), (11, -2.5), (9, -2.20), (7, -2.45), (5, -2.05),
        (2.5, -2.35), (0, -2.10), (-1.5, -2.40), (-3, -2.5)]
slab("spit_rock", SPIT, -1.5, 0.12, R)
slab("spit_cap", SPIT, 0.10, 0.25, V)

# --- spit water edge (review 4): the bevel now FOLLOWS the jagged spit water edge: one rotated
# wedge per edge segment (ridge z 0.25 on the cap edge, sloping down to -0.25 into the pool),
# extended 0.08 m past each corner so the jogs never bury the bevel or leave a raw lip.
SPIT_WEDGE = [(-0.12, -0.4), (0.85, -0.4), (0.85, -0.25), (0.0, 0.25), (-0.12, 0.25)]
_edge = SPIT[2:10][::-1]                              # water edge, west -> east
for i in range(len(_edge) - 1):
    (xa, ya), (xb, yb) = _edge[i], _edge[i + 1]
    b.prism("spit_edge_%d" % i, SPIT_WEDGE, math.hypot(xb - xa, yb - ya) + 0.16, V,
            at=((xa + xb) / 2, (ya + yb) / 2, 0), axis="x",
            rot=(0, 0, math.degrees(math.atan2(yb - ya, xb - xa))))

# --- ramp: starts at the trail edge y -8.5 exactly (z 1.10) down to the spit (z 0.25) at y -5.5; x 4..7
b.prism("ramp", [(-8.5, 0.0), (-5.5, 0.0), (-5.5, 0.25), (-8.5, 1.10)], 3, V, at=(5.5, 0, 0), axis="x", bevel=0.03)

# --- upper run bed: x -18..-5, y -3.3..5.1 (back edge runs under the cliff feet, review 3),
# bed 0.35 at the sides / 0.15 in the middle
b.prism("upper_run", [(-3.3, -1.5), (5.1, -1.5), (5.1, 0.35), (0.7, 0.15), (-3.3, 0.35)], 13, C, at=(-11.5, 0, 0), axis="x")

# --- riffle (job 2 step D): three shelves stepping down left to right, each broken into 3
# overlapping slabs; tops within 0.04 of the shelf height, outline corners jittered up to 0.22 m.
# Both sides of a split edge carry the SAME jitter, so the 0.3 m overlap survives it.
RIFFLE = [(-5.0, -3.85, (0.35, 0.31, 0.35), (0.35, 2.75)),
          (-3.95, -2.8, (0.10, 0.06, 0.10), (0.05, 3.05)),
          (-2.9, -1.75, (-0.15, -0.19, -0.15), (0.45, 2.60))]
RJIT = [(0.15, -0.20, 0.10, 0.20, -0.15, 0.18),
        (-0.18, 0.12, 0.22, -0.12, 0.16, -0.20),
        (0.10, 0.20, -0.14, 0.16, -0.22, 0.12)]
for s, (rx0, rx1, stops, cuts) in enumerate(RIFFLE):
    rxm, j = (rx0 + rx1) / 2, RJIT[s]
    m1, m2 = cuts
    slab("riffle_%d_a" % s, [(rx0, -3.3 + j[0]), (rxm, -3.3 + j[1]), (rx1, -3.3 + j[2]),
         (rx1, m1 + 0.15 + j[3]), (rxm, m1 + 0.15 + j[4]), (rx0, m1 + 0.15 + j[5])], -1.5, stops[0], C)
    slab("riffle_%d_b" % s, [(rx0, m1 - 0.15 + j[5]), (rxm, m1 - 0.15 + j[4]), (rx1, m1 - 0.15 + j[3]),
         (rx1, m2 + 0.15 + j[0]), (rxm, m2 + 0.15 + j[1]), (rx0, m2 + 0.15 + j[2])], -1.5, stops[1], C)
    slab("riffle_%d_c" % s, [(rx0, m2 - 0.15 + j[2]), (rxm, m2 - 0.15 + j[1]), (rx1, m2 - 0.15 + j[0]),
         (rx1, 5.1), (rx0, 5.1)], -1.5, stops[2], C)

# --- lower pool bed: x -1.9..18, y -5.7..5.1 (back edge runs under the cliff feet, review 3),
# -0.20 at the sides / -0.95 in the middle
b.prism("lower_pool", [(-5.7, -1.5), (5.1, -1.5), (5.1, -0.2), (0, -0.95), (-5.7, -0.2)], 19.9, C, at=(8.05, 0, 0), axis="x")

# --- cut cliff (job 2 step A): 7 overlapping rock parts across x, each a back-leaning face
# (centre x, width, top 1.8-2.4 with neighbours >= 0.15 apart, y0 4.4-5.0 so the front jogs)
CLIFF = [(-15.3, 5.4, 1.90, 4.60), (-10.2, 5.4, 2.15, 4.90), (-5.1, 5.4, 2.40, 4.50),
         (0.0, 5.4, 2.05, 5.00), (5.1, 5.4, 2.30, 4.70), (10.2, 5.4, 1.95, 4.40),
         (15.3, 5.4, 2.20, 4.85)]
# facet pass (budget): 3 zig points along the top edge (+-0.04 m, neighbours still >= 0.15 apart)
# and one bulge on the leaning face, so the 31-degree camera sees broken rock, not one plane.
# Back edge at y 9.0 covers tier 1's outward jogs (up to 8.9) - nothing is measured up there
# (checks.json only pins the cliff tops at y = 7). The bevel wear varies per part (review 4).
CLIFF_ZJ = [(0.03, -0.04, 0.02), (-0.04, 0.02, 0.03), (0.02, 0.04, -0.03),
            (0.04, -0.03, 0.02), (-0.02, 0.03, -0.04), (0.03, -0.02, 0.04), (-0.03, 0.04, -0.02)]
CLIFF_BEV = [0.020, 0.035, 0.050, 0.025, 0.045, 0.030, 0.050]
for i, (cx, cw, ctop, cy0) in enumerate(CLIFF):
    jz = CLIFF_ZJ[i]
    ytop0, ytop1 = 9.0, cy0 + 0.5                      # top edge runs back-to-front
    span = (ytop0 - ytop1) / 4.0
    outline = [(cy0, -1.5), (ytop0, -1.5), (ytop0, ctop)]
    outline += [(ytop0 - span * k, ctop + jz[k - 1]) for k in (1, 2, 3)]
    outline += [(ytop1, ctop), (ytop1 - 0.13, ctop - 0.37), (cy0, ctop - 0.8)]
    b.prism("cliff_%d" % i, outline, cw, R, at=(cx, 0, 0), axis="x", bevel=CLIFF_BEV[i])

# --- tier 1: rock below 2.27 + grass cap 2.25..2.40, front edge with 5 real jogs between
# y 8.40 and 8.90 (0.5 m deep); the cliff parts' backs at y 9.0 cover the outward jogs
T1_FRONT = [(-18, 8.50), (-12, 8.90), (-6.5, 8.40), (-0.5, 8.90), (5.5, 8.40), (11.5, 8.90), (18, 8.50)]
T1 = T1_FRONT + [(18, 11.1), (-18, 11.1)]
slab("tier1_rock", T1, -1.5, 2.27, R)
slab("tier1_cap", T1, 2.25, 2.40, G)

# --- tier 2 (job 2 step B): 5 slabs along x, rock + grass cap each, overlapping 0.2 m,
# tops stepping 4.2-4.8, front edges y 10.9-11.1 (kept <= tier 1's back edge 11.1, no slots)
T2 = [(-14.9167, 6.1667, 4.45, 11.00), (-8.95, 6.1667, 4.70, 10.92), (-2.9833, 6.1667, 4.30, 11.05),
      (2.9833, 6.1667, 4.55, 10.95), (8.95, 6.1667, 4.25, 11.08), (14.9167, 6.1667, 4.60, 11.00)]
T2_JOG = [(0.00, 0.00), (0.14, 0.06), (0.30, -0.04), (0.46, 0.05),
          (0.62, -0.03), (0.78, 0.05), (0.90, -0.04), (1.00, 0.00)]
for i, (cx, cw, ctop, cfy) in enumerate(T2):
    x0, x1 = cx - cw / 2, cx + cw / 2
    outline = [(x0 + cw * f, min(11.10, max(10.90, cfy + d))) for f, d in T2_JOG]
    outline += [(x1, 14.0), (x0, 14.0)]
    slab("tier2_%d_rock" % i, outline, -1.5, ctop - 0.13, R)
    slab("tier2_%d_cap" % i, outline, ctop - 0.15, ctop, G)

# --- toe ledges (job 2 step E, review 4 fix): 5 low rock slabs TIED to the cliff foot - each
# back edge runs under the cliff part in front of it (back >= that part's y0 + 0.3), fronts
# y 4.2-5.0, tops -0.1..0.4, 2.2-3.8 m long. Upper-run ledges sit just proud of the 0.35 bed.
LEDGE = [(-12.0, 3.0, 0.40, 4.38, 5.25), (-2.2, 2.2, 0.05, 4.38, 5.35), (2.0, 3.4, 0.25, 4.42, 5.35),
         (8.5, 2.6, -0.05, 4.28, 4.80), (14.5, 3.8, 0.15, 4.34, 5.20)]
for i, (lx, ll, lt, yf, yb) in enumerate(LEDGE):
    x0, x1 = lx - ll / 2, lx + ll / 2
    slab("toe_%d" % i, [(x0, yf), (lx - 0.2 * ll, yf - 0.08), (x0 + 0.75 * ll, yf + 0.05), (x1, yf - 0.03),
         (x1, yb), (x0, yb)], -1.5, lt, R)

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