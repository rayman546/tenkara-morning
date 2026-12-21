extends RefCounted
# Failing tests for the framing props of pillar 3 (a diorama at dawn):
#  1) an area's "props" entry with "model": "res://...glb" is built as a
#     Node3D named "Prop_<i>" (i = its index in the props list) containing a
#     MeshInstance3D, snapped to the terrain (y = ground_y(x, z) + y_offset),
#     scaled and rotated like the model trees.
#  2) multi-water areas (data["waters"] non-empty, "water" empty) still get
#     dawn mist: a FogVolume child whose name starts with "WaterMist".
#  3) the area's "lights" array builds an OmniLight3D named "PoolLight_<i>"
#     per entry with its pos, color, energy, range and shadows off.
# The old stream area must be untouched by all of it.
# GODOT axes: x right, y up, z toward the camera.

const BOULDER_MODEL := "res://game/assets/models/bank_boulders_mossy.glb"
const FERN_MODEL := "res://game/assets/models/fern_clump.glb"
const STREAM2_SCENE := "res://game/scenes/stream2.tscn"


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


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


func _load_area(t, area_id: String) -> Dictionary:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return {}
	var area: Dictionary = g.load_area(area_id)
	t.assert_true(not area.is_empty(), "Game.load_area('%s') must return a non-empty area" % area_id)
	return area


func _has_mesh_instance(node: Node) -> bool:
	if node is MeshInstance3D:
		return true
	for c in node.get_children():
		if _has_mesh_instance(c):
			return true
	return false


func _instantiate(t, path: String) -> Node3D:
	var scene := load(path) as PackedScene
	t.assert_true(scene != null, "%s must load" % path)
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	t.assert_true(inst != null, "%s must instantiate" % path)
	if inst == null:
		return null
	(Engine.get_main_loop() as SceneTree).root.add_child(inst)
	return inst


# 1) stream2.json's "props" carry at least 3 entries, at least one boulder and
# at least one fern glb; the scene builds each as Prop_<i>: a Node3D with a
# mesh child, snapped onto the terrain, at the entry's scale and rot_y.
func test_stream2_model_props(t) -> void:
	var data := _json_file(t, "res://data/areas/stream2.json")
	if data.is_empty():
		return
	var props: Variant = data.get("props", null)
	t.assert_true(props is Array, "stream2.json must have a 'props' list")
	if not (props is Array):
		return
	var arr := props as Array
	t.assert_true(arr.size() >= 3, "stream2 props must have at least 3 entries (got %d)" % arr.size())
	var has_boulder := false
	var has_fern := false
	for raw in arr:
		if not (raw is Dictionary):
			t.assert_true(false, "every stream2 prop entry must be an object")
			continue
		var model := str((raw as Dictionary).get("model", ""))
		if model == BOULDER_MODEL:
			has_boulder = true
		elif model == FERN_MODEL:
			has_fern = true
	t.assert_true(has_boulder, "stream2 props must use at least one %s" % BOULDER_MODEL)
	t.assert_true(has_fern, "stream2 props must use at least one %s" % FERN_MODEL)

	var area := _load_area(t, "stream2")
	if area.is_empty():
		return
	var geo := AreaGeo.for_area(area)
	t.assert_true(geo.has_terrain(), "stream2 area must have terrain for prop placement")

	var inst := _instantiate(t, STREAM2_SCENE)
	if inst == null:
		return
	for i in range(arr.size()):
		var entry := arr[i] as Dictionary
		if not (entry is Dictionary and str(entry.get("model", "")) != ""):
			continue
		var prop := inst.get_node_or_null("Prop_%d" % i)
		t.assert_true(prop != null, "stream2 scene must have a child Node3D named 'Prop_%d'" % i)
		var n3 := prop as Node3D
		if n3 == null:
			t.assert_true(false, "'Prop_%d' must be a Node3D" % i)
			continue
		var pos: Variant = entry.get("pos", null)
		t.assert_true(pos is Array and (pos as Array).size() >= 2, "'Prop_%d' entry needs a pos" % i)
		if not (pos is Array and (pos as Array).size() >= 2):
			continue
		var p := pos as Array
		t.assert_near(
			n3.global_position.x, float(p[0]), 0.05,
			"'Prop_%d' global x must be its entry pos x" % i
		)
		t.assert_near(
			n3.global_position.z, float(p[2]), 0.05,
			"'Prop_%d' global z must be its entry pos z" % i
		)
		t.assert_true(_has_mesh_instance(n3), "'Prop_%d' must contain at least one MeshInstance3D" % i)
		var want_y := geo.ground_y(n3.global_position.x, n3.global_position.z) + float(entry.get("y_offset", 0.0))
		t.assert_true(not is_nan(want_y), "terrain height at prop %d pos must not be NAN" % i)
		t.assert_near(
			n3.global_position.y, want_y, 0.05,
			"'Prop_%d' y must be ground_y(x, z) + y_offset at its own x/z" % i
		)
		t.assert_near(
			n3.scale.x, float(entry.get("scale", 1.0)), 0.001,
			"'Prop_%d' scale.x must equal its entry scale" % i
		)
		# Godot reads Euler angles back in -180..180, so compare the wrapped
		# angular difference: rot_y 190 must read as -170.
		var want_rot := float(entry.get("rot_y", 0.0))
		var delta := fposmod(n3.rotation_degrees.y - want_rot + 180.0, 360.0) - 180.0
		t.assert_true(
			absf(delta) <= 0.5,
			"'Prop_%d' rotation_degrees.y must equal its entry rot_y %s (got %s)" % [i, str(want_rot), str(n3.rotation_degrees.y)]
		)
	inst.free()


