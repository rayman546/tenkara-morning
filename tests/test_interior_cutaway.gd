extends RefCounted
# Failing tests for the interior roof cutaway + near-DOF off + raised ice bed
# (fm-cutaway-impl): occlusion_cutout(.gdshader and its _double twin) must
# declare a "cutaway_y" uniform and discard fragments above it in world Y in
# the perspective pass; data/areas/fish_market.json sets interior_cutaway_y
# (~2.72) and lifts ice_bed.y to >= 0.95; data/areas/player_house.json sets
# interior_cutaway_y (~2.55); and both interior scenes hide the RoomShell
# "roof_shingles" mesh, push cutaway_y into every (non-roof) RoomShell
# ShaderMaterial, and turn Camera3D near-DOF off.
# Everything about the not-yet-delivered shaders/data/scene behaviour is
# accessed dynamically so missing files/uniforms/keys produce FAIL lines,
# never SCRIPT ERROR. Runner is synchronous: no await.

const SHADER_MAIN := "res://game/shaders/occlusion_cutout.gdshader"
const SHADER_DOUBLE := "res://game/shaders/occlusion_cutout_double.gdshader"
const FM_AREA_ID := "fish_market"
const FM_AREA_JSON := "res://data/areas/fish_market.json"
const FM_AREA_SCENE := "res://game/scenes/fish_market.tscn"
const PH_AREA_ID := "player_house"
const PH_AREA_JSON := "res://data/areas/player_house.json"
const PH_AREA_SCENE := "res://game/scenes/player_house.tscn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _instantiate_area(t, path: String) -> Node3D:
	if not FileAccess.file_exists(path):
		t.assert_true(false, "%s must exist" % path)
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load as a PackedScene" % path)
		return null
	var area := scene.instantiate() as Node3D
	if area == null:
		t.assert_true(false, "%s must instantiate" % path)
		return null
	_root().add_child(area)
	return area


func _free(area: Node3D) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


## Snapshot/restore of the Game area globals so a test never leaks state into
## the tests that run after it.
static func _area_state(g: Node) -> Array:
	return [str(g.get("current_area_id")), g.get("current_area_data")]


static func _restore_area_state(g: Node, snap: Array) -> void:
	g.set("current_area_id", snap[0])
	g.set("current_area_data", snap[1])


static func _parse_area_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


## True when some "world Y above cutaway_y" comparison (">" with the world-Y
## source on the left, or the reversed "cutaway_y < ..." order) appears close
## to a cutaway_y mention inside `win`.
static func _has_above_cutaway_cmp(win: String) -> bool:
	var idx := win.find("cutaway_y")
	while idx != -1:
		var lo := maxi(0, idx - 48)
		var hi := mini(win.length(), idx + "cutaway_y".length() + 48)
		var near := win.substr(lo, hi - lo)
		if near.contains(">") or near.contains("<"):
			return true
		idx = win.find("cutaway_y", idx + 1)
	return false


## True when some "discard" statement sits in a window that also holds the
## perspective-pass guard (PROJECTION_MATRIX[3][3]), a world-space Y source
## (VERTEX/WORLD/MODEL .y), and an above-cutaway_y comparison — i.e. the
## fragment shader discards above the world-Y cutaway plane on the perspective
## pass, not merely somewhere in the file.
static func _has_cutaway_discard(src: String) -> bool:
	var idx := src.find("discard")
	while idx != -1:
		var start := maxi(0, idx - 600)
		var win := src.substr(start, idx - start + 8)
		if win.contains("cutaway_y") and win.contains("PROJECTION_MATRIX[3][3]") \
				and win.contains(".y") \
				and (win.contains("VERTEX") or win.contains("WORLD") or win.contains("MODEL")) \
				and _has_above_cutaway_cmp(win):
			return true
		idx = src.find("discard", idx + 1)
	return false


static func _find_node_named(root: Node, want: String) -> Node:
	if root.name == want:
		return root
	for ch in root.get_children():
		var found := _find_node_named(ch, want)
		if found != null:
			return found
	return null


static func _find_camera3d(root: Node) -> Camera3D:
	var cam := root as Camera3D
	if cam != null:
		return cam
	for ch in root.get_children():
		var found := _find_camera3d(ch)
		if found != null:
			return found
	return null


