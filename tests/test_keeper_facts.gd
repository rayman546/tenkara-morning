extends RefCounted
# Keeper-facts tests (data/businesses): every keeper gets a data-only FactSheet
# (who they are + what their shop sells with prices); no other keeper's facts
# leak in; the existing NPC sheets (tackle, fish_market, ranger) stay untouched.

const KEEPER_IDS := ["keeper_rod", "keeper_fly", "keeper_inn", "keeper_line", "keeper_museum", "keeper_outfit", "keeper_pets"]
const KEEPER_NAMES := {
	"keeper_rod": "Tetsu", "keeper_fly": "Genji", "keeper_inn": "Fumi", "keeper_line": "Mio",
	"keeper_museum": "Dr. Kuroda", "keeper_outfit": "Rin", "keeper_pets": "Haru",
}
## Names that must never appear in another keeper's sheet (keepers + the three
## legacy NPCs whose facts belong to their own sheets only).
const FOREIGN := ["Tetsu", "Genji", "Mio", "Fumi", "Rin", "Haru", "Kuroda", "Dot", "Hana", "Wren"]


func _fs(t) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	var fs: Node = r.get_node("FactSheet") if r.has_node("FactSheet") else null
	t.assert_true(fs != null, "FactSheet autoload missing")
	return fs


func _joined(sheet: Dictionary) -> String:
	return "\n".join(sheet.get("facts", []))


func test_keeper_rod_sheet_lists_rods_with_prices(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	var sheet: Dictionary = fs.build("keeper_rod", "free")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Tetsu's Rod Shop") >= 0, "keeper sheet must name their own shop")
	t.assert_true(joined.find("3.6m Carbon Tenkara") >= 0, "keeper rod sheet must list the carbon rod")
	t.assert_true(joined.find("120 coins") >= 0, "keeper rod sheet must carry the rod price")


func test_keeper_sheets_leak_no_other_keeper_facts(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	for kid in KEEPER_IDS:
		var joined := _joined(fs.build(kid, "free"))
		for name in FOREIGN:
			var own := str(KEEPER_NAMES.get(kid, ""))
			if name == own or own.find(name) >= 0:
				continue
			t.assert_true(joined.find(name) == -1, "%s sheet must not carry %s's facts" % [kid, name])


func test_keeper_inn_sheet_lists_recipes_with_prices(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	var joined := _joined(fs.build("keeper_inn", "free"))
	t.assert_true(joined.find("Shioyaki") >= 0, "inn sheet must list a recipe name from data")
	t.assert_true(joined.find("140 coins") >= 0, "inn sheet must carry the recipe price")


func test_keeper_outfit_sheet_lists_slots_with_prices(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	var joined := _joined(fs.build("keeper_outfit", "free"))
	t.assert_true(joined.find("hat_straw_t1") >= 0, "outfit sheet must list a hat piece id")
	t.assert_true(joined.find("120 coins") >= 0, "outfit sheet must carry the piece price")


func test_keeper_fly_and_line_sheets_list_stock(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	var fly := _joined(fs.build("keeper_fly", "free"))
	t.assert_true(fly.find("Blue-Winged Olive Dry") >= 0, "fly shop must list a fly from the registry")
	t.assert_true(fly.find("15 coins") >= 0, "fly shop must carry the fly price")
	var line := _joined(fs.build("keeper_line", "free"))
	t.assert_true(line.find("Tapered Furled Line") >= 0, "line shop must list a line")
	t.assert_true(line.find("2X Heavy Tippet") >= 0, "line shop must list a tippet")
	t.assert_true(line.find("90 coins") >= 0, "line shop must carry the tippet price")


func test_keeper_pet_shop_prices_and_museum_honesty(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	var sheet: Dictionary = fs.build("keeper_pets", "free")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Corgi") >= 0, "pet shop must list a priced pet")
	t.assert_true(joined.find("120 coins") >= 0, "pet shop must carry the pet price")
	t.assert_true(joined.find("Tanuki") >= 0, "museum-unlocked pets named honestly")
	for raw in sheet.get("facts", []):
		var fact := str(raw)
		if fact.find("Tanuki") >= 0:
			t.assert_true(fact.find("coins") == -1, "museum-unlocked pet must not carry a shop price")
	t.assert_true((sheet.get("shop_items", []) as Array).size() > 0, "pet shop shop_items populated")


func test_keeper_shop_items_match_priced_facts(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	for kid in ["keeper_inn", "keeper_outfit", "keeper_pets"]:
		var items: Array = fs.build(kid, "free").get("shop_items", []) as Array
		t.assert_true(not items.is_empty(), "%s shop_items must carry the priced stock" % kid)
	t.assert_true((fs.build("keeper_museum", "free").get("shop_items", []) as Array).is_empty(),
			"museum sells nothing: empty shop_items")


func test_keeper_museum_sheet_has_no_shop_prices(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	var joined := _joined(fs.build("keeper_museum", "free"))
	t.assert_true(joined.find("Dr. Kuroda") >= 0, "museum sheet must say who the keeper is")
	t.assert_true(joined.find("coins") == -1, "museum sells nothing: no price facts")


func test_existing_npc_sheets_unchanged(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	var dot := _joined(fs.build("shopkeeper", "free"))
	t.assert_true(dot.find("Rods on my shelves") >= 0, "Dot keeps the rod ladder fact")
	t.assert_true(dot.find("Shop prices:") >= 0, "Dot keeps the tackle price fact")
	var hana := _joined(fs.build("fishmonger", "free"))
	t.assert_true(hana.find("Cedar Town Fish Market base prices") >= 0, "Hana keeps the market price fact")
	var wren: Dictionary = fs.build("old_ranger", "free")
	t.assert_true((wren.get("areas", []) as Array).size() > 0, "Wren keeps the area facts")
	t.assert_true(_joined(wren).find("My shop:") == -1, "Wren is not a keeper: no shop fact")


func test_keeper_prompt_carries_identity(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	var sheet: Dictionary = fs.build("keeper_rod", "free")
	var prompt: String = fs.format_system_prompt(sheet)
	t.assert_true(prompt.begins_with("You are Tetsu,"), "prompt must name the keeper")
	t.assert_true(prompt.find("bamboo as if it were family") >= 0, "prompt must carry the persona")


## The shop only sells what it prices (Economy.shop_catalog sells price > 0):
## 0-coin starter gear must not appear as keeper stock in facts or shop_items.
func test_keeper_starter_gear_is_not_shop_stock(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	var rod: Dictionary = fs.build("keeper_rod", "free")
	t.assert_true(_joined(rod).find("3.3m Bamboo Tenkara") == -1,
			"free starter rod must not be listed as shop stock")
	for raw in rod.get("shop_items", []) as Array:
		var it := raw as Dictionary
		t.assert_true(int(it.get("price", 0)) > 0, "shop_items must not carry zero-price gear")
	t.assert_true(_joined(fs.build("keeper_fly", "free")).find("Sakasa Kebari") == -1,
			"free starter fly must not be listed as shop stock")
	t.assert_true(_joined(fs.build("keeper_line", "free")).find("4X Nylon Tippet") == -1,
			"free starter tippet must not be listed as shop stock")


## The keeper sheet carries the question kind it was built with, not a fixed "free".
func test_keeper_sheet_carries_question_kind(t) -> void:
	var fs := _fs(t)
	if fs == null:
		return
	t.assert_true(str(fs.build("keeper_rod", "shop").get("question_kind", "")) == "shop",
			"keeper sheet must carry the question kind passed to build")
