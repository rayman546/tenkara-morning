# Smoke-test fixture for tools/blender-build (NOT a game asset): a jittered icosphere resting on z=0.
import bpy
import bmesh
import random
random.seed(7)
me = bpy.data.meshes.new("SmokeRock")
bm = bmesh.new()
bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.5)
for v in bm.verts:
    v.co *= 0.85 + 0.3 * random.random()
    v.co.z = max(v.co.z, -0.25)
lowest = min(v.co.z for v in bm.verts)
for v in bm.verts:
    v.co.z -= lowest
bm.to_mesh(me)
bm.free()
for p in me.polygons:
    p.use_smooth = False
ob = bpy.data.objects.new("SmokeRock", me)
bpy.context.scene.collection.objects.link(ob)
result["notes"] = "smoke fixture"
