# blender -b -P character_rig.py -- <spec.json> <rawdir>      (NOT --factory-startup: the MPFB extension must load)
# Builds the character from the spec (MPFB human + game_engine rig + vest + hat + rod/net), poses every requested animation by aiming bones,
# renders 64x64 cells x4 as two passes per frame (flat material ids + studio light) for paint.py. Views: front, back, side.
import bpy, bmesh, sys, os, math, json
from importlib import import_module
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import spec as SP
R = math.radians
M = "bl_ext.user_default.mpfb"
HS = import_module(M + ".services.humanservice").HumanService
DZ = 0.855      # the game_engine rig is built around the pelvis, ~0.855 m too low for the mesh (measured from ankle/elbow/wrist weight centroids)
IDC = {"skin": (1, 0, 0), "hair": (0, 1, 0), "hat": (0, 0, 1), "shirt": (1, 1, 0), "vest": (0, 1, 1), "pants": (1, 0, 1), "boots": (.5, .5, .5), "rod": (1, .5, 0), "band": (1, .5, .5), "net": (.5, 1, 1)}
L1, L2 = 0.40, 0.41      # thigh / calf length (rig units = metres)

def mhclo(kind, name):
    d = os.path.join(SP.MPFB_DATA, kind, name); return os.path.join(d, [f for f in os.listdir(d) if f.endswith(".mhclo")][0])
def idmat(k):
    m = bpy.data.materials.new("id_" + k); m.diffuse_color = (*IDC[k], 1); return m
def update(): bpy.context.view_layer.update()

def make_character(spec):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    h = HS.create_human(mask_helpers=True, detailed_helpers=False, extra_vertex_groups=True, feet_on_ground=True, scale=0.1)
    rig = HS.add_builtin_rig(h, "game_engine")
    bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")       # shift the BONES, not the object (the meshes are its children)
    for eb in rig.data.edit_bones: eb.head.z += DZ; eb.tail.z += DZ
    bpy.ops.object.mode_set(mode="OBJECT"); update()
    A = spec["assets"]
    for kind, name in (("clothes", A["pants"]), ("clothes", A["boots"]), ("clothes", A["shirt"]), ("hair", A["hair"])):
        HS.add_mhclo_asset(mhclo(kind, name), h, asset_type="Hair" if kind == "hair" else "Clothes", subdiv_levels=0, material_type="MAKESKIN",
                           set_up_rigging=True, interpolate_weights=True, import_subrig=False, import_weights=True)
    parts = {o.name.split(".", 1)[1]: o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Human.")}
    named = {"skin": h, "pants": parts[A["pants"]], "boots": parts[A["boots"]], "shirt": parts[A["shirt"]], "hair": parts[A["hair"]]}
    if spec["vest"]:      # copy of the shirt with sleeves, hem, neck and a front slit cut away, pushed outward
        sh = named["shirt"]; v = sh.copy(); v.data = sh.data.copy(); v.name = "vest"; bpy.context.scene.collection.objects.link(v)
        bm = bmesh.new(); bm.from_mesh(v.data); bm.faces.ensure_lookup_table()
        kill = []
        for f in bm.faces:
            c = f.calc_center_median()
            if abs(c.x) > 0.19 or c.z < 0.95 or c.z > 1.40 or (abs(c.x) < 0.018 and c.y < 0 and c.z < 1.36): kill.append(f)
        bmesh.ops.delete(bm, geom=kill, context="FACES"); bm.normal_update()
        for vt in bm.verts: vt.co += vt.normal * 0.014
        bm.to_mesh(v.data); bm.free(); named["vest"] = v
    head_top = max((h.matrix_world @ Vector(c)).z for c in h.bound_box)
    hat = []
    def cyl(name, r, depth, z, mat, sq=1.0):
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=r, depth=depth, location=(0, -0.005, z)); o = bpy.context.object; o.name = name; o.scale.y = sq; hat.append((o, mat))
    if spec["hat"] == "straw": cyl("brim", 0.20, 0.008, head_top - 0.20, "hat"); cyl("crown", 0.098, 0.085, head_top - 0.16, "hat"); cyl("band", 0.1, 0.022, head_top - 0.19, "band")
    elif spec["hat"] == "cap": cyl("crown", 0.098, 0.06, head_top - 0.14, "hat"); cyl("brim", 0.11, 0.008, head_top - 0.175, "hat", 1.3); cyl("band", 0.1, 0.015, head_top - 0.175, "band")
    elif spec["hat"] == "beanie": cyl("crown", 0.1, 0.11, head_top - 0.12, "hat"); cyl("band", 0.104, 0.03, head_top - 0.175, "band")
    for o, mat in hat:
        o.parent = rig; o.parent_type = "BONE"; o.parent_bone = "head"; o.matrix_parent_inverse = (rig.matrix_world @ rig.data.bones["head"].matrix_local).inverted(); o.data.materials.append(idmat(mat)); named[o.name] = o
    def prop(name, kind, mat, **kw):
        getattr(bpy.ops.mesh, kind)(**kw); o = bpy.context.object; o.name = name; o.parent = rig; o.data.materials.append(idmat(mat)); named[name] = o; return o
    prop("rod", "primitive_cylinder_add", "rod", vertices=8, radius=0.017, depth=1.0)
    prop("net_handle", "primitive_cylinder_add", "net", vertices=8, radius=0.02, depth=1.0)
    prop("net_ring", "primitive_torus_add", "net", major_radius=0.15, minor_radius=0.02, major_segments=20, minor_segments=6)
    for k, o in named.items():
        if k in ("skin", "pants", "boots", "shirt", "hair", "vest"): o.data.materials.clear(); o.data.materials.append(idmat(k))
    h.scale = (spec["scale"],) * 3
    rig.scale = (spec["scale"],) * 3
    return h, rig, named

