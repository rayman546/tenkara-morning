extends RefCounted

# Atmosphere kit (2026-12-23 HD-2D atmosphere research, review round):
#  1) the GLOBAL Environment volumetric_fog_density is 0.0 on EVERY built
#     environment — build_environment() forces it, so per-area look overrides
#     (cascade_steps 0.0008, terraced_pool/reed_marsh 0.002) cannot reintroduce
#     uniform haze; visible fog comes only from localized FogVolume nodes;
#  2) SceneLook.god_ray_intensity(hour): exactly 0.0 through the night window
#     19:30-05:00 INCLUDING both endpoints (00:00, 05:00, 19:30) and > 0 at
#     08:00, coupled to the daylight sun energy; the fan material's ray_color
#     matches look.json god_ray_color with R-B <= 42/255;
#  3) ground.gdshader / rock.gdshader expose the optional dapple_strength
#     uniform (0.0 default, no extra shadow maps / texture reads) and the
#     outdoor proof zones (look.json dapple_areas) wire a nonzero value;
#  4) the proof zones build >= 2 CROSSED god-ray quads over the focal pool.
# Headless runs use the dummy renderer (no real shader compile), so shader
# correctness is asserted on the source: exact uniform declarations, the
# dapple multiply present, and zero sampler2D/texture() reads.

const LOOK_PATH := "res://data/look.json"
const GROUND_SHADER := "res://game/shaders/ground.gdshader"
const ROCK_SHADER := "res://game/shaders/rock.gdshader"
const GOD_RAYS_SHADER := "res://game/shaders/fake_god_rays.gdshader"
const STREAM2_SCENE := "res://game/scenes/stream2.tscn"
const PROOF_AREAS: Array[String] = ["cascade_steps", "terraced_pool", "reed_marsh"]


func _load_look(t) -> Dictionary:
	var f := FileAccess.open(LOOK_PATH, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % LOOK_PATH)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object" % LOOK_PATH)
	if not (parsed is Dictionary):
		return {}
	return parsed as Dictionary


func _collect_by_prefix(node: Node, prefix: String, out: Array[Node]) -> void:
	for c in node.get_children():
		if str(c.name).begins_with(prefix):
			out.append(c)
		_collect_by_prefix(c, prefix, out)


## The dapple strength the material builders hand to a shader for the current
## area (AreaBase._ready calls SceneLook.set_current_area before building).
func _dapple_of(t, area_id: String, kind: String) -> float:
	SceneLook.set_current_area(area_id)
	var sm: ShaderMaterial = null
	match kind:
		"ground":
			sm = SceneLook.ground_material(Color.RED)
		"rock":
			sm = SceneLook.rock_material()
		"terrain":
			sm = SceneLook.terrain_rock_material("cliff")
	t.assert_true(sm != null and sm.shader != null, "SceneLook must build a %s material" % kind)
	if sm == null or sm.shader == null:
		return -1.0
	return float(sm.get_shader_parameter("dapple_strength"))


## The focal water of an area, read straight from the area JSON (same rule as
## AreaBase._focal_water: "pool"/"marsh" when present, else the largest box).
func _focal_water(t, area_id: String) -> Dictionary:
	var f := FileAccess.open("res://data/areas/%s.json" % area_id, FileAccess.READ)
	t.assert_true(f != null, "data/areas/%s.json must exist" % area_id)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return {}
	var waters: Variant = (parsed as Dictionary).get("waters", null)
	if not (waters is Array):
		return {}
	var best: Dictionary = {}
	var best_area := -1.0
	for raw in waters as Array:
		if not (raw is Dictionary):
			continue
		var w := raw as Dictionary
		var wid := str(w.get("id", ""))
		if wid == "pool" or wid == "marsh":
			return w
		var a := (float(w.get("max_x", 0.0)) - float(w.get("min_x", 0.0))) \
				* (float(w.get("max_z", 0.0)) - float(w.get("min_z", 0.0)))
		if a > best_area:
			best_area = a
			best = w
	return best


