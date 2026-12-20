# ph_radio_b (prop). Metres. Blender forward = +Y (away from camera), up = +Z, origin at floor centre.
# FRONT (speaker grille + dial + knobs) faces -Y so in Godot it faces +Z toward the camera.
# Matches the radioB turnaround sheet: chamfered 45-degree octagonal-corner cedar cabinet (distinct silhouette
# from ph_radio_a), square cream grille with circular ring recess (left), arched amber analog meter dial with
# angled needle + two chunky brass knobs (right), 4 feet, REAR-mounted 3-segment brass antenna on a swivel boss
# at the upper back-left (rear-view) corner with ball tip, back vent slats in two columns + coiled cord stub.
# 4 matte materials, flat-shaded HD-2D style.
import sys, os, math; sys.path.insert(0, os.path.dirname(os.environ["BK_KIT"]))
from blendkit import *
OUT = os.environ["BK_OUT"]
# width X 0.34..0.38, total height Z (cabinet 0.22 + antenna to ~0.37), depth ~0.20.
SPEC = dict(width=(0.34, 0.38), height=(0.33, 0.39), tris_max=1400, mats_max=4)

b = Builder("ph_radio_b")
CEDAR = b.mat("cedar_wood", (0.22, 0.12, 0.06), 0.0, 0.9)
CLOTH = b.mat("speaker_cloth", (0.48, 0.42, 0.30), 0.0, 0.95)
DIAL = b.mat("dial_amber", (0.54, 0.33, 0.10), 0.0, 0.45)  # deepened from (0.62,0.40,0.14) so the dark needle stays readable
try:  # subtle warm glow so the dial reads indoors (low strength: town shot washed the needle out at 0.35)
    p = DIAL.node_tree.nodes["Principled BSDF"]
    if "Emission Color" in p.inputs:
        p.inputs["Emission Color"].default_value = (0.62, 0.40, 0.14, 1)
    if "Emission Strength" in p.inputs:
        p.inputs["Emission Strength"].default_value = 0.12
except Exception as e:
    print("emission setup skipped:", e)
BRASS = b.mat("brass_dark", (0.36, 0.28, 0.12), 0.4, 0.55)

# --- cabinet: chamfered octagonal-corner prism (45 deg corner cuts), 0.36 x 0.19 deep x 0.196 tall,
# sits z 0.024..0.22 so total with feet = 0.22. Front face y=-0.095, back y=+0.095. ---
C = 0.042  # chamfer size (bold 45-degree corner cuts, distinct silhouette from ph_radio_a)
OCT = [(-0.18 + C, -0.098), (0.18 - C, -0.098), (0.18, -0.098 + C), (0.18, 0.098 - C),
       (0.18 - C, 0.098), (-0.18 + C, 0.098), (-0.18, 0.098 - C), (-0.18, -0.098 + C)]
b.prism("body", OCT, 0.19, CEDAR, at=(0, 0, 0.122), axis="y", bevel=0.0)

# --- recessed speaker grille, left half (front at y=-0.103, 8 mm proud of the cabinet front) ---
b.box("grille", (0.14, 0.014, 0.14), (-0.088, -0.096, 0.122), CLOTH, bevel=0.0)
# subtle circular recess: dark cedar step + smaller cream centre step (reads as an inset cone, not a bold ring)
b.cyl("grille_recess", 0.050, 0.004, (-0.088, -0.1025, 0.122), CEDAR, axis="y", verts=16)
b.cyl("grille_cone", 0.037, 0.004, (-0.088, -0.1035, 0.122), CLOTH, axis="y", verts=16)

