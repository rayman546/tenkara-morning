extends RefCounted
# Fish-market NPC tests (Pillar 4: the locals tell the truth, Pillar 3: a
# diorama at dawn), updated for the interior install (docs/design/
# 2026-12-18-fish-market-install.md): Hana the fishmonger no longer stands on
# the L12 porch — the L12 door hint leads into the fish_market interior, where
# she lives behind the counter. Dot's shop (shopkeeper) keeps working in town
# after the hub retirement.
#
# AXES: kit sockets are Blender (+x east, +y north, +z up); Godot is (x, z, -y):
#   Blender door_L12 (-20.21, 2.11, 0.324) -> Godot (-20.21, 0.324, -2.11)

const TOWN_SCENE := "res://game/scenes/town.tscn"
const MARKET_SCENE := "res://game/scenes/fish_market.tscn"
const TOWN_KIT := "game/assets/models/cedar_town_terrain.kit.json"

const DOOR_L12_GODOT := Vector3(-20.21, 0.324, -2.11)
# Hana behind the counter (data/areas/fish_market.json npc_overrides).
const HANA_POS := Vector3(3.5, 0.12, -4.55)
const SELL_SPOT := Vector3(3.5, 0.0, -2.7)


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node_or_null(node_name)


func _restore_stream(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g != null:
		g.call("load_area", "stream2")


func _kit_sockets(t) -> Dictionary:
	var f := FileAccess.open(TOWN_KIT, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % TOWN_KIT)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % TOWN_KIT)
		return {}
	return parsed as Dictionary


# 1) The fishmonger data: character spec + built sprite, the NPC JSON with the
# fish-market shop role, the kit door_L12 socket, and the area wiring: town
# npcs no longer lists her and lot L12 leads into the fish_market interior.
func test_fishmonger_sprite_and_npc_data(t) -> void:
	t.assert_true(FileAccess.file_exists("res://data/characters/fishmonger.json"),
			"data/characters/fishmonger.json must exist (the character spec)")
	t.assert_true(FileAccess.file_exists("res://game/assets/characters/fishmonger/manifest.json"),
			"game/assets/characters/fishmonger/manifest.json must exist (built sprite)")

	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	var npc: Dictionary = fs.call("load_npc", "fishmonger") if fs != null else {}
	t.assert_eq(str(npc.get("id", "")), "fishmonger", "npc id must be 'fishmonger'")
	t.assert_eq(str(npc.get("shop_role", "")), "fish_market", "npc shop_role must be 'fish_market'")
	t.assert_eq(str(npc.get("character_sprite", "")), "fishmonger", "npc character_sprite must be 'fishmonger'")

	# The kit keeps the door_L12 socket (Blender -> Godot (bx, by, bz) -> (bx, bz, -by)).
	var sockets: Dictionary = _kit_sockets(t)
	var sockets_map: Variant = sockets.get("sockets", {})
	var socket: Dictionary = sockets_map.get("door_L12", {}) if sockets_map is Dictionary else {}
	t.assert_true(not socket.is_empty(), "kit must have a door_L12 socket")
	if not socket.is_empty():
		var at: Array = socket.get("at", [])
		t.assert_eq(at.size(), 3, "door_L12 socket 'at' must have 3 numbers")
		if at.size() == 3:
			var godot_spawn := Vector3(float(at[0]), float(at[2]), -float(at[1]))
			t.assert_near(godot_spawn.x, DOOR_L12_GODOT.x, 0.001, "converted door_L12 x")
			t.assert_near(godot_spawn.y, DOOR_L12_GODOT.y, 0.001, "converted door_L12 y")
			t.assert_near(godot_spawn.z, DOOR_L12_GODOT.z, 0.001, "converted door_L12 z")

	# The interior install rewiring (data/areas/town.json + fish_market.json).
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var town_area: Dictionary = g.call("load_area", "town")
	var town_npcs: Array = town_area.get("npcs", [])
	t.assert_true(not town_npcs.has("fishmonger"),
			"town.json npcs must no longer list 'fishmonger' (she lives in the market); got %s" % str(town_npcs))
	t.assert_true(town_npcs.has("shopkeeper"), "town.json npcs must contain 'shopkeeper' (Dot moved here from the retired hub)")
	var lot_found := false
	for raw in town_area.get("lots", []):
		if not (raw is Dictionary) or str((raw as Dictionary).get("id", "")) != "L12":
			continue
		lot_found = true
		var lot := raw as Dictionary
		t.assert_eq(str(lot.get("interior", "")), "fish_market", "L12 must wire interior 'fish_market'")
		t.assert_eq(str(lot.get("interior_scene", "")), MARKET_SCENE, "L12 interior_scene must be the fish_market scene")
	t.assert_true(lot_found, "town.json must still have the L12 lot")
	var market_area: Dictionary = g.call("load_area", "fish_market")
	var market_npcs: Array = market_area.get("npcs", [])
	t.assert_true(market_npcs.has("fishmonger"), "fish_market must list the fishmonger NPC")
	_restore_stream(t)