## 1) The global volumetric fog density is exactly 0.0 in data/look.json AND
## on a built environment (stream2 carries no override, so it inherits the
## global value; the proof-zone overrides are asserted in the proof-zone
## test). Volumetric fog stays enabled (FogVolume needs it).
func test_global_volumetric_fog_density_is_zero(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	var dens: Variant = look.get("volumetric_fog_density", null)
	t.assert_true(dens is float or dens is int, "look.json must carry a numeric volumetric_fog_density (got %s)" % str(dens))
	if dens is float or dens is int:
		t.assert_near(float(dens), 0.0, 0.0000001, "global volumetric_fog_density must be 0.0 (zero uniform haze)")
	var root := (Engine.get_main_loop() as SceneTree).root
	t.assert_true(root != null, "main loop root must exist")
	if root == null:
		return
	var scene := load(STREAM2_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % STREAM2_SCENE)
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % STREAM2_SCENE)
	if area == null:
		return
	root.add_child(area)
	var we_list: Array[Node] = []
	_collect_by_prefix(area, "WorldEnvironment", we_list)
	var we: WorldEnvironment = null
	if we_list.size() > 0:
		we = we_list[0] as WorldEnvironment
	t.assert_true(we != null and we.environment != null, "stream2 must build a WorldEnvironment with an Environment")
	if we != null and we.environment != null:
		t.assert_near(we.environment.volumetric_fog_density, 0.0, 0.0000001,
			"a built environment must read volumetric_fog_density == 0.0 (got %.6f)" % we.environment.volumetric_fog_density)
		t.assert_true(we.environment.volumetric_fog_enabled,
			"volumetric_fog must stay ENABLED so the localized FogVolume nodes render")
	area.free()


## 2) God-ray intensity is exactly 0.0 across the whole night window
## 19:30-05:00 (endpoints included: 00:00, 05:00, 19:30) and > 0 by 08:00,
## coupled to the daylight sun energy. The fan material's ray_color matches
## look.json god_ray_color (warm pale ivory, R-B <= 42/255) — the value that
## actually reaches the shader, not just the shader default.
func test_god_ray_intensity_night_zero_day_positive(t) -> void:
	t.assert_eq(SceneLook.god_ray_intensity(0.0), 0.0, "god-ray intensity at 00:00 must be exactly 0.0 (night)")
	for h in [5.0, 19.5, 20.5, 22.0, 2.0]:
		t.assert_eq(SceneLook.god_ray_intensity(h), 0.0, "god-ray intensity at %.1f must be exactly 0.0 (night window 19:30-05:00 inclusive)" % h)
	for h in [5.01, 8.0, 12.0, 19.49]:
		t.assert_true(SceneLook.god_ray_intensity(h) > 0.0, "god-ray intensity at %.2f must be > 0" % h)
	t.assert_true(SceneLook.god_ray_intensity(8.0) <= 1.0, "god-ray intensity must stay within 0..1")
	# The material wires look.json god_ray_color into the shader.
	var look := _load_look(t)
	if look.is_empty():
		return
	var want: Variant = look.get("god_ray_color", null)
	t.assert_true(want is Array and (want as Array).size() == 4 or (want as Array).size() == 3,
		"look.json god_ray_color must be an RGB(A) array (got %s)" % str(want))
	var mat := SceneLook.god_ray_material()
	t.assert_true(mat != null and mat.shader != null and mat.shader.resource_path == GOD_RAYS_SHADER,
		"SceneLook.god_ray_material() must build a material on the fake_god_rays shader")
	if mat == null or mat.shader == null:
		return
	t.assert_near(float(mat.get_shader_parameter("intensity")), 0.0, 0.0000001,
		"the fan material must start at intensity 0.0 (daylight refresh drives it)")
	var c: Variant = mat.get_shader_parameter("ray_color")
	t.assert_true(c is Color, "ray_color must be a vec4/Color parameter (got %s)" % type_string(typeof(c)))
	if not (c is Color):
		return
	var col: Color = c
	if want is Array and (want as Array).size() >= 3:
		t.assert_near(col.r, float((want as Array)[0]), 0.0001, "ray_color.r must match look.json god_ray_color")
		t.assert_near(col.g, float((want as Array)[1]), 0.0001, "ray_color.g must match look.json god_ray_color")
		t.assert_near(col.b, float((want as Array)[2]), 0.0001, "ray_color.b must match look.json god_ray_color")
	var rb := (col.r - col.b) * 255.0
	t.assert_true(rb <= 42.0, "the wired god-ray color must stay warm pale ivory (R-B <= 42/255, got %.1f)" % rb)


