extends RefCounted
# Failing tests for the Cedar Town morning-lighting / tree-shade milestone:
#   1) the near-camera tree fade is data (tree_near_cam_fade_m, tree_near_cam_fade_band_m
#      in data/tuning.json), the tree shade-blob shader exists, and both occlusion
#      cutout shaders declare AND use near_cam_fade_dist / near_cam_fade_band;
#   2) town.json keeps the morning lit (look.ambient_energy >= 0.45), keeps >= 15
#      tree props (t_cedar_/t_maple_/t_willow_), every tree prop casts no shadow,
#      fades near the camera and declares a shade radius, and the pond-inlet
#      bridge stays where it was;
#   3) the built town.tscn gives every tree prop shadow-casting-OFF Model meshes,
#      a no-shadow ShadeBlob child and a near-camera fade distance > 0 on its
#      wrapped ShaderMaterial, while the Lot_L12 building keeps casting shadows
#      and (since the m25 retire job) fades near the camera like every other
#      town lot.
# These tests fail cleanly while tuning.json has no fade keys, town.json's morning
# is dark, trees are missing or still cast shadows, or the scene has no ShadeBlobs.
#
# AXES: n/a (file listings, JSON checks and scene-node property checks; no kit
# sockets are converted here).

const TOWN_SCENE := "res://game/scenes/town.tscn"
const TOWN_JSON := "res://data/areas/town.json"
const TUNING_JSON := "res://data/tuning.json"
const SHADE_BLOB_SHADER := "res://game/shaders/tree_shade_blob.gdshader"
const CUTOUT_SHADER := "res://game/shaders/occlusion_cutout.gdshader"
const CUTOUT_DOUBLE_SHADER := "res://game/shaders/occlusion_cutout_double.gdshader"

const TREE_MODEL_PREFIXES: Array[String] = ["t_cedar_", "t_maple_", "t_willow_"]

const MIN_TREE_PROPS := 15
const MIN_AMBIENT_ENERGY := 0.45
const BRIDGE_POS := [-47.0, 0.24, 6.5]


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


