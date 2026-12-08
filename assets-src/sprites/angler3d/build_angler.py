# blender -b -P build_angler.py -- <preview.png>   (needs the MPFB extension enabled: NOT --factory-startup)
import bpy, sys, math, os
from importlib import import_module
from mathutils import Vector
M = "bl_ext.user_default.mpfb"
HS = import_module(M+".services.humanservice").HumanService
LS = import_module(M+".services.locationservice").LocationService
D = LS.get_user_data("")
def mhclo(kind, name):
    d = f"{D}{kind}/{name}"; return os.path.join(d, [f for f in os.listdir(d) if f.endswith(".mhclo")][0])
def build(spec):
    for o in list(bpy.data.objects): bpy.data.objects.remove(o, do_unlink=True)      # drop the default cube/light/camera
    h = HS.create_human(mask_helpers=True, detailed_helpers=False, extra_vertex_groups=True, feet_on_ground=True, scale=0.1)
    for kind, name in spec["assets"]:
        HS.add_mhclo_asset(mhclo(kind, name), h, asset_type="Hair" if kind == "hair" else "Clothes", subdiv_levels=0,
                           material_type="MAKESKIN", set_up_rigging=False, interpolate_weights=False, import_subrig=False, import_weights=False)
    return h
if __name__ == "__main__":
    out = sys.argv[sys.argv.index("--")+1]
    h = build({"assets": [("clothes","cortu_cargo_pants"),("clothes","culturalibre_male_boots"),("clothes","toigo_fisherman_sweater"),("hair","short02")]})
    print("BODY", h.name, [round(x,2) for x in h.dimensions], "children", [c.name for c in h.children])
    sc = bpy.context.scene; sc.render.engine = "BLENDER_WORKBENCH"; sc.render.resolution_x, sc.render.resolution_y = 512, 768
    sc.display.shading.light = "STUDIO"; sc.display.shading.color_type = "TEXTURE"; sc.render.film_transparent = False
    cd = bpy.data.cameras.new("c"); cd.type = "ORTHO"; cd.ortho_scale = 2.0; cam = bpy.data.objects.new("cam", cd); sc.collection.objects.link(cam); sc.camera = cam
    cam.location = (0,-8,0.85); cam.rotation_euler = (math.radians(90),0,0)
    sun = bpy.data.objects.new("sun", bpy.data.lights.new("sun","SUN")); sc.collection.objects.link(sun); sun.rotation_euler=(math.radians(50),0,math.radians(-30))
    sc.render.filepath = out; bpy.ops.render.render(write_still=True)
