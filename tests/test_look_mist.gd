extends RefCounted

# Dawn mist (docs/archive/art/hd2d-look-target.md): every area's water carries a
# low-lying FogVolume ("WaterMist") over the water box, driven by
# look.mist_density / look.mist_height_m / look.mist_color in data/look.json,
# and the WorldEnvironment must have volumetric fog so the volume renders.
# These tests fail while no scene builds the mist.

const STREAM_SCENE := "res://game/scenes/stream2.tscn"  # the retired stream scene is gone; its fog/mist checks moved to pond
const POND_SCENE := "res://game/scenes/pond.tscn"


func _load_look(t) -> Dictionary:
	var path := "res://data/look.json"
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object" % path)
	if not (parsed is Dictionary):
		return {}
	return parsed as Dictionary


func _area_json(t, area_id: String) -> Dictionary:
	var path := "res://data/areas/%s.json" % area_id
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


func _water_box(t, area_id: String) -> Box:
	var area := _area_json(t, area_id)
	var water: Variant = area.get("water")
	t.assert_true(water is Dictionary, "data/areas/%s.json must have a 'water' object" % area_id)
	if not (water is Dictionary):
		return Box.new()
	var w := water as Dictionary
	var pos: Variant = w.get("pos")
	var size: Variant = w.get("size")
	if not (pos is Array) or not (size is Array):
		t.assert_true(false, "water must have 'pos' and 'size' arrays")
		return Box.new()
	var p: Array = pos
	var s: Array = size
	var b := Box.new()
	b.center = Vector3(float(p[0]), float(p[1]), float(p[2]))
	b.size = Vector3(float(s[0]), float(s[1]), float(s[2]))
	return b


func _instantiate_area(t, scene_path: String, root: Node) -> Node3D:
	var scene := load(scene_path) as PackedScene
	t.assert_true(scene != null, "%s must load" % scene_path)
	if scene == null:
		return null
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % scene_path)
	if area != null:
		root.add_child(area)
	return area


func _world_environment(t, area: Node, scene_path: String) -> WorldEnvironment:
	var we := area.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if we == null:
		for c in area.get_children():
			if c is WorldEnvironment:
				we = c as WorldEnvironment
				break
	t.assert_true(we != null, "%s must have a WorldEnvironment node" % scene_path)
	return we


## Find the node named WaterMist anywhere under `area`; fail the test if absent.
func _find_water_mist(t, area: Node, scene_path: String) -> FogVolume:
	var fv := _find_node_named(area, "WaterMist")
	if fv == null:
		t.assert_true(false, "%s must contain a FogVolume node named 'WaterMist'" % scene_path)
		return null
	t.assert_true(fv is FogVolume, "%s: node 'WaterMist' must be a FogVolume (got %s)" % [scene_path, fv.get_class()])
	return fv as FogVolume


func _find_node_named(node: Node, wanted: String) -> Node:
	for c in node.get_children():
		if c.name == wanted:
			return c
		var deep := _find_node_named(c, wanted)
		if deep != null:
			return deep
	return null


## World-space corners of a FogVolume's box. FogVolume.size is the FULL
## extent (probed: size (9,1,3) gives an instance AABB of
## P(-4.5,-0.5,-1.5) S(9,1,3)), so corners are at +/-size*0.5, transformed
## by global_transform to honour rotation and scale.
func _global_bounds(fv: FogVolume) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var xf := fv.global_transform
	var half: Vector3 = fv.size * 0.5
	for i in range(8):
		var cx := -half.x if (i & 1) == 0 else half.x
		var cy := -half.y if (i & 2) == 0 else half.y
		var cz := -half.z if (i & 4) == 0 else half.z
		out.append(xf * Vector3(cx, cy, cz))
	return out

## Coverage failures of the bounds against the water box: must cover the box
## in x and z, and stay at most `height` above the water surface. Empty when ok.
func _coverage_failures(bounds: Array[Vector3], water: Box, height: float) -> Array[String]:
	var fails: Array[String] = []
	if bounds.size() != 8:
		fails.append("WaterMist bounds must have 8 corners (got %d)" % bounds.size())
		return fails
	var min_v: Vector3 = bounds[0]
	var max_v: Vector3 = bounds[0]
	for p in bounds:
		min_v = min_v.min(p)
		max_v = max_v.max(p)
	var wx0 := water.center.x - water.size.x * 0.5
	var wx1 := water.center.x + water.size.x * 0.5
	var wz0 := water.center.z - water.size.z * 0.5
	var wz1 := water.center.z + water.size.z * 0.5
	# +0.001: float32 corners of a perfectly-sized box round a hair inside.
	if not (min_v.x <= wx0 + 0.001 and max_v.x >= wx1 - 0.001):
		fails.append("must cover the water box in x ([%.2f, %.2f] vs mist [%.2f, %.2f])" % [wx0, wx1, min_v.x, max_v.x])
	if not (min_v.z <= wz0 + 0.001 and max_v.z >= wz1 - 0.001):
		fails.append("must cover the water box in z ([%.2f, %.2f] vs mist [%.2f, %.2f])" % [wz0, wz1, min_v.z, max_v.z])
	var surface_y := water.center.y + water.size.y * 0.5
	if max_v.y > surface_y + height + 0.001:
		fails.append("top (%.3f) must be at most %.3f above the water surface (%.3f)" % [max_v.y, height, surface_y])
	return fails