# Game.load_area() also applies the area's SceneLook overrides; loading 'stream2'
# again puts the look back to the reference area so one test cannot leak into another.
func _restore_stream(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g != null:
		g.call("load_area", "stream2")


func _json_file(t, path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


# Strip // and /* */ comments from shader source so substring checks cannot pass on
# a name that only appears in a comment.
func _strip_comments(text: String) -> String:
	var out := ""
	var i := 0
	var n := text.length()
	while i < n:
		var two := text.substr(i, 2)
		if two == "//":
			while i < n and text[i] != "\n":
				i += 1
		elif two == "/*":
			i += 2
			while i + 1 < n and text.substr(i, 2) != "*/":
				i += 1
			i += 2
		else:
			out += text[i]
			i += 1
	return out


# Count non-overlapping occurrences of a substring.
func _occurrences(haystack: String, needle: String) -> int:
	var count := 0
	var idx := haystack.find(needle)
	while idx >= 0:
		count += 1
		idx = haystack.find(needle, idx + needle.length())
	return count


func _model_stem(p: Dictionary) -> String:
	return str(p.get("model", "")).get_file().trim_suffix(".glb")


func _is_tree_model(model: String) -> bool:
	for prefix in TREE_MODEL_PREFIXES:
		if model.contains(prefix):
			return true
	return false


# The tree prop indices of town.json, in props order.
func _tree_prop_indices(props: Array) -> Array[int]:
	var out: Array[int] = []
	for i in props.size():
		if props[i] is Dictionary and _is_tree_model(str((props[i] as Dictionary).get("model", ""))):
			out.append(i)
	return out


func _collect_mesh_instances(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_mesh_instances(c, out)


# The ShaderMaterial actually drawn for surface si of mi (override first), or null.
func _drawn_shader_material(mi: MeshInstance3D, si: int) -> ShaderMaterial:
	var m := mi.get_surface_override_material(si)
	if m == null:
		m = mi.material_override
	return m as ShaderMaterial


# The near_cam_fade_dist of a wrapped ShaderMaterial: INF when the parameter is
# not a float (fails the test), else the float.
func _fade_dist(t, where: String, sm: ShaderMaterial) -> float:
	if sm == null:
		t.assert_true(false, "%s must draw through a wrapped ShaderMaterial" % where)
		return INF
	var v: Variant = sm.get_shader_parameter("near_cam_fade_dist")
	if not (v is float):
		t.assert_true(false, "%s must set the float parameter 'near_cam_fade_dist' (got %s)" % [where, str(v)])
		return INF
	return float(v)


# 1) The near-camera tree fade is data and shader code: data/tuning.json carries
# tree_near_cam_fade_m in [5.0, 12.0] and tree_near_cam_fade_band_m in [0.5, 5.0],
# res://game/shaders/tree_shade_blob.gdshader exists, and both occlusion cutout
# shaders declare AND use near_cam_fade_dist and near_cam_fade_band.
func test_tree_near_cam_fade_tuning_and_shaders(t) -> void:
	var tuning := _json_file(t, TUNING_JSON)
	if not tuning.is_empty():
		var fade: Variant = tuning.get("tree_near_cam_fade_m")
		t.assert_true(fade is float or fade is int,
			"%s must set 'tree_near_cam_fade_m' to a number (got %s)" % [TUNING_JSON, str(fade)])
		if fade is float or fade is int:
			var fm := float(fade)
			t.assert_true(fm >= 5.0 and fm <= 12.0,
				"tree_near_cam_fade_m must be in [5.0, 12.0] metres (got %s)" % str(fm))
		var band: Variant = tuning.get("tree_near_cam_fade_band_m")
		t.assert_true(band is float or band is int,
			"%s must set 'tree_near_cam_fade_band_m' to a number (got %s)" % [TUNING_JSON, str(band)])
		if band is float or band is int:
			var bm := float(band)
			t.assert_true(bm >= 0.5 and bm <= 5.0,
				"tree_near_cam_fade_band_m must be in [0.5, 5.0] metres (got %s)" % str(bm))

	t.assert_true(FileAccess.file_exists(SHADE_BLOB_SHADER),
		"the tree shade-blob shader must exist (%s missing)" % SHADE_BLOB_SHADER)

	for path: String in [CUTOUT_SHADER, CUTOUT_DOUBLE_SHADER]:
		t.assert_true(FileAccess.file_exists(path), "%s must exist" % path)
		if not FileAccess.file_exists(path):
			continue
		var f := FileAccess.open(path, FileAccess.READ)
		t.assert_true(f != null, "%s must be readable" % path)
		if f == null:
			continue
		var code := _strip_comments(f.get_as_text())
		for param: String in ["near_cam_fade_dist", "near_cam_fade_band"]:
			t.assert_true(code.contains("uniform float " + param),
				"%s must declare 'uniform float %s'" % [path, param])
			t.assert_true(_occurrences(code, param) >= 2,
				"%s must USE %s in the fade math, not just declare it" % [path, param])


# 2) town.json keeps the morning lit and the trees: look.ambient_energy >= 0.45,
# >= 15 tree props, every tree prop casts no shadow, fades near the camera and
# declares a positive shade radius; the pond-inlet bridge has not moved.
func test_town_json_keeps_trees_bridge_and_lit_morning(t) -> void:
	var town := _json_file(t, TOWN_JSON)
	if town.is_empty():
		return
	var look: Variant = town.get("look")
	t.assert_true(look is Dictionary, "%s must keep a 'look' object" % TOWN_JSON)
	if look is Dictionary:
		var amb: Variant = (look as Dictionary).get("ambient_energy")
		t.assert_true(amb is float or amb is int,
			"town look must keep 'ambient_energy' as a number (got %s)" % str(amb))
		if amb is float or amb is int:
			t.assert_true(float(amb) >= MIN_AMBIENT_ENERGY,
				"the town morning must stay lit: look.ambient_energy >= %s (got %s)" % [str(MIN_AMBIENT_ENERGY), str(float(amb))])

	var props_raw: Variant = town.get("props", [])
	var props: Array = props_raw if props_raw is Array else []
	var tree_indices := _tree_prop_indices(props)
	t.assert_true(tree_indices.size() >= MIN_TREE_PROPS,
		"the town must keep at least %d tree props (t_cedar_/t_maple_/t_willow_); got %d" % [MIN_TREE_PROPS, tree_indices.size()])
	for i in tree_indices:
		var p := props[i] as Dictionary
		var where := "town.json props[%d] (%s)" % [i, _model_stem(p)]
		t.assert_eq(bool(p.get("cast_shadow", true)), false,
			"%s must cast no shadow (cast_shadow: false)" % where)
		t.assert_eq(bool(p.get("near_cam_fade", false)), true,
			"%s must fade out near the camera (near_cam_fade: true)" % where)
		var radius: Variant = p.get("shade_radius_m")
		t.assert_true(radius is float or radius is int,
			"%s must declare a 'shade_radius_m' number (got %s)" % [where, str(radius)])
		if radius is float or radius is int:
			t.assert_true(float(radius) > 0.0,
				"%s shade_radius_m must be positive (got %s)" % [where, str(float(radius))])

	var bridges_raw: Variant = town.get("bridges", [])
	t.assert_true(bridges_raw is Array and not (bridges_raw as Array).is_empty(),
		"%s must keep its 'bridges' array" % TOWN_JSON)
	if bridges_raw is Array and not (bridges_raw as Array).is_empty():
		var b0: Variant = (bridges_raw as Array)[0]
		t.assert_true(b0 is Dictionary, "bridges[0] must be an object")
		if b0 is Dictionary:
			var pos: Variant = (b0 as Dictionary).get("pos")
			t.assert_eq(pos, BRIDGE_POS,
				"the pond-inlet bridge must stay at pos [-47.0, 0.24, 6.5]")


# 3) The built town.tscn: every tree prop node (Prop_<idx> for the tree props of
# town.json) has cast-shadow-OFF Model meshes, a no-shadow ShadeBlob child and
# near_cam_fade_dist > 0 on its wrapped ShaderMaterial; the Lot_L12 building
# meshes still cast shadows (SHADOW_CASTING_SETTING_ON) with no fade (0.0).
func test_town_scene_tree_shadows_blobs_and_fade_live(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		_restore_stream(t)
		return
	var area_data: Dictionary = g.call("load_area", "town")
	t.assert_true(not area_data.is_empty(), "Game.load_area('town') must return a non-empty area")
	if area_data.is_empty():
		_restore_stream(t)
		return

	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(TOWN_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % TOWN_SCENE)
	if scene == null:
		_restore_stream(t)
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % TOWN_SCENE)
	if area == null:
		_restore_stream(t)
		return
	root.add_child(area)

	# Every tree prop: no shadows on the model meshes, a no-shadow ShadeBlob,
	# and a live near-camera fade on the wrapped ShaderMaterial.
	var props_raw: Variant = area_data.get("props", [])
	var props: Array = props_raw if props_raw is Array else []
	var tree_indices := _tree_prop_indices(props)
	for i in tree_indices:
		var holder := area.get_node_or_null("Prop_%d" % i)
		if holder == null:
			t.assert_true(false, "the town scene must build a 'Prop_%d' node for the tree at town.json props[%d]" % [i, i])
			continue
		var model := holder.get_node_or_null("Model")
		t.assert_true(model != null, "Prop_%d must have a 'Model' child" % i)
		var mis: Array = []
		if model != null:
			_collect_mesh_instances(model, mis)
		t.assert_true(not mis.is_empty(), "Prop_%d Model must contain at least one MeshInstance3D" % i)
		for mraw in mis:
			var mi := mraw as MeshInstance3D
			t.assert_eq(int(mi.cast_shadow), int(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF),
				"Prop_%d (tree) model mesh must not cast shadows" % i)
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var sm := _drawn_shader_material(mi, si)
				t.assert_true(_fade_dist(t, "Prop_%d model mesh surface %d" % [i, si], sm) > 0.0,
					"Prop_%d tree must fade near the camera (near_cam_fade_dist > 0)" % i)
		var blob := holder.get_node_or_null("ShadeBlob")
		t.assert_true(blob is MeshInstance3D,
			"Prop_%d must have a 'ShadeBlob' MeshInstance3D child" % i)
		if blob is MeshInstance3D:
			t.assert_eq(int((blob as MeshInstance3D).cast_shadow),
				int(GeometryInstance3D.SHADOW_CASTING_SETTING_OFF),
				"the ShadeBlob of Prop_%d must not cast shadows" % i)

	# The Lot_L12 building keeps its shadows; since the m25 retire job every
	# town lot (L12 included) fades near the camera on purpose.
	var lot := area.get_node_or_null("Lot_L12")
	t.assert_true(lot is Node3D, "the town scene must keep a 'Lot_L12' node")
	if lot != null:
		var lmis: Array = []
		_collect_mesh_instances(lot, lmis)
		t.assert_true(not lmis.is_empty(), "Lot_L12 must contain at least one MeshInstance3D")
		var faded := false
		for mraw in lmis:
			var mi := mraw as MeshInstance3D
			t.assert_eq(int(mi.cast_shadow), int(GeometryInstance3D.SHADOW_CASTING_SETTING_ON),
				"Lot_L12 building mesh must still cast shadows")
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var sm := _drawn_shader_material(mi, si)
				if sm == null:
					t.assert_true(false, "Lot_L12 surface %d must draw through a wrapped ShaderMaterial" % si)
					continue
				var v: Variant = sm.get_shader_parameter("near_cam_fade_dist")
				var got := 0.0 if not (v is float) else float(v)
				if got > 0.0:
					faded = true
		t.assert_true(faded,
				"Lot_L12 must carry a near-camera fade (near_cam_fade_dist > 0) like every other town lot")

	area.free()
	_restore_stream(t)