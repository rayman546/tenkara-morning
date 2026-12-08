# Day-one sprite test, route A: a posed blocky angler rendered side-on in Workbench (flat colours), 4 walk poses -> RGBA PNGs.
import bpy, math, os, sys
OUT = os.environ.get("BW_OUT", "blender_raw")
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
def mat(name, rgb):
    m = bpy.data.materials.new(name); m.diffuse_color = (*rgb, 1); return m
SKIN, VEST, PANTS, BOOT, HAT, SHIRT, ROD = (mat(n, c) for n, c in [("skin",(0.85,0.66,0.5)),("vest",(0.28,0.33,0.2)),("pants",(0.36,0.38,0.24)),("boot",(0.28,0.17,0.1)),("hat",(0.78,0.62,0.32)),("shirt",(0.85,0.82,0.7)),("rod",(0.45,0.3,0.12))])
def put(obj, m, parent=None, loc=(0,0,0), rot=(0,0,0), scale=(1,1,1)):
    obj.data.materials.append(m); obj.location = loc; obj.rotation_euler = rot; obj.scale = scale
    if parent: obj.parent = parent
    return obj
def cyl(r, h, m, **k):
    bpy.ops.mesh.primitive_cylinder_add(radius=r, depth=h, vertices=10); return put(bpy.context.object, m, **k)
def box(sx, sy, sz, m, **k):
    bpy.ops.mesh.primitive_cube_add(size=1); return put(bpy.context.object, m, scale=(sx, sy, sz), **k)
def ball(r, m, **k):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=r, segments=12, ring_count=8); return put(bpy.context.object, m, **k)
def pivot(loc, parent=None):
    e = bpy.data.objects.new("pv", None); bpy.context.collection.objects.link(e); e.location = loc
    if parent: e.parent = parent
    return e
root = pivot((0,0,0))
# facing +Y; camera looks along -X so +Y is screen-right
bpy.ops.object.empty_add(); 
torso = box(0.34, 0.22, 0.56, VEST, parent=root, loc=(0,0,1.2)); shirt = box(0.30, 0.20, 0.10, SHIRT, parent=root, loc=(0,0,1.5))
head = ball(0.11, SKIN, parent=root, loc=(0,0.01,1.66), scale=(0.9,1,1.1))
brim = cyl(0.23, 0.02, HAT, parent=root, loc=(0,0.01,1.74)); crown = cyl(0.12, 0.10, HAT, parent=root, loc=(0,0.01,1.79))
hips = [pivot((0.0,0,0.92), root) for _ in range(2)]; legs = []
for hp in hips:
    cyl(0.075, 0.8, PANTS, parent=hp, loc=(0,0,-0.4)); box(0.12, 0.26, 0.10, BOOT, parent=hp, loc=(0,0.06,-0.85))
shoulders = [pivot((0.0,0,1.42), root) for _ in range(2)]
for i, sp in enumerate(shoulders):
    cyl(0.05, 0.55, SHIRT, parent=sp, loc=(0,0,-0.27)); ball(0.045, SKIN, parent=sp, loc=(0,0,-0.58))
# rod held in near hand, pointing forward-up
cyl(0.012, 1.7, ROD, parent=shoulders[0], loc=(0,0.42,-0.15), rot=(math.radians(-62),0,0))
# camera + render
sc.render.engine = 'BLENDER_WORKBENCH'; sc.render.film_transparent = True
sc.display.shading.light = 'FLAT'; sc.display.shading.color_type = 'MATERIAL'
sc.render.resolution_x, sc.render.resolution_y = 384, 512
cam = bpy.data.cameras.new("c"); cam.type = 'ORTHO'; cam.ortho_scale = 2.9
co = bpy.data.objects.new("c", cam); bpy.context.collection.objects.link(co); sc.camera = co
co.location = (6, 0.25, 1.0); co.rotation_euler = (math.radians(90), 0, math.radians(90))
sc.render.image_settings.file_format = 'PNG'; sc.render.image_settings.color_mode = 'RGBA'
legA = [28, 6, -28, -6]; bob = [0.0, 0.03, 0.0, 0.03]
for i in range(4):
    a = math.radians(legA[i])
    hips[0].rotation_euler.x = -a; hips[1].rotation_euler.x = a
    shoulders[0].rotation_euler.x = a * 0.4; shoulders[1].rotation_euler.x = -a * 0.9
    root.location.z = bob[i]
    sc.render.filepath = os.path.join(OUT, f"walk_{i}.png"); bpy.ops.render.render(write_still=True)
print("rendered 4 frames to", OUT)