def aim(rig, bone, target):
    """rotate pose bone about its head so its y axis points along target (armature space)."""
    update(); pb = rig.pose.bones[bone]; m = pb.matrix.copy(); cur = (m.to_3x3() @ Vector((0, 1, 0))).normalized()
    rot = cur.rotation_difference(Vector(target).normalized()).to_matrix().to_4x4(); T = Matrix.Translation(m.translation.copy())
    pb.matrix = T @ rot @ T.inverted() @ m; update()
def sag(angle, out=0.0): return Vector((out, -math.sin(R(angle)), -math.cos(R(angle))))       # from straight down, forward (-y) positive
def up(angle): return Vector((0, -math.sin(R(angle)), math.cos(R(angle))))                    # from straight up, forward positive
def pose_rest(rig):
    for pb in rig.pose.bones: pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = (1, 0, 0, 0); pb.location = (0, 0, 0)
    update()
def lean(rig, a):
    if not a: return
    for i, b in enumerate(("spine_01", "spine_02", "spine_03")): aim(rig, b, up(a * (i + 1) / 3))
    aim(rig, "neck_01", up(a * 0.35)); aim(rig, "head", up(a * 0.1))
def crouch(rig, thigh, knee):
    """lower+shift the pelvis so the feet stay under the body when the legs fold."""
    t, c = R(thigh), R(thigh - knee); d = (L1 + L2) - (L1 * math.cos(t) + L2 * math.cos(c)); x = L1 * math.sin(t) + L2 * math.sin(c)
    pb = rig.pose.bones["pelvis"]; m = pb.matrix.copy(); m.translation += Vector((0, -x, -d)); pb.matrix = m; update()
def leg(rig, s, thigh, knee):
    aim(rig, f"thigh_{s}", sag(thigh, 0.03 * (1 if s == "l" else -1))); aim(rig, f"calf_{s}", sag(thigh - knee, 0.02 * (1 if s == "l" else -1)))
