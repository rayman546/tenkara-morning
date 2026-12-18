extends RefCounted
# Failing tests for the fish_market interior install (docs/design/
# 2026-12-18-fish-market-install.md): data/areas/fish_market.json +
# game/scenes/fish_market.tscn, the town L12 wiring, the Hana npc_override,
# and the AreaBase ice bed (yesterday's sold fish on Hana's ice).
# Everything about the not-yet-delivered data/scene is accessed dynamically so
# missing files/properties/statics produce FAIL lines, never SCRIPT ERROR.
# Runner is synchronous: no await.

const AREA_ID := "fish_market"
const AREA_JSON := "res://data/areas/fish_market.json"
const AREA_SCENE := "res://game/scenes/fish_market.tscn"
const TOWN_JSON := "res://data/areas/town.json"
const ROOM_GLB := "res://game/assets/models/fish_market_interior.glb"
const AREA_SCRIPT := "res://game/scripts/area_base.gd"

# The 13 fm_* furniture GLBs from the design doc (model names are fm_<name>).
const FURNITURE_MODELS: Array[String] = [
	"fm_display_tray", "fm_scale_stand", "fm_gyotaku_board", "fm_price_board",
	"fm_live_tank", "fm_barrel_a", "fm_barrel_b", "fm_crates",
	"fm_fish_bucket_floor", "fm_fish_bucket_back", "fm_ice_chest",
	"fm_drying_rack", "fm_chopping_block",
]
# Hana lives behind the counter; the angler sells at the spot in front of it.
const HANA_POS := Vector3(3.5, 0.12, -4.55)
const SELL_SPOT := Vector3(3.5, 0.0, -2.7)
const ICE_SPECIES: Array = ["fish_iwana_t1", "fish_ayu_t1", "fish_kajika_t1"]


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _economy() -> Node:
	return _root().get_node_or_null("Economy")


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


func _arr_near(t, arr: Variant, expected: Array, tol: float, msg: String) -> void:
	if not (typeof(arr) == TYPE_ARRAY and (arr as Array).size() == expected.size()):
		t.assert_true(false, "%s: expected a %d-element array, got %s" % [msg, expected.size(), str(arr)])
		return
	var a := arr as Array
	for i in range(expected.size()):
		t.assert_near(float(a[i]), float(expected[i]), tol, "%s element %d" % [msg, i])


# Snapshot/restore of the Game area globals so a test never leaks state into
# the tests that run after it.
static func _area_state(g: Node) -> Array:
	return [str(g.get("current_area_id")), g.get("current_area_data")]


static func _restore_area_state(g: Node, snap: Array) -> void:
	g.set("current_area_id", snap[0])
	g.set("current_area_data", snap[1])


## True when the node has the named script property (dynamic-safe: reading or
## setting a missing property would print engine errors).
static func _has_prop(obj: Object, name: String) -> bool:
	for p in obj.get_property_list():
		if str((p as Dictionary).get("name", "")) == name:
			return true
	return false


## Calls AreaBase.ice_bed_layout(species_ids, rect) without referencing the
## static by name (a missing method would be a parse error). Returns null when
## the area script or the static method does not exist yet.
static func _call_ice_bed_layout(species_ids: Array, rect: Dictionary) -> Variant:
	var s := load(AREA_SCRIPT) as GDScript
	if s == null:
		return null
	var names: Array = []
	for m in s.get_script_method_list():
		names.append(str((m as Dictionary).get("name", "")))
	if not names.has("ice_bed_layout"):
		return null
	var node := ClassDB.instantiate("Node3D") as Node3D
	node.set_script(s)
	var out: Variant = node.call("ice_bed_layout", species_ids, rect)
	node.free()
	return out


static func _find_node_named(root: Node, want: String) -> Node:
	if root.name == want:
		return root
	for ch in root.get_children():
		var found := _find_node_named(ch, want)
		if found != null:
			return found
	return null


static func _sprite3ds_under(node: Node) -> Array:
	var out: Array = []
	var s3 := node as Sprite3D
	if s3 != null:
		out.append(s3)
	for ch in node.get_children():
		for s in _sprite3ds_under(ch):
			out.append(s)
	return out


