extends RefCounted
# Milestone m25 (retire stream/hub + town P1 triangle budget):
#   1. stream2 spawns all six of its species through the surviving "stream"
#      ecology (data/species.json area_id "stream", hatches.json untouched);
#   2. the rod + fly purchase that used to happen at the hub now works in
#      town headless (Dot's shop_area flag + Economy.buy_item);
#   3. the level-2 gate wording still points at Dot's tackle shop in town;
#   4. old saves carrying area_id "stream" or "hub" migrate to "town";
#   5. town.tscn sets visibility_range_end on props, lots and trees and
#      near_cam_fade_dist on Lot_HOUSE and the trees.

const TOWN_SCENE := "res://game/scenes/town.tscn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(name: String) -> Node:
	var r := _root()
	return r.get_node_or_null(name) if r != null else null


func _load_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _species_list() -> Array:
	var d := _load_json("res://data/species.json")
	var list: Variant = d.get("species", d)
	return list as Array if list is Array else []


# 1) stream2's six caps all live under the "stream" ecology.
func test_stream2_spawns_its_six_species_via_stream_ecology(t) -> void:
	var area := _load_json("res://data/areas/stream2.json")
	var caps: Variant = area.get("species_caps", {})
	t.assert_true(caps is Dictionary, "stream2.json must carry a species_caps object")
	if not (caps is Dictionary):
		return
	var cap_ids: Array = (caps as Dictionary).keys()
	t.assert_eq(cap_ids.size(), 6, "stream2 must carry exactly 6 species caps")
	var stream_count := 0
	for raw in _species_list():
		if not (raw is Dictionary):
			continue
		var sp := raw as Dictionary
		if str(sp.get("id", "")) in cap_ids:
			t.assert_eq(str(sp.get("area_id", "")), "stream",
				"species %s must keep area_id 'stream' (the 'stream' ecology survives the retirement)" % str(sp.get("id", "?")))
			stream_count += 1
	t.assert_eq(stream_count, 6, "all 6 of stream2's caps must exist in species.json under the 'stream' ecology")
	# The stream hatches stay too.
	var h := _load_json("res://data/hatches.json")
	var text := JSON.stringify(h)
	t.assert_true(text.contains("stream"), "data/hatches.json must keep its 'stream' entries")


# 2) Headless purchase at Dot's tackle shop in town: the shop is town's
# (shop_area flag), money goes down, the items are owned and equipped.
func test_rod_and_fly_purchase_works_in_town(t) -> void:
	var g := _autoload("Game")
	var economy := _autoload("Economy")
	t.assert_true(g != null and economy != null, "Game/Economy autoload missing")
	if g == null or economy == null:
		return
	var town: Dictionary = g.load_area("town")
	t.assert_eq(bool(town.get("shop_area", false)), true, "town must be a shop area (Dot's tackle shop)")
	g.money = 500
	g.owned_items.clear()
	var rod_res: Dictionary = economy.call("buy_item", "rod_carbon_t2")
	t.assert_eq(bool(rod_res.get("ok", false)), true, "buying rod_carbon_t2 in town must succeed (got %s)" % str(rod_res))
	t.assert_eq(g.money, 500 - 120, "money must drop by the rod price")
	var fly_res: Dictionary = economy.call("buy_item", "fly_bwo_t1")
	t.assert_eq(bool(fly_res.get("ok", false)), true, "buying fly_bwo_t1 in town must succeed (got %s)" % str(fly_res))
	t.assert_eq(g.money, 500 - 120 - 15, "money must drop by the fly price too")
	t.assert_true(g.owned_items.has("rod_carbon_t2") and g.owned_items.has("fly_bwo_t1"),
		"both items must end up owned (got %s)" % str(g.owned_items))
	t.assert_eq(g.active_loadout.rod_id, "rod_carbon_t2", "the bought rod must be equipped")
	t.assert_eq(g.active_loadout.fly_or_bait_id, "fly_bwo_t1", "the bought fly must be equipped")