def arm(rig, s, upper, fore, out=0.12):
    k = 1 if s == "l" else -1; aim(rig, f"upperarm_{s}", sag(upper, out * k)); aim(rig, f"lowerarm_{s}", sag(fore, out * 0.5 * k))
def place(rig, obj, bone, tilt, length, offset=0.12, axis_scale=None):
    update(); hand = rig.pose.bones[bone].head.copy(); d = Vector((0, -math.sin(R(tilt)), math.cos(R(tilt)))); center = hand + d * (length * 0.5 - offset)
    obj.matrix_basis = Matrix.Translation(center) @ Vector((0, 0, 1)).rotation_difference(d).to_matrix().to_4x4() @ Matrix.Diagonal((1, 1, length, 1)); return hand, d

CAST = [(35, 150, 60), (48, 168, 30), (58, 176, 0), (48, 150, 38), (30, 104, 60), (40, 150, 28), (58, 176, 0), (46, 148, 42), (30, 100, 60), (30, 100, 62), (26, 92, 78), (30, 100, 60)]
HOOK = [(30, 100, 60), (44, 150, 20), (52, 172, -10), (46, 152, 8)]
NET = [  # (thigh, knee, lean, Larm upper, Larm fore, net tilt)
    (10, 12, 5, 25, 60, 110), (28, 45, 14, 35, 85, 125), (38, 62, 22, 45, 95, 140), (38, 62, 22, 45, 95, 140), (24, 38, 14, 30, 100, 105), (10, 12, 5, 20, 95, 80)]
def pose_anim(rig, objs, anim, f):
    pose_rest(rig); n = SP.ANIMS[anim][0]; t = 2 * math.pi * f / n; s = math.sin(t); rod = 55; net_tilt = None
    if anim in ("walk", "run", "wade"):
        run = anim == "run"; amp, kn, ar = {"walk": (24, 30, 26), "run": (38, 70, 44), "wade": (16, 52, 10)}[anim]
        if run or anim == "wade": lean(rig, 8 if run else 5)
        for sd, off in (("l", 0.0), ("r", math.pi)): tl = t + off; leg(rig, sd, amp * math.sin(tl), 6 + kn * max(0.0, math.cos(tl)))
        arm(rig, "l", -s * ar, 20 + (30 if run else 0))
        if objs["_spec"]["props"]["rod"]: arm(rig, "r", 40 if run else 28, 100 if run else 95)
        else: arm(rig, "r", s * ar, 20 + (30 if run else 0))                       # no rod: both arms swing
        rod = 70 if run else 55
    elif anim == "idle":
        for sd, a in (("l", 3), ("r", -3)): leg(rig, sd, a, 3)
        b = math.sin(t) * 2; arm(rig, "l", 10 + b, 26); rod = 52
        if objs["_spec"]["props"]["rod"]: arm(rig, "r", 28 + b, 96)
        else: arm(rig, "r", 10 + b, 26)
        pb = rig.pose.bones["pelvis"]; m = pb.matrix.copy(); m.translation.z += math.sin(t) * 0.006; pb.matrix = m; update()
    elif anim == "cast":
        ua, fa, rod = CAST[f]; leg(rig, "l", 4, 3); leg(rig, "r", -4, 3); arm(rig, "r", ua, fa, -0.05); arm(rig, "l", 12, 32)
    elif anim == "hookset":
        ua, fa, rod = HOOK[f]; lean(rig, -6 if f else 0); leg(rig, "l", 6, 4); leg(rig, "r", -8, 4); arm(rig, "r", ua, fa, -0.05); arm(rig, "l", 10 - 20 * min(f, 2) / 2, 60)
    elif anim == "fight":
        p = (1 + s) / 2; lean(rig, -8); crouch(rig, 12, 14); leg(rig, "l", 14, 14); leg(rig, "r", -10, 14)
        arm(rig, "r", 38, 150, -0.05); arm(rig, "l", 50 - 40 * p, 75 + 75 * p); rod = 22 + 8 * s
    elif anim == "net":
        th, kn, ln, lu, lf, net_tilt = NET[f]; lean(rig, ln); crouch(rig, th, kn); leg(rig, "l", th, kn); leg(rig, "r", th - 6, kn); arm(rig, "r", 22, 100, -0.05); arm(rig, "l", lu, lf); rod = 25
    objs["rod"].hide_render = not objs["_spec"]["props"]["rod"]; objs["rod"].hide_viewport = objs["rod"].hide_render
    if not objs["rod"].hide_render: place(rig, objs["rod"], "hand_r", rod, 1.5)
    show_net = anim == "net" and objs["_spec"]["props"]["net"] and net_tilt is not None
    for k in ("net_handle", "net_ring"): objs[k].hide_render = not show_net; objs[k].hide_viewport = not show_net
    if show_net:
        hand, d = place(rig, objs["net_handle"], "hand_l", net_tilt, 0.55, 0.05)
        ring = hand + d * 0.7; n = d.cross(Vector((1, 0, 0))).normalized()
        objs["net_ring"].matrix_basis = Matrix.Translation(ring) @ Vector((0, 0, 1)).rotation_difference(n).to_matrix().to_4x4()

