extends RefCounted
# Failing tests for the screen-space occlusion cutout pass (m16-t5-occlusion-bubble,
# Pillar 3 "a diorama at dawn" + Pillar 5 "unhurried, never punished": the player stays
# readable behind tall buildings and trees). These tests fail cleanly while
# game/shaders/occlusion_cutout.gdshader and occlusion_cutout_double.gdshader, the
# [shader_globals] entries in project.godot and the lot/tree/prop material wiring in
# area_base.gd do not exist yet. Nothing here edits production code: every assert is
# written against the real production call paths (Game.load_area, scene instantiate,
# RenderingServer global parameters, apply_season_palette).

const OCCLUSION_SHADER_PATH := "res://game/shaders/occlusion_cutout.gdshader"
const OCCLUSION_DOUBLE_SHADER_PATH := "res://game/shaders/occlusion_cutout_double.gdshader"
const TERRAIN_TILE_SHADER_PATH := "res://game/shaders/terrain_tile.gdshader"
const GROUND_SHADER_PATH := "res://game/shaders/ground.gdshader"
const ROCK_SHADER_PATH := "res://game/shaders/rock.gdshader"

# The 16 town lots (15 lot ids + the player's own house) that must be cut out.
const LOT_IDS := ["L1", "L2", "L3", "L4", "L5", "L6", "L7", "L8", "L9", "L10",
	"L11", "L12", "L13", "L14", "L15", "HOUSE"]


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