# 3) The level-2 gate: old_ranger still sends the player to Dot in town, and
# the tier gate itself (rod/tippet caps feeding Fight) still works.
func test_level2_gate_still_works(t) -> void:
	var npc := _load_json("res://data/npc/old_ranger.json")
	var ql: Variant = npc.get("quest_lines", {})
	var gate := ""
	if ql is Dictionary:
		gate = str((ql as Dictionary).get("level2_gate", ""))
	t.assert_true(gate.contains("Dot") and gate.contains("Town"),
		"quest_lines.level2_gate must still point at Dot's tackle shop (got '%s')" % gate)
	var f := _autoload("Fishing")
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return
	t.assert_true(f.has_method("_gear_max_tier"), "Fishing must keep the gear tier gate (_gear_max_tier)")
	var g := _autoload("Game")
	if g != null:
		var prev_rod: String = g.active_loadout.rod_id
		var prev_tippet: String = g.active_loadout.tippet_id
		g.active_loadout.rod_id = "rod_bamboo_t1"
		g.active_loadout.tippet_id = "tippet_4x_t1"
		# Starter gear (rod_bamboo_t1 max_fish_tier 2, tippet_4x_t1 strength_tier 2)
		# caps the fight at tier 2: trophy tier-3 fish stay out of reach.
		t.assert_eq(int(f.call("_gear_max_tier")), 2, "starter rod+tippet must cap the fight at tier 2")
		t.assert_true(int(f.call("_gear_max_tier")) < 3, "starter gear must not reach trophy tier 3")
		g.active_loadout.rod_id = "rod_master_t3"
		g.active_loadout.tippet_id = "tippet_3x_t2"
		t.assert_true(int(f.call("_gear_max_tier")) >= 2, "master rod + level-2 tippet must clear the tier-2 gate")
		g.active_loadout.rod_id = prev_rod
		g.active_loadout.tippet_id = prev_tippet


# 4) Old saves: area_id "stream"/"hub" load into "town".
func test_old_saves_migrate_stream_and_hub_to_town(t) -> void:
	var s := _autoload("Save")
	var g := _autoload("Game")
	t.assert_true(s != null and g != null, "Save/Game autoload missing")
	if s == null or g == null:
		return
	for old_id in ["stream", "hub"]:
		var migrated: Dictionary = s.migrate({
			"version": 1,
			"money": 100,
			"area_id": old_id,
			"loadouts": [Loadout.new().to_dict()],
		})
		t.assert_eq(str(migrated.get("area_id", "")), "town",
			"a save with area_id '%s' must migrate to 'town'" % old_id)
		g.apply_state(migrated)
		var area: Dictionary = g.load_area(str(migrated.get("area_id", "")))
		t.assert_true(not area.is_empty(), "the migrated area id must load (got '%s')" % str(migrated.get("area_id", "")))


# 5) town.tscn carries the P1 triangle budget: visibility ranges on props,
# lots and trees, and near-cam fade on Lot_HOUSE and the trees.
func _mesh_instance_stats(holder: Node) -> Dictionary:
	var seen := 0
	var ranged := 0
	var stack: Array[Node] = [holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null or mi.name == "ShadeBlob":
			# ShadeBlob planes are added after the visibility range is applied
			# (2 triangles, nothing to cull): they are excluded on purpose.
			continue
		seen += 1
		if mi.visibility_range_end > 0.0:
			ranged += 1
	return {"seen": seen, "ranged": ranged}


func _fade_param_of(holder: Node) -> float:
	# The largest near_cam_fade_dist found on any ShaderMaterial in the subtree
	# (0.0 when nothing carries the parameter).
	var best := 0.0
	var stack: Array[Node] = [holder]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var mats: Array = []
		if mi.material_override != null:
			mats.append(mi.material_override)
		for si in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(si)
			if m != null:
				mats.append(m)
		for mat in mats:
			if mat is ShaderMaterial:
				var v: Variant = (mat as ShaderMaterial).get_shader_parameter("near_cam_fade_dist")
				if v != null and float(v) > best:
					best = float(v)
	return best


func test_town_scene_sets_visibility_ranges_and_fade(t) -> void:
	var root := _root()
	if root == null:
		return
	var scene := load(TOWN_SCENE) as PackedScene
	t.assert_true(scene != null, "town.tscn must load")
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "town.tscn must instantiate")
	if area == null:
		return
	root.add_child(area)
	area.call("_process", 0.016)

	var holders: Array[Node] = []
	var lot_house: Node = null
	for c in area.get_children():
		if c.name.begins_with("Prop_") or c.name.begins_with("Tree_"):
			holders.append(c)
		elif c.name == "Lot_HOUSE":
			lot_house = c
		elif c.name.begins_with("Lot_"):
			holders.append(c)

	var props_checked := 0
	for h in holders:
		var stats := _mesh_instance_stats(h)
		if stats["seen"] > 0:
			props_checked += 1
			t.assert_true(stats["ranged"] == stats["seen"],
				"every mesh in town holder '%s' must carry visibility_range_end > 0 (%d/%d)" % [h.name, stats["ranged"], stats["seen"]])
	t.assert_true(props_checked >= 10, "town must build at least 10 prop/lot/trees holders to check (got %d)" % props_checked)

	t.assert_true(lot_house != null, "town must have a Lot_HOUSE holder")
	if lot_house != null:
		t.assert_true(_fade_param_of(lot_house) > 0.0,
			"Lot_HOUSE must carry a near_cam_fade_dist > 0 shader parameter")
	for c in area.get_children():
		if c.name.begins_with("Tree_"):
			t.assert_true(_fade_param_of(c) > 0.0,
				"town tree '%s' must carry a near_cam_fade_dist > 0 shader parameter" % c.name)
	area.free()