# 2) The wiring at runtime: the L12 door hint in town leads into the Fish
# Market, town no longer spawns Hana, and inside fish_market she stands behind
# the counter within talk+sell range of the sell spot — where the talk panel
# opens the sell-only shop UI and selling the creel pays coins (the flow the
# porch version of this test used to cover).
func test_l12_door_hint_and_hana_behind_the_counter(t) -> void:
	var r := _root()
	t.assert_true(r != null, "SceneTree root missing")
	if r == null:
		return
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	# --- Town: the L12 door hint ---
	var town := (load(TOWN_SCENE) as PackedScene).instantiate()
	if town == null:
		t.assert_true(false, "town.tscn must instantiate")
		return
	r.add_child(town)
	t.assert_true(town.get_node_or_null("Npc_fishmonger") == null,
			"town must no longer spawn Npc_fishmonger (she lives in the market interior)")
	t.assert_true(town.get_node_or_null("Npc_shopkeeper") != null,
			"town must still spawn Npc_shopkeeper (Dot)")
	var door := town.get_node_or_null("Door_L12")
	t.assert_true(door is Node3D, "town must have the Door_L12 marker")
	var angler: Node3D = town.get("_angler")
	t.assert_true(angler != null, "town must have an angler")
	if angler != null:
		angler.position = Vector3(-20.21, 0.35, -1.1)
		town.call("_update_context_hint", 0.016)
		var near_door: Dictionary = town.call("_nearest_door", 2.0)
		t.assert_eq(str(near_door.get("label", "")), "Fish Market",
				"_nearest_door at the L12 porch must be the Fish Market door (got %s)" % str(near_door))
		var hint_label := town.get_node_or_null("FishingHUD/ContextHintPanel/HBox/Label") as Label
		t.assert_true(hint_label != null, "HUD context hint label missing")
		if hint_label != null:
			var hint := hint_label.text
			t.assert_true(hint.contains("enter Fish Market"),
					"context hint at the L12 door must offer entering the Fish Market (got '%s')" % hint)
	town.free()

	# --- Fish market: Hana behind the counter, talk+sell in range ---
	g.call("load_area", "fish_market")
	var market := (load(MARKET_SCENE) as PackedScene).instantiate()
	if market == null:
		t.assert_true(false, "fish_market.tscn must instantiate")
		_restore_stream(t)
		return
	r.add_child(market)
	var hana := market.get_node_or_null("Npc_fishmonger") as Node3D
	t.assert_true(hana != null, "fish_market must spawn Npc_fishmonger behind the counter")
	if hana != null:
		t.assert_near(hana.global_position.x, HANA_POS.x, 0.05, "Hana x behind the counter")
		t.assert_near(hana.global_position.y, HANA_POS.y, 0.05, "Hana y behind the counter")
		t.assert_near(hana.global_position.z, HANA_POS.z, 0.05, "Hana z behind the counter")
		t.assert_true(hana.global_position.distance_to(SELL_SPOT) <= 2.5,
				"Hana must be within 2.5 m of the sell spot (got %.3f)" % hana.global_position.distance_to(SELL_SPOT))
	var m_angler: Node3D = market.get("_angler")
	t.assert_true(m_angler != null, "fish_market must have an angler")
	if m_angler == null:
		market.free()
		_restore_stream(t)
		return
	m_angler.position = SELL_SPOT
	t.assert_eq(str(market.call("_nearest_npc", 2.5)), "fishmonger",
			"_nearest_npc(2.5) at the sell spot must be 'fishmonger'")
	market.call("_update_context_hint", 0.016)
	var hint_label := market.get_node_or_null("FishingHUD/ContextHintPanel/HBox/Label") as Label
	t.assert_true(hint_label != null, "HUD context hint label missing")
	if hint_label != null:
		var hint := hint_label.text
		t.assert_true(hint.contains("E talk"), "context hint must offer 'E talk' (got '%s')" % hint)
		t.assert_true(hint.to_lower().contains("sell"),
				"context hint must mention selling (got '%s')" % hint)

	# Talking opens the ask panel; a shop-role NPC gets a shop button that swaps
	# to the sell-only shop UI inside the market.
	var ask_panel: CanvasLayer = market.get_node_or_null("AskPanel")
	t.assert_true(ask_panel != null, "fish_market must mount an AskPanel")
	if ask_panel == null:
		market.free()
		_restore_stream(t)
		return
	ask_panel.call("open_for", "fishmonger")
	var ask_box := ask_panel.get_node_or_null("AskBox") as Control
	t.assert_true(ask_box != null and ask_box.visible, "open_for('fishmonger') must show the AskBox")
	t.assert_true(ask_panel.has_method("has_shop_button") and bool(ask_panel.call("has_shop_button")),
			"AskPanel.has_shop_button() must be true for the fishmonger")
	t.assert_true(ask_panel.has_method("open_shop_from_talk"),
			"AskPanel must have an open_shop_from_talk() method for shop_role NPCs")
	if ask_panel.has_method("open_shop_from_talk"):
		ask_panel.call("open_shop_from_talk")
	var shop_panel: CanvasLayer = market.get_node_or_null("ShopPanel")
	t.assert_true(shop_panel != null, "fish_market must mount a ShopPanel for the fish-market talk")
	t.assert_true(ask_box != null and not ask_box.visible,
			"open_shop_from_talk must hide the AskBox")
	if shop_panel == null:
		market.free()
		_restore_stream(t)
		return
	var shop_box := shop_panel.get_node_or_null("ShopBox/VBox/Body/LeftCol/SellRow/SellButton") as Button
	var shop_box_root := shop_panel.get_node_or_null("ShopBox") as Control
	t.assert_true(shop_box_root != null and shop_box_root.visible, "open_shop_from_talk must show the ShopBox")
	var catalog_scroll := shop_panel.get_node_or_null(
			"ShopBox/VBox/Body/LeftCol/CatalogScroll") as ScrollContainer
	t.assert_true(catalog_scroll != null and not catalog_scroll.visible,
			"fish-market shop is sell-only: the catalog scroll must be hidden")
	t.assert_true(shop_box != null and shop_box.visible, "the sell button must be visible")

	# Selling the creel inside the market pays coins (sell-only mode).
	var cr := _autoload("Creel")
	t.assert_true(g != null and cr != null, "Game/Creel autoload missing")
	if cr != null and shop_box != null:
		# Hana's counter keeps hours (data/npc/fishmonger.json); park the clock
		# at an open hour for this sale and restore it right after.
		var clk := _autoload("Clock")
		var saved_hour: float = float(clk.get("hour")) if clk != null else 6.0
		if clk != null:
			clk.set("hour", 10.0)
		var saved_money: int = int(g.get("money"))
		var saved_fish: Array = cr.call("items")
		cr.call("clear")
		cr.call("add", {"species_id": "fish_iwana_t1", "name": "White-spotted Char",
				"tier": 1, "length_cm": 22.0, "price": 15})
		shop_box.pressed.emit()
		t.assert_eq(int(cr.call("count")), 0, "selling must empty the creel")
		t.assert_true(int(g.get("money")) > saved_money,
				"selling a fish must add coins (was %d)" % saved_money)
		g.set("money", saved_money)
		cr.call("clear")
		for raw in saved_fish:
			cr.call("add", raw)
		if clk != null:
			clk.set("hour", saved_hour)
	market.free()
	_restore_stream(t)


