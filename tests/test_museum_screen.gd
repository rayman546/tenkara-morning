extends RefCounted
# Museum screen (skeleton): game/ui/museum_panel.tscn implements the custom-panel
# contract open(id)/close()/is_open(); donations run through Museum.donate over
# FeatureStore.section(id), the donated fish leaves the Creel autoload and the
# coins land on Game.money; keyboard (move_up/move_down/ui_accept) and mouse
# (button press) both reach the donation path. Prices/names are placeholders
# from data/museum.json and data/species.json. No await; autoloads reached by
# node lookup, panel reached by scene instantiate.


const MUSEUM_SCENE := "res://game/ui/museum_panel.tscn"
const MUSEUM_CFG := "res://data/museum.json"
const SPECIES_PATH := "res://data/species.json"
const FS_SCRIPT := "res://game/scripts/features/feature_store.gd"
const BUS_SCRIPT := "res://game/scripts/features/businesses.gd"
const AREA_SCRIPT := "res://game/scripts/area_base.gd"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node_or_null(node_name)


func _cfg() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MUSEUM_CFG))
	return parsed if parsed is Dictionary else {}


func _tier_species(t, tier: int) -> String:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPECIES_PATH))
	var rows: Variant = (parsed as Dictionary).get("species", []) if parsed is Dictionary else []
	for row in (rows as Array):
		if int((row as Dictionary).get("tier", 0)) == tier:
			return str((row as Dictionary).get("id", ""))
	t.assert_true(false, "no tier %d species in data/species.json" % tier)
	return ""


func _fresh_panel() -> CanvasLayer:
	var scene := load(MUSEUM_SCENE) as PackedScene
	if scene == null:
		return null
	var panel := scene.instantiate() as CanvasLayer
	if panel == null:
		return null
	_root().add_child(panel)
	return panel


func _drop(panel: CanvasLayer) -> void:
	if panel != null:
		panel.get_parent().remove_child(panel)
		panel.free()


func _creel_buttons(panel: CanvasLayer) -> Array:
	var list := panel.get_node_or_null("MuseumBox/VBox/Body/RightCol/CreelScroll/CreelList")
	var out: Array = []
	if list != null:
		for ch in list.get_children():
			if ch is Button:
				out.append(ch)
	return out


func _section(id: String) -> Dictionary:
	var s: GDScript = load(FS_SCRIPT)
	if s == null:
		return {}
	return s.section(id)


func _json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


# --- 1. The modal contract and the 800x600 fit -------------------------------

func test_open_close_is_open_and_800x600(t) -> void:
	var panel := _fresh_panel()
	t.assert_true(panel != null, "museum_panel.tscn must load and instantiate")
	if panel == null:
		return
	t.assert_true(not bool(panel.call("is_open")), "panel starts closed")
	var box := panel.get_node_or_null("MuseumBox") as Control
	t.assert_true(box != null, "MuseumBox panel container must exist")
	panel.call("open", "museum_contract")
	t.assert_true(bool(panel.call("is_open")), "open(id) opens the panel")
	t.assert_true(box.visible, "the panel box is visible after open")
	var design: Variant = panel.get("_box_full")
	t.assert_true(design is Rect2, "_box_full must hold the design Rect2")
	if design is Rect2:
		t.assert_near((design as Rect2).size.x, 800.0, 1.0, "design width 800")
		t.assert_near((design as Rect2).size.y, 600.0, 1.0, "design height 600")
	var fit := Vector2(box.offset_right - box.offset_left, box.offset_bottom - box.offset_top)
	t.assert_true(fit.x > 0.0 and fit.y > 0.0, "the open panel has a positive rect")
	panel.call("close")
	t.assert_true(not bool(panel.call("is_open")), "close() closes the panel")
	t.assert_true(not box.visible, "the panel box hides after close")
	_drop(panel)


# --- 2. Wiring: the business record, the keeper NPC and the real open path ----