static func _mesh_paths_under(node: Node) -> Array:
	# [MeshInstance3D, bool in_roof]: every mesh under node; in_roof marks
	# meshes under a node named "roof_shingles" (excluded from cutaway_y).
	var out: Array = []
	if node.name == "roof_shingles":
		out.append([node, true])
	var mi := node as MeshInstance3D
	if mi != null and mi.mesh != null and node.name != "roof_shingles":
		out.append([mi, false])
	for ch in node.get_children():
		for entry in _mesh_paths_under(ch):
			out.append(entry)
	return out


static func _shader_mats_for(entry: Array) -> Array:
	var mats: Array = []
	var mi := entry[0] as MeshInstance3D
	if mi.material_override is ShaderMaterial:
		mats.append(mi.material_override as ShaderMaterial)
	if mi.mesh == null:
		return mats
	for si in mi.mesh.get_surface_count():
		# The occlusion wrap installs its ShaderMaterial twin as a surface
		# override, so check the override first, then the raw mesh material.
		var m := mi.get_surface_override_material(si)
		if m == null:
			m = mi.mesh.surface_get_material(si)
		if m is ShaderMaterial and not mats.has(m as ShaderMaterial):
			mats.append(m as ShaderMaterial)
	return mats


## 1) Both occlusion shaders declare "uniform float cutaway_y" and discard
## fragments above cutaway_y in world Y inside the perspective pass.
func test_occlusion_shaders_declare_cutaway(t) -> void:
	for path: String in [SHADER_MAIN, SHADER_DOUBLE]:
		t.assert_true(FileAccess.file_exists(path), "%s must exist" % path)
		if not FileAccess.file_exists(path):
			continue
		var src := FileAccess.get_file_as_string(path)
		t.assert_true(src.contains("uniform float cutaway_y"),
				"%s must declare 'uniform float cutaway_y'" % path)
		# _has_cutaway_discard already requires the perspective guard, a
		# world-Y source and an above-cutaway_y comparison around a discard.
		t.assert_true(_has_cutaway_discard(src),
				"%s must discard fragments above cutaway_y in world Y on the perspective pass" % path)


# 2) fish_market.json: interior_cutaway_y in (2.5, 2.95) and ice_bed.y >= 0.95.
func test_fish_market_cutaway_data(t) -> void:
	t.assert_true(FileAccess.file_exists(FM_AREA_JSON), "%s must exist" % FM_AREA_JSON)
	if not FileAccess.file_exists(FM_AREA_JSON):
		return
	var data := _parse_area_json(FM_AREA_JSON)
	t.assert_true(not data.is_empty(), "fish_market.json must parse as a Dictionary")
	if data.is_empty():
		return
	var cut: Variant = data.get("interior_cutaway_y", null)
	t.assert_true(cut is float or cut is int,
			"fish_market.json must set a numeric interior_cutaway_y (got %s)" % str(cut))
	if cut is float or cut is int:
		var y := float(cut)
		t.assert_true(y > 2.5 and y < 2.95,
				"fish_market interior_cutaway_y must sit in (2.5, 2.95) (got %.3f)" % y)
	var ib: Variant = data.get("ice_bed", null)
	t.assert_true(ib is Dictionary, "fish_market.json must declare an ice_bed dict (got %s)" % str(ib))
	if ib is Dictionary:
		var bed_y: Variant = (ib as Dictionary).get("y", null)
		t.assert_true(bed_y is float or bed_y is int,
				"ice_bed must declare a numeric y (got %s)" % str(bed_y))
		if bed_y is float or bed_y is int:
			t.assert_true(float(bed_y) >= 0.95,
					"ice_bed.y must be >= 0.95 for the raised ice bed (got %s)" % str(bed_y))