# 1) The area file exists and carries the interior/shop/pixel-texture flags,
# the room GLB, all 13 fm_* furniture props, 4 lights, the exit_to_town door,
# the ice_bed rect, and the fishmonger npc_override.
func test_fish_market_area_data(t) -> void:
	t.assert_true(FileAccess.file_exists(AREA_JSON), "data/areas/fish_market.json must exist")
	if not FileAccess.file_exists(AREA_JSON):
		return
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var snap := _area_state(g)
	var data: Dictionary = g.load_area(AREA_ID)
	t.assert_true(not data.is_empty(), "data/areas/fish_market.json must load")
	if data.is_empty():
		_restore_area_state(g, snap)
		return
	t.assert_eq(str(data.get("kind", "")), "interior", "fish_market must be kind interior")
	t.assert_eq(bool(data.get("shop_area", false)), true, "fish_market must set shop_area true")
	t.assert_eq(bool(data.get("pixel_textures", false)), true, "fish_market must set pixel_textures true")
	t.assert_eq(str(data.get("room_scene", "")), ROOM_GLB, "room_scene must be the interior GLB")
	# All 13 furniture props by model name.
	var models: Array[String] = []
	var props: Variant = data.get("props", [])
	if props is Array:
		for raw in props as Array:
			if raw is Dictionary:
				models.append(str((raw as Dictionary).get("model", "")))
	for f in FURNITURE_MODELS:
		var found := false
		for m in models:
			if m.contains(f):
				found = true
		t.assert_true(found, "props must include '%s' (got %s)" % [f, str(models)])
	# Four lights.
	var lights: Variant = data.get("lights", [])
	t.assert_true(lights is Array and (lights as Array).size() == 4,
			"fish_market must declare exactly 4 lights (got %s)" % str(lights))
	# The exit door targets town.
	var exit_found := false
	for raw in data.get("doors", []):
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == "exit_to_town":
			exit_found = true
			t.assert_eq(str((raw as Dictionary).get("target_area", "")), "town",
					"exit_to_town must target the town area")
	t.assert_true(exit_found, "fish_market must declare the exit_to_town door")
	# The ice bed rect.
	var ib: Variant = data.get("ice_bed", null)
	t.assert_true(ib is Dictionary, "fish_market must declare an ice_bed dict (got %s)" % str(ib))
	if ib is Dictionary:
		var r := ib as Dictionary
		for key: String in ["min_x", "max_x", "min_z", "max_z", "y", "max_cards"]:
			t.assert_true(r.has(key), "ice_bed must declare '%s' (got %s)" % [key, str(r)])
		if r.has("max_cards"):
			t.assert_eq(int(r["max_cards"]), 8, "ice_bed max_cards must be 8")
	# The fishmonger override parks Hana behind the counter.
	var ovr: Variant = data.get("npc_overrides", null)
	t.assert_true(ovr is Dictionary, "fish_market must declare npc_overrides (got %s)" % str(ovr))
	if ovr is Dictionary:
		var hana: Variant = (ovr as Dictionary).get("fishmonger", null)
		t.assert_true(hana is Dictionary, "npc_overrides must include 'fishmonger' (got %s)" % str(ovr))
		if hana is Dictionary:
			_arr_near(t, (hana as Dictionary).get("pos", null), [3.5, 0.12, -4.55], 0.001,
					"fishmonger override pos behind the counter")
			_arr_near(t, (hana as Dictionary).get("facing", null), [0.0, 1.0], 0.001,
					"fishmonger override facing (toward the door)")
	_restore_area_state(g, snap)


# 2) The town wiring: lot L12 enters fish_market and Hana is no longer a town
# NPC (she lives behind the counter inside).
func test_town_l12_wiring(t) -> void:
	t.assert_true(FileAccess.file_exists(TOWN_JSON), "%s must exist" % TOWN_JSON)
	if not FileAccess.file_exists(TOWN_JSON):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(TOWN_JSON))
	t.assert_true(parsed is Dictionary, "town.json must parse as a Dictionary")
	if not (parsed is Dictionary):
		return
	var town := parsed as Dictionary
	var lot_found := false
	for raw in town.get("lots", []):
		if not (raw is Dictionary):
			continue
		if str((raw as Dictionary).get("id", "")) != "L12":
			continue
		lot_found = true
		var lot := raw as Dictionary
		t.assert_eq(str(lot.get("interior", "")), AREA_ID, "L12 must set interior 'fish_market'")
		t.assert_eq(str(lot.get("interior_scene", "")), AREA_SCENE,
				"L12 must point interior_scene at fish_market.tscn")
	t.assert_true(lot_found, "town.json must still have the L12 lot")
	var npcs: Variant = town.get("npcs", [])
	var lists_hana := false
	if npcs is Array:
		lists_hana = (npcs as Array).has("fishmonger")
	t.assert_true(not lists_hana,
			"town npcs must no longer list 'fishmonger' (she lives in the market); got %s" % str(npcs))