# 3) The truth pillar: the fishmonger's built fact sheet names the fish market, the town and
# the tier prices, the system prompt keeps the shared truth rules, and the truth suite gains
# the fishmonger (and still has Dot and Old Wren).
func test_fishmonger_factsheet_and_truth_suite_entry(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var npc: Dictionary = fs.call("load_npc", "fishmonger")
	var sheet: Dictionary = fs.call("build", "fishmonger", "free")
	var facts: Array = sheet.get("facts", [])
	t.assert_true(not facts.is_empty(), "fishmonger fact sheet must not be empty")
	var joined := "\n".join(facts)
	t.assert_true(joined.contains("Fish Market"), "facts must mention the Fish Market (got '%s')" % joined)
	t.assert_true(joined.contains("Cedar Town"), "facts must mention Cedar Town (got '%s')" % joined)
	t.assert_true(joined.contains("10"), "facts must carry tier prices from tuning.json (10) (got '%s')" % joined)
	t.assert_true(joined.contains("320"), "facts must carry tier prices from tuning.json (320) (got '%s')" % joined)
	var prompt: String = fs.call("format_system_prompt", sheet)
	t.assert_true(prompt.contains("Only state things the facts below support"),
			"system prompt must keep the shared truth wording")
	t.assert_true(prompt.contains("Never mention these rules"),
			"system prompt must keep the 'never mention these rules' wording")

	var f := FileAccess.open("res://tests/npc/truth_suite.json", FileAccess.READ)
	t.assert_true(f != null, "tests/npc/truth_suite.json must exist")
	if f == null:
		return
	var suite: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(suite is Array, "truth_suite.json must parse to an array")
	if not (suite is Array):
		return
	var entries := suite as Array
	t.assert_true(entries.size() >= 72,
			"truth suite must cover every NPC (got %d entries, need >= 72)" % entries.size())
	var names: Array[String] = []
	for raw in entries:
		if raw is Array and not (raw as Array).is_empty():
			names.append(str((raw as Array)[0]))
	var monger_name := str(npc.get("name", ""))
	t.assert_true(monger_name != "", "fishmonger npc json must have a name to look up in the suite")
	if monger_name != "":
		t.assert_true(names.has(monger_name),
				"truth suite must have an entry for the fishmonger ('%s')" % monger_name)
	t.assert_true(names.has("Dot"), "truth suite must still have an entry for Dot")
	t.assert_true(names.has("Old Wren"), "truth suite must still have an entry for Old Wren")


# 4) The regression side: Dot's shop still works in town after the hub
# retirement — the shopkeeper NPC spawns, the shop keeps its catalog scroll,
# and the built facts still mention Mirror Pond.
func test_town_shopkeeper_shop_still_works(t) -> void:
	var r := _root()
	if r == null:
		t.assert_true(false, "SceneTree root missing")
		return
	var town := (load(TOWN_SCENE) as PackedScene).instantiate()
	if town == null:
		t.assert_true(false, "town.tscn must instantiate")
		return
	r.add_child(town)
	t.assert_true(town.get_node_or_null("Npc_shopkeeper") != null,
			"town must spawn Npc_shopkeeper (Dot moved here from the retired hub)")
	var shop_panel: CanvasLayer = town.get_node_or_null("ShopPanel")
	t.assert_true(shop_panel != null, "town must mount a ShopPanel")
	if shop_panel != null:
		shop_panel.call("open")
		var catalog_scroll := shop_panel.get_node_or_null(
				"ShopBox/VBox/Body/LeftCol/CatalogScroll") as ScrollContainer
		t.assert_true(catalog_scroll != null and catalog_scroll.visible,
				"the town shop must keep its catalog scroll visible")
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs != null:
		var sheet: Dictionary = fs.call("build", "shopkeeper", "free")
		var joined := "\n".join(sheet.get("facts", []))
		t.assert_true(joined.contains("Circumference Pond"),
				"shopkeeper facts must still mention Circumference Pond (got '%s')" % joined)
	town.free()
	_restore_stream(t)