# Game.load_area() also applies the area's SceneLook overrides; loading 'stream' again
# puts the look back to the reference area so one test cannot leak into another.
func _restore_stream(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g != null:
		g.call("load_area", "stream2")


func _load_area(t, area_id: String) -> bool:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return false
	var area: Dictionary = g.call("load_area", area_id)
	if area.is_empty():
		t.assert_true(false, "Game.load_area('%s') must return a non-empty area" % area_id)
		return false
	return true


func _text_file(t, path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return ""
	return f.get_as_text()


func _collect_mesh_instances(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_mesh_instances(c, out)


# The ShaderMaterial actually drawn for surface si of mi: the surface override when
# there is one, else the node's material_override, else null.
func _drawn_material(mi: MeshInstance3D, si: int) -> Material:
	var m := mi.get_surface_override_material(si)
	if m == null:
		m = mi.material_override
	return m


# The resource path of the ShaderMaterial a node surface uses ("" when none).
func _shader_path_of(mat: Material) -> String:
	if mat is ShaderMaterial:
		var sh := (mat as ShaderMaterial).shader
		return "" if sh == null else sh.resource_path
	return ""


func _is_occlusion_path(path: String) -> bool:
	return path == OCCLUSION_SHADER_PATH or path == OCCLUSION_DOUBLE_SHADER_PATH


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


# A global shader parameter as a float; fails the test (and returns INF) when the
# parameter is not set or is not a float, instead of raising a script error on null.
func _global_float(t, param: String) -> float:
	var v: Variant = RenderingServer.global_shader_parameter_get(param)
	if not (v is float):
		t.assert_true(false,
			"global shader parameter '%s' must be set to a float (got %s)" % [param, str(v)])
		return INF
	return float(v)


# The same for a vec3 global; fails (and returns a huge vector) when unset.
func _global_vec3(t, param: String) -> Vector3:
	var v: Variant = RenderingServer.global_shader_parameter_get(param)
	if not (v is Vector3):
		t.assert_true(false,
			"global shader parameter '%s' must be set to a Vector3 (got %s)" % [param, str(v)])
		return Vector3(INF, INF, INF)
	return v as Vector3


# A ShaderMaterial parameter as a float, or INF when missing (fails the test).
func _mat_float(t, sm: ShaderMaterial, param: String) -> float:
	var v: Variant = sm.get_shader_parameter(param)
	if not (v is float):
		t.assert_true(false,
			"%s must set the float parameter '%s' (got %s)" % [sm.resource_path, param, str(v)])
		return INF
	return float(v)


# 1) The two cutout shaders exist and load, both declare the two global uniforms and
# the two bubble-shape uniforms (cutout_screen_fraction, cutout_core_ratio), avoid
# aspect-ratio scaling (no VIEWPORT_SIZE.x / SCREEN_PIXEL_SIZE.x), guard the shadow
# pass with PROJECTION_MATRIX[3][3], discard pixels, dither with FRAGCOORD and use
# diffuse_burley; the single-pass shader culls back faces, the double-pass one
# disables culling. And project.godot declares the [shader_globals] section with
# player_world_pos and occlusion_active.
func test_shader_files_and_global_uniform_declared(t) -> void:
	var godot_text := _text_file(t, "res://project.godot")
	if godot_text != "":
		t.assert_true(godot_text.contains("[shader_globals]"),
			"project.godot must declare a [shader_globals] section")
		t.assert_true(godot_text.contains("player_world_pos="),
			"project.godot [shader_globals] must declare player_world_pos")
		t.assert_true(godot_text.contains("occlusion_active="),
			"project.godot [shader_globals] must declare occlusion_active")

	for path: String in [OCCLUSION_SHADER_PATH, OCCLUSION_DOUBLE_SHADER_PATH]:
		t.assert_true(FileAccess.file_exists(path), "%s must exist" % path)
		if not FileAccess.file_exists(path):
			continue
		var sh := load(path) as Shader
		t.assert_true(sh != null, "%s must load as a Shader" % path)
		if sh == null:
			continue
		var text := _text_file(t, path)
		if text == "":
			continue
		t.assert_true(text.contains("global uniform vec3 player_world_pos"),
			"%s must declare 'global uniform vec3 player_world_pos'" % path)
		t.assert_true(text.contains("global uniform float occlusion_active"),
			"%s must declare 'global uniform float occlusion_active'" % path)
		var code := _strip_comments(text)
		t.assert_true(code.contains("uniform float cutout_screen_fraction"),
			"%s must declare 'uniform float cutout_screen_fraction'" % path)
		t.assert_true(code.contains("uniform float cutout_core_ratio"),
			"%s must declare 'uniform float cutout_core_ratio'" % path)
		# Declared AND used: each name must appear beyond its declaration (comment-free),
		# so a declare-only shader cannot pass.
		t.assert_true(_occurrences(code, "cutout_screen_fraction") >= 2,
			"%s must use cutout_screen_fraction in the cutout distance math, not just declare it" % path)
		t.assert_true(_occurrences(code, "cutout_core_ratio") >= 2,
			"%s must use cutout_core_ratio in the cutout ellipse math, not just declare it" % path)
		# No aspect-ratio scaling: VIEWPORT_SIZE.x or SCREEN_PIXEL_SIZE.x both give it.
		t.assert_true(not code.contains("VIEWPORT_SIZE.x"),
			"%s must not use VIEWPORT_SIZE.x (aspect-ratio scaling in the cutout distance math)" % path)
		t.assert_true(not code.contains("SCREEN_PIXEL_SIZE.x"),
			"%s must not use SCREEN_PIXEL_SIZE.x (the same aspect-ratio math)" % path)
		# Positive checks on the comment-free code: shadow-pass guard, discard, dither
		# coordinates and the burley render mode.
		t.assert_true(code.contains("PROJECTION_MATRIX[3][3]"),
			"%s must guard the shadow pass with PROJECTION_MATRIX[3][3]" % path)
		t.assert_true(code.contains("discard"), "%s must use discard for the cutout" % path)
		t.assert_true(code.contains("FRAGCOORD"),
			"%s must use FRAGCOORD for ordered dithering" % path)
		t.assert_true(code.contains("diffuse_burley"),
			"%s must keep diffuse_burley in its render_mode" % path)

	if FileAccess.file_exists(OCCLUSION_SHADER_PATH):
		var single_text := _text_file(t, OCCLUSION_SHADER_PATH)
		if single_text != "":
			t.assert_true(single_text.contains("cull_back"),
				"%s must be a cull_back single-pass shader" % OCCLUSION_SHADER_PATH)
	if FileAccess.file_exists(OCCLUSION_DOUBLE_SHADER_PATH):
		var double_text := _text_file(t, OCCLUSION_DOUBLE_SHADER_PATH)
		if double_text != "":
			t.assert_true(double_text.contains("cull_disabled"),
				"%s must be a cull_disabled double-pass shader" % OCCLUSION_DOUBLE_SHADER_PATH)


# 2) With the town scene live, occlusion_active is 1.0 and player_world_pos tracks the
# angler's chest; every Lot_* building mesh surface draws through a cutout ShaderMaterial
# (albedo texture + cutout radii configured), while the Terrain keeps terrain_tile.gdshader.
# Freeing the town resets occlusion_active to 0.0.
func test_town_buildings_use_occlusion_shader_and_global_uniform(t) -> void:
	if not _load_area(t, "town"):
		_restore_stream(t)
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load("res://game/scenes/town.tscn") as PackedScene
	t.assert_true(scene != null, "res://game/scenes/town.tscn must load")
	if scene == null:
		_restore_stream(t)
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "town.tscn must instantiate")
	if area == null:
		_restore_stream(t)
		return
	root.add_child(area)

	var angler := area.get_node_or_null("Angler") as Node3D
	t.assert_true(angler != null, "the town scene must contain the 'Angler' node")
	var want := Vector3.ZERO
	if angler != null:
		want = angler.global_position + Vector3(0.0, 0.9, 0.0)
	# Under --headless the dummy renderer returns null from global_shader_parameter_get
	# even after global_shader_parameter_set(), so fall back to the area's own query
	# methods when the global parameter is unreadable.
	if RenderingServer.global_shader_parameter_get("occlusion_active") != null:
		var active := _global_float(t, "occlusion_active")
		if active != INF:
			t.assert_near(active, 1.0, 0.01,
				"occlusion_active must be 1.0 while the town is live")
		if angler != null:
			var got := _global_vec3(t, "player_world_pos")
			t.assert_near(got.distance_to(want), 0.0, 0.15,
				"player_world_pos must track the angler's chest (angler.global_position + 0.9 m up)")
	else:
		t.assert_true(area.has_method("is_occlusion_active"),
			"the town area must expose is_occlusion_active() for the dummy renderer")
		if area.has_method("is_occlusion_active"):
			t.assert_true(area.call("is_occlusion_active") == true,
				"is_occlusion_active() must return true while the town is live")
		t.assert_true(area.has_method("get_occlusion_player_pos"),
			"the town area must expose get_occlusion_player_pos() for the dummy renderer")
		if area.has_method("get_occlusion_player_pos") and angler != null:
			var ppos: Variant = area.call("get_occlusion_player_pos")
			t.assert_true(ppos is Vector3,
				"get_occlusion_player_pos() must return a Vector3 (got %s)" % str(ppos))
			if ppos is Vector3:
				t.assert_true((ppos as Vector3).distance_to(want) <= 0.15,
					"get_occlusion_player_pos() must be within 0.15 m of the angler's chest")

	for lot_id: String in LOT_IDS:
		var lot := area.get_node_or_null("Lot_" + lot_id)
		t.assert_true(lot is Node3D, "the town scene must have a 'Lot_%s' node" % lot_id)
		if lot == null:
			continue
		var mis: Array = []
		_collect_mesh_instances(lot, mis)
		t.assert_true(not mis.is_empty(), "Lot_%s must contain at least one MeshInstance3D" % lot_id)
		for mraw in mis:
			var mi := mraw as MeshInstance3D
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var mat := _drawn_material(mi, si)
				var where := "Lot_%s surface %d" % [lot_id, si]
				if not (mat is ShaderMaterial):
					t.assert_true(false, "%s must draw through a ShaderMaterial" % where)
					continue
				var sm := mat as ShaderMaterial
				var path := _shader_path_of(sm)
				t.assert_true(_is_occlusion_path(path),
					"%s must use an occlusion cutout shader (got '%s')" % [where, path])
				var albedo: Variant = sm.get_shader_parameter("albedo_texture")
				t.assert_true(albedo is Texture2D,
					"%s must set an albedo_texture on the cutout material" % where)
				var fraction := _mat_float(t, sm, "cutout_screen_fraction")
				t.assert_true(fraction >= 0.30 and fraction <= 0.50,
					"%s cutout_screen_fraction must be in [0.30, 0.50] (got %s)" % [where, str(fraction)])
				t.assert_near(fraction, 0.40, 0.005,
					"%s cutout_screen_fraction must be ~0.40" % where)
				var core := _mat_float(t, sm, "cutout_core_ratio")
				t.assert_near(core, 0.60, 0.01,
					"%s cutout_core_ratio must be ~0.60" % where)

	# Regression: the town terrain keeps terrain_tile.gdshader, never the cutout shader.
	var terrain := area.get_node_or_null("Terrain")
	t.assert_true(terrain != null, "the town scene must have a 'Terrain' node")
	if terrain != null:
		var t_mis: Array = []
		_collect_mesh_instances(terrain, t_mis)
		for mraw in t_mis:
			var mi := mraw as MeshInstance3D
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var sp := _shader_path_of(_drawn_material(mi, si))
				t.assert_eq(sp, TERRAIN_TILE_SHADER_PATH,
					"town Terrain surface %d must keep terrain_tile.gdshader" % si)
				t.assert_true(not _is_occlusion_path(sp),
					"town Terrain surface %d must NOT use an occlusion cutout shader" % si)

	area.free()
	if RenderingServer.global_shader_parameter_get("occlusion_active") != null:
		var after := _global_float(t, "occlusion_active")
		if after != INF:
			t.assert_near(after, 0.0, 0.01,
				"occlusion_active must reset to 0.0 after the town scene is freed")
	_restore_stream(t)


# 3) With the stream2 scene live, every Tree_0..Tree_7 and Prop_0..Prop_4 mesh surface
# draws through an occlusion cutout ShaderMaterial (at least one surface through the
# double-sided variant), each occlusion surface's cutout radii match the values in
# data/tuning.json, and the terrain keeps its existing ground/rock shaders (never an
# occlusion cutout).
func test_stream2_trees_and_props_use_occlusion_shader(t) -> void:
	if not _load_area(t, "stream2"):
		_restore_stream(t)
		return
	# The expected cutout radii come from tuning.json, not from literals.
	var want_sf := INF
	var want_cr := INF
	var tt: Variant = JSON.parse_string(_text_file(t, "res://data/tuning.json"))
	if tt is Dictionary:
		var vsf: Variant = (tt as Dictionary).get("occlusion_screen_fraction", null)
		if vsf is float:
			want_sf = float(vsf)
		var vcr: Variant = (tt as Dictionary).get("occlusion_core_ratio", null)
		if vcr is float:
			want_cr = float(vcr)
	t.assert_true(want_sf != INF and want_cr != INF,
		"data/tuning.json must carry float occlusion_screen_fraction and occlusion_core_ratio for the stream2 comparison")
	var saw_double := false
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "res://game/scenes/stream2.tscn must load")
	if scene == null:
		_restore_stream(t)
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "stream2.tscn must instantiate")
	if area == null:
		_restore_stream(t)
		return
	root.add_child(area)

	for i in range(8):
		var holder := area.get_node_or_null("Tree_%d" % i)
		t.assert_true(holder is Node3D, "the stream2 scene must have a 'Tree_%d' node" % i)
		if holder == null:
			continue
		var mis: Array = []
		_collect_mesh_instances(holder, mis)
		t.assert_true(not mis.is_empty(), "Tree_%d must contain at least one MeshInstance3D" % i)
		for mraw in mis:
			var mi := mraw as MeshInstance3D
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var mat := _drawn_material(mi, si)
				var sp := _shader_path_of(mat)
				t.assert_true(_is_occlusion_path(sp),
					"Tree_%d surface %d must use an occlusion cutout shader (got '%s')" % [i, si, sp])
				if sp == OCCLUSION_DOUBLE_SHADER_PATH:
					saw_double = true
				if not (mat is ShaderMaterial):
					t.assert_true(false, "Tree_%d surface %d must draw through a ShaderMaterial" % [i, si])
					continue
				var sm := mat as ShaderMaterial
				var where := "Tree_%d surface %d" % [i, si]
				if want_sf != INF:
					t.assert_near(_mat_float(t, sm, "cutout_screen_fraction"), want_sf, 0.001,
						"%s cutout_screen_fraction must equal tuning.json occlusion_screen_fraction" % where)
				if want_cr != INF:
					t.assert_near(_mat_float(t, sm, "cutout_core_ratio"), want_cr, 0.001,
						"%s cutout_core_ratio must equal tuning.json occlusion_core_ratio" % where)
	for i in range(5):
		var holder := area.get_node_or_null("Prop_%d" % i)
		t.assert_true(holder is Node3D, "the stream2 scene must have a 'Prop_%d' node" % i)
		if holder == null:
			continue
		var mis: Array = []
		_collect_mesh_instances(holder, mis)
		t.assert_true(not mis.is_empty(), "Prop_%d must contain at least one MeshInstance3D" % i)
		for mraw in mis:
			var mi := mraw as MeshInstance3D
			if mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var mat := _drawn_material(mi, si)
				var sp := _shader_path_of(mat)
				t.assert_true(_is_occlusion_path(sp),
					"Prop_%d surface %d must use an occlusion cutout shader (got '%s')" % [i, si, sp])
				if sp == OCCLUSION_DOUBLE_SHADER_PATH:
					saw_double = true
				if not (mat is ShaderMaterial):
					t.assert_true(false, "Prop_%d surface %d must draw through a ShaderMaterial" % [i, si])
					continue
				var sm := mat as ShaderMaterial
				var where := "Prop_%d surface %d" % [i, si]
				if want_sf != INF:
					t.assert_near(_mat_float(t, sm, "cutout_screen_fraction"), want_sf, 0.001,
						"%s cutout_screen_fraction must equal tuning.json occlusion_screen_fraction" % where)
				if want_cr != INF:
					t.assert_near(_mat_float(t, sm, "cutout_core_ratio"), want_cr, 0.001,
						"%s cutout_core_ratio must equal tuning.json occlusion_core_ratio" % where)

	# Regression: no terrain surface may pick up a cutout shader; the baked terrain keeps
	# its existing shaders (surface 0 is the 'rock' material on rock.gdshader, the grass
	# surface keeps ground.gdshader).
	var terrain := area.get_node_or_null("Terrain")
	t.assert_true(terrain != null, "the stream2 scene must have a 'Terrain' node")
	if terrain != null:
		var t_mis: Array = []
		_collect_mesh_instances(terrain, t_mis)
		t.assert_true(not t_mis.is_empty(), "stream2 Terrain must contain a MeshInstance3D")
		for mraw in t_mis:
			var mi := mraw as MeshInstance3D
			if mi.mesh == null:
				continue
			t.assert_true(mi.mesh.get_surface_count() > 0,
				"stream2 Terrain must keep its baked surfaces")
			for si in mi.mesh.get_surface_count():
				var sp := _shader_path_of(_drawn_material(mi, si))
				t.assert_true(not _is_occlusion_path(sp),
					"stream2 Terrain surface %d must NOT use an occlusion cutout shader" % si)
				var orig := mi.mesh.surface_get_material(si)
				var oname := "" if orig == null else orig.resource_name
				match oname:
					"grass":
						t.assert_eq(sp, GROUND_SHADER_PATH,
							"stream2 Terrain grass surface must keep ground.gdshader")
					_:
						t.assert_eq(sp, ROCK_SHADER_PATH,
							"stream2 Terrain '%s' surface must keep rock.gdshader" % oname)

	t.assert_true(saw_double,
		"at least one stream2 Tree/Prop surface must use the double-sided occlusion cutout shader")

	area.free()
	_restore_stream(t)