def ground(rig, objs):
    dg = bpy.context.evaluated_depsgraph_get(); b = objs["boots"]; e = b.evaluated_get(dg); me = e.to_mesh()
    low = min((b.matrix_world @ v.co).z for v in me.vertices); e.to_mesh_clear(); rig.location.z -= low; update()

if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--") + 1:]; spec = json.load(open(a[0])); out = a[1]; os.makedirs(out, exist_ok=True)
    spec, errs = SP.validate(spec)
    if errs: print("SPEC_ERRORS", errs); sys.exit(3)
    h, rig, objs = make_character(spec); objs["_spec"] = spec; sc = bpy.context.scene
    CELL, K = 64, 4; sc.render.resolution_x = sc.render.resolution_y = CELL * K; sc.render.film_transparent = True
    sc.render.engine = "BLENDER_WORKBENCH"; sc.display.render_aa = "OFF"; sc.view_settings.view_transform = "Standard"; sh = sc.display.shading; sh.show_object_outline = False
    cd = bpy.data.cameras.new("c"); cd.type = "ORTHO"; cd.ortho_scale = 2.0; cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
    el = R(14); tgt = Vector((0, 0, 0.875)); cam.location = tgt + Vector((0, -10 * math.cos(el), 10 * math.sin(el))); cam.rotation_euler = (R(90) - el, 0, 0)
    from bpy_extras.object_utils import world_to_camera_view
    hands = {}   # right-hand (rod hand) position per frame, in sprite metres from the feet anchor: x = screen right, y = up
    for anim in spec["anims"]:
        hands[anim] = {}
        for dn, yaw in (("front", 0), ("back", 180), ("side", -90)):
            hands[anim][dn] = []
            for f in range(SP.ANIMS[anim][0]):
                rig.rotation_euler = (0, 0, 0); rig.location = (0, 0, 0); pose_anim(rig, objs, anim, f); ground(rig, objs); rig.rotation_euler.z = R(yaw)
                bpy.context.view_layer.update(); pb = rig.pose.bones["hand_r"]
                co = world_to_camera_view(sc, cam, rig.matrix_world @ ((pb.head + pb.tail) / 2))
                hands[anim][dn].append([round((co.x * CELL - 32) / 32, 4), round((62 - (1 - co.y) * CELL) / 32, 4)])
                for pas in ("ids", "light"):
                    if pas == "ids": sh.light = "FLAT"; sh.color_type = "MATERIAL"
                    else: sh.light = "STUDIO"; sh.color_type = "SINGLE"; sh.single_color = (1, 1, 1)
                    sc.render.filepath = f"{out}/{pas}_{anim}_{dn}_{f}.png"; bpy.ops.render.render(write_still=True)
    json.dump(hands, open(f"{out}/hands.json", "w"))
    print("RIG_DONE", len(spec["anims"]))
