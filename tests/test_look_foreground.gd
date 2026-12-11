extends RefCounted

# Blurred foreground strip (docs/art/hd2d-look-target.md, Octopath-style):
# each area carries a strip of small 3D props (grass tufts, ferns, reeds,
# logs, rocks) that the near depth of field blurs. The strip rides in FRONT
# of the camera: Foreground.global_position.z tracks
# Camera3D.global_position.z - look.foreground_depth_m while its children
# keep fixed world x, so they slide past the angler when he walks sideways.
# area_base updates it at the end of _process, after the camera.
# These tests fail while no area builds or drives the strip.

const STREAM_SCENE := "res://game/scenes/stream.tscn"
const POND_SCENE := "res://game/scenes/pond.tscn"
const HUB_SCENE := "res://game/scenes/hub.tscn"

const AREA_IDS := ["stream", "pond", "hub"]
const VALID_KINDS := ["grass", "fern", "reeds", "log", "rock"]
const MIN_STRIP_CHILDREN := 6


func _load_json_dict(t, path: String, what: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable (%s)" % [path, what])
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object (%s)" % [path, what])
	if not (parsed is Dictionary):
		return {}
	return parsed as Dictionary


func _look(t) -> Dictionary:
	return _load_json_dict(t, "res://data/look.json", "look")


func _area_json(t, area_id: String) -> Dictionary:
	return _load_json_dict(t, "res://data/areas/%s.json" % area_id, "area")


func _scene_for(area_id: String) -> String:
	match area_id:
		"stream": return STREAM_SCENE
		"pond": return POND_SCENE
	return HUB_SCENE


func _instantiate_area(t, area_id: String, root: Node) -> Node3D:
	var scene_path := _scene_for(area_id)
	var scene := load(scene_path) as PackedScene
	t.assert_true(scene != null, "%s must load" % scene_path)
	if scene == null:
		return null
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % scene_path)
	if area != null:
		root.add_child(area)
	return area


## Walk every descendant of `root` (excluding root itself) and collect the
## ones that are `cls`.
func _descendants_of_type(root: Node, cls: String) -> Array[Node]:
	var out: Array[Node] = []
	for c in root.get_children():
		if c.is_class(cls):
			out.append(c)
		out.append_array(_descendants_of_type(c, cls))
	return out


## The local AABB corners: aabb.position and aabb.end mixed on each axis.
func _aabb_corners(aabb: AABB) -> Array[Vector3]:
	var p: Vector3 = aabb.position
	var e: Vector3 = aabb.end
	var out: Array[Vector3] = []
	for i in range(8):
		out.append(Vector3(
			e.x if (i & 1) == 0 else p.x,
			e.y if (i & 2) == 0 else p.y,
			e.z if (i & 4) == 0 else p.z
		))
	return out


# ---------------------------------------------------------------- data tests


func test_look_json_has_foreground_depth(t) -> void:
	var look := _look(t)
	if look.is_empty():
		return
	t.assert_true(look.has("foreground_depth_m"), "data/look.json must contain 'foreground_depth_m'")
	var depth := float(look.get("foreground_depth_m", -1.0))
	t.assert_true(depth > 0.0, "look.foreground_depth_m must be > 0 (got %s)" % str(depth))


func test_area_jsons_define_foreground(t) -> void:
	for area_id in AREA_IDS:
		var area := _area_json(t, area_id)
		if area.is_empty():
			continue
		var fg: Variant = area.get("foreground")
		t.assert_true(fg is Dictionary, "data/areas/%s.json must have a 'foreground' object" % area_id)
		if not (fg is Dictionary):
			continue
		var kinds: Variant = (fg as Dictionary).get("kinds")
		t.assert_true(kinds is Array, "%s: foreground.kinds must be an Array (got %s)" % [area_id, type_string(typeof(kinds))])
		if kinds is Array:
			var arr := kinds as Array
			t.assert_true(not arr.is_empty(), "%s: foreground.kinds must be non-empty" % area_id)
			for k in arr:
				t.assert_true(VALID_KINDS.has(k), "%s: foreground.kinds entry '%s' must be one of %s" % [area_id, str(k), str(VALID_KINDS)])
		var spacing: Variant = (fg as Dictionary).get("spacing_m")
		t.assert_true(spacing is float or spacing is int, "%s: foreground.spacing_m must be a number (got %s)" % [area_id, str(spacing)])
		if spacing is float or spacing is int:
			t.assert_true(float(spacing) > 0.0, "%s: foreground.spacing_m must be > 0 (got %s)" % [area_id, str(spacing)])


