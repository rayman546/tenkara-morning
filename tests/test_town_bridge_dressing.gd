extends RefCounted
# Failing tests for milestone m23-town-bridge-and-dressing (pillar 3 "A diorama at
# dawn"; pillar 5 "unhurried, never punished": the pond footbridge lets the angler
# cross the inlet on foot instead of punishing her with a detour or a swim). Three checks:
#   1) the walkable footbridge (p_footbridge_walk.glb + .kit.json + .source.json) is
#      installed and the two non-walkable variants (p_footbridge_a/b) are NOT, and all
#      25 batch 4-6 dressing models carry a .glb and a .source.json;
#   2) the town area declares the bridge ("bridges" entry id 'pond_inlet') and
#      AreaGeo lets the angler walk from the north bank across the pond inlet in
#      0.2 m steps: every step advances, the deck over the water is bank + 0.28 m,
#      and the deck point is dry (not wading);
#   3) town.tscn builds the 'Bridge_pond_inlet' node whose rail colliders push the
#      angler sideways while the deck centre stays clear, places >= 40 Prop_* dressing
#      nodes and >= 4 PoolLight_* lamppost lights, and terrain + lots + props +
#      bridges stay within the 1M-triangle budget.
# These tests fail cleanly while p_footbridge_walk.glb is not installed, the town
# area has no "bridges" array and town.tscn builds no Bridge_* nodes, no dressing
# props and no lamppost PoolLights.
#
# AXES: n/a (file listings, AreaGeo height grid and scene-node counts in Godot
# coords; no kit sockets are converted here).

const MODELS_DIR := "res://game/assets/models/"
const TOWN_SCENE := "res://game/scenes/town.tscn"
const TOWN_JSON := "res://data/areas/town.json"
const WALK_BRIDGE := "p_footbridge_walk"
const TRI_BUDGET := 1000000  # terrain + lots + props + bridges

# The 25 batch 4-6 dressing models: town trees, shrine, fences, beds, lamps,
# street furniture. Every one must be installed with a source stamp.
const DRESSING_MODELS: Array[String] = [
	"t_cedar_a", "t_cedar_b", "t_maple_a", "t_maple_b", "t_willow_a", "t_willow_b",
	"t_shrub_a", "t_shrub_b", "t_cattail_clump", "b_shrine_hall", "p_cart_sacks_a",
	"p_cart_sacks_b", "w_stone_wall_a", "p_fence_picket", "p_fence_rail",
	"p_flowerbed", "p_vending", "p_postbox", "p_bicycle", "p_laundry_pole",
	"p_lamppost", "p_vegbed_a", "p_vegbed_b", "b_busstop", "p_bins",
]

# Walk test on the pond inlet: start on the north bank, walk south across the deck.
const WALK_START := Vector3(-47.0, 0.28, 2.8)
const WALK_STEP := Vector2(0.0, 0.2)  # AreaGeo.move takes step as (x, z)
const WALK_STEPS := 40
const WALK_Z_END := 10.2
const DECK_Z := 6.5  # middle of the pond crossing
const DECK_BAND := 0.6  # steps within this |z - DECK_Z| measure the deck height
const DECK_MIN_Y := 0.45  # bank height (~0.17) + 0.28 m deck above the terrain
const DECK_MAX_WATER := 0.001  # dry deck: the angler walks, she does not wade
const DECK_BESIDE := Vector2(-45.0, DECK_Z)  # off the planks (deck half-width ~0.95 m), in the inlet
const BESIDE_MIN_WATER := 0.05  # beside the deck there must be real water, else "dry deck" is vacuous

# The dressing the reviewer's brief demands: every category needs at least one
# placed prop, so a town dressed with only road barricades cannot pass.
const DRESS_CATEGORIES: Dictionary = {
	"tree": ["t_cedar_a", "t_cedar_b", "t_maple_a", "t_maple_b", "t_willow_a", "t_willow_b", "t_shrub_a", "t_shrub_b"],
	"shrine": ["b_shrine_hall"],
	"fence": ["p_fence_picket", "p_fence_rail"],
	"flowerbed_vegbed": ["p_flowerbed", "p_vegbed_a", "p_vegbed_b"],
	"lamppost": ["p_lamppost"],
	"busstop": ["b_busstop"],
	"vending": ["p_vending"],
	"stone_wall": ["w_stone_wall_a"],
}


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


