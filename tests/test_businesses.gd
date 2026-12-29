extends RefCounted
# Business-framework tests (data-driven businesses, keepers and shop stock):
# data/businesses/<id>.json records, the folder scan proven with a fixture
# business in a user:// dir, the keeper-spawn wiring (area_base spawns every
# keeper whose business area_id is the current area, next to the npcs list),
# the shop panel's business mode (title + sells filter) with Dot/Hana
# unchanged, and the custom panel contract open(id)/close()/is_open() counted
# as a modal. New APIs are reached dynamically so a missing method FAILS
# instead of raising a script error. No await anywhere.

const BUS_SCRIPT := "res://game/scripts/features/businesses.gd"
const AREA_SCRIPT := "res://game/scripts/area_base.gd"
const SHOP_SCENE := "res://game/ui/shop_panel.tscn"
const FIXTURE_DIR := "user://biz_fixtures"


## Stub business helper for the fixture keeper-spawn test: this area runs
## "shopkeeper" no matter what the real folder says.
class FixtureBizStub extends RefCounted:
	func keepers_for_area(_area_id: String, _dir: String = "") -> Array[String]:
		return ["shopkeeper"]


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node_or_null(node_name)


func _biz(t) -> RefCounted:
	var s := load(BUS_SCRIPT) as GDScript
	if s == null:
		t.assert_true(false, "%s must load" % BUS_SCRIPT)
		return null
	var inst: RefCounted = s.new()
	if inst == null:
		t.assert_true(false, "businesses.gd must instantiate")
		return null
	return inst


