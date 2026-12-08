# blender -b -P angler_rig.py -- <outdir> [anim ...]   -> raw ids/light passes per anim/view/frame (flat ids + studio light), 64px cell x4
import bpy, bmesh, sys, os, math
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from mathutils import Vector, Matrix
import build_angler as B
R = math.radians
DZ = 0.855      # the game_engine rig is built around the pelvis: lift it onto the mesh (measured from ankle/elbow/wrist weight centroids)
IDC = {"skin":(1,0,0),"hair":(0,1,0),"hat":(0,0,1),"shirt":(1,1,0),"vest":(0,1,1),"pants":(1,0,1),"boots":(.5,.5,.5),"rod":(1,.5,0),"band":(1,.5,.5)}
def idmat(k):
    m = bpy.data.materials.new("id_"+k); m.diffuse_color = (*IDC[k],1); return m
def make_angler():
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)
    h = B.HS.create_human(mask_helpers=True, detailed_helpers=False, extra_vertex_groups=True, feet_on_ground=True, scale=0.1)
    rig = B.HS.add_builtin_rig(h, "game_engine")
    bpy.context.view_layer.objects.active = rig; bpy.ops.object.mode_set(mode="EDIT")      # shift the BONES (not the object: the meshes are its children)
    for eb in rig.data.edit_bones: eb.head.z += DZ; eb.tail.z += DZ
    bpy.ops.object.mode_set(mode="OBJECT"); rig["dz"] = 0.0; bpy.context.view_layer.update()
    for kind, name in (("clothes","cortu_cargo_pants"),("clothes","culturalibre_male_boots"),("clothes","toigo_fisherman_sweater"),("hair","short02")):
        B.HS.add_mhclo_asset(B.mhclo(kind, name), h, asset_type="Hair" if kind == "hair" else "Clothes", subdiv_levels=0, material_type="MAKESKIN",
                             set_up_rigging=True, interpolate_weights=True, import_subrig=False, import_weights=True)
    parts = {o.name.split(".",1)[1]: o for o in bpy.data.objects if o.type == "MESH" and o.name.startswith("Human.")}
    named = {"skin": h, "pants": parts["cortu_cargo_pants"], "boots": parts["culturalibre_male_boots"], "shirt": parts["toigo_fisherman_sweater"], "hair": parts["short02"]}
    # vest: copy of the sweater with the sleeves, hem, neck and a front slit cut away, pushed outward
    sh = named["shirt"]; v = sh.copy(); v.data = sh.data.copy(); v.name = "vest"; bpy.context.scene.collection.objects.link(v)
    bm = bmesh.new(); bm.from_mesh(v.data); bm.faces.ensure_lookup_table()
    kill = [f for f in bm.faces if abs(f.calc_center_median().x) > 0.19 or f.calc_center_median().z < 0.95 or f.calc_center_median().z > 1.40 or (abs(f.calc_center_median().x) < 0.018 and f.calc_center_median().y < 0 and f.calc_center_median().z < 1.36)]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bm.normal_update()
    for vt in bm.verts: vt.co += vt.normal * 0.014
    bm.to_mesh(v.data); bm.free(); named["vest"] = v
    # straw hat: brim + crown + band, bone-parented to the head
    head_top = max((h.matrix_world @ Vector(c)).z for c in h.bound_box)
    hat = []
    def cyl(name, r, depth, z, mat):
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=r, depth=depth, location=(0,-0.005,z)); o = bpy.context.object; o.name = name; hat.append((o, mat)); return o
    cyl("brim", 0.20, 0.008, head_top - 0.20, "hat"); cyl("crown", 0.098, 0.085, head_top - 0.16, "hat"); cyl("band", 0.1, 0.022, head_top - 0.19, "band")
    for o, mat in hat:
        o.parent = rig; o.parent_type = "BONE"; o.parent_bone = "head"; o.matrix_parent_inverse = (rig.matrix_world @ rig.data.bones["head"].matrix_local).inverted(); named[o.name] = o; o.data.materials.append(idmat(mat))
    # rod: thin cylinder, positioned by hand each frame
    bpy.ops.mesh.primitive_cylinder_add(vertices=8, radius=0.011, depth=1.0); rod = bpy.context.object; rod.name = "rod"; rod.parent = rig; named["rod"] = rod; rod.data.materials.append(idmat("rod"))
    for k, o in named.items():
        if k in ("brim","crown","band","rod"): continue
        o.data.materials.clear(); o.data.materials.append(idmat(k))
    return h, rig, named
def update(): bpy.context.view_layer.update()
def aim(rig, bone, target, lock_head=True):
    """rotate pose bone about its head so its y axis points along `target` (world/armature space)."""
    update(); pb = rig.pose.bones[bone]; m = pb.matrix.copy(); cur = (m.to_3x3() @ Vector((0,1,0))).normalized()
    rot = cur.rotation_difference(Vector(target).normalized()).to_matrix().to_4x4(); head = m.translation.copy(); T = Matrix.Translation(head)
    pb.matrix = T @ rot @ T.inverted() @ m; update()
