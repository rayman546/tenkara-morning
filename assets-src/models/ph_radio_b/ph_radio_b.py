# ph_radio_b (prop). Metres. Blender forward = +Y (away from camera), up = +Z, origin at floor centre.
# FRONT (speaker grille + dial + knobs) faces -Y so in Godot it faces +Z toward the camera.
# v2 Polish pass (cloud-review fixes + textured pixel art, 2026-12-19):
#   - grille shrunk + recentred strictly inside the flat front octagon face; NO 3D ring (faint cone shadow lives in speaker_cloth.png)
#   - NO floating 3D needle/tick bars: the arch scale + ticks + red-orange needle are painted in dial_b.png
#   - continuous rectangular cedar bezel frame around the recessed dial (4 overlapping bars, no gaps)
#   - stepped/rimmed knobs: dark cedar base collar + beveled brass face (chunky protrusion, high contrast)
#   - coiled cord hangs clear of the lower-left foot; feet pulled inside the chamfers (no lower-right foot gap)
#   - single textured back panel (rear_b.png: vents upper-right + cord socket lower-left in the REAR view)
# Textures: CPU pixel art in tex/ (cedar_wood 64, speaker_cloth 64, dial_b 128x64, rear_b 128x64), Closest filtering.
import sys, os, math; sys.path.insert(0, os.path.dirname(os.environ["BK_KIT"]))
from blendkit import *

HERE = os.path.dirname(os.path.abspath(__file__))
TEX = os.path.join(HERE, "tex")
OUT = os.environ["BK_OUT"]
SPEC = dict(width=(0.34, 0.38), height=(0.33, 0.39), tris_max=2200, mats_max=6)

b = Builder("ph_radio_b")

# ---- materials: flat fallbacks replaced by packed Closest textures below ----
# warm mid-brown cedar albedo (matches ph_radio_a / tex ~(108,69,39)) so the cabinet does not collapse to charcoal
CEDAR = b.mat("cedar_wood", (0.42, 0.27, 0.15), 0.0, 0.9)
CLOTH = b.mat("speaker_cloth", (0.70, 0.62, 0.46), 0.0, 0.95)
DIAL = b.mat("dial_amber", (0.62, 0.40, 0.14), 0.0, 0.75)
BRASS = b.mat("brass_dark", (0.58, 0.43, 0.16), 0.55, 0.38)  # antique gold

def tex_apply(mat, path, rough, emit=None, emit_str=0.0):
    """Pack a CPU pixel-art texture into an existing material: ShaderNodeTexImage, Closest interpolation,
    emission optional. (No bk_tile tag: finish() would box-project over the per-part UVs we assign below.)"""
    nt = mat.node_tree; bsdf = nt.nodes["Principled BSDF"]
    bsdf.inputs["Roughness"].default_value = rough
    im = bpy.data.images.load(path); im.colorspace_settings.name = "sRGB"; im.pack()
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = im; t.interpolation = 'Closest'
    nt.links.new(t.outputs["Color"], bsdf.inputs["Base Color"])
    if emit:
        # link the IMAGE into Emission Color (never a constant RGB: that exports flat solid emission and
        # wipes out the painted gradient/needle) at a low strength for a warm backlit glow
        try:
            if "Emission Color" in bsdf.inputs: nt.links.new(t.outputs["Color"], bsdf.inputs["Emission Color"])
            if "Emission Strength" in bsdf.inputs: bsdf.inputs["Emission Strength"].default_value = emit_str
        except Exception as e:
            print("emission setup skipped:", e)

tex_apply(CEDAR, os.path.join(TEX, "cedar_wood.png"), 0.9)
tex_apply(CLOTH, os.path.join(TEX, "speaker_cloth.png"), 0.95)
tex_apply(DIAL, os.path.join(TEX, "dial_b.png"), 0.75, emit=True, emit_str=0.15)
REAR = b.mat("rear_panel", (0.42, 0.27, 0.15), 0.0, 0.9)
tex_apply(REAR, os.path.join(TEX, "rear_b.png"), 0.9)

# ---- UV helpers (mesh coords are world-baked after transform_apply) ----
def _uv_layer(ob):
    me = ob.data
    if not me.uv_layers: me.uv_layers.new(name="UVMap")
    return me.uv_layers[0]