# Game.load_area() also applies the area's SceneLook overrides; loading 'stream'
# again puts the look back to the reference area so one test cannot leak into another.
func _restore_stream(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g != null:
		g.call("load_area", "stream")


func _load_area(t, area_id: String) -> Dictionary:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return {}
	var area: Dictionary = g.call("load_area", area_id)
	t.assert_true(not area.is_empty(), "Game.load_area('%s') must return a non-empty area" % area_id)
	return area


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


func _model_stem(p: Dictionary) -> String:
	return str(p.get("model", "")).get_file().trim_suffix(".glb")


func _collect_mesh_instances(node: Node, out: Array) -> void:
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		_collect_mesh_instances(c, out)


func _count_tris(mis: Array) -> int:
	var total := 0
	for raw in mis:
		var mi := raw as MeshInstance3D
		if mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(si)
			var idx := arrays[Mesh.ARRAY_INDEX] as Array
			if idx != null and idx.size() > 0:
				total += int(idx.size()) / 3
			else:
				var verts := arrays[Mesh.ARRAY_VERTEX] as Array
				if verts != null:
					total += int(verts.size()) / 3
	return total


# 1) The walkable footbridge is installed (glb + kit + source stamp), the two
# non-walkable footbridge variants are NOT, and all 25 dressing models have a
# .glb and a .source.json from tools/model-install.
func test_bridge_and_batch4_to_6_models_installed(t) -> void:
	var walk_glb := MODELS_DIR + WALK_BRIDGE + ".glb"
	var walk_kit := MODELS_DIR + WALK_BRIDGE + ".kit.json"
	var walk_src := MODELS_DIR + WALK_BRIDGE + ".source.json"
	t.assert_true(FileAccess.file_exists(walk_glb),
		"the walkable footbridge must be installed (%s missing)" % walk_glb)
	t.assert_true(FileAccess.file_exists(walk_kit),
		"the walkable footbridge must carry its socket manifest (%s missing)" % walk_kit)
	t.assert_true(FileAccess.file_exists(walk_src),
		"the walkable footbridge must carry a source stamp (%s missing)" % walk_src)
	for variant in ["p_footbridge_a", "p_footbridge_b"]:
		t.assert_true(not FileAccess.file_exists(MODELS_DIR + variant + ".glb"),
			"%s.glb must NOT be installed: only the walkable footbridge is on the bridge plan" % variant)

	for name in DRESSING_MODELS:
		var glb := MODELS_DIR + name + ".glb"
		var src := MODELS_DIR + name + ".source.json"
		t.assert_true(FileAccess.file_exists(glb), "dressing model %s must be installed (%s missing)" % [name, glb])
		t.assert_true(FileAccess.file_exists(src), "dressing model %s must carry a source stamp (%s missing)" % [name, src])


# 2) The town area declares the pond-inlet footbridge and AreaGeo walks it: 40 steps
# of 0.2 m from the north bank reach z >= 10.2 without a blocked step, the deck
# across the water stands at least bank + 0.28 m high, and the deck centre is dry
# ground (depth <= 0.001), so the angler crosses instead of wading (pillar 5).
func test_pond_footbridge_walkable_in_area_geo(t) -> void:
	var area := _load_area(t, "town")
	if area.is_empty():
		_restore_stream(t)
		return
	var bridges: Variant = area.get("bridges")
	if not (bridges is Array):
		t.assert_true(false, "the town area must have a 'bridges' array with the pond_inlet footbridge")
		_restore_stream(t)
		return
	var found_bridge := false
	for raw in bridges as Array:
		if not (raw is Dictionary):
			continue
		var b := raw as Dictionary
		if str(b.get("id", "")) != "pond_inlet":
			continue
		t.assert_eq(str(b.get("model", "")), MODELS_DIR + WALK_BRIDGE + ".glb",
			"the pond_inlet bridge must use the walkable footbridge model")
		found_bridge = true
	t.assert_true(found_bridge, "the town 'bridges' array must contain an entry with id 'pond_inlet'")

	var geo := AreaGeo.for_area(area)
	var pos := WALK_START
	var deck_peak_y := -INF
	for i in WALK_STEPS:
		var next := geo.move(pos, WALK_STEP)
		if next.z <= pos.z:
			t.assert_true(false,
				"the footbridge walk must advance south at step %d: moved from %s to %s (blocked crossing)" % [i, str(pos), str(next)])
			break
		pos = next
		if absf(pos.z - DECK_Z) <= DECK_BAND:
			deck_peak_y = maxf(deck_peak_y, pos.y)
	t.assert_true(pos.z >= WALK_Z_END,
		"40 steps of 0.2 m from z=%.1f must reach z >= %.1f across the inlet (got z=%.2f)" % [WALK_START.z, WALK_Z_END, pos.z])
	if deck_peak_y > -INF:
		t.assert_true(deck_peak_y >= DECK_MIN_Y,
			"the deck over the water near z=%.1f must stand at least %.2f m (bank + 0.28 m deck), got peak y=%.3f" % [DECK_Z, DECK_MIN_Y, deck_peak_y])
	else:
		t.assert_true(false, "the walk never reached the deck band near z=%.1f" % DECK_Z)
	# Dry deck is only meaningful if the deck spans water: just beside the planks
	# (off the deck) the inlet must be wet, and under the deck the ground is dry.
	var beside_depth := geo.depth(DECK_BESIDE.x, DECK_BESIDE.y)
	t.assert_true(beside_depth > BESIDE_MIN_WATER,
		"the deck must span water: just beside it at %s the inlet depth is %.3f m (dry there, so 'dry deck' proves nothing)" % [str(DECK_BESIDE), beside_depth])
	t.assert_true(geo.depth(-47.0, DECK_Z) <= DECK_MAX_WATER,
		"the deck centre at (-47.0, %.1f) must be dry ground, not wading (water depth %.3f m)" % [DECK_Z, geo.depth(-47.0, DECK_Z)])
	_restore_stream(t)


# 3) town.tscn builds 'Bridge_pond_inlet' with rail colliders that push the angler
# sideways at the rail while the deck centre stays clear; >= 40 Prop_* dressing
# nodes cover trees/shrine/fences/beds/lamppost/busstop/vending/wall; >= 4
# PoolLight_* nodes light the lampposts; terrain + lots + props + bridges stay
# within the triangle budget.
func test_town_scene_bridge_dressing_lights_and_budgets(t) -> void:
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

	# The footbridge node exists.
	var bridge := area.get_node_or_null("Bridge_pond_inlet")
	t.assert_true(bridge != null, "the town scene must have a 'Bridge_pond_inlet' node")

	# Rail colliders push the angler SIDEWAYS (along x, across the walkway) at the
	# west rail while the deck centre (midpoint between the rails) stays clear.
	var colliders: Array = area.get("_colliders")
	var rail_probe := Vector3(-47.9, 0.3, DECK_Z)
	var deck_probe := Vector3(-47.0, 0.5, DECK_Z)
	var rail_d: Vector3 = Angler.resolve_collisions(rail_probe, 0.4, colliders) - rail_probe
	t.assert_true(absf(rail_d.x) > 0.05 and absf(rail_d.z) <= 0.05 and absf(rail_d.z) <= absf(rail_d.x),
		"the bridge rail colliders must push the angler sideways at the west rail (-47.9, 0.3, %.1f): got displacement (%.3f, %.3f) -- it must be across the walkway (x), not along it (z)" % [DECK_Z, rail_d.x, rail_d.z])
	var deck_push := Angler.resolve_collisions(deck_probe, 0.4, colliders).distance_to(deck_probe)
	t.assert_true(deck_push <= 0.02,
		"the deck centre (-47.0, 0.5, %.1f) must stay clear between the rails (pushed %.3f m)" % [DECK_Z, deck_push])

	# Dressing coverage: every brief category needs at least one placed prop (from
	# town.json props, whose index names the scene's Prop_%d node) and at least one
	# of those nodes must exist in the built scene.
	var props_raw: Variant = (_json_file(t, TOWN_JSON) as Dictionary).get("props", [])
	var props: Array = props_raw if props_raw is Array else []
	var category_counts: Dictionary = {}
	var category_index: Dictionary = {}
	for i in props.size():
		if not (props[i] is Dictionary):
			continue
		var stem := _model_stem(props[i] as Dictionary)
		for cat in DRESS_CATEGORIES:
			if stem in (DRESS_CATEGORIES[cat] as Array):
				category_counts[cat] = int(category_counts.get(cat, 0)) + 1
				category_index[cat] = i
	for cat in DRESS_CATEGORIES:
		var n := int(category_counts.get(cat, 0))
		t.assert_true(n >= 1,
			"town must be dressed with at least one '%s' prop (%s); got %d" % [cat, str(DRESS_CATEGORIES[cat]), n])
		if n >= 1:
			t.assert_true(area.get_node_or_null("Prop_%d" % int(category_index[cat])) != null,
				"the '%s' prop (town.json props index %d) must build a Prop_ node in the scene" % [cat, int(category_index[cat])])

	# Prop and light-pool totals.
	var props_nodes := 0
	var lights := 0
	for child in area.get_children():
		var cname := str(child.name)
		if cname.begins_with("Prop_"):
			props_nodes += 1
		elif cname.begins_with("PoolLight_"):
			lights += 1
	t.assert_true(props_nodes >= 40,
		"the town must be dressed with at least 40 Prop_* nodes; got %d" % props_nodes)
	t.assert_true(lights >= 4,
		"the lampposts must light the town: at least 4 PoolLight_* nodes (got %d)" % lights)

	# Triangle budget: Terrain + every Lot_* + every Prop_* + every Bridge_*.
	var counted: Array = []
	var terrain := area.get_node_or_null("Terrain")
	if terrain != null:
		_collect_mesh_instances(terrain, counted)
	for child in area.get_children():
		var cname := str(child.name)
		if cname.begins_with("Lot_") or cname.begins_with("Prop_") or cname.begins_with("Bridge_"):
			_collect_mesh_instances(child, counted)
	var total_tris := _count_tris(counted)
	t.assert_true(total_tris <= TRI_BUDGET,
		"terrain + lots + props + bridges must stay within the %d triangle budget (got %d)" % [TRI_BUDGET, total_tris])

	area.free()
	_restore_stream(t)