func test_business_record_npc_and_area_open_path(t) -> void:
	var bs: GDScript = load(BUS_SCRIPT)
	t.assert_true(bs != null, "businesses.gd must load")
	if bs == null:
		return
	var biz: Dictionary = (bs.new() as RefCounted).for_id("museum")
	t.assert_true(not biz.is_empty(), "Businesses.for_id('museum') must resolve the record")
	t.assert_eq(str(biz.get("panel", "")), MUSEUM_SCENE, "the business panel names the museum scene")
	t.assert_eq(str(biz.get("keeper", "")), "keeper_museum", "the business keeper is keeper_museum")
	t.assert_eq(str(biz.get("area_id", "")), "town", "the business runs in town")
	var npc := _json("res://data/npc/keeper_museum.json")
	t.assert_true(not npc.is_empty(), "data/npc/keeper_museum.json must exist")
	t.assert_eq(str(npc.get("shop_role", "")), "museum", "keeper shop_role equals the business id")
	t.assert_true(str(npc.get("voice", "")) != "", "keeper must declare a voice")
	# The keeper stands at lot L14's door in data/areas/town.json.
	var town := _json("res://data/areas/town.json")
	var door: Array = []
	for lot in (town.get("lots", []) as Array):
		if str((lot as Dictionary).get("id", "")) == "L14":
			door = (lot as Dictionary).get("door", []) as Array
	var spawn: Array = npc.get("spawn", []) as Array
	t.assert_true(door.size() == 3 and spawn.size() == 3, "L14 door and keeper spawn must be 3-vectors")
	if door.size() == 3 and spawn.size() == 3:
		for i in range(3):
			t.assert_near(float(spawn[i]), float(door[i]), 0.01, "keeper spawn coordinate %d at L14 door" % i)
	# The real open path: area_base._open_business instances the scene and opens it.
	var s: GDScript = load(AREA_SCRIPT)
	if s == null:
		t.assert_true(false, "area_base.gd must load")
		return
	var area := ClassDB.instantiate("Node3D") as Node3D
	t.assert_true(area != null, "area_base must instantiate on a Node3D")
	if area == null:
		return
	area.set_script(s)
	area.set("area_id", "museum_wiring_fixture_area")
	_root().add_child(area)
	area.call("_open_business", biz)
	var inst := area.get_node_or_null("BusinessPanel_museum")
	t.assert_true(inst != null, "_open_business must instance the museum panel scene")
	t.assert_true(inst != null and bool(inst.call("is_open")), "the instanced panel opens via open(id)")
	t.assert_true(bool(area.call("_any_modal_open")), "an open museum panel counts as a modal")
	t.assert_true(bool(area.call("_close_biz_panels")), "the pause close path closes the museum panel")
	t.assert_true(inst != null and not bool(inst.call("is_open")), "the closed panel is no longer open")
	area.free()


# --- 3. Mouse donation: creel fish leaves, coins land, state records ----------