def uv_cube_tile(ob, tile):
    """Box-project UVs at `tile` metres per repeat: clean tiling wood grain on every axis-aligned face."""
    me = ob.data; uvl = _uv_layer(ob)
    for poly in me.polygons:
        n = poly.normal
        ax = 0 if abs(n.x) >= max(abs(n.y), abs(n.z)) else (1 if abs(n.y) >= abs(n.z) else 2)
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            u, v = (co.y, co.z) if ax == 0 else ((co.x, co.z) if ax == 1 else (co.x, co.y))
            uvl.data[li].uv = (u / tile, v / tile)

def uv_fit(ob, uax, vax, flip_u=False):
    """Map the part bbox 0..1 onto the two given axes (uax/vax: 0=x,1=y,2=z) so a painted texture
    covers exactly one panel face (grille, dial, back)."""
    me = ob.data; uvl = _uv_layer(ob)
    us = [v.co[uax] for v in me.vertices]; vs = [v.co[vax] for v in me.vertices]
    lo, hi, vlo, vhi = min(us), max(us), min(vs), max(vs)
    su, sv = (hi - lo) or 1.0, (vhi - vlo) or 1.0
    for poly in me.polygons:
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co
            u = (co[uax] - lo) / su; v = (co[vax] - vlo) / sv
            uvl.data[li].uv = (1.0 - u if flip_u else u, v)

# --- cabinet: chamfered octagonal-corner prism, 0.36 x 0.19 deep x 0.196 tall, z 0.024..0.22 ---
C = 0.042
OCT = [(-0.18 + C, -0.098), (0.18 - C, -0.098), (0.18, -0.098 + C), (0.18, 0.098 - C),
       (0.18 - C, 0.098), (-0.18 + C, 0.098), (-0.18, 0.098 - C), (-0.18, -0.098 + C)]
body = b.prism("body", OCT, 0.19, CEDAR, at=(0, 0, 0.122), axis="y", bevel=0.0)

# --- speaker grille: shrunk + recentred strictly inside the flat front face (x -0.135..-0.01, z 0.070..0.175);
# faint circular cone shadow is painted in speaker_cloth.png -- no 3D ring/recess steps. ---
grille = b.box("grille", (0.125, 0.014, 0.105), (-0.0725, -0.096, 0.1225), CLOTH, bevel=0.0)

# --- recessed arch dial (right half, upper): the arch scale, ticks and needle are PAINTED in dial_b.png. ---
DARCH = [(-0.050, -0.026), (0.050, -0.026), (0.050, 0.004), (0.034, 0.018), (0.0, 0.026), (-0.034, 0.018), (-0.050, 0.004)]
dial = b.prism("dial", DARCH, 0.010, DIAL, at=(0.076, -0.092, 0.164), axis="y", bevel=0.0)
# continuous rectangular BRASS bezel frame (overlapping bars, no gaps): contrasts with the cedar cabinet
# like the warm brass frame in the reference; stands ~6 mm proud of the cabinet face
bz = -0.099
b.box("bezel_bottom", (0.120, 0.010, 0.010), (0.076, bz, 0.132), BRASS, bevel=0.0)
b.box("bezel_top", (0.120, 0.010, 0.010), (0.076, bz, 0.196), BRASS, bevel=0.0)
b.box("bezel_left", (0.010, 0.010, 0.064), (0.021, bz, 0.164), BRASS, bevel=0.0)
b.box("bezel_right", (0.010, 0.010, 0.064), (0.131, bz, 0.164), BRASS, bevel=0.0)

# --- two stepped/rimmed brass knobs (right half, lower): deep charcoal-brown collar + antique-brass face ---
KNOB_DARK = b.mat("knob_collar_dark", (0.08, 0.055, 0.04), 0.0, 0.85)  # deep charcoal-brown: sharp dark ring under the brass
for i, kx in enumerate((0.046, 0.106)):
    # dark base collar WIDER than the brass (r 0.026 vs 0.015) so a dark ring reads around the face head-on
    b.cyl("knob_base%d" % i, 0.026, 0.012, (kx, -0.0995, 0.078), KNOB_DARK, axis="y", verts=12)
    # stepped brass: cone 0.021 -> 0.015 then a 0.015 face cap, both proud of the dark base
    b.cyl("knob_step%d" % i, 0.021, 0.008, (kx, -0.1085, 0.078), BRASS, axis="y", verts=12, r2=0.015)
    b.cyl("knob_face%d" % i, 0.015, 0.008, (kx, -0.1125, 0.078), BRASS, axis="y", verts=12)