# 4) The retired hub is gone: its ShopCounter / FishMarketStall checks move to
# town, whose model props draw through the occlusion cutout shader, and
# apply_season_palette() completes cleanly there (the leaf material, when the
# area builds one, is converted to a cutout ShaderMaterial).
func test_town_props_and_season_palette_compatible(t) -> void:
	if not _load_area(t, "town"):
		_restore_stream(t)
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load("res://game/scenes/town.tscn") as PackedScene
	t.assert_true(scene != null, "res://game/scenes/town.tscn must load")
	if scene == null:
		_restore_stream(t)
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "town.tscn must instantiate")
	if area == null:
		_restore_stream(t)
		return
	root.add_child(area)

	# At least one town prop draws through the occlusion cutout shader.
	var saw_occlusion := false
	for prop: Node in area.get_children():
		if not prop.name.begins_with("Prop_"):
			continue
		var stack: Array[Node] = [prop]
		while not stack.is_empty():
			var n: Node = stack.pop_back()
			for c in n.get_children():
				stack.append(c)
			var mi := n as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for si in mi.mesh.get_surface_count():
				var sp := _shader_path_of(_drawn_material(mi, si))
				if sp == OCCLUSION_SHADER_PATH or sp == OCCLUSION_DOUBLE_SHADER_PATH:
					saw_occlusion = true
	t.assert_true(saw_occlusion,
				"town props must draw through the occlusion cutout shader")

	# apply_season_palette() must run without a script error (ErrorTrap fails the test if
	# it raises one) and the leaf material, when present, must be a cutout ShaderMaterial.
	area.call("apply_season_palette")
	var leaf: Variant = area.get("_leaf_mat")
	if leaf != null:
		t.assert_true(leaf is ShaderMaterial,
				"the town leaf material must be a ShaderMaterial after apply_season_palette (got %s)"
				% str(leaf.get_class()))
		if leaf is ShaderMaterial:
			var sp2 := _shader_path_of(leaf as ShaderMaterial)
			t.assert_eq(sp2, OCCLUSION_SHADER_PATH,
					"the town leaf material must use the occlusion cutout shader (got '%s')" % sp2)

	area.free()

