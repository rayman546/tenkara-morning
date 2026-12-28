extends RefCounted
# Mio's Line Shop (skeleton): the keeper_line business record and npc file,
# the npc file validated through the real dialogue load path (FactSheet.load_npc),
# the business resolved through businesses.for_id / for_keeper / keepers_for_area,
# and the shared shop panel opened in business mode showing ONLY the types the
# business sells ("line", "tippet"). New APIs are reached dynamically so a missing
# method FAILS instead of raising a script error.

const BIZ_SCRIPT := "res://game/scripts/features/businesses.gd"
const SHOP_SCENE := "res://game/ui/shop_panel.tscn"
const NPC_ID := "keeper_line"
const BIZ_ID := "line_shop"
const SELLS: Array[String] = ["line", "tippet"]


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	return _root().get_node_or_null(node_name)


## 1) The business record loads through the real Businesses helper and carries
## the shop's fields: title, keeper, area, shared panel, sells ["line","tippet"].
func test_line_shop_business_record(t) -> void:
	var bs: RefCounted = load(BIZ_SCRIPT).new()
	if bs == null:
		t.assert_true(false, "%s must instantiate" % BIZ_SCRIPT)
		return
	var biz: Dictionary = bs.call("for_id", BIZ_ID)
	t.assert_true(not biz.is_empty(), "%s business record must load via for_id" % BIZ_ID)
	if biz.is_empty():
		return
	t.assert_eq(str(biz.get("title", "")), "Mio's Line Shop", "business title")
	t.assert_eq(str(biz.get("keeper", "")), NPC_ID, "business keeper")
	t.assert_eq(str(biz.get("area_id", "")), "town", "line shop stands in town")
	t.assert_eq(str(biz.get("panel", "")), "shop", "line shop rides the shared shop panel")
	t.assert_eq(biz.get("sells") as Array, SELLS, "line shop sells only line and tippet")
	t.assert_eq(str((bs.call("for_keeper", NPC_ID) as Dictionary).get("id", "")),
			BIZ_ID, "for_keeper finds the line shop by its keeper")
	t.assert_true((bs.call("keepers_for_area", "town") as Array).has(NPC_ID),
			"keepers_for_area(town) lists the line keeper (spawn wiring)")


## 2) The npc file is valid through the real load path (FactSheet.load_npc, as
## the dialogue path calls it) and carries the keeper's fields.
func test_keeper_npc_file_valid(t) -> void:
	var sheet_node := _autoload("FactSheet")
	t.assert_true(sheet_node != null and sheet_node.has_method("load_npc"),
			"FactSheet autoload must expose load_npc")
	if sheet_node == null:
		return
	var npc: Dictionary = sheet_node.call("load_npc", NPC_ID)
	t.assert_true(not npc.is_empty(), "%s must load via FactSheet.load_npc" % NPC_ID)
	if npc.is_empty():
		return
	t.assert_eq(str(npc.get("id", "")), NPC_ID, "npc id")
	t.assert_eq(str(npc.get("name", "")), "Mio", "npc name")
	t.assert_eq(str(npc.get("character_sprite", "")), NPC_ID, "npc sprite")
	t.assert_eq(str(npc.get("area_id", "")), "town", "npc area")
	t.assert_eq(str(npc.get("shop_role", "")), BIZ_ID, "shop_role equals the business id")
	t.assert_eq(str(npc.get("voice", "")), "af_nova", "npc voice")
	t.assert_eq((npc.get("spawn", []) as Array).size(), 3, "spawn is a 3-vector")
	t.assert_eq((npc.get("facing", []) as Array).size(), 2, "facing is a 2-vector")
	t.assert_true(str(npc.get("persona", "")) != "", "npc needs a persona")
	var greetings: Array = npc.get("greetings", [])
	t.assert_eq(greetings.size(), 3, "npc needs three greetings")
	for g in greetings:
		t.assert_true(str(g).strip_edges() != "", "every greeting line is non-empty")
	t.assert_true(FileAccess.file_exists("res://game/assets/characters/%s/manifest.json" % NPC_ID),
			"the keeper_line sprite manifest must exist")


## 3) The real panel path: open_business("line_shop") shows Mio's title and a
## catalog limited to the business's sells types (line and tippet only).
func test_line_shop_catalog_only_sells_line_and_tippet(t) -> void:
	var scene := load(SHOP_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % SHOP_SCENE)
		return
	var panel := scene.instantiate()
	if panel == null:
		t.assert_true(false, "shop panel must instantiate")
		return
	_root().add_child(panel)
	panel.call("open_business", BIZ_ID)
	t.assert_true(bool(panel.call("is_open")), "open_business opens the panel")
	var title := panel.get_node_or_null("ShopBox/VBox/Header/TitleLabel") as Label
	t.assert_true(title != null and title.text == "Mio's Line Shop",
			"the panel title comes from the business record")
	var list := panel.get_node_or_null("ShopBox/VBox/Body/LeftCol/CatalogScroll/CatalogList")
	var reg := _autoload("Registry")
	t.assert_true(reg != null, "Registry autoload must exist")
	if list == null or reg == null:
		panel.call("close")
		panel.free()
		return
	t.assert_true(list.get_child_count() > 0, "the line shop catalog must not be empty")
	var saw_type := false
	for ch in list.get_children():
		var btn := ch as Button
		if btn == null or not btn.has_meta("item_id"):
			continue
		saw_type = true
		var item: Dictionary = reg.call("get_item", str(btn.get_meta("item_id")))
		t.assert_true(SELLS.has(str(item.get("type", ""))),
				"the line shop catalog must only list line/tippet items (got '%s')" % str(item.get("type", "")))
	t.assert_true(saw_type, "the catalog must carry at least one sellable item")
	panel.call("close")
	panel.free()