# --- four small feet, pulled inside the chamfers (closes the lower-right chamfer/foot gap) ---
for i, (fx, fy) in enumerate(((-0.118, -0.052), (0.118, -0.052), (-0.118, 0.052), (0.118, 0.052))):
    b.box("foot%d" % i, (0.040, 0.040, 0.03), (fx, fy, 0.015), CEDAR, bevel=0.0)

# --- REAR-mounted 3-segment telescoping brass antenna, upper back-left in the REAR view (world +X) ---
b.sphere("swivel_boss", 0.014, (0.145, 0.062, 0.212), BRASS, seg=8)
d = (0.10, 0.17, 0.98)
n = math.sqrt(d[0] ** 2 + d[1] ** 2 + d[2] ** 2); d = tuple(v / n for v in d)
rx, ry = -math.degrees(math.atan2(d[1], d[2])), math.degrees(math.atan2(d[0], d[2]))
seg = [(0.060, 0.0085, 0.0060), (0.050, 0.0058, 0.0042), (0.045, 0.0040, 0.0032)]
base = (0.145, 0.062, 0.212)
at = base
for i, (L, r1, r2) in enumerate(seg):
    c = tuple(at[k] + d[k] * (L / 2.0) for k in range(3))
    b.cyl("ant%d" % i, r1, L, c, BRASS, axis="z", verts=6, r2=r2, rot=(rx, ry, 0))
    at = tuple(at[k] + d[k] * L for k in range(3))
b.sphere("ant_ball", 0.008, tuple(at[k] + d[k] * 0.004 for k in range(3)), BRASS, seg=6)

# --- back: one textured panel (rear_b.png = cedar + vent slots upper-right + cord socket lower-left in the
# REAR view). Socket is painted; the 3D cord coil hangs below it clear of the lower-left foot (world +X, x=0.085). ---
rear = b.box("back_panel", (0.270, 0.006, 0.180), (0, 0.0965, 0.1225), REAR, bevel=0.0)
b.box("cord_stub", (0.007, 0.022, 0.007), (0.085, 0.109, 0.078), KNOB_DARK, bevel=0.0)
# coiled cord in dark rubber (KNOB_DARK): 7 loops arcing from the socket at x=0.085, z=0.072 down and
# across toward x=0.02, z=0.048 (clear of the lower-left foot), each ring perpendicular to the path
from mathutils import Vector


def coil_ring(name, c, d):
    ro = b.ring(name, 0.0085, 0.0032, c, KNOB_DARK, axis="z", seg=10)
    q = Vector(d).normalized().to_track_quat('Z', 'Y')  # torus axis (local Z) along the path direction
    cv = Vector(c)
    ro.location = cv - q.to_matrix() @ cv  # rotate in place about the ring centre (origin baked at 0)
    ro.rotation_euler = q.to_euler()
    bpy.context.view_layer.objects.active = ro
    for o in bpy.context.selected_objects: o.select_set(False)
    ro.select_set(True)
    bpy.ops.object.transform_apply(location=True, rotation=True)


for i in range(7):
    t = i / 6.0
    cx = 0.085 - 0.065 * t
    cz = 0.072 - 0.024 * t - 0.005 * math.sin(math.pi * t)  # slight hanging sag
    dz = -0.024 - 0.005 * math.pi * math.cos(math.pi * t)
    coil_ring("coil%d" % i, (cx, 0.110, cz), (-0.065, 0.0, dz))
b.cyl("cord_tail", 0.0040, 0.020, (0.010, 0.110, 0.044), KNOB_DARK, axis="x", verts=8)  # plug tail, points toward rear-view right (-X)

# ---- UVs: painted 0..1 fits for the three panels, tiled cedar elsewhere ----
uv_fit(grille, 0, 2)                       # front (-Y): u = +x, v = +z
uv_fit(dial, 0, 2)                         # arch face, bbox 0..1
uv_fit(rear, 0, 2, flip_u=True)            # back (+Y): image right = world -X (rear-view orientation)
for ob in b.parts:
    if ob not in (grille, dial, rear):
        uv_cube_tile(ob, 0.35)

ob = b.finish(origin=(0, 0, 0))
verify(ob, SPEC, preset="prop")
export_glb(ob, os.path.join(OUT, "ph_radio_b.glb"))
contact_sheet(ob, os.path.join(OUT, "ph_radio_b_sheet.png"))