# 5) The bubble size is data, not literals: data/tuning.json carries
# occlusion_screen_fraction / occlusion_core_ratio / occlusion_depth_margin_m, and the
# area_base occlusion wrapper reads Game.tuning at wrap time (proved by changing the
# tuning values, instantiating a fresh scene and reading the wrapped materials).
func test_occlusion_bubble_driven_by_tuning_json(t) -> void:
	var text := _text_file(t, "res://data/tuning.json")
	var tuning: Variant = null
	if text != "":
		tuning = JSON.parse_string(text)
	t.assert_true(tuning is Dictionary, "data/tuning.json must parse to a Dictionary")
	if tuning is Dictionary:
		var dict := tuning as Dictionary
		var sf: Variant = dict.get("occlusion_screen_fraction", null)
		t.assert_true(sf is float,
			"data/tuning.json must carry a float occlusion_screen_fraction (got %s)" % str(sf))
		if sf is float:
			t.assert_true(float(sf) >= 0.30 and float(sf) <= 0.50,
				"data/tuning.json occlusion_screen_fraction must be in [0.30, 0.50] (got %s)" % str(sf))
			t.assert_near(float(sf), 0.40, 0.005,
				"data/tuning.json occlusion_screen_fraction must be ~0.40")
		var cr: Variant = dict.get("occlusion_core_ratio", null)
		t.assert_true(cr is float,
			"data/tuning.json must carry a float occlusion_core_ratio (got %s)" % str(cr))
		if cr is float:
			t.assert_near(float(cr), 0.60, 0.01,
				"data/tuning.json occlusion_core_ratio must be ~0.60")
		var dm: Variant = dict.get("occlusion_depth_margin_m", null)
		t.assert_true(dm is float and float(dm) > 0.0,
			"data/tuning.json occlusion_depth_margin_m must be a float > 0.0 (got %s)" % str(dm))

	# Prove AreaBase reads Game.tuning (not literals): load the scene FIRST (a failed
	# load must fail the whole test, not silently skip the proof), then swap the
	# values, wrap a fresh scene, read the wrapped material parameters, restore.
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "res://game/scenes/stream2.tscn must load")
	if scene == null:
		return
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		_restore_stream(t)
		return
	var tuning_dict: Dictionary = g.get("tuning")
	t.assert_true(not tuning_dict.is_empty(), "Game.tuning must be loaded at startup")
	if tuning_dict.is_empty():
		_restore_stream(t)
		return
	var had_sf := tuning_dict.has("occlusion_screen_fraction")
	var had_cr := tuning_dict.has("occlusion_core_ratio")
	var saved_sf: Variant = tuning_dict.get("occlusion_screen_fraction", null)
	var saved_cr: Variant = tuning_dict.get("occlusion_core_ratio", null)
	tuning_dict["occlusion_screen_fraction"] = 0.33
	tuning_dict["occlusion_core_ratio"] = 0.55

	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "stream2.tscn must instantiate")
	var checked := false
	var got_sf := INF
	var got_cr := INF
	if area != null:
		(Engine.get_main_loop() as SceneTree).root.add_child(area)
		for i in range(8):
			var holder := area.get_node_or_null("Tree_%d" % i) as Node3D
			if holder == null or checked:
				continue
			var mis: Array = []
			_collect_mesh_instances(holder, mis)
			for mraw in mis:
				var mi := mraw as MeshInstance3D
				if mi.mesh == null or checked:
					continue
				for si in mi.mesh.get_surface_count():
					var mat := _drawn_material(mi, si)
					if not (mat is ShaderMaterial):
						continue
					var sm := mat as ShaderMaterial
					if not _is_occlusion_path(_shader_path_of(sm)):
						continue
					# Capture the wrapped values NOW, before anything that could fail
					# changes Game.tuning again.
					got_sf = _mat_float(t, sm, "cutout_screen_fraction")
					got_cr = _mat_float(t, sm, "cutout_core_ratio")
					checked = true
					break
		if not checked:
			t.assert_true(false,
				"at least one wrapped tree material must be readable to check Game.tuning")
		area.free()

	# Restore Game.tuning and the reference area's look BEFORE asserting on the
	# captured locals: an early failure can never poison Game.tuning.
	if had_sf:
		tuning_dict["occlusion_screen_fraction"] = saved_sf
	else:
		tuning_dict.erase("occlusion_screen_fraction")
	if had_cr:
		tuning_dict["occlusion_core_ratio"] = saved_cr
	else:
		tuning_dict.erase("occlusion_core_ratio")
	_restore_stream(t)

	if checked:
		t.assert_near(got_sf, 0.33, 0.001,
			"wrapped tree material cutout_screen_fraction must follow Game.tuning['occlusion_screen_fraction'] = 0.33")
		t.assert_near(got_cr, 0.55, 0.001,
			"wrapped tree material cutout_core_ratio must follow Game.tuning['occlusion_core_ratio'] = 0.55")
