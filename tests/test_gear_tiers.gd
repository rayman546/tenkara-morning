extends RefCounted
# Five gear tiers (gear-five-tiers job): rods and lines run tiers 1..5, price
# rises with tier, and the rod/line shop catalogs list the priced items. New
# APIs are reached dynamically so a missing method FAILS instead of raising a
# script error.

const BIZ_SCRIPT := "res://game/scripts/features/businesses.gd"
const SHOP_SCENE := "res://game/ui/shop_panel.tscn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	return _root().get_node_or_null(node_name)


## Collect the item ids the given business catalog shows (real panel path).
func _catalog_ids(biz_id: String) -> Array[String]:
	var scene := load(SHOP_SCENE) as PackedScene
	if scene == null:
		return []
	var panel := scene.instantiate()
	if panel == null:
		return []
	_root().add_child(panel)
	panel.call("open_business", biz_id)
	var list := panel.get_node_or_null("ShopBox/VBox/Body/LeftCol/CatalogScroll/CatalogList")
	var out: Array[String] = []
	if list != null:
		for ch in list.get_children():
			var btn := ch as Button
			if btn != null and btn.has_meta("item_id"):
				out.append(str(btn.get_meta("item_id")))
	panel.call("close")
	panel.free()
	return out


## 1) Rods carry tiers 1..5.
func test_five_rod_tiers(t) -> void:
	var reg := _autoload("Registry")
	t.assert_true(reg != null, "Registry autoload must exist")
	if reg == null:
		return
	var rods: Array = reg.call("items_of_type", "rod")
	var tiers: Dictionary = {}
	for raw in rods:
		tiers[int((raw as Dictionary).get("tier", 0))] = true
	for tier in range(1, 6):
		t.assert_true(tiers.has(tier), "rod tier %d missing" % tier)


## 2) Lines carry tiers 1..5.
func test_five_line_tiers(t) -> void:
	var reg := _autoload("Registry")
	t.assert_true(reg != null, "Registry autoload must exist")
	if reg == null:
		return
	var lines: Array = reg.call("items_of_type", "line")
	var tiers: Dictionary = {}
	for raw in lines:
		tiers[int((raw as Dictionary).get("tier", 0))] = true
	for tier in range(1, 6):
		t.assert_true(tiers.has(tier), "line tier %d missing" % tier)


## 3) Price rises with tier for both rod and line ladders (highest price per
## tier must be strictly greater than the previous tier's highest price).
func test_price_rises_with_tier(t) -> void:
	var reg := _autoload("Registry")
	t.assert_true(reg != null, "Registry autoload must exist")
	if reg == null:
		return
	for item_type in ["rod", "line"]:
		var items: Array = reg.call("items_of_type", item_type)
		var max_price: Dictionary = {}
		for raw in items:
			var item := raw as Dictionary
			var tier := int(item.get("tier", 0))
			var price := int(item.get("price", 0))
			if not max_price.has(tier) or price > int(max_price[tier]):
				max_price[tier] = price
		var prev := -1
		for tier in range(1, 6):
			t.assert_true(max_price.has(tier), "%s tier %d missing" % [item_type, tier])
			if not max_price.has(tier):
				continue
			var p := int(max_price[tier])
			t.assert_true(p > prev, "%s price must rise with tier (tier %d: %d, previous: %d)" % [item_type, tier, p, prev])
			prev = p


## 4) The rod shop lists every priced rod; the line shop lists every priced
## line (real panel catalogs).
func test_shops_list_priced_items(t) -> void:
	var reg := _autoload("Registry")
	var bs: RefCounted = load(BIZ_SCRIPT).new()
	t.assert_true(reg != null and bs != null, "Registry and Businesses must load")
	if reg == null or bs == null:
		return
	var priced_rod: Array[String] = []
	var priced_line: Array[String] = []
	for raw in reg.call("all_items"):
		var item := raw as Dictionary
		var ty := str(item.get("type", ""))
		if int(item.get("price", 0)) <= 0:
			continue
		if ty == "rod":
			priced_rod.append(str(item.get("id", "")))
		elif ty == "line":
			priced_line.append(str(item.get("id", "")))
	t.assert_true(not priced_rod.is_empty(), "priced rods must exist")
	t.assert_true(not priced_line.is_empty(), "priced lines must exist")
	var rod_ids := _catalog_ids("rod_shop")
	t.assert_true(not rod_ids.is_empty(), "rod shop catalog must not be empty")
	for iid in priced_rod:
		t.assert_true(rod_ids.has(iid), "rod shop must list priced rod %s" % iid)
	var line_ids := _catalog_ids("line_shop")
	t.assert_true(not line_ids.is_empty(), "line shop catalog must not be empty")
	for iid in priced_line:
		t.assert_true(line_ids.has(iid), "line shop must list priced line %s" % iid)