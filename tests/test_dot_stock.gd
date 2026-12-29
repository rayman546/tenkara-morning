extends RefCounted
# Dot is the beginner counter (dot-beginner job): Dot's Tackle Shop sells only
# tier 1 rod, line and fly plus ALL tippet — the upgrades live at the specialist
# rod, line and fly shops. The stock rule is DATA in
# data/businesses/shopkeeper.json ("tier_caps": type -> max tier; a type with
# no cap sells every tier), the shared shop panel filters its catalog by it,
# and Dot's fact sheet matches her real stock. The Fish Market header and the
# Sell All button only show at Hana's fish-market counter, never at a gear
# shop. New APIs are reached dynamically so a missing method FAILS instead of
# raising a script error.

const BIZ_SCRIPT := "res://game/scripts/features/businesses.gd"
const SHOP_SCENE := "res://game/ui/shop_panel.tscn"
const SELL_ROW_PATH := "ShopBox/VBox/Body/LeftCol/SellRow"
const CATALOG_LIST_PATH := "ShopBox/VBox/Body/LeftCol/CatalogScroll/CatalogList"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	return _root().get_node_or_null(node_name)


func _json(t, path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		t.assert_true(false, "%s must exist" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


## Instantiate + open the shared panel in business mode; returns the panel
## (added to the root) or null when the scene cannot load.
func _open_biz(t, biz_id: String) -> CanvasLayer:
	var scene := load(SHOP_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % SHOP_SCENE)
		return null
	var panel := scene.instantiate() as CanvasLayer
	if panel == null:
		t.assert_true(false, "shop panel must instantiate")
		return null
	_root().add_child(panel)
	panel.call("open_business", biz_id)
	return panel


func _catalog_item_ids(t, panel: CanvasLayer) -> Array[String]:
	var list := panel.get_node_or_null(CATALOG_LIST_PATH) as Node
	var out: Array[String] = []
	if list == null:
		return out
	for ch in list.get_children():
		var btn := ch as Button
		if btn != null and btn.has_meta("item_id"):
			out.append(str(btn.get_meta("item_id")))
	return out


## 1) The stock rule is data: Dot's business record keeps sells
## [rod, line, tippet, fly] and caps rod/line/fly at tier 1; tippet carries no
## cap (she sells every tippet).
func test_dot_stock_rule_is_data(t) -> void:
	var biz := _json(t, "res://data/businesses/shopkeeper.json")
	if biz.is_empty():
		return
	t.assert_eq(biz.get("sells") as Array, ["rod", "line", "tippet", "fly"],
			"Dot still sells the four tackle types")
	var caps: Variant = biz.get("tier_caps", null)
	t.assert_true(caps is Dictionary, "shopkeeper.json must carry a tier_caps object")
	if caps is Dictionary:
		var caps_dict := caps as Dictionary
		t.assert_eq(int(caps_dict.get("rod", 0)), 1, "Dot caps rods at tier 1")
		t.assert_eq(int(caps_dict.get("line", 0)), 1, "Dot caps lines at tier 1")
		t.assert_eq(int(caps_dict.get("fly", 0)), 1, "Dot caps flies at tier 1")
		t.assert_true(not caps_dict.has("tippet"),
				"tippet carries no cap: Dot sells every tippet")
	# The businesses helper reads the record unchanged (pure data access).
	var bs: RefCounted = load(BIZ_SCRIPT).new()
	var via_helper: Dictionary = bs.call("for_id", "tackle")
	t.assert_true((via_helper.get("tier_caps", {}) as Dictionary).has("rod"),
			"businesses.for_id hands the tier_caps record through")


## 2) The real panel path: Dot's catalog shows only tier 1 rod/line/fly plus
## every priced tippet — no tier 2+ upgrades.
func test_dot_panel_catalog_is_tier1_plus_all_tippet(t) -> void:
	var panel := _open_biz(t, "tackle")
	if panel == null:
		return
	var reg := _autoload("Registry")
	t.assert_true(reg != null, "Registry autoload must exist")
	var ids := _catalog_item_ids(t, panel)
	t.assert_true(not ids.is_empty(), "Dot's catalog must not be empty")
	for iid in ids:
		var item: Dictionary = reg.call("get_item", iid)
		var ty := str(item.get("type", ""))
		var tier := int(item.get("tier", 0))
		if ty == "tippet":
			continue  # every tippet tier stays on her counter
		t.assert_true(tier <= 1, "Dot must not sell tier %d %s (%s)" % [tier, ty, iid])
	for needle in ["line_level_36", "fly_futsuu_kebari", "tippet_2x_t3"]:
		t.assert_true(ids.has(needle), "Dot's catalog must keep %s" % needle)
	for banned in ["rod_carbon_t2", "rod_master_t3", "line_braided_t2", "fly_caddis_t2"]:
		t.assert_true(not ids.has(banned), "Dot's catalog must drop %s (specialist stock)" % banned)
	panel.call("close")
	panel.free()


## 3) The specialist shops keep the full upgrade ladders (unchanged records).
func test_specialist_shops_keep_full_ladders(t) -> void:
	var reg := _autoload("Registry")
	t.assert_true(reg != null, "Registry autoload must exist")
	if reg == null:
		return
	var rod_ids := _catalog_item_ids_checked(t, "rod_shop")
	for needle in ["rod_carbon_t2", "rod_master_t3", "rod_honryu_t5"]:
		t.assert_true(rod_ids.has(needle), "Tetsu's Rod Shop must still list %s" % needle)
	var line_ids := _catalog_item_ids_checked(t, "line_shop")
	t.assert_true(line_ids.has("line_braided_t2"), "Mio's Line Shop must still list line_braided_t2")
	t.assert_true(line_ids.has("tippet_3x_t2"), "Mio's Line Shop must still list tippet_3x_t2")
	var fly_ids := _catalog_item_ids_checked(t, "fly_shop")
	t.assert_true(fly_ids.has("fly_caddis_t2"), "Genji's Fly Shop must still list fly_caddis_t2")


func _catalog_item_ids_checked(t, biz_id: String) -> Array[String]:
	var panel := _open_biz(t, biz_id)
	if panel == null:
		return []
	var ids := _catalog_item_ids(t, panel)
	panel.call("close")
	panel.free()
	return ids


## 4) Dot's fact sheet matches her real stock: her "Shop prices:" line names
## her tier 1 / tippet stock and no upgrade rod; the rod ladder is derived
## from real PRICED stock — the free bamboo starter is never listed as stock
## and no upgrade rod appears; upgrade names live only in the specialist
## lines.
func test_dot_facts_match_real_stock(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload must exist")
	if fs == null:
		return
	var sheet: Dictionary = fs.call("build", "shopkeeper", "free")
	var facts: Array = sheet.get("facts", [])
	var shop_prices := ""
	var rod_ladder := ""
	for raw in facts:
		var line := str(raw)
		if line.begins_with("Shop prices:"):
			shop_prices = line
		if line.begins_with("Rods on my shelves"):
			rod_ladder = line
	t.assert_true(shop_prices != "", "Dot's facts must carry a 'Shop prices:' line")
	t.assert_true(shop_prices.contains("Level Line 3.6m"),
			"Dot's shop prices must name her tier 1 line stock (got '%s')" % shop_prices)
	t.assert_true(shop_prices.contains("3X Fluorocarbon Tippet"),
			"Dot's shop prices must keep every tippet (got '%s')" % shop_prices)
	t.assert_true(not shop_prices.contains("Keiryu Master"),
			"Dot's shop prices must not advertise an upgrade she no longer stocks (got '%s')" % shop_prices)
	t.assert_true(rod_ladder != "", "Dot keeps the rod ladder fact")
	t.assert_true(not rod_ladder.contains("3.3m Bamboo Tenkara (Tier 1, 0 coins)"),
			"zero-price starter gear must not be listed as Dot's stock (got '%s')" % rod_ladder)
	t.assert_true(not rod_ladder.contains("4.5m Honryu Rod"),
			"Dot's rod ladder must not list rods she no longer stocks (got '%s')" % rod_ladder)
	# Upgrade names only in the specialist lines: no fact outside them quotes
	# an upgrade rod/line/fly as Dot's own advice.
	for raw in facts:
		var line := str(raw)
		if line.begins_with("Shop prices:") or line.begins_with("Rods on my shelves"):
			continue
		if line.contains(" sells:"):
			continue
		t.assert_true(not line.contains("Keiryu Master Rod") and not line.contains("Honryu Rod"),
				"upgrade names must stay in specialist-shop lines (got '%s')" % line)


## 5) The Fish Market header and Sell All button only show at Hana's
## fish-market counter — never at a gear shop, Dot's shop or the legacy full
## trading post.
func test_sell_row_only_at_hana_counter(t) -> void:
	var market := _open_biz(t, "fish_market")
	if market == null:
		return
	var sell_row := market.get_node_or_null(SELL_ROW_PATH) as CanvasItem
	t.assert_true(sell_row != null and sell_row.visible,
			"Hana's counter shows the Fish Market header + Sell All row")
	market.call("close")
	market.free()
	for biz_id in ["tackle", "rod_shop", "line_shop", "fly_shop"]:
		var panel := _open_biz(t, biz_id)
		if panel == null:
			continue
		var row := panel.get_node_or_null(SELL_ROW_PATH) as CanvasItem
		t.assert_true(row != null and not row.visible,
				"%s must not show the Fish Market header / Sell All row" % biz_id)
		panel.call("close")
		panel.free()
	# Legacy full mode stays a buy-only trading post.
	var scene := load(SHOP_SCENE) as PackedScene
	var full := scene.instantiate() as CanvasLayer
	_root().add_child(full)
	full.call("open")
	var full_row := full.get_node_or_null(SELL_ROW_PATH) as CanvasItem
	t.assert_true(full_row != null and not full_row.visible,
			"open() legacy full mode must hide the sell row")
	full.call("close")
	full.free()


## 6) No selling at a gear shop: the sell press is a no-op outside Hana's
## counter (money and creel untouched even if the handler is called directly).
func test_gear_shop_cannot_sell(t) -> void:
	var g := _autoload("Game")
	var cr := _autoload("Creel")
	t.assert_true(g != null and cr != null, "Game/Creel autoloads must exist")
	if g == null or cr == null:
		return
	var saved_money: int = int(g.get("money"))
	var saved_fish: Array = cr.call("items")
	var panel := _open_biz(t, "tackle")
	if panel == null:
		return
	cr.call("clear")
	cr.call("add", {"species_id": "fish_iwana_t1", "name": "White-spotted Char",
			"tier": 1, "length_cm": 22.0, "price": 15})
	panel.call("_on_sell_pressed")
	t.assert_eq(int(g.get("money")), saved_money,
			"Dot's counter must never charge the sell path (money unchanged)")
	t.assert_eq(int(cr.call("count")), 1, "Dot's counter must not empty the creel")
	panel.call("close")
	panel.free()
	cr.call("clear")
	for raw in saved_fish:
		cr.call("add", raw)
	g.set("money", saved_money)


## 7) sheet.shop_items is Dot's real stock (business sells + tier caps), not
## the whole priced registry: NpcClient._best_rod reads it, so it must never
## hand back an upgrade rod she no longer shelves.
func test_dot_shop_items_are_real_stock(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload must exist")
	if fs == null:
		return
	var items: Array = fs.call("build", "shopkeeper", "free").get("shop_items", [])
	t.assert_true(not items.is_empty(), "Dot's shop_items must carry her stock")
	var has_rod := false
	for raw in items:
		var it := raw as Dictionary
		t.assert_true(int(it.get("price", 0)) > 0,
				"zero-price starter gear must not be Dot's shop stock (%s)" % it.get("name", ""))
		var ty := str(it.get("type", ""))
		if ty == "rod":
			has_rod = true
		t.assert_true(ty == "tippet" or int(it.get("tier", 0)) <= 1,
				"Dot's shop_items must respect her tier caps (%s tier %d)" % [ty, int(it.get("tier", 0))])
	t.assert_true(not has_rod, "Dot stocks no priced rod: shop_items must carry none")
	t.assert_true(items.any(func(x: Variant) -> bool: return str((x as Dictionary).get("name", "")) == "2X Heavy Tippet"),
			"tippet carries no cap: shop_items must keep 2X Heavy Tippet")


## 8) The offline rod/pond replies never quote the unstocked 4.5m Honryu /
## 500 coins; the upgrade pointers live in Dot's specialist-shop facts.
func test_dot_offline_replies_drop_upgrade_stock(t) -> void:
	var fs := _autoload("FactSheet")
	var npc_client := _autoload("NpcClient")
	t.assert_true(fs != null and npc_client != null, "FactSheet/NpcClient autoloads must exist")
	if fs == null or npc_client == null:
		return
	var saved_offline: bool = bool(npc_client.get("offline_mode"))
	npc_client.set("offline_mode", true)
	npc_client.call("ask", "shopkeeper", "How much does a better rod cost?")
	var rod_reply := str(npc_client.get("last_reply")).to_lower()
	t.assert_true(rod_reply.find("honryu") == -1 and rod_reply.find("500") == -1,
			"offline rod reply must not quote unstocked Honryu/500 (got '%s')" % rod_reply)
	var pond_reply := ""
	npc_client.call("ask", "shopkeeper", "What rod do I need for the pond?")
	pond_reply = str(npc_client.get("last_reply")).to_lower()
	t.assert_true(pond_reply.find("honryu") == -1,
			"offline pond reply must not name the unstocked Honryu (got '%s')" % pond_reply)
	npc_client.set("offline_mode", saved_offline)
	var facts_joined := "\n".join(fs.call("build", "shopkeeper", "free").get("facts", []))
	for needle in ["Tetsu's Rod Shop sells:", "Mio's Line Shop sells:", "Genji's Fly Shop sells:"]:
		t.assert_true(facts_joined.contains(needle),
				"Dot's facts must point upgrades at the specialists ('%s')" % needle)


## 9) Keyboard/mouse selection on a gear shop: the sell button is not in
## all_buttons(), so catalog row indices start at 0 — hover must land _sel on
## the row the mouse entered, and activation must buy that row.
func test_gear_shop_selection_has_no_sell_offset(t) -> void:
	var panel := _open_biz(t, "tackle")
	if panel == null:
		return
	var list := panel.get_node_or_null(CATALOG_LIST_PATH) as Node
	t.assert_true(list != null and list.get_child_count() > 1, "Dot's catalog must have rows")
	var buttons: Array = panel.call("all_buttons")
	t.assert_true(buttons.size() == list.get_child_count(),
			"all_buttons must hold exactly the catalog rows (no hidden sell slot)")
	var first := list.get_child(0) as Button
	first.mouse_entered.emit()
	t.assert_eq(int(panel.get("_sel")), 0, "hover on the first catalog row must select index 0")
	var sel_btn := panel.call("selected_button") as Button
	t.assert_true(sel_btn == first,
			"selected_button must be the hovered row, not a phantom sell slot")
	t.assert_eq(str(first.get_meta("item_id")), str(sel_btn.get_meta("item_id")),
			"hovered row and selected row must agree")
	var second := list.get_child(1) as Button
	second.mouse_entered.emit()
	t.assert_eq(int(panel.get("_sel")), 1, "hover on the second catalog row must select index 1")
	panel.call("move_selection", -1)
	t.assert_eq(int(panel.get("_sel")), 0, "move_up must clamp at the first catalog row")
	panel.call("close")
	panel.free()