def sag(angle, out=0.0, up=False):
    """direction in the sagittal plane: angle from straight-down, forward (-y) positive; out = sideways lean."""
    return Vector((out, -math.sin(R(angle)), -math.cos(R(angle))))
def pose_rest(rig):
    for pb in rig.pose.bones: pb.rotation_mode = "QUATERNION"; pb.rotation_quaternion = (1,0,0,0); pb.location = (0,0,0)
    update()
SIDE = {"L": 1, "R": -1}
def set_leg(rig, s, thigh, knee, foot_flat=True):
    aim(rig, f"thigh_{s.lower()}", sag(thigh, 0.03*SIDE[s])); aim(rig, f"calf_{s.lower()}", sag(thigh - knee, 0.02*SIDE[s]))
    pass
def set_arm(rig, s, upper, fore, out=0.12):
    aim(rig, f"upperarm_{s.lower()}", sag(upper, out*SIDE[s]*-1 if False else out*(1 if s=="L" else -1)))
    aim(rig, f"lowerarm_{s.lower()}", sag(fore, out*0.5*(1 if s=="L" else -1)))
def place_rod(rig, rod, tilt, length=1.5):
    update(); hand = rig.pose.bones["hand_r"].head.copy()
    d = Vector((0, -math.sin(R(tilt)), math.cos(R(tilt)))); center = hand + d * (length*0.5 - 0.12)
    rod.matrix_basis = Matrix.Translation(center) @ Vector((0,0,1)).rotation_difference(d).to_matrix().to_4x4() @ Matrix.Diagonal((1,1,length,1))
def pose_anim(rig, rod, anim, f):
    pose_rest(rig)
    if anim in ("walk","run"):
        t = 2*math.pi*f/6; run = anim == "run"; amp = 38 if run else 24; kneeamp = 70 if run else 30
        for s_, off in (("L", 0.0), ("R", math.pi)):
            tl = t + off; set_leg(rig, s_, amp*math.sin(tl), 6 + kneeamp*max(0.0, math.cos(tl)))
        a = math.sin(t)
        set_arm(rig, "L", -ph_arm(a, run), 20 + (30 if run else 0))
        set_arm(rig, "R", 28 if not run else 40, 95 if not run else 100)
        rod_tilt = 55
    else:
        CAST = [(35,150,60),(48,168,30),(58,176,0),(48,150,38),(30,104,60),(40,150,28),(58,176,0),(46,148,42),(30,100,60),(30,100,62),(26,92,78),(30,100,60)]
        ua, fa, rod_tilt = CAST[f]
        for s in "LR": set_leg(rig, s, 4 if s == "L" else -4, 3)
        set_arm(rig, "R", ua, fa, out=-0.05); set_arm(rig, "L", 12, 32)
    place_rod(rig, rod, rod_tilt)
def ph_arm(a, run): return a * (44 if run else 26)
def ground(rig, objs):
    dg = bpy.context.evaluated_depsgraph_get(); low = 9
    for o in (objs["boots"],):
        e = o.evaluated_get(dg); me = e.to_mesh(); low = min(low, min((o.matrix_world @ v.co).z for v in me.vertices)); e.to_mesh_clear()
    rig.location.z = rig["dz"] - low
if __name__ == "__main__":
    a = sys.argv[sys.argv.index("--")+1:]; out = a[0]; anims = a[1:] or ["walk"]; os.makedirs(out, exist_ok=True)
    h, rig, objs = make_angler(); sc = bpy.context.scene
    CELL = 64; K = 4; sc.render.resolution_x = sc.render.resolution_y = CELL*K; sc.render.film_transparent = True
    sc.render.engine = "BLENDER_WORKBENCH"; sc.display.render_aa = "OFF"; sc.view_settings.view_transform = "Standard"; sh = sc.display.shading; sh.show_object_outline = False
    cd = bpy.data.cameras.new("c"); cd.type = "ORTHO"; cd.ortho_scale = 2.0; cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
    el = R(14); tgt = Vector((0, 0, 0.875)); cam.location = tgt + Vector((0, -10*math.cos(el), 10*math.sin(el))); cam.rotation_euler = (R(90)-el, 0, 0)
    NFR = {"walk": 6, "run": 6, "cast": 12}
    for anim in anims:
        for dn, yaw in (("front", 0), ("back", 180), ("side", -90)):
            for f in range(NFR[anim]):
                rig.rotation_euler = (0,0,0); rig.location = (0,0,rig["dz"]); pose_anim(rig, objs["rod"], anim, f); ground(rig, objs); rig.rotation_euler.z = R(yaw)
                if "side" == dn: rig.location.x = 0
                for pas in ("ids", "light"):
                    if pas == "ids": sh.light = "FLAT"; sh.color_type = "MATERIAL"
                    else: sh.light = "STUDIO"; sh.color_type = "SINGLE"; sh.single_color = (1,1,1)
                    sc.render.filepath = f"{out}/{pas}_{anim}_{dn}_{f}.png"; bpy.ops.render.render(write_still=True)