func test_mouse_donation_flow(t) -> void:
	var cr := _autoload("Creel")
	var g := _autoload("Game")
	t.assert_true(cr != null and g != null, "Creel and Game autoloads must exist")
	if cr == null or g == null:
		return
	cr.clear()
	var sid := _tier_species(t, 1)
	if sid == "":
		return
	cr.add({"species_id": sid, "length_cm": 20.0})
	var money_before := int(g.money)
	var tier_coins := int((_cfg().get("tier_coins", {}) as Dictionary).get("1", 0))
	var panel := _fresh_panel()
	t.assert_true(panel != null, "museum panel must instantiate")
	if panel == null:
		return
	panel.call("open", "museum_mouse")
	var btns := _creel_buttons(panel)
	t.assert_eq(btns.size(), 1, "one creel fish button")
	if btns.size() != 1:
		_drop(panel)
		return
	btns[0].pressed.emit()
	t.assert_eq(cr.count(), 0, "the donated fish left the creel")
	t.assert_eq(int(g.money), money_before + tier_coins, "Game.money gained the tier coins")
	var st := _section("museum_mouse")
	var by := st.get("by_species", {}) as Dictionary
	t.assert_true(by.has(sid), "donated species recorded in FeatureStore section")
	t.assert_near(float((by.get(sid, {}) as Dictionary).get("best_cm", 0.0)), 20.0, 0.01, "recorded length")
	var msg := panel.get_node_or_null("MuseumBox/VBox/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.contains("Donated"), "accepted message shown")
	_drop(panel)


# --- 4. Rejection: equal length is refused, nothing moves ---------------------

func test_equal_length_rejected(t) -> void:
	var cr := _autoload("Creel")
	var g := _autoload("Game")
	if cr == null or g == null:
		return
	cr.clear()
	var sid := _tier_species(t, 1)
	if sid == "":
		return
	cr.add({"species_id": sid, "length_cm": 20.0})
	cr.add({"species_id": sid, "length_cm": 20.0})
	var money_before := int(g.money)
	var tier_coins := int((_cfg().get("tier_coins", {}) as Dictionary).get("1", 0))
	var panel := _fresh_panel()
	if panel == null:
		return
	panel.call("open", "museum_reject")
	var btns := _creel_buttons(panel)
	t.assert_eq(btns.size(), 2, "two equal fish in the creel")
	if btns.size() != 2:
		_drop(panel)
		return
	btns[0].pressed.emit()
	btns[0].pressed.emit()
	t.assert_eq(cr.count(), 1, "rejected donation keeps the fish")
	t.assert_eq(int(g.money), money_before + tier_coins, "only the first donation pays")
	var st := _section("museum_reject")
	var by := st.get("by_species", {}) as Dictionary
	t.assert_near(float((by.get(sid, {}) as Dictionary).get("best_cm", 0.0)), 20.0, 0.01, "best stays 20")
	_drop(panel)


# --- 5. Keyboard: move_selection + activate_selection reach the button path ---

func test_keyboard_move_and_accept_donate(t) -> void:
	var cr := _autoload("Creel")
	if cr == null:
		return
	cr.clear()
	var sid_a := _tier_species(t, 1)
	var sid_b := _tier_species(t, 2)
	if sid_a == "" or sid_b == "":
		return
	cr.add({"species_id": sid_a, "length_cm": 18.0})
	cr.add({"species_id": sid_b, "length_cm": 22.0})
	var panel := _fresh_panel()
	if panel == null:
		return
	panel.call("open", "museum_keys")
	t.assert_eq(_creel_buttons(panel).size(), 2, "two creel buttons for keyboard selection")
	panel.call("move_selection", 1)
	panel.call("activate_selection")
	t.assert_eq(cr.count(), 1, "activate_selection donated the selected fish")
	var st := _section("museum_keys")
	var by := st.get("by_species", {}) as Dictionary
	t.assert_true(by.has(sid_b), "the moved-to (second) species was donated")
	t.assert_true(not by.has(sid_a), "the first species stayed in the creel")
	_drop(panel)


# --- 6. Listed species and the biggest ---------------------------------------

func test_listed_species_and_biggest(t) -> void:
	var cr := _autoload("Creel")
	if cr == null:
		return
	cr.clear()
	var sid_a := _tier_species(t, 1)
	var sid_b := _tier_species(t, 2)
	if sid_a == "" or sid_b == "":
		return
	cr.add({"species_id": sid_a, "length_cm": 15.0})
	cr.add({"species_id": sid_b, "length_cm": 30.0})
	var panel := _fresh_panel()
	if panel == null:
		return
	panel.call("open", "museum_list")
	var btns := _creel_buttons(panel)
	t.assert_eq(btns.size(), 2, "two creel buttons")
	if btns.size() != 2:
		_drop(panel)
		return
	btns[0].pressed.emit()
	var remaining := _creel_buttons(panel)
	t.assert_eq(remaining.size(), 1, "one fish left after the first donation")
	if remaining.size() == 1:
		remaining[0].pressed.emit()
	var list := panel.get_node_or_null("MuseumBox/VBox/Body/RightCol/MuseumScroll/MuseumList")
	t.assert_true(list != null, "MuseumList must exist")
	var texts: Array[String] = []
	var rows := 0
	if list != null:
		for ch in list.get_children():
			if ch is Label:
				var tx := (ch as Label).text
				texts.append(tx)
				if not tx.begins_with("Biggest"):
					rows += 1
	t.assert_eq(rows, 2, "two donated species listed")
	var joined := " ".join(texts)
	t.assert_true(joined.contains("30.0"), "the biggest length is listed")
	var header := panel.get_node_or_null("MuseumBox/VBox/Body/RightCol/MuseumLabel") as Label
	t.assert_true(header != null and header.text.contains("2"), "header counts the species")
	_drop(panel)


# --- 7. Donations survive Game save/restore (FeatureStore features blob) ------

func test_donation_survives_save_restore(t) -> void:
	var cr := _autoload("Creel")
	var g := _autoload("Game")
	if cr == null or g == null:
		return
	cr.clear()
	var sid := _tier_species(t, 1)
	if sid == "":
		return
	cr.add({"species_id": sid, "length_cm": 21.0})
	var panel := _fresh_panel()
	if panel == null:
		return
	panel.call("open", "museum_save")
	var btns := _creel_buttons(panel)
	t.assert_eq(btns.size(), 1, "one creel fish")
	if btns.size() != 1:
		_drop(panel)
		return
	btns[0].pressed.emit()
	var money_after := int(g.money)
	var blob: Dictionary = g.call("serialize_state")
	t.assert_true(blob.has("features"), "serialize_state must carry the features blob")
	g.call("apply_state", blob)
	t.assert_eq(int(g.money), money_after, "money restored from the save blob")
	var st := _section("museum_save")
	var by := st.get("by_species", {}) as Dictionary
	t.assert_true(by.has(sid), "donated species restored after apply_state")
	t.assert_near(float((by.get(sid, {}) as Dictionary).get("best_cm", 0.0)), 21.0, 0.01, "donated length restored")
	_drop(panel)
