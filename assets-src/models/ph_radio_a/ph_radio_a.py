# ph_radio_a (prop). Metres. Blender forward = +Y (away from camera), up = +Z, origin at floor centre.
# FRONT (speaker grille + dial + knobs) faces -Y so in Godot it faces +Z toward the camera.
# Matches the radioA turnaround sheet: chunky cedar box, beveled front frame rim, recessed cream grille (left),
# recessed amber dial + tick bars + two chunky brass knobs (right), 4 feet, top-back-right tilted 3-segment
# antenna with ball tip, back vent-slot panel / battery plate / cord block. 4 matte materials.
import sys, os, math; sys.path.insert(0, os.path.dirname(os.environ["BK_KIT"]))
from blendkit import *
OUT = os.environ["BK_OUT"]
# width X 0.34..0.38, total height Z (cabinet 0.22 + antenna to ~0.37), depth ~0.20 + antenna tilt + back details.
SPEC = dict(width=(0.34, 0.38), height=(0.33, 0.39), tris_max=1400, mats_max=4)

b = Builder("ph_radio_a")
CEDAR = b.mat("cedar_wood", (0.22, 0.12, 0.06), 0.0, 0.9)
CLOTH = b.mat("speaker_cloth", (0.48, 0.42, 0.30), 0.0, 0.95)
DIAL = b.mat("dial_amber", (0.62, 0.40, 0.14), 0.0, 0.45)
try:  # subtle warm glow so the dial reads indoors (kept subtle; flat export keeps emissive)
    p = DIAL.node_tree.nodes["Principled BSDF"]
    if "Emission Color" in p.inputs:
        p.inputs["Emission Color"].default_value = (0.62, 0.40, 0.14, 1)
    if "Emission Strength" in p.inputs:
        p.inputs["Emission Strength"].default_value = 0.35
except Exception as e:
    print("emission setup skipped:", e)
BRASS = b.mat("brass_dark", (0.36, 0.28, 0.12), 0.4, 0.55)

# --- cabinet body (front skin replaced by the frame rim below; y -0.084..0.10) ---
b.box("body", (0.356, 0.184, 0.20), (0, 0.008, 0.12), CEDAR, bevel=0.002)

# --- front frame rim (beveled border around the front opening; front face at y=-0.10) ---
b.box("rim_top", (0.36, 0.022, 0.016), (0, -0.089, 0.212), CEDAR, bevel=0.004)
b.box("rim_bottom", (0.36, 0.022, 0.018), (0, -0.089, 0.029), CEDAR, bevel=0.004)
b.box("rim_left", (0.016, 0.022, 0.168), (-0.172, -0.089, 0.1215), CEDAR, bevel=0.004)
b.box("rim_right", (0.016, 0.022, 0.168), (0.172, -0.089, 0.1215), CEDAR, bevel=0.004)

# --- recessed speaker grille, left half (front at y=-0.096, 4 mm behind the rim) ---
b.box("grille", (0.145, 0.016, 0.145), (-0.088, -0.088, 0.12), CLOTH, bevel=0.0)

# --- recessed amber dial window + dark tick bars, right half (upper) ---
b.box("dial", (0.135, 0.016, 0.055), (0.088, -0.088, 0.163), DIAL, bevel=0.0)
for i, tx in enumerate((0.052, 0.088, 0.124)):
    b.box("tick%d" % i, (0.004, 0.006, 0.022), (tx, -0.0955, 0.163), CEDAR, bevel=0.0)

# --- two chunky brass knobs, right half (lower, side by side) ---
b.cyl("knob_l", 0.023, 0.030, (0.055, -0.093, 0.085), BRASS, axis="y", verts=10)
b.cyl("knob_r", 0.023, 0.030, (0.122, -0.093, 0.085), BRASS, axis="y", verts=10)

# --- four small feet ---
for i, (fx, fy) in enumerate(((-0.145, -0.065), (0.145, -0.065), (-0.145, 0.065), (0.145, 0.065))):
    b.box("foot%d" % i, (0.045, 0.045, 0.03), (fx, fy, 0.014), CEDAR, bevel=0.0)

# --- 3-segment telescoping brass antenna, top back-right corner, tilted out(+X)/back(+Y), ball tip ---
d = (0.11, 0.20, 0.973)  # tilt direction (normalised below)
n = math.sqrt(d[0] ** 2 + d[1] ** 2 + d[2] ** 2); d = tuple(v / n for v in d)
rx, ry = -math.degrees(math.atan2(d[1], d[2])), math.degrees(math.atan2(d[0], d[2]))
seg = [(0.060, 0.009, 0.0065), (0.050, 0.006, 0.0045), (0.045, 0.0042, 0.0034)]
base = (0.145, 0.072, 0.212)  # starts inside the cabinet top for a solid overlap
at = base
for i, (L, r1, r2) in enumerate(seg):
    c = tuple(at[k] + d[k] * (L / 2.0) for k in range(3))
    b.cyl("ant%d" % i, r1, L, c, BRASS, axis="z", verts=6, r2=r2, rot=(rx, ry, 0))
    at = tuple(at[k] + d[k] * L for k in range(3))
b.sphere("ant_ball", 0.009, tuple(at[k] + d[k] * 0.004 for k in range(3)), BRASS, seg=8)

# --- back details (back face at y=+0.10) ---
# vent slot panel, upper area seen on the right in the rear view (-X)
b.box("vent_panel", (0.11, 0.008, 0.08), (-0.07, 0.102, 0.165), CEDAR, bevel=0.0)
for i in range(5):
    b.box("vent_slat%d" % i, (0.007, 0.004, 0.058), (-0.108 + i * 0.019, 0.1045, 0.165), BRASS, bevel=0.0)
# battery plate seam, lower area seen on the left in the rear view (+X)
b.box("battery_plate", (0.10, 0.006, 0.07), (0.065, 0.1015, 0.062), CEDAR, bevel=0.0)
b.box("battery_seam", (0.088, 0.005, 0.007), (0.065, 0.105, 0.062), BRASS, bevel=0.0)
# cord plug block, lower right in the rear view (-X)
b.box("cord_block", (0.038, 0.016, 0.030), (-0.133, 0.105, 0.052), BRASS, bevel=0.0)

ob = b.finish(origin=(0, 0, 0))
verify(ob, SPEC, preset="prop")
export_glb(ob, os.path.join(OUT, "ph_radio_a.glb"))
contact_sheet(ob, os.path.join(OUT, "ph_radio_a_sheet.png"))