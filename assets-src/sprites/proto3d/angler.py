# blender -b -P angler.py -- <outdir> ; chibi-free angler (rigid parts); anims walk/run/cast x front/back/side; passes ids + light
import bpy, math, sys, os
from mathutils import Vector
out = sys.argv[sys.argv.index("--")+1]; os.makedirs(out, exist_ok=True)
CELL = 64; K = 4; W = H = CELL*K
bpy.ops.wm.read_factory_settings(use_empty=True)
sc = bpy.context.scene
IDS = {"skin":(1,0,0),"hair":(0,1,0),"hat":(0,0,1),"shirt":(1,1,0),"vest":(0,1,1),"pants":(1,0,1),"boots":(.5,.5,.5),"rod":(1,.5,0),"eye":(.5,0,1),"belt":(.5,1,.5),"band":(1,.5,.5)}
mats = {}
for k,c in IDS.items():
    m = bpy.data.materials.new(k); m.diffuse_color = (*c,1); mats[k] = m
def part(kind, name, mat, loc, size, parent, rot=(0,0,0)):
    if kind == "box": bpy.ops.mesh.primitive_cube_add(size=1)
    elif kind == "sph": bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=16, radius=.5)
    elif kind == "cyl": bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=.5, depth=1)
    o = bpy.context.object; o.name = name; o.scale = size; o.location = loc; o.rotation_euler = rot
    o.data.materials.append(mats[mat]); o.parent = parent; bpy.ops.object.shade_flat(); return o
def pivot(name, loc, parent=None):
    e = bpy.data.objects.new(name, None); sc.collection.objects.link(e); e.location = loc; e.parent = parent; return e
root = pivot("root", (0,0,0)); hips = pivot("hips", (0,0,1.1), root)
torso = pivot("torso", (0,0,0), hips)
part("box","torso","shirt",(0,0,.36),(.50,.30,.72),torso); part("box","vest","vest",(0,-.01,.40),(.54,.34,.50),torso)
part("box","belt","belt",(0,0,.07),(.54,.34,.09),torso)
for x in (-.15,.15): part("box","pocket","vest",(x,-.19,.28),(.15,.06,.14),torso)          # bumps catch the light pass
head = pivot("head",(0,0,.74),torso)
part("sph","head","skin",(0,0,.30),(.58,.54,.62),head); part("box","nose","skin",(0,-.30,.26),(.07,.08,.1),head)
part("box","hair","hair",(0,.12,.36),(.56,.34,.5),head); part("box","sideburnL","hair",(-.27,-.1,.34),(.06,.12,.26),head); part("box","sideburnR","hair",(.27,-.1,.34),(.06,.12,.26),head)
part("cyl","brim","hat",(0,0,.52),(.90,.90,.06),head); part("cyl","band","band",(0,0,.57),(.46,.46,.05),head); part("cyl","crown","hat",(0,0,.64),(.44,.44,.2),head)
part("box","eyeL","eye",(-.11,-.27,.28),(.06,.04,.1),head); part("box","eyeR","eye",(.11,-.27,.28),(.06,.04,.1),head)
legs = {}
for s_,x in (("L",-.12),("R",.12)):
    hp = pivot("hip"+s_,(x,0,0),hips); legs[s_]=hp
    part("box","leg"+s_,"pants",(0,0,-.48),(.2,.22,.92),hp); part("box","boot"+s_,"boots",(0,-.04,-.98),(.22,.34,.16),hp)
arms = {}
for s_,x in (("L",-.34),("R",.34)):
    sh = pivot("sh"+s_,(x,0,.66),torso); arms[s_]=sh
    part("box","arm"+s_,"shirt",(0,0,-.3),(.14,.16,.6),sh); part("box","hand"+s_,"skin",(0,0,-.64),(.13,.13,.12),sh)
rodp = pivot("rodp",(0,0,-.64),arms["R"])
part("box","grip","boots",(0,0,.1),(.1,.1,.34),rodp); part("cyl","rod","rod",(0,0,.95),(.085,.085,1.5),rodp)
R = math.radians
CAST = [(-30,50),(-12,20),(10,-35),(4,-42),(-60,25),(-92,75),(-72,82),(-45,62)]   # (arm angle, rod tilt in world)
NFR = {"walk":6,"run":6,"cast":8}
def pose(anim, f):
    n = NFR[anim]; t = 2*math.pi*f/n; a = math.sin(t)
    for o in (hips,torso): o.rotation_euler = (0,0,0)
    hips.location = (0,0,1.1)
    if anim in ("walk","run"):
        run = anim == "run"; amp = 1.0 if run else .55
        legs["L"].rotation_euler.x = a*amp; legs["R"].rotation_euler.x = -a*amp
        arms["L"].rotation_euler.x = -a*amp*.8; arms["R"].rotation_euler.x = R(-60 if run else -35) + a*.05
        hips.location.z = 1.1 + abs(math.sin(t))*(.1 if run else .045) - (.05 if run else 0)
        hips.location.x = a*(.05 if run else .035); torso.rotation_euler = (.22 if run else .04, a*.06, 0)
        rodp.rotation_euler.x = R(85 if not run else 100) - arms["R"].rotation_euler.x*0 + (0 if not run else 0)
        rodp.rotation_euler.x = R(50 if not run else 70) - arms["R"].rotation_euler.x
    else:
        th, tilt = CAST[f]
        for s_ in "LR": legs[s_].rotation_euler.x = 0
        legs["L"].rotation_euler.x = .18; legs["R"].rotation_euler.x = -.18
        arms["R"].rotation_euler.x = R(th); arms["L"].rotation_euler.x = R(th*.3)
        rodp.rotation_euler.x = R(tilt) - R(th); torso.rotation_euler.x = R(-.15*th*.2) 
        hips.location.z = 1.1 - .03
cam_d = bpy.data.cameras.new("c"); cam_d.type = "ORTHO"; cam_d.ortho_scale = 3.0
cam = bpy.data.objects.new("cam", cam_d); sc.collection.objects.link(cam); sc.camera = cam
tgt = Vector((0,0,1.31)); el = R(14)
sc.render.resolution_x, sc.render.resolution_y = W, H; sc.render.film_transparent = True
sc.render.engine = "BLENDER_WORKBENCH"; sc.display.render_aa = "OFF"; sc.render.image_settings.file_format = "PNG"
sh = sc.display.shading; sh.show_object_outline = False; sc.view_settings.view_transform = "Standard"
for anim in NFR:
  for dn, yaw in (("front",0),("back",180),("side",-90)):
    root.rotation_euler.z = R(yaw)
    cam.location = tgt + Vector((0,-10*math.cos(el),10*math.sin(el))); cam.rotation_euler = (R(90)-el,0,0)
    for f in range(NFR[anim]):
        pose(anim, f)
        for pas in ("ids","light"):
            if pas == "ids": sh.light = "FLAT"; sh.color_type = "MATERIAL"
            else: sh.light = "STUDIO"; sh.color_type = "SINGLE"; sh.single_color = (1,1,1)
            sc.render.filepath = f"{out}/{pas}_{anim}_{dn}_{f}.png"; bpy.ops.render.render(write_still=True)