# --------------------------------------------------------- structure tests


## Assert the area has a direct child Node3D named Foreground carrying at
## least 6 prop children, none of which (nor any descendant) is a
## CollisionObject3D. Returns the strip or null when absent.
func _foreground_strip(t, area: Node3D, area_id: String) -> Node3D:
	var fg := area.get_node_or_null("Foreground")
	if fg == null:
		t.assert_true(false, "%s (%s) must have a direct child Node3D named 'Foreground'" % [area_id, _scene_for(area_id)])
		return null
	t.assert_true(fg is Node3D, "%s: 'Foreground' must be a Node3D (got %s)" % [area_id, fg.get_class()])
	var strip := fg as Node3D
	if strip == null:
		return null
	t.assert_true(strip.get_child_count() >= MIN_STRIP_CHILDREN,
		"%s: Foreground must carry at least %d prop children (got %d)" % [area_id, MIN_STRIP_CHILDREN, strip.get_child_count()])
	var colliders := _descendants_of_type(strip, "CollisionObject3D")
	t.assert_true(colliders.is_empty(),
		"%s: Foreground props must not be collidable (found %d CollisionObject3D under Foreground)" % [area_id, colliders.size()])
	return strip


func test_stream_has_foreground_strip(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var area := _instantiate_area(t, "stream", root)
	if area == null:
		return
	_foreground_strip(t, area, "stream")
	area.free()


func test_pond_has_foreground_strip(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var area := _instantiate_area(t, "pond", root)
	if area == null:
		return
	_foreground_strip(t, area, "pond")
	area.free()


func test_hub_has_foreground_strip(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var area := _instantiate_area(t, "hub", root)
	if area == null:
		return
	_foreground_strip(t, area, "hub")
	area.free()


# ------------------------------------------------- follow / never-cover tests


## foreground_depth_m from look.json, asserted > 0; -1 (and a failure) when
## absent or invalid, so the follow tests skip instead of failing twice.
func _foreground_depth(t) -> float:
	var look := _look(t)
	t.assert_true(look.has("foreground_depth_m"), "data/look.json must contain 'foreground_depth_m'")
	var depth := float(look.get("foreground_depth_m", -1.0))
	t.assert_true(depth > 0.0, "look.foreground_depth_m must be > 0 (got %s)" % str(depth))
	return depth if depth > 0.0 else -1.0


## Run the full placement check for one area at the three angler z positions
## (spawn, bounds.min_z, bounds.max_z, always at spawn x): the strip's z must
## ride at camera z - foreground_depth_m, at least two of its props must be
## inside the camera frustum, and every frustum-visible corner of every
## prop's global AABB must unproject BELOW the angler's feet on screen (the
## props never cover him).
func _foreground_follows_camera(t, area: Node3D, area_id: String, look_depth: float) -> void:
	var data := _area_json(t, area_id)
	if data.is_empty():
		return
	var spawn: Variant = data.get("spawn")
	var bounds: Variant = data.get("bounds")
	t.assert_true(spawn is Array, "%s: area json must have a 'spawn' array" % area_id)
	t.assert_true(bounds is Dictionary, "%s: area json must have a 'bounds' object" % area_id)
	if not (spawn is Array) or not (bounds is Dictionary):
		return
	var spawn_p := _vec3_from(spawn as Array, Vector3.ZERO)
	var b := bounds as Dictionary
	var min_z := float(b.get("min_z", 0.0))
	var max_z := float(b.get("max_z", 0.0))

	var angler := area.get_node_or_null("Angler") as Node3D
	var cam := area.get_node_or_null("Camera3D") as Camera3D
	t.assert_true(angler != null, "%s: area must have a child named 'Angler'" % area_id)
	t.assert_true(cam != null, "%s: area must have a child Camera3D named 'Camera3D'" % area_id)
	if angler == null or cam == null:
		return
	var strip := _foreground_strip(t, area, area_id)
	if strip == null:
		return

	for z in [spawn_p.z, min_z, max_z]:
		angler.global_position = Vector3(spawn_p.x, spawn_p.y, z)
		# Two full-delta frames: the camera lerp factor min(1, 1.0 * 8) == 1,
		# so the camera lands exactly on its target and stays there.
		area._process(1.0)
		area._process(1.0)
		var tag := "%s @ angler z=%.2f" % [area_id, z]

		# a) the strip rides in front of the camera by exactly foreground_depth_m
		t.assert_near(strip.global_position.z, cam.global_position.z - look_depth, 0.01,
			"%s: Foreground.global_position.z must be Camera3D z - foreground_depth_m" % tag)

		# b) the strip is actually on screen
		var visible_props := 0
		for c in strip.get_children():
			if (c as Node3D) != null and cam.is_position_in_frustum((c as Node3D).global_position):
				visible_props += 1
		t.assert_true(visible_props >= 2,
			"%s: at least 2 Foreground children must be inside the camera frustum (got %d)" % [tag, visible_props])

		# c) every visible prop corner stays BELOW the angler's feet on screen:
		# screen y grows downwards, so a corner covering the angler would
		# unproject at a y smaller than his feet. A strip that draws no meshes
		# (or whose meshes never show) would pass vacuously, so the mesh count
		# and the number of corners actually checked are asserted too.
		var meshes := _descendants_of_type(strip, "MeshInstance3D")
		t.assert_true(not meshes.is_empty(),
			"%s: Foreground must contain MeshInstance3D props (the strip would draw nothing without them)" % tag)
		var feet_y := cam.unproject_position(angler.global_position).y
		var corners_checked := 0
		for mi in meshes:
			var mesh := mi as MeshInstance3D
			for local_corner in _aabb_corners(mesh.get_aabb()):
				var world_corner := mesh.global_transform * local_corner
				if not cam.is_position_in_frustum(world_corner):
					continue
				corners_checked += 1
				var screen := cam.unproject_position(world_corner)
				t.assert_true(screen.y > feet_y,
					"%s: prop '%s' corner unprojects at screen y %.1f, above the angler's feet (%.1f): the foreground would cover him" % [tag, mesh.name, screen.y, feet_y])
		t.assert_true(corners_checked >= 1,
			"%s: the never-cover check must not be vacuous: no prop AABB corner was inside the camera frustum (meshes found: %d)" % [tag, meshes.size()])


func _vec3_from(a: Array, fallback: Vector3) -> Vector3:
	if a.size() < 3:
		return fallback
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func test_stream_foreground_follows_camera(t) -> void:
	var depth := _foreground_depth(t)
	if depth <= 0.0:
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var area := _instantiate_area(t, "stream", root)
	if area == null:
		return
	_foreground_follows_camera(t, area, "stream", depth)
	area.free()


func test_pond_foreground_follows_camera(t) -> void:
	var depth := _foreground_depth(t)
	if depth <= 0.0:
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var area := _instantiate_area(t, "pond", root)
	if area == null:
		return
	_foreground_follows_camera(t, area, "pond", depth)
	area.free()


func test_hub_foreground_follows_camera(t) -> void:
	var depth := _foreground_depth(t)
	if depth <= 0.0:
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var area := _instantiate_area(t, "hub", root)
	if area == null:
		return
	_foreground_follows_camera(t, area, "hub", depth)
	area.free()
