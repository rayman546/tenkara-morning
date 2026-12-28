extends RefCounted
# Genji's Fly Shop (skeleton): the keeper_fly business record and npc file,
# the npc file validated through the path the game really uses
# (DataLoader.load_dict, as area_base._spawn_npc does), the business resolved
# through businesses.for_id / for_keeper / keepers_for_area, and the shared
# shop panel opened in business mode showing ONLY the types the business
# sells (its "sells" filter). New APIs are reached dynamically so a missing
# method FAILS instead of raising a script error.

const BIZ_SCRIPT := "res://game/scripts/features/businesses.gd"
const SHOP_SCENE := "res://game/ui/shop_panel.tscn"
const NPC_PATH := "res://data/npc/keeper_fly.json"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	return _root().get_node_or_null(node_name)


## 1) The business record loads through the real Businesses helper and
## carries the shop's fields: title, keeper, area, shared panel, sells ["fly"].
func test_fly_shop_business_record(t) -> void:
	var bs: RefCounted = load(BIZ_SCRIPT).new()
	if bs == null:
		t.assert_true(false, "%s must instantiate" % BIZ_SCRIPT)
		return
	var biz: Dictionary = bs.call("for_id", "fly_shop")
	t.assert_true(not biz.is_empty(), "fly_shop business record must load via for_id")
	if biz.is_empty():
		return
	t.assert_eq(str(biz.get("title", "")), "Genji's Fly Shop", "business title")
	t.assert_eq(str(biz.get("keeper", "")), "keeper_fly", "business keeper")
	t.assert_eq(str(biz.get("area_id", "")), "town", "fly shop stands in town")
	t.assert_eq(str(biz.get("panel", "")), "shop", "fly shop rides the shared shop panel")
	t.assert_eq(biz.get("sells") as Array, ["fly"], "fly shop sells only flies")
	t.assert_eq(str((bs.call("for_keeper", "keeper_fly") as Dictionary).get("id", "")),
			"fly_shop", "for_keeper finds the fly shop by its keeper")
	t.assert_true((bs.call("keepers_for_area", "town") as Array).has("keeper_fly"),
			"keepers_for_area(town) lists the fly keeper (spawn wiring)")


## 2) The npc file is valid through the real load path (DataLoader.load_dict,
## the call area_base._spawn_npc makes) and carries the keeper's fields.
func test_keeper_npc_file_valid(t) -> void:
	var npc: Dictionary = DataLoader.load_dict(NPC_PATH, ["id", "character_sprite"])
	t.assert_true(not npc.is_empty(), "%s must load via DataLoader.load_dict" % NPC_PATH)
	if npc.is_empty():
		return
	t.assert_eq(str(npc.get("id", "")), "keeper_fly", "npc id")
	t.assert_eq(str(npc.get("name", "")), "Genji", "npc name")
	t.assert_eq(str(npc.get("character_sprite", "")), "keeper_fly", "npc sprite")
	t.assert_eq(str(npc.get("area_id", "")), "town", "npc area")
	t.assert_eq(str(npc.get("shop_role", "")), "fly_shop", "shop_role equals the business id")
	t.assert_eq(str(npc.get("voice", "")), "am_fenrir", "npc voice")
	t.assert_eq((npc.get("spawn", []) as Array).size(), 3, "spawn is a 3-vector")
	t.assert_eq((npc.get("facing", []) as Array).size(), 2, "facing is a 2-vector")
	t.assert_true(str(npc.get("persona", "")) != "", "npc needs a persona")
	var greetings: Array = npc.get("greetings", [])
	t.assert_eq(greetings.size(), 3, "npc needs three greetings")
	for g in greetings:
		t.assert_true(str(g).strip_edges() != "", "every greeting line is non-empty")
	t.assert_true(FileAccess.file_exists("res://game/assets/characters/keeper_fly/manifest.json"),
			"the keeper_fly sprite manifest must exist")


## 3) The real panel path: open_business("fly_shop") shows Genji's title and
## a catalog limited to the business's sells types (only "fly" items).
func test_fly_shop_catalog_only_sells_flies(t) -> void:
	var scene := load(SHOP_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % SHOP_SCENE)
		return
	var panel := scene.instantiate()
	if panel == null:
		t.assert_true(false, "shop panel must instantiate")
		return
	_root().add_child(panel)
	panel.call("open_business", "fly_shop")
	t.assert_true(bool(panel.call("is_open")), "open_business opens the panel")
	var title := panel.get_node_or_null("ShopBox/VBox/Header/TitleLabel") as Label
	t.assert_true(title != null and title.text == "Genji's Fly Shop",
			"the panel title comes from the business record")
	var list := panel.get_node_or_null("ShopBox/VBox/Body/LeftCol/CatalogScroll/CatalogList")
	var reg := _autoload("Registry")
	t.assert_true(reg != null, "Registry autoload must exist")
	if list == null or reg == null:
		panel.call("close")
		panel.free()
		return
	t.assert_true(list.get_child_count() > 0, "the fly shop catalog must not be empty")
	for ch in list.get_children():
		var btn := ch as Button
		if btn == null or not btn.has_meta("item_id"):
			continue
		var item: Dictionary = reg.call("get_item", str(btn.get_meta("item_id")))
		t.assert_eq(str(item.get("type", "")), "fly",
				"the fly shop catalog must only list fly-type items")
	panel.call("close")
	panel.free()