# 2) stream2 has three waters but no single water box, yet the dawn mist must
# still lie on the water: a FogVolume child whose name starts with "WaterMist".
func test_stream2_has_water_mist(t) -> void:
	var data := _json_file(t, "res://data/areas/stream2.json")
	if data.is_empty():
		return
	var waters: Variant = data.get("waters", null)
	t.assert_true(waters is Array and not (waters as Array).is_empty(), "stream2.json must have a non-empty 'waters' list")
	if not (waters is Array):
		return

	var inst := _instantiate(t, STREAM2_SCENE)
	if inst == null:
		return
	var found := 0
	for c in inst.get_children():
		if c is FogVolume and c.name.begins_with("WaterMist"):
			found += 1
	t.assert_true(
		found >= 1,
		"stream2 (multi-water) must still have at least one FogVolume child named 'WaterMist*' (found %d)" % found
	)
	inst.free()


# 3) stream2.json's "lights" (1-4 entries) each build an OmniLight3D with
# energy >= 0, range and no shadows: "PoolLight_<i>" for ordinary lights,
# "LanternLight_<i>" for lights whose data id begins with "lantern" (the
# lantern-glow job renamed those; every light still gets its own node).
# Pool lights keep a strictly positive energy check; lantern energy is
# clock-dependent (SceneLook.lantern_glow_at(hour) is 0 at daytime hours),
# so a LanternLight may legitimately read 0 and only needs >= 0.
func test_stream2_has_warm_light_pools(t) -> void:
	var data := _json_file(t, "res://data/areas/stream2.json")
	if data.is_empty():
		return
	var lights: Variant = data.get("lights", null)
	t.assert_true(lights is Array, "stream2.json must have a 'lights' list")
	if not (lights is Array):
		return
	var arr := lights as Array
	t.assert_true(
		arr.size() >= 1 and arr.size() <= 4,
		"stream2 lights must have 1 to 4 entries (got %d)" % arr.size()
	)
	if arr.is_empty():
		return

	var inst := _instantiate(t, STREAM2_SCENE)
	if inst == null:
		return
	for i in range(arr.size()):
		var entry := arr[i] as Dictionary
		t.assert_true(entry is Dictionary, "every stream2 light entry must be an object")
		if not (entry is Dictionary):
			continue
		var lid := str(entry.get("id", ""))
		var node_name := ("LanternLight_%d" if lid.begins_with("lantern") else "PoolLight_%d") % i
		var light := inst.get_node_or_null(node_name)
		t.assert_true(light != null, "stream2 scene must have a child named '%s'" % node_name)
		var omni := light as OmniLight3D
		if omni == null:
			t.assert_true(false, "'%s' must be an OmniLight3D" % node_name)
			continue
		if node_name.begins_with("Lantern"):
			# Lantern energy follows the clock curve (0 in daylight), so
			# only require >= 0; an earlier test can leave the Clock daytime.
			t.assert_true(omni.light_energy >= 0.0, "'%s' light_energy must be >= 0 (got %s)" % [node_name, str(omni.light_energy)])
		else:
			t.assert_true(omni.light_energy > 0.0, "'%s' light_energy must be > 0 (got %s)" % [node_name, str(omni.light_energy)])
		t.assert_true(omni.omni_range > 0.0, "'%s' omni_range must be > 0 (got %s)" % [node_name, str(omni.omni_range)])
		t.assert_true(not omni.shadow_enabled, "'%s' must have shadow_enabled == false" % node_name)
	inst.free()