# 3) The real scene: RoomShell builds, Npc_fishmonger spawns at the counter
# override, and standing at the sell spot puts Hana in _nearest_npc range.
func test_fish_market_scene_npc(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var snap := _area_state(g)
	if not FileAccess.file_exists(AREA_JSON):
		t.assert_true(false, "%s must exist before the scene test" % AREA_JSON)
		_restore_area_state(g, snap)
		return
	g.load_area(AREA_ID)
	var area := _instantiate_area(t, AREA_SCENE)
	if area == null:
		_restore_area_state(g, snap)
		return
	t.assert_true(area.get_node_or_null("RoomShell") is Node3D, "the area must build a RoomShell node")
	var hana := area.get_node_or_null("Npc_fishmonger") as Node3D
	t.assert_true(hana != null, "fish_market must spawn Npc_fishmonger (npc_overrides)")
	if hana != null:
		t.assert_near(hana.global_position.x, HANA_POS.x, 0.05, "Hana x behind the counter")
		t.assert_near(hana.global_position.y, HANA_POS.y, 0.05, "Hana y behind the counter")
		t.assert_near(hana.global_position.z, HANA_POS.z, 0.05, "Hana z behind the counter")
		t.assert_true(hana.global_position.distance_to(SELL_SPOT) <= 2.5,
				"Hana must be within 2.5 m of the sell spot (got %.3f)" % hana.global_position.distance_to(SELL_SPOT))
	# Standing at the sell spot, _nearest_npc finds her.
	var an := area.get("_angler") as Node3D
	t.assert_true(an != null, "fish_market must spawn an angler")
	if an != null:
		an.global_position = SELL_SPOT
		t.assert_eq(str(area.call("_nearest_npc", 2.5)), "fishmonger",
				"_nearest_npc(2.5) at the sell spot must return 'fishmonger'")
	_free(area)
	_restore_area_state(g, snap)


# 4) AreaBase.ice_bed_layout: empty input, one centered card, six cards spread
# inside the bed, and the max_cards cap.
func test_ice_bed_layout(t) -> void:
	# The rect from the area data (falls back to nothing when absent).
	var rect: Dictionary = {}
	if FileAccess.file_exists(AREA_JSON):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(AREA_JSON))
		if parsed is Dictionary and (parsed as Dictionary).get("ice_bed", null) is Dictionary:
			rect = (parsed as Dictionary)["ice_bed"] as Dictionary
	if rect.is_empty():
		t.assert_true(false, "fish_market.json must declare the ice_bed rect for the layout test")
		return
	var min_x := float(rect.get("min_x", 0.0))
	var max_x := float(rect.get("max_x", 0.0))
	var min_z := float(rect.get("min_z", 0.0))
	var max_z := float(rect.get("max_z", 0.0))
	var want_y := float(rect.get("y", 0.92))
	var max_cards := int(rect.get("max_cards", 8))
	# Empty input -> no entries.
	var empty: Variant = _call_ice_bed_layout([], rect)
	if empty == null:
		t.assert_true(false, "AreaBase.ice_bed_layout(species_ids, rect) must exist")
		return
	t.assert_true(empty is Array and (empty as Array).is_empty(),
			"ice_bed_layout([]) must return 0 entries (got %s)" % str(empty))
	# One species -> one centered card.
	var one := _call_ice_bed_layout(ICE_SPECIES.slice(0, 1), rect) as Array
	t.assert_true(one != null and one.size() == 1,
			"ice_bed_layout with 1 species must return 1 entry (got %s)" % str(one))
	if one != null and one.size() == 1:
		var e: Dictionary = one[0]
		var p: Vector3 = e.get("pos", Vector3.INF)
		t.assert_near(p.x, (min_x + max_x) * 0.5, 0.05, "the single card centers on the bed x")
		t.assert_near(p.z, (min_z + max_z) * 0.5, 0.05, "the single card centers on the bed z")
		t.assert_near(p.y, want_y, 0.001, "the single card sits at the bed y")
		var rot: Vector3 = e.get("rotation_deg", Vector3(INF, INF, INF))
		t.assert_near(rot.x, -90.0, 0.001, "the card lies flat (rotation_deg.x == -90)")
	# Six species -> six non-overlapping entries inside the bed.
	var six_ids: Array = [
		"fish_iwana_t1", "fish_ayu_t1", "fish_kajika_t1",
		"fish_minnow_t1", "fish_crucian_t1", "fish_yamame_t2",
	]
	var six := _call_ice_bed_layout(six_ids, rect) as Array
	t.assert_true(six != null and six.size() == 6,
			"ice_bed_layout with 6 species must return 6 entries (got %s)" % str(six))
	if six != null and six.size() == 6:
		var xs: Array = []
		for raw in six:
			var e := raw as Dictionary
			var p: Vector3 = e.get("pos", Vector3(Vector3.INF.x, Vector3.INF.y, Vector3.INF.z))
			t.assert_true(p.x >= min_x - 0.01 and p.x <= max_x + 0.01,
					"card x %.3f must sit inside the bed [%.2f, %.2f]" % [p.x, min_x, max_x])
			t.assert_true(p.z >= min_z - 0.01 and p.z <= max_z + 0.01,
					"card z %.3f must sit inside the bed [%.2f, %.2f]" % [p.z, min_z, max_z])
			t.assert_near(p.y, want_y, 0.001, "card sits at the bed y")
			var rot: Vector3 = e.get("rotation_deg", Vector3(INF, INF, INF))
			t.assert_near(rot.x, -90.0, 0.001, "the card lies flat (rotation_deg.x == -90)")
			xs.append(p.x)
		xs.sort()
		var overlapping := false
		for i in range(1, xs.size()):
			if absf(float(xs[i]) - float(xs[i - 1])) < 0.01:
				overlapping = true
		t.assert_true(not overlapping, "the 6 cards must not overlap (xs %s)" % str(xs))
	# Twelve species -> capped at max_cards.
	var many: Array = []
	for i in range(12):
		many.append("sp_%d" % i)
	var capped := _call_ice_bed_layout(many, rect) as Array
	t.assert_true(capped != null and capped.size() == maxi(1, max_cards),
			"ice_bed_layout must cap at max_cards=%d (got %s)" % [max_cards, str(capped)])


