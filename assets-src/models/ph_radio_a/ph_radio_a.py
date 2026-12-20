# ph_radio_a v2 (Polish pass). Metres. Blender forward = +Y (away from camera), up = +Z, origin at floor centre.
# FRONT (speaker grille + dial + knobs) faces -Y so in Godot it faces +Z toward the camera.
# v2 changes over v1 (Topher rejected v1 as too flat/blocky): pixel-art textures (make_tex.py -> tex/),
# Closest interpolation, per-face 0..1 UVs on grille/dial/rear panel + tiled cedar on the cabinet,
# chamfered cabinet edges (bevel 0.008), stepped brass knobs (dark collar + brighter beveled face),
# 3-segment stepped antenna + ball tip (kept from v1), folded cord loop below the rear socket.
# Budget: <= 2200 tris, <= 6 materials.
import sys, os, math; sys.path.insert(0, os.path.dirname(os.environ["BK_KIT"]))
from blendkit import *
import bpy, bmesh
OUT = os.environ["BK_OUT"]
TEX = os.path.join(os.path.dirname(os.path.abspath(__file__)), "tex")
# width X 0.34..0.38, total height Z (cabinet 0.22 + antenna to ~0.37), depth ~0.20 + antenna tilt + cord loop.
SPEC = dict(width=(0.34, 0.38), height=(0.33, 0.39), tris_max=2200, mats_max=6)

b = Builder("ph_radio_a")


def tex_mat(name, png, rough=0.9, metal=0.0, emit=None):
    """Material with a packed pixel-art image on Base Color, Closest filtering (crisp pixels)."""
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; bsdf = nt.nodes["Principled BSDF"]
    im = bpy.data.images.load(os.path.join(TEX, png)); im.colorspace_settings.name = "sRGB"; im.pack()
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = im; t.interpolation = "Closest"
    nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if emit:
        bsdf.inputs["Emission Color"].default_value = (*emit, 1)
        bsdf.inputs["Emission Strength"].default_value = 0.35
    m.diffuse_color = (0.3, 0.2, 0.1, 1); b.mats[name] = m
    return m


CEDAR = tex_mat("cedar_wood", "cedar_wood.png", 0.9)
CLOTH = tex_mat("speaker_cloth", "speaker_cloth.png", 0.95)
DIAL = tex_mat("dial_amber", "dial_a.png", 0.9, emit=(0.62, 0.40, 0.14))
REAR = tex_mat("rear_panel", "rear_a.png", 0.9)
BRASS = b.mat("brass", (0.44, 0.34, 0.15), 0.45, 0.5)          # knobs + antenna
CORD = b.mat("cord_dark", (0.05, 0.05, 0.05), 0.0, 0.9)        # dark rubber cord loop

# --- cabinet body (front skin replaced by the frame rim below; y -0.084..0.10) ---
body = b.box("body", (0.356, 0.184, 0.20), (0, 0.008, 0.12), CEDAR, bevel=0.008)

# --- front frame rim (beveled border around the front opening; front face at y=-0.10) ---
rim_top = b.box("rim_top", (0.36, 0.022, 0.016), (0, -0.089, 0.212), CEDAR, bevel=0.004)
rim_bottom = b.box("rim_bottom", (0.36, 0.022, 0.018), (0, -0.089, 0.029), CEDAR, bevel=0.004)
rim_left = b.box("rim_left", (0.016, 0.022, 0.168), (-0.172, -0.089, 0.1215), CEDAR, bevel=0.004)
rim_right = b.box("rim_right", (0.016, 0.022, 0.168), (0.172, -0.089, 0.1215), CEDAR, bevel=0.004)

# --- recessed speaker grille, left half (front at y=-0.096, 4 mm behind the rim) ---
grille = b.box("grille", (0.145, 0.016, 0.145), (-0.088, -0.088, 0.12), CLOTH, bevel=0.0)