## 3) Shader source assertions (headless uses the dummy renderer, so no real
## compile happens — assert the source instead): the dapple uniform is
## declared exactly once with hint_range(0.0, 0.5) = 0.0, the fragment applies
## it, and ground/rock read zero textures (the dapple must not add shadow
## maps or texture fetches). The shaders still load and attach cleanly.
func test_atmosphere_shaders_compile_clean(t) -> void:
	var codes := {}
	for path in [GROUND_SHADER, ROCK_SHADER, GOD_RAYS_SHADER]:
		t.assert_true(ResourceLoader.exists(path), "%s must exist" % path)
		var sh := ResourceLoader.load(path) as Shader
		t.assert_true(sh != null, "%s must load as a Shader resource" % path)
		if sh == null:
			continue
		var sm := ShaderMaterial.new()
		sm.shader = sh
		t.assert_true(sm.shader == sh, "%s must attach to a ShaderMaterial cleanly" % path)
		var uniforms: Array = sh.get_shader_uniform_list()
		t.assert_true(not uniforms.is_empty(), "%s must declare uniforms" % path)
		codes[path] = sh.code
		if path == GOD_RAYS_SHADER:
			t.assert_true(sh.code.contains("uniform float intensity"), "the god-ray shader must declare intensity")
			t.assert_true(sh.code.contains("blend_add"), "the god-ray shader must be additive (blend_add)")
	for path in [GROUND_SHADER, ROCK_SHADER]:
		var code: String = codes.get(path, "")
		if code.is_empty():
			continue
		t.assert_eq(code.count("uniform float dapple_strength"), 1,
			"%s must declare dapple_strength exactly once" % path)
		t.assert_true(code.contains("uniform float dapple_strength : hint_range(0.0, 0.5) = 0.0;"),
			"%s: dapple_strength must be a hint_range(0.0, 0.5) uniform defaulting to 0.0 (off)" % path)
		t.assert_true(code.contains("if (dapple_strength > 0.0)"),
			"%s: the fragment must gate the dapple on dapple_strength > 0.0" % path)
		t.assert_true(code.contains("smoothstep(0.38, 0.72"),
			"%s: the dapple mask must smoothstep into light/shade patches" % path)
		t.assert_true(not code.contains("sampler2D") and not code.contains("texture("),
			"%s must read zero textures (no extra shadow maps for the dapple)" % path)