# 5) The ice bed shows yesterday's sales: 0 Sprite3D children when
# Economy.yesterday_sold is empty, one per species when populated.
func test_ice_bed_sprites(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	var e := _economy()
	t.assert_true(e != null, "Economy autoload missing")
	if g == null or e == null:
		return
	if not _has_prop(e, "yesterday_sold"):
		t.assert_true(false, "Economy must track a 'yesterday_sold' array for the ice bed")
		return
	var snap_sold: Variant = e.get("yesterday_sold")
	var snap := _area_state(g)
	# Rect for the bounds check (falls back to the design-doc values).
	var rect: Dictionary = {"min_x": 1.02, "max_x": 6.08, "min_z": -3.85, "max_z": -3.43}
	if FileAccess.file_exists(AREA_JSON):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(AREA_JSON))
		if parsed is Dictionary and (parsed as Dictionary).get("ice_bed", null) is Dictionary:
			rect = (parsed as Dictionary)["ice_bed"] as Dictionary
	# Empty yesterday: bare ice bed. Economy.yesterday_sold is typed Array[String],
	# so only typed arrays (or from_dict) can be set without an engine error.
	var empty_sold: Array[String] = []
	e.set("yesterday_sold", empty_sold)
	g.load_area(AREA_ID)
	var bare := _instantiate_area(t, AREA_SCENE)
	if bare == null:
		e.set("yesterday_sold", snap_sold)
		_restore_area_state(g, snap)
		return
	var bare_bed := _find_node_named(bare, "IceBedFish")
	t.assert_true(bare_bed != null, "fish_market must build an IceBedFish node")
	if bare_bed != null:
		t.assert_eq(_sprite3ds_under(bare_bed).size(), 0,
				"an empty yesterday_sold leaves the ice bed bare")
	_free(bare)
	# Three species: three Sprite3D cards inside the bed bounds.
	var species_sold: Array[String] = []
	species_sold.assign(ICE_SPECIES)
	e.set("yesterday_sold", species_sold)
	g.load_area(AREA_ID)
	var stocked := _instantiate_area(t, AREA_SCENE)
	if stocked == null:
		e.set("yesterday_sold", snap_sold)
		_restore_area_state(g, snap)
		return
	var bed := _find_node_named(stocked, "IceBedFish")
	t.assert_true(bed != null, "fish_market must build an IceBedFish node")
	if bed != null:
		var sprites := _sprite3ds_under(bed)
		t.assert_eq(sprites.size(), ICE_SPECIES.size(),
				"3 sold species must render 3 Sprite3D cards")
		for s3 in sprites:
			var p: Vector3 = (s3 as Sprite3D).global_position
			t.assert_true(p.x >= float(rect["min_x"]) - 0.05 and p.x <= float(rect["max_x"]) + 0.05,
					"card x %.3f must sit inside the ice bed" % p.x)
			t.assert_true(p.z >= float(rect["min_z"]) - 0.05 and p.z <= float(rect["max_z"]) + 0.05,
					"card z %.3f must sit inside the ice bed" % p.z)
	_free(stocked)
	e.set("yesterday_sold", snap_sold)
	_restore_area_state(g, snap)