func test_look_json_has_mist_keys(t) -> void:
	var look := _load_look(t)
	if look.is_empty():
		return
	t.assert_true(look.has("mist_density"), "data/look.json must contain 'mist_density'")
	t.assert_true(look.has("mist_height_m"), "data/look.json must contain 'mist_height_m'")
	t.assert_true(look.has("mist_color"), "data/look.json must contain 'mist_color'")
	var density := float(look.get("mist_density", -1.0))
	t.assert_true(density > 0.0, "look.mist_density must be > 0 (got %s)" % str(density))
	var height := float(look.get("mist_height_m", -1.0))
	t.assert_true(height >= 0.2 and height <= 2.0, "look.mist_height_m must be in [0.2, 2.0] (got %s)" % str(height))
	var color: Variant = look.get("mist_color")
	t.assert_true(color is Array and (color as Array).size() == 3, "look.mist_color must be an array of 3 numbers (got %s)" % str(color))
	if color is Array and (color as Array).size() == 3:
		for c in color as Array:
			t.assert_true(c is float or c is int, "look.mist_color entries must be numbers (got %s)" % str(c))


func test_pond_environment_has_volumetric_fog(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var area := _instantiate_area(t, POND_SCENE, root)
	if area == null:
		return
	var we := _world_environment(t, area, POND_SCENE)
	t.assert_true(
		we != null and we.environment != null and we.environment.volumetric_fog_enabled,
		"pond WorldEnvironment must have volumetric_fog_enabled == true (FogVolume needs it)"
	)
	area.free()


func test_pond_water_mist_covers_water(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var look := _load_look(t)
	var water := _water_box(t, "pond")
	var area := _instantiate_area(t, POND_SCENE, root)
	if area == null:
		return
	if look.is_empty():
		area.free()
		return
	var fv := _find_water_mist(t, area, POND_SCENE)
	if fv == null:
		area.free()
		return
	var height := float(look.get("mist_height_m", 0.0))
	for fail in _coverage_failures(_global_bounds(fv), water, height):
		t.assert_true(false, "WaterMist %s" % fail)
	var mat := fv.material as FogMaterial
	t.assert_true(mat != null, "WaterMist must have a FogMaterial (got %s)" % type_string(typeof(fv.material)))
	if mat != null:
		t.assert_near(mat.density, float(look.get("mist_density", -1.0)), 0.0001,
			"WaterMist material density must equal look.mist_density")
	area.free()


func test_pond_has_water_mist(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var area := _instantiate_area(t, POND_SCENE, root)
	if area == null:
		return
	_find_water_mist(t, area, POND_SCENE)
	area.free()


## Sanity-check the bounds/coverage math on probe FogVolumes: one sized and
## centred on the water box passes; shrunk, offset or too-tall ones fail.
func test_water_mist_geometry_selfcheck(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var water := _water_box(t, "pond")
	var height := 1.0
	var fv := FogVolume.new()
	root.add_child(fv)
	fv.size = water.size
	fv.global_transform = Transform3D(Basis(), water.center)
	var first_fails := _coverage_failures(_global_bounds(fv), water, height)
	t.assert_true(first_fails.is_empty(),
		"selfcheck: a WaterMist sized and centred on the water box must pass (%s)" % str(first_fails))
	fv.size = water.size * 0.5
	t.assert_true(not _coverage_failures(_global_bounds(fv), water, height).is_empty(),
		"selfcheck: a shrunk WaterMist must fail")
	fv.size = water.size
	fv.global_position += Vector3(1.0, 0.0, 0.0)
	t.assert_true(not _coverage_failures(_global_bounds(fv), water, height).is_empty(),
		"selfcheck: a WaterMist offset by a metre must fail")
	fv.global_position = water.center
	fv.global_position.y += 5.0
	t.assert_true(not _coverage_failures(_global_bounds(fv), water, height).is_empty(),
		"selfcheck: a WaterMist with its top above surface+height must fail")
	fv.free()


# Tiny value box used to carry the water extents without a Vector4 stand-in.
class Box:
	var center: Vector3 = Vector3.ZERO
	var size: Vector3 = Vector3.ZERO