# 3) player_house.json: interior_cutaway_y in (2.3, 2.75).
func test_player_house_cutaway_data(t) -> void:
	t.assert_true(FileAccess.file_exists(PH_AREA_JSON), "%s must exist" % PH_AREA_JSON)
	if not FileAccess.file_exists(PH_AREA_JSON):
		return
	var data := _parse_area_json(PH_AREA_JSON)
	t.assert_true(not data.is_empty(), "player_house.json must parse as a Dictionary")
	if data.is_empty():
		return
	var cut: Variant = data.get("interior_cutaway_y", null)
	t.assert_true(cut is float or cut is int,
			"player_house.json must set a numeric interior_cutaway_y (got %s)" % str(cut))
	if cut is float or cut is int:
		var y := float(cut)
		t.assert_true(y > 2.3 and y < 2.75,
				"player_house interior_cutaway_y must sit in (2.3, 2.75) (got %.3f)" % y)


# 4) The real scenes: the RoomShell roof_shingles mesh is hidden, every
# (non-roof) RoomShell ShaderMaterial carries cutaway_y == interior_cutaway_y,
# and the area camera has near-DOF off.
func test_interior_scenes_cutaway(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var snap := _area_state(g)
	for area_id: String in [FM_AREA_ID, PH_AREA_ID]:
		var json_path := FM_AREA_JSON if area_id == FM_AREA_ID else PH_AREA_JSON
		var scene_path := FM_AREA_SCENE if area_id == FM_AREA_ID else PH_AREA_SCENE
		var data := _parse_area_json(json_path)
		var want_y := float(data.get("interior_cutaway_y", -1.0))
		t.assert_true(data.has("interior_cutaway_y"),
				"%s must set interior_cutaway_y before the scene test" % json_path)
		g.load_area(area_id)
		var area := _instantiate_area(t, scene_path)
		if area == null:
			continue
		var shell := area.get_node_or_null("RoomShell") as Node3D
		t.assert_true(shell != null, "%s must build a RoomShell node" % area_id)
		if shell != null:
			# The roof mesh is hidden outright.
			var roof := _find_node_named(shell, "roof_shingles")
			t.assert_true(roof != null, "%s RoomShell must contain a roof_shingles mesh" % area_id)
			if roof != null:
				t.assert_eq(bool(roof.visible), false,
						"%s RoomShell roof_shingles must be hidden (visible == false)" % area_id)
			# Every non-roof RoomShell ShaderMaterial carries cutaway_y.
			var mats_checked := 0
			for entry in _mesh_paths_under(shell):
				if bool(entry[1]):
					continue
				for sm in _shader_mats_for(entry):
					mats_checked += 1
					var node_name := str((entry[0] as MeshInstance3D).name)
					if sm.shader == null:
						t.assert_true(false,
								"%s RoomShell '%s' ShaderMaterial must carry a shader" % [area_id, node_name])
						continue
					var uniform_list: Array = sm.shader.get_shader_uniform_list()
					var has_uniform := false
					for u in uniform_list:
						if str((u as Dictionary).get("name", "")) == "cutaway_y":
							has_uniform = true
					if not has_uniform:
						t.assert_true(false,
								"%s RoomShell '%s' ShaderMaterial must declare cutaway_y" % [area_id, node_name])
						continue
					var param: Variant = sm.get_shader_parameter("cutaway_y")
					if not (param is float or param is int):
						t.assert_true(false,
								"%s RoomShell '%s' cutaway_y must be set to a number (got %s)" % [area_id, node_name, str(param)])
						continue
					t.assert_near(float(param), want_y, 0.001,
							"%s RoomShell '%s' cutaway_y" % [area_id, node_name])
			t.assert_true(mats_checked > 0,
					"%s RoomShell must expose at least one ShaderMaterial to carry cutaway_y" % area_id)
		# The area camera keeps near-DOF off for interiors.
		var cam := _find_camera3d(area)
		t.assert_true(cam != null, "%s must spawn a Camera3D" % area_id)
		if cam != null:
			var attrs: Variant = cam.attributes
			# Only CameraAttributesPractical carries dof_blur_near_*; reading it
			# off a base/tweaked attributes type would be an invalid get.
			t.assert_true(attrs is CameraAttributesPractical,
					"%s camera attributes must be CameraAttributesPractical (got %s)" % [area_id, str(attrs)])
			if attrs is CameraAttributesPractical:
				t.assert_eq(bool((attrs as CameraAttributesPractical).dof_blur_near_enabled), false,
						"%s interior camera must disable dof_blur_near (near-DOF off)" % area_id)
		_free(area)
	_restore_area_state(g, snap)