# --- recessed arched amber analog meter dial, right half (upper): flush behind a thin cedar bezel ---
DARCH = [(-0.062, -0.028), (0.062, -0.028), (0.062, 0.004), (0.042, 0.020), (0.0, 0.028), (-0.042, 0.020), (-0.062, 0.004)]
# dial prism sits ~2 mm PROUD of the cabinet front (y=-0.097 vs -0.095; the cabinet cap is solid, so a
# truly sunken dial would be hidden) but well behind the bezel front (-0.103): reads as an inset meter
b.prism("dial", DARCH, 0.010, DIAL, at=(0.088, -0.092, 0.164), axis="y", bevel=0.0)
# thin cedar bezel frame around the arch opening, standing ~8 mm proud (bars leave the opening clear)
bz = -0.099  # bezel bar centre y: spans -0.103..-0.095
b.box("bezel_bottom", (0.140, 0.008, 0.009), (0.088, bz, 0.133), CEDAR, bevel=0.0)
b.box("bezel_left", (0.009, 0.008, 0.056), (0.0225, bz, 0.161), CEDAR, bevel=0.0)
b.box("bezel_right", (0.009, 0.008, 0.056), (0.1535, bz, 0.161), CEDAR, bevel=0.0)
b.box("bezel_top_l", (0.054, 0.008, 0.010), (0.052, bz, 0.182), CEDAR, rot=(0, 0, 16), bevel=0.0)
b.box("bezel_top_m", (0.056, 0.008, 0.010), (0.088, bz, 0.189), CEDAR, bevel=0.0)
b.box("bezel_top_r", (0.054, 0.008, 0.010), (0.124, bz, 0.182), CEDAR, rot=(0, 0, -16), bevel=0.0)
# thin angled needle strip across the dial face (in front of the dial, behind the bezel)
b.box("needle", (0.0045, 0.005, 0.044), (0.080, -0.0985, 0.170), CEDAR, rot=(0, -30, 0), bevel=0.0)
b.sphere("needle_pivot", 0.006, (0.088, -0.0985, 0.148), BRASS, seg=6)
# tick marks along the arch
for i, (tx, tz) in enumerate(((0.052, 0.180), (0.088, 0.187), (0.124, 0.180))):
    b.box("tick%d" % i, (0.006, 0.004, 0.008), (tx, -0.0985, tz), CEDAR, bevel=0.0)

# --- two chunky brass knobs, right half (lower, side by side) ---
b.cyl("knob_l", 0.022, 0.034, (0.058, -0.100, 0.080), BRASS, axis="y", verts=10)
b.cyl("knob_r", 0.022, 0.034, (0.118, -0.100, 0.080), BRASS, axis="y", verts=10)

# --- four small feet ---
for i, (fx, fy) in enumerate(((-0.14, -0.06), (0.14, -0.06), (-0.14, 0.06), (0.14, 0.06))):
    b.box("foot%d" % i, (0.045, 0.045, 0.03), (fx, fy, 0.015), CEDAR, bevel=0.0)

# --- REAR-mounted 3-segment telescoping brass antenna on a swivel boss, upper back-left corner in the
# REAR view = world +X side; tilted slightly out(+X)/back(+Y), ball tip. ---
b.sphere("swivel_boss", 0.014, (0.145, 0.062, 0.212), BRASS, seg=8)
d = (0.10, 0.17, 0.98)  # tilt direction (normalised below)
n = math.sqrt(d[0] ** 2 + d[1] ** 2 + d[2] ** 2); d = tuple(v / n for v in d)
rx, ry = -math.degrees(math.atan2(d[1], d[2])), math.degrees(math.atan2(d[0], d[2]))
seg = [(0.060, 0.0085, 0.0060), (0.050, 0.0058, 0.0042), (0.045, 0.0040, 0.0032)]
base = (0.145, 0.062, 0.212)  # starts at the swivel boss for a solid overlap
at = base
for i, (L, r1, r2) in enumerate(seg):
    c = tuple(at[k] + d[k] * (L / 2.0) for k in range(3))
    b.cyl("ant%d" % i, r1, L, c, BRASS, axis="z", verts=6, r2=r2, rot=(rx, ry, 0))
    at = tuple(at[k] + d[k] * L for k in range(3))
b.sphere("ant_ball", 0.008, tuple(at[k] + d[k] * 0.004 for k in range(3)), BRASS, seg=6)

# --- back details (back face at y=+0.095) ---
# recessed vent panel, upper area seen on the RIGHT in the rear view (world -X)
b.box("vent_panel", (0.115, 0.006, 0.075), (-0.083, 0.0975, 0.155), CEDAR, bevel=0.0)
# two side-by-side columns of horizontal vent slats
for col, cx in enumerate((-0.052, -0.114)):
    for i in range(5):
        # louvered slats: same cedar as the panel but tilted, so the shaded undersides read as dark vent slots
        b.box("slat_%d_%d" % (col, i), (0.045, 0.007, 0.005), (cx, 0.1015, 0.133 + i * 0.011), CEDAR, rot=(20, 0, 0), bevel=0.0)
# coiled cord stub descending from a lower-left socket in the rear view (world +X); dark cord, not brass
b.box("cord_socket", (0.03, 0.014, 0.026), (0.105, 0.100, 0.058), CEDAR, bevel=0.0)
for i, (ry_, rz) in enumerate(((0.108, 0.046), (0.112, 0.035), (0.116, 0.024))):
    b.ring("coil%d" % i, 0.010, 0.0035, (0.105, ry_, rz), CEDAR, axis="y", seg=8)

ob = b.finish(origin=(0, 0, 0))
verify(ob, SPEC, preset="prop")
export_glb(ob, os.path.join(OUT, "ph_radio_b.glb"))
contact_sheet(ob, os.path.join(OUT, "ph_radio_b_sheet.png"))