## 4) The dapple gate: every material builder hands the outdoor proof zones
## (look.json dapple_areas) a nonzero dapple_strength inside 0.14-0.20, and
## non-proof areas keep exactly 0.0. (cascade_steps' terrain uses baked
## StandardMaterial3D surfaces, so the wiring is asserted at the builder level
## — the same call AreaBase._ready makes after set_current_area.)
func test_dapple_wired_for_proof_zones_only(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	var areas: Variant = look.get("dapple_areas", [])
	t.assert_true(areas is Array and (areas as Array).size() == PROOF_AREAS.size(),
		"look.json dapple_areas must list the proof zones (got %s)" % str(areas))
	for area_id in PROOF_AREAS:
		for kind in ["ground", "rock", "terrain"]:
			var d := _dapple_of(t, area_id, kind)
			t.assert_true(d >= 0.14 and d <= 0.20,
				"%s: the %s material must carry the proof-zone dapple 0.14-0.20 (got %.3f)" % [area_id, kind, d])
	for area_id in ["stream2", "pond", ""]:
		var d := _dapple_of(t, area_id, "ground")
		t.assert_near(d, 0.0, 0.0000001, "non-proof area '%s' must keep dapple_strength 0.0" % area_id)
	SceneLook.set_current_area("")


## 5) The proof zones: built environments read volumetric_fog_density == 0.0
## (the per-area JSON overrides must not leak), >= 2 CROSSED god-ray quads sit
## over the focal pool, and cascade_steps + reed_marsh carry a localized
## FogPocket while stream2 builds neither.
func test_proof_areas_build_god_rays_and_fog_pockets(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	t.assert_true(root != null, "main loop root must exist")
	if root == null:
		return
	for area_id in PROOF_AREAS:
		var scene := load("res://game/scenes/%s.tscn" % area_id) as PackedScene
		t.assert_true(scene != null, "%s scene must load" % area_id)
		if scene == null:
			continue
		var area := scene.instantiate() as Node3D
		t.assert_true(area != null, "%s must instantiate" % area_id)
		if area == null:
			continue
		root.add_child(area)
		# (a) the built environment forces volumetric fog density to 0.0 even
		# though the area JSON overrides it (0.0008 / 0.002).
		var we_list: Array[Node] = []
		_collect_by_prefix(area, "WorldEnvironment", we_list)
		var we: WorldEnvironment = null
		if we_list.size() > 0:
			we = we_list[0] as WorldEnvironment
		t.assert_true(we != null and we.environment != null, "%s must build an Environment" % area_id)
		if we != null and we.environment != null:
			t.assert_near(we.environment.volumetric_fog_density, 0.0, 0.0000001,
				"%s: built volumetric_fog_density must be 0.0 despite the area override (got %.6f)"
				% [area_id, we.environment.volumetric_fog_density])
		# (b) >= 2 crossed god-ray quads over the focal pool.
		var rays: Array[Node] = []
		_collect_by_prefix(area, "GodRay_", rays)
		t.assert_true(rays.size() >= 2,
			"%s must build >= 2 god-ray fans over the focal pool (got %d)" % [area_id, rays.size()])
		var focal := _focal_water(t, area_id)
		var yaws: Array[float] = []
		for r in rays:
			var mi := r as MeshInstance3D
			t.assert_true(mi != null and mi.material_override is ShaderMaterial,
				"%s: %s must be a MeshInstance3D with a ShaderMaterial" % [area_id, r.name])
			if mi == null:
				continue
			if mi.material_override is ShaderMaterial:
				var sh := (mi.material_override as ShaderMaterial).shader
				t.assert_true(sh != null and sh.resource_path == GOD_RAYS_SHADER,
					"%s: %s must use the fake_god_rays shader" % [area_id, r.name])
			yaws.append(mi.rotation_degrees.y)
			if not focal.is_empty():
				var gp := mi.global_position
				t.assert_true(gp.x >= float(focal.get("min_x", 0.0)) - 1.5 and gp.x <= float(focal.get("max_x", 0.0)) + 1.5,
					"%s: %s must sit over the focal pool in x (got %.1f, pool %.1f..%.1f)"
					% [area_id, r.name, gp.x, float(focal.get("min_x", 0.0)), float(focal.get("max_x", 0.0))])
				t.assert_true(gp.z >= float(focal.get("min_z", 0.0)) - 1.5 and gp.z <= float(focal.get("max_z", 0.0)) + 1.5,
					"%s: %s must sit over the focal pool in z (got %.1f, pool %.1f..%.1f)"
					% [area_id, r.name, gp.z, float(focal.get("min_z", 0.0)), float(focal.get("max_z", 0.0))])
				t.assert_true(gp.y > float(focal.get("level", 0.0)),
					"%s: %s must hang above the water level (got %.1f <= %.1f)"
					% [area_id, r.name, gp.y, float(focal.get("level", 0.0))])
		var distinct_yaws: Array[float] = []
		for y in yaws:
			var seen := false
			for d in distinct_yaws:
				if is_equal_approx(y, d):
					seen = true
					break
			if not seen:
				distinct_yaws.append(y)
		t.assert_true(distinct_yaws.size() >= 2,
			"%s: the %d god-ray quads must be CROSSED (>= 2 distinct yaws, got %d)" % [area_id, rays.size(), distinct_yaws.size()])
		# (c) localized fog pocket where look.json says so.
		var pockets: Array[Node] = []
		_collect_by_prefix(area, "FogPocket", pockets)
		var want_pocket: bool = area_id == "cascade_steps" or area_id == "reed_marsh"
		if want_pocket:
			t.assert_true(pockets.size() >= 1, "%s must build a localized FogPocket FogVolume" % area_id)
			for p in pockets:
				t.assert_true(p is FogVolume, "%s: FogPocket must be a FogVolume" % area_id)
		else:
			t.assert_eq(pockets.size(), 0, "%s is not a fog-pocket area (look.json fog_pocket_areas)" % area_id)
		area.free()
	# stream2 is not a proof zone: no god rays, no pockets, dapple stays 0.0.
	var s2 := load(STREAM2_SCENE) as PackedScene
	t.assert_true(s2 != null, "%s must load" % STREAM2_SCENE)
	if s2 == null:
		return
	var a2 := s2.instantiate() as Node3D
	if a2 == null:
		return
	root.add_child(a2)
	var rays2: Array[Node] = []
	_collect_by_prefix(a2, "GodRay_", rays2)
	t.assert_eq(rays2.size(), 0, "stream2 must build no god-ray fans (not in look.json god_ray_areas)")
	var pockets2: Array[Node] = []
	_collect_by_prefix(a2, "FogPocket", pockets2)
	t.assert_eq(pockets2.size(), 0, "stream2 must build no fog pockets (not in look.json fog_pocket_areas)")
	a2.free()