func _json(t, path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		t.assert_true(false, "%s must exist" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


## 1) The two shipped business records: required keys, the keeper's npc
## shop_role equals the business id (the existing shop gates keep working),
## and the keeper/area files they point at exist.
func test_business_records_parse(t) -> void:
	for file_name in ["shopkeeper", "fishmonger"]:
		var biz := _json(t, "res://data/businesses/%s.json" % file_name)
		if biz.is_empty():
			continue
		var keeper := str(biz.get("keeper", ""))
		t.assert_true(str(biz.get("id", "")) != "", "%s.json needs an id" % file_name)
		t.assert_true(str(biz.get("title", "")) != "", "%s.json needs a title" % file_name)
		t.assert_true(keeper != "", "%s.json needs a keeper" % file_name)
		t.assert_true(str(biz.get("area_id", "")) != "", "%s.json needs an area_id" % file_name)
		t.assert_eq(str(biz.get("panel", "")), "shop", "%s.json panel must be 'shop'" % file_name)
		t.assert_true(biz.get("sells") is Array, "%s.json sells must be an array" % file_name)
		t.assert_true(FileAccess.file_exists("res://data/npc/%s.json" % keeper),
				"keeper npc %s.json must exist" % keeper)
		t.assert_true(FileAccess.file_exists("res://data/areas/%s.json" % str(biz.get("area_id", ""))),
				"business area %s.json must exist" % str(biz.get("area_id", "")))
		# shop_role == business id: Dot's "tackle" and Hana's "fish_market".
		var npc: Dictionary = _json(t, "res://data/npc/%s.json" % keeper)
		t.assert_eq(str(npc.get("shop_role", "")), str(biz.get("id", "")),
				"%s.json shop_role must equal the business id" % keeper)


## 2) Folder scan with a fixture business: a user:// dir with one valid
## record, one id-less record (skipped) and one non-JSON file (ignored).
func test_folder_scan_fixture(t) -> void:
	var b := _biz(t)
	if b == null:
		return
	var d := DirAccess.open("user://")
	if d != null:
		d.make_dir_recursive("biz_fixtures")
	var valid := {"id": "fixture_coop", "title": "Fixture Bait Coop", "keeper": "fixture_keeper",
			"area_id": "fixture_area", "panel": "shop", "sells": ["bait"]}
	var f := FileAccess.open(FIXTURE_DIR + "/fixture_coop.json", FileAccess.WRITE)
	t.assert_true(f != null, "fixture dir must be writable")
	if f == null:
		return
	f.store_string(JSON.stringify(valid))
	f = FileAccess.open(FIXTURE_DIR + "/no_id.json", FileAccess.WRITE)
	f.store_string(JSON.stringify({"title": "No id", "keeper": "x", "area_id": "y", "panel": "shop", "sells": []}))
	f = FileAccess.open(FIXTURE_DIR + "/notes.txt", FileAccess.WRITE)
	f.store_string("not json")
	var scanned: Array = b.call("load_all", FIXTURE_DIR)
	t.assert_eq(scanned.size(), 1, "folder scan must keep exactly the valid fixture record")
	if scanned.size() != 1:
		return
	var got: Dictionary = scanned[0]
	t.assert_eq(str(got.get("id", "")), "fixture_coop", "scanned record id")
	t.assert_eq(str(got.get("title", "")), "Fixture Bait Coop", "scanned record title")
	t.assert_eq(str(got.get("keeper", "")), "fixture_keeper", "scanned record keeper")
	t.assert_eq(str(got.get("area_id", "")), "fixture_area", "scanned record area_id")
	t.assert_eq((got.get("sells") as Array), ["bait"], "scanned record sells")
	t.assert_eq(str((b.call("for_id", "fixture_coop", FIXTURE_DIR) as Dictionary).get("title", "")),
			"Fixture Bait Coop", "for_id finds the fixture by business id")
	t.assert_eq(str((b.call("for_keeper", "fixture_keeper", FIXTURE_DIR) as Dictionary).get("id", "")),
			"fixture_coop", "for_keeper finds the fixture by keeper id")
	var keepers: Array = b.call("keepers_for_area", "fixture_area", FIXTURE_DIR)
	t.assert_eq(keepers as Array, ["fixture_keeper"], "keepers_for_area returns the fixture keeper")
	t.assert_true((b.call("keepers_for_area", "nowhere", FIXTURE_DIR) as Array).is_empty(),
			"keepers_for_area is empty for an area with no business")


## 3) Keeper-spawn wiring: the shipped businesses map onto areas that already
## list their keeper in npcs (dedupe => no double spawn), and the area script
## carries the shared spawn helper the business-keeper scan calls.
func test_keeper_spawn_wiring(t) -> void:
	var b := _biz(t)
	if b == null:
		return
	# Presence-only against the real folder: more keepers may join later;
	# exact lists are proven with the fixture dir in test_folder_scan_fixture.
	var town_keepers: Array = b.call("keepers_for_area", "town")
	t.assert_true(town_keepers.has("shopkeeper"),
			"town businesses spawn Dot (already in town's npcs list)")
	var market_keepers: Array = b.call("keepers_for_area", "fish_market")
	t.assert_true(market_keepers.has("fishmonger"),
			"fish_market businesses spawn Hana (already in her npcs list)")
	var town: Dictionary = _json(t, "res://data/areas/town.json")
	t.assert_true((town.get("npcs") as Array).has("shopkeeper"), "town npcs must still list shopkeeper")
	var market: Dictionary = _json(t, "res://data/areas/fish_market.json")
	t.assert_true((market.get("npcs") as Array).has("fishmonger"), "fish_market npcs must still list fishmonger")
	var s := load(AREA_SCRIPT) as GDScript
	if s == null:
		t.assert_true(false, "%s must load" % AREA_SCRIPT)
		return
	var names: Array = []
	for m in s.get_script_method_list():
		names.append(str((m as Dictionary).get("name", "")))
	t.assert_true(names.has("_spawn_npc"), "area_base must expose the shared _spawn_npc helper")
	t.assert_true(names.has("_open_business"), "area_base must expose _open_business")
	t.assert_true(names.has("_close_biz_panels"), "area_base must expose _close_biz_panels")


## 4) The shared shop panel in business mode: Dot's business shows its title
## and only the types it sells; Hana's stays the sell-only counter with her
## title; open_mode("full") keeps the unfiltered legacy catalog.
func test_shop_panel_business_mode(t) -> void:
	var scene := load(SHOP_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % SHOP_SCENE)
		return
	var panel := scene.instantiate()
	if panel == null:
		t.assert_true(false, "shop panel must instantiate")
		return
	_root().add_child(panel)
	var title_label := panel.get_node_or_null("ShopBox/VBox/Header/TitleLabel") as Label
	t.assert_true(title_label != null, "TitleLabel must exist")
	# Dot: business mode filtered to her sells types AND her tier caps
	# (dot-beginner: tier 1 rod/line/fly + every tippet — not the full catalog).
	panel.call("open_business", "tackle")
	t.assert_eq(str(title_label.text), "Dot's Tackle Shop", "Dot's business title")
	t.assert_true(bool(panel.call("is_open")), "open_business opens the panel (is_open)")
	var reg := _autoload("Registry")
	var econ := _autoload("Economy")
	t.assert_true(reg != null and econ != null, "Registry/Economy autoloads must exist")
	var list := panel.get_node_or_null("ShopBox/VBox/Body/LeftCol/CatalogScroll/CatalogList")
	var types: Array = []
	var biz_rec := _json(t, "res://data/businesses/shopkeeper.json")
	var biz_sells := biz_rec.get("sells", []) as Array
	var biz_caps: Dictionary = biz_rec.get("tier_caps", {}) if biz_rec.get("tier_caps", {}) is Dictionary else {}
	if list != null and reg != null:
		for ch in list.get_children():
			var btn := ch as Button
			if btn == null or not btn.has_meta("item_id"):
				continue
			var item: Dictionary = reg.call("get_item", str(btn.get_meta("item_id")))
			var itype := str(item.get("type", ""))
			types.append(itype)
			t.assert_true((biz_sells as Array).has(itype),
					"Dot's catalog must only sell her business types (got %s)" % itype)
			t.assert_true(not biz_caps.has(itype) or int(item.get("tier", 0)) <= int(biz_caps[itype]),
					"Dot's catalog must respect her tier caps (got %s tier %d)" % [itype, int(item.get("tier", 0))])
	t.assert_true(not types.is_empty(), "Dot's catalog must not be empty")
	# The exact expected set: priced catalog rows within her sells + tier caps.
	var all_catalog: Array = econ.call("shop_catalog") if econ != null else []
	var expected_dot: int = 0
	for raw in all_catalog:
		var item := raw as Dictionary
		var itype := str(item.get("type", ""))
		if not (biz_sells as Array).has(itype):
			continue
		if biz_caps.has(itype) and int(item.get("tier", 0)) > int(biz_caps[itype]):
			continue
		expected_dot += 1
	t.assert_eq(types.size(), expected_dot,
			"Dot's catalog is her tier-capped stock, not the full legacy catalog")
	# Hana: sell-only counter with her title.
	panel.call("open_business", "fish_market")
	t.assert_eq(str(title_label.text), "Cedar Town Fish Market — sell your catch", "Hana's business title")
	var scroll := panel.get_node_or_null("ShopBox/VBox/Body/LeftCol/CatalogScroll") as CanvasItem
	t.assert_true(scroll != null and not scroll.visible, "Hana's counter stays sell-only (no catalog)")
	# close()/is_open() and the legacy unfiltered path.
	panel.call("close")
	t.assert_true(not bool(panel.call("is_open")), "close hides the panel")
	panel.call("open_mode", "full")
	t.assert_eq(str(title_label.text), "Dot's Tackle Shop", "legacy full mode title unchanged")
	var legacy_count: int = 0
	if list != null:
		legacy_count = list.get_child_count()
	t.assert_eq(legacy_count, all_catalog.size(), "open_mode('full') shows the whole catalog")
	panel.call("close")
	panel.get_parent().remove_child(panel)
	panel.free()


## 5) Custom panel contract through the real open path: a business whose
## panel is a res:// scene gets instanced once, opened with open(id), counts
## as a modal (_any_modal_open) and the pause close path closes it.
func test_custom_panel_contract_and_modal(t) -> void:
	var s := load(AREA_SCRIPT) as GDScript
	if s == null:
		t.assert_true(false, "%s must load" % AREA_SCRIPT)
		return
	var area := ClassDB.instantiate("Node3D") as Node3D
	if area == null:
		t.assert_true(false, "Node3D must instantiate")
		return
	area.set_script(s)
	area.set("area_id", "no_such_business_fixture_area")
	_root().add_child(area)
	var biz := {"id": "fixture_panel", "title": "Fixture Panel", "keeper": "fixture_keeper",
			"area_id": "no_such_business_fixture_area", "panel": SHOP_SCENE, "sells": []}
	area.call("_open_business", biz)
	var inst := area.get_node_or_null("BusinessPanel_fixture_panel")
	t.assert_true(inst != null, "a non-shop business panel scene must be instanced")
	if inst == null:
		area.free()
		return
	t.assert_true(bool(inst.call("is_open")), "the instanced panel is open after open(id)")
	t.assert_true(bool(area.call("_any_modal_open")), "an open business panel counts as a modal")
	t.assert_true(bool(area.call("_close_biz_panels")), "_close_biz_panels reports closing one")
	t.assert_true(not bool(inst.call("is_open")), "the pause close path closes the business panel")
	t.assert_true(not bool(area.call("_any_modal_open")), "closed panel is no longer a modal")
	t.assert_true(not bool(area.call("_close_biz_panels")),
			"a cached-but-closed panel does not consume the pause key")
	# The instance is reused, not re-created.
	area.call("_open_business", biz)
	t.assert_eq(area.get_node("BusinessPanel_fixture_panel"), inst, "panel instance is cached per business")
	area.free()


## 6) Keeper spawning from a fixture business: area_base spawns every keeper
## whose business area_id is the current area, next to (and deduped against)
## the area's own npcs list — proven with a stub business record for a real
## NPC that no area npcs list would place here.
func test_fixture_keeper_spawns(t) -> void:
	var s := load(AREA_SCRIPT) as GDScript
	if s == null:
		t.assert_true(false, "%s must load" % AREA_SCRIPT)
		return
	var area := ClassDB.instantiate("Node3D") as Node3D
	if area == null:
		t.assert_true(false, "Node3D must instantiate")
		return
	area.set_script(s)
	area.set("area_id", "fixture_spawn_area")
	# Stub business helper: the fixture business says this area runs "shopkeeper".
	area.set("_biz_data", FixtureBizStub.new())
	_root().add_child(area)
	var overrides := {"shopkeeper": {"pos": [0.0, 0.0, 0.0]}}
	area.call("_spawn_npcs", {"npcs": [], "npc_overrides": overrides})
	var spawned := area.get_node_or_null("Npc_shopkeeper")
	t.assert_true(spawned != null, "the business keeper spawns from the fixture business")
	var npcs_map: Dictionary = area.get("_npcs")
	t.assert_true(npcs_map.has("shopkeeper"), "the keeper is registered in _npcs")
	# Dedupe: the same keeper in the area's own npcs list must not double-spawn.
	area.call("_spawn_npcs", {"npcs": ["shopkeeper"], "npc_overrides": overrides})
	var npc_count := 0
	for ch in area.get_children():
		if ch.name.begins_with("Npc_"):
			npc_count += 1
	t.assert_eq(npc_count, 1, "a keeper in both the business and the npcs list spawns once")
	area.free()


## 7) The real open paths for restricted/empty stock: the talk path
## (shop_panel.open_mode routing) and the B path (area_base._shop_action)
## both ride the business record — title, sell-only counter and an empty
## catalog for a business whose sells list is empty.
func test_talk_and_b_open_paths_use_business_records(t) -> void:
	var scene := load(SHOP_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % SHOP_SCENE)
		return
	var panel := scene.instantiate()
	_root().add_child(panel)
	var title_label := panel.get_node_or_null("ShopBox/VBox/Header/TitleLabel") as Label
	var scroll := panel.get_node_or_null("ShopBox/VBox/Body/LeftCol/CatalogScroll") as CanvasItem
	var list := panel.get_node_or_null("ShopBox/VBox/Body/LeftCol/CatalogScroll/CatalogList")
	# A fixture business with an EMPTY sells list: inject it into the panel's
	# business-record cache (keyed "<dir>|<id>" by businesses.for_id).
	var bs := load(BUS_SCRIPT) as GDScript
	var biz_helper: RefCounted = bs.new()
	biz_helper.set("_cache", {"res://data/businesses|fixture_empty": {
			"id": "fixture_empty", "title": "Fixture Empty Stock", "keeper": "fixture_keeper",
			"area_id": "fixture_area", "panel": "shop", "sells": []}})
	panel.set_meta("_biz_data", biz_helper)
	# Talk path: open_mode("fixture_empty") must route through the record.
	panel.call("open_mode", "fixture_empty")
	t.assert_eq(str(title_label.text), "Fixture Empty Stock", "talk path shows the business title")
	t.assert_true(scroll != null and not scroll.visible, "empty sells = sell-only counter (no catalog)")
	t.assert_true(list != null and list.get_child_count() == 0, "empty sells = no catalog stock")
	t.assert_true(bool(panel.call("is_open")), "the talk path opens the panel")
	# Talk path for a real business id routes through the record too.
	panel.call("open_mode", "tackle")
	t.assert_eq(str(title_label.text), "Dot's Tackle Shop", "open_mode('tackle') rides Dot's record")
	# B path: the area's shop handler resolves the role to the same record.
	var s := load(AREA_SCRIPT) as GDScript
	if s == null:
		t.assert_true(false, "%s must load" % AREA_SCRIPT)
		return
	var area := ClassDB.instantiate("Node3D") as Node3D
	area.set_script(s)
	area.set("area_id", "no_such_business_fixture_area_2")
	_root().add_child(area)
	area.set("_shop_panel", panel)
	area.set("_area_data_cache", {"npcs": ["fixture_npc"], "shop_area": true})
	area.set("_npc_shop_roles", {"fixture_npc": "fixture_empty"})
	panel.call("close")
	area.call("_shop_action")
	t.assert_eq(str(title_label.text), "Fixture Empty Stock", "B path shows the business title")
	t.assert_true(scroll != null and not scroll.visible, "B path: empty sells = sell-only counter")
	# B toggles closed again.
	area.call("_shop_action")
	t.assert_true(not bool(panel.call("is_open")), "B toggles the business panel closed")
	area.free()
	panel.get_parent().remove_child(panel)
	panel.free()