# --- recessed amber dial window, right half upper (ticks/needle live in dial_a.png now;
# box aspect 0.135 x 0.0675 = 2:1 matches the 128x64 texture so pixels stay square) ---
dial = b.box("dial", (0.135, 0.016, 0.0675), (0.088, -0.088, 0.1625), DIAL, bevel=0.0)

# --- two stepped brass knobs, right half lower (dark base collar + beveled stepped face) ---
for name, kx in (("knob_l", 0.055), ("knob_r", 0.122)):
    b.cyl(name + "_collar", 0.0235, 0.014, (kx, -0.090, 0.085), BRASS, axis="y", verts=10)
    b.cyl(name + "_face", 0.0185, 0.030, (kx, -0.098, 0.085), BRASS, axis="y", verts=10, bevel=0.0022)

# --- four small feet ---
for i, (fx, fy) in enumerate(((-0.145, -0.065), (0.145, -0.065), (-0.145, 0.065), (0.145, 0.065))):
    b.box("foot%d" % i, (0.045, 0.045, 0.03), (fx, fy, 0.014), CEDAR, bevel=0.0)

# --- 3-segment stepped telescoping brass antenna, top back-right corner, tilted out(+X)/back(+Y), ball tip ---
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

# --- back: one textured panel (vents/battery/socket painted in rear_a.png, seen as-is from the rear) ---
rear = b.box("rear_panel", (0.34, 0.006, 0.19), (0, 0.101, 0.12), REAR, bevel=0.0)
# --- short folded cord loop, dark rubber, laid flat-ish and hanging BELOW the rear socket
# (socket graphic z 0.049..0.102; loop z 0.031..0.041 clears feet tops (0.03) and the floor) ---
b.ring("cord_loop", 0.021, 0.005, (-0.105, 0.108, 0.036), CORD, axis="z", seg=12)
b.ring("cord_loop2", 0.019, 0.005, (-0.101, 0.111, 0.0335), CORD, axis="z", seg=12)


# --- per-part UVs (finish() leaves them alone unless a material has bk_tile) ---
def _uv(part, mode, tile=0.20, umirror=False, vflip=False):
    """mode 'full': each face normalised 0..1 over the part box (panels); 'tile': box projection in metres
    (cedar repeats every `tile` m). umirror/vflip flip the mapping to fix orientation."""
    bm = bmesh.new(); bm.from_mesh(part.data); uv = bm.loops.layers.uv.verify()
    xs = [v.co.x for v in bm.verts]; ys = [v.co.y for v in bm.verts]; zs = [v.co.z for v in bm.verts]
    span = {"x": max(xs) - min(xs) or 1, "y": max(ys) - min(ys) or 1, "z": max(zs) - min(zs) or 1}
    lo = {"x": min(xs), "y": min(ys), "z": min(zs)}
    axes = "xyz"
    for f in bm.faces:
        ax = max(range(3), key=lambda i: abs(f.normal[i]))
        ua, va = ((1, 2), (0, 2), (0, 1))[ax]  # projection axes for (u, v)
        for lp in f.loops:
            c = lp.vert.co
            if mode == "full":
                uu = (getattr(c, axes[ua]) - lo[axes[ua]]) / span[axes[ua]]
                vv = (getattr(c, axes[va]) - lo[axes[va]]) / span[axes[va]]
            else:
                uu = getattr(c, axes[ua]) / tile
                vv = getattr(c, axes[va]) / tile
            if umirror:
                uu = 1.0 - uu
            if vflip:
                vv = 1.0 - vv
            lp[uv].uv = (uu, vv)
    bm.to_mesh(part.data); bm.free()


TILED = [body, rim_top, rim_bottom, rim_left, rim_right] + \
        [p for p in b.parts if p.name.startswith("foot")]
for p in TILED:
    _uv(p, "tile")
_uv(grille, "full")
_uv(dial, "full")
_uv(rear, "full", umirror=True)

ob = b.finish(origin=(0, 0, 0))
verify(ob, SPEC, preset="prop")
export_glb(ob, os.path.join(OUT, "ph_radio_a.glb"))
contact_sheet(ob, os.path.join(OUT, "ph_radio_a_sheet.png"))