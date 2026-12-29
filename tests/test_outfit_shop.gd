extends RefCounted
# Outfit shop (skeleton): game/ui/outfit_panel.tscn satisfies the custom-panel
# contract open(id)/close()/is_open(), buys outfit pieces through
# game/scripts/features/outfits.gd over FeatureStore.section("outfits"), and
# the keeper_outfit business/npc records point at it. Reached through the same
# paths the game uses: buttons (mouse), keyboard selection helpers, and the
# business record's panel field. No await anywhere.

const FS := preload("res://game/scripts/features/feature_store.gd")
const O := preload("res://game/scripts/features/outfits.gd")
const PANEL_SCENE := "res://game/ui/outfit_panel.tscn"
const AREA_SCRIPT := "res://game/scripts/area_base.gd"
const BUS_SCRIPT := "res://game/scripts/features/businesses.gd"
## Lot L10's door position in data/areas/town.json: Rin stands here.
const L10_DOOR := Vector2(-17.34, 19.95)


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


## Snapshot the FeatureStore and Game.money so a test cannot leak state into
## the rest of the suite (FeatureStore sections are static process-wide).
func _guard() -> Dictionary:
	var g := _game()
	return {"store": FS.to_dict(), "money": int(g.money) if g != null else 0}


func _unguard(snap: Dictionary) -> void:
	FS.from_dict(snap.get("store", {}) as Dictionary)
	var g := _game()
	if g != null:
		g.money = int(snap.get("money", 0))


## Fresh panel instance attached to the tree (the way area_base instancing
## adds a business panel). Game.money is the authoritative purse, so the test
## purse is set there (the snapshot guards restore it); the section seed keeps
## a bare-harness read consistent.
func _fresh_panel(t, money: int) -> CanvasLayer:
	var scene: PackedScene = load(PANEL_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % PANEL_SCENE)
		return null
	var panel := scene.instantiate() as CanvasLayer
	if panel == null:
		t.assert_true(false, "outfit panel must instantiate")
		return null
	var g := _game()
	if g != null:
		g.money = money
	_root().add_child(panel)
	FS.clear()
	FS.section("outfits")["money"] = money
	return panel


func _drop(panel: CanvasLayer) -> void:
	if panel != null and panel.get_parent() != null:
		panel.get_parent().remove_child(panel)
		panel.free()


func _button_for(panel: CanvasLayer, piece_id: String) -> Button:
	var list := panel.get_node_or_null("OutfitBox/VBox/CatalogScroll/CatalogList")
	if list == null:
		return null
	for ch in list.get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("piece_id", "")) == piece_id:
			return b
	return null


func _coins_label(panel: CanvasLayer) -> Label:
	return panel.get_node_or_null("OutfitBox/VBox/Header/CoinsLabel") as Label


## The shared confirm dialog's Buy button (job "confirm-others": every purchase
## asks first, so a test that buys must confirm the dialog).
func _confirm_buy(panel: CanvasLayer) -> Button:
	var dlg := panel.get_node_or_null("ConfirmDialog") as Control
	if dlg == null:
		return null
	return dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button


# --- 1. The custom-panel contract: open(id)/close()/is_open() --------------

func test_open_close_contract(t) -> void:
	var snap := _guard()
	var scene: PackedScene = load(PANEL_SCENE) as PackedScene
	t.assert_true(scene != null, "outfit_panel.tscn must exist and load")
	if scene == null:
		_unguard(snap)
		return
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	t.assert_true(not bool(panel.call("is_open")), "panel starts closed")
	panel.call("open", "outfit_shop")
	t.assert_true(bool(panel.call("is_open")), "open(id) shows the panel")
	panel.call("close")
	t.assert_true(not bool(panel.call("is_open")), "close() hides the panel")
	_drop(panel)
	_unguard(snap)


# --- 2. The catalog lists every piece from data/outfits.json ---------------

func test_catalog_lists_all_pieces(t) -> void:
	var snap := _guard()
	var panel := _fresh_panel(t, 5000)
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "outfit_shop")
	var list := panel.get_node_or_null("OutfitBox/VBox/CatalogScroll/CatalogList")
	t.assert_true(list != null, "CatalogList must exist")
	t.assert_eq(list.get_child_count(), O.pieces().size(), "one button per piece")
	var seen := 0
	for ch in list.get_children():
		var b := ch as Button
		if b != null and b.has_meta("piece_id"):
			seen += 1
	t.assert_eq(seen, O.pieces().size(), "every button carries a piece_id")
	var coins := _coins_label(panel)
	t.assert_true(coins != null and coins.text.contains("5000"), "coins label shows the purse")
	var close_b := panel.get_node_or_null("OutfitBox/VBox/Header/CloseButton") as Button
	t.assert_true(close_b != null and close_b.focus_mode == Control.FOCUS_NONE, "close button is FOCUS_NONE")
	var focus_leaks := 0
	for ch in list.get_children():
		var b := ch as Button
		if b != null and b.focus_mode != Control.FOCUS_NONE:
			focus_leaks += 1
	t.assert_eq(focus_leaks, 0, "every catalog button is FOCUS_NONE")
	_drop(panel)
	_unguard(snap)


# --- 2b. The purse is reconciled with Game.money between visits ------------

func test_purse_reconciled_between_visits(t) -> void:
	var snap := _guard()
	var g := _game()
	t.assert_true(g != null, "Game autoload must exist")
	if g == null:
		_unguard(snap)
		return
	g.money = 500
	var panel := _fresh_panel(t, 500)
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "outfit_shop")
	var coins := _coins_label(panel)
	t.assert_true(coins != null and coins.text.contains("500"), "first visit shows the Game purse")
	panel.call("close")
	# Coins earned elsewhere between visits: the panel must not keep a stale purse.
	g.money = 50
	panel.call("open", "outfit_shop")
	coins = _coins_label(panel)
	t.assert_true(coins != null and coins.text.contains("50"), "reopened visit shows the new Game purse")
	t.assert_eq(int(FS.section("outfits").get("money", -1)), 50, "section purse synced to Game.money")
	var list := panel.get_node_or_null("OutfitBox/VBox/CatalogScroll/CatalogList")
	var enabled := 0
	for ch in list.get_children():
		var b := ch as Button
		if b != null and not b.disabled:
			enabled += 1
	t.assert_eq(enabled, 0, "nothing buyable at 50 coins (cheapest piece is 120)")
	_drop(panel)
	_unguard(snap)


# --- 3. Buying deducts money, records ownership, syncs Game.money ----------

func test_buy_deducts_and_records(t) -> void:
	var snap := _guard()
	var g := _game()
	if g != null:
		g.money = 1000
	var panel := _fresh_panel(t, 1000)
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "outfit_shop")
	var btn := _button_for(panel, "hat_straw_t1")
	t.assert_true(btn != null, "hat_straw_t1 must be listed")
	if btn == null:
		_drop(panel)
		_unguard(snap)
		return
	btn.pressed.emit()
	var cb := _confirm_buy(panel)
	t.assert_true(cb != null, "the purchase must ask through the confirm dialog")
	if cb != null:
		cb.pressed.emit()
	var st: Dictionary = FS.section("outfits")
	t.assert_eq(int(st.get("money", -1)), 1000 - 120, "price deducted from the store state")
	t.assert_true((st.get("owned_outfits", []) as Array).has("hat_straw_t1"), "ownership recorded")
	if g != null:
		t.assert_eq(g.money, 880, "Game.money synced after the purchase")
	var coins := _coins_label(panel)
	t.assert_true(coins != null and coins.text.contains("880"), "coins label refreshes")
	_drop(panel)
	_unguard(snap)


# --- 4. Owned pieces can be worn (equip) through the same button -----------

func test_equip_owned_piece(t) -> void:
	var snap := _guard()
	var panel := _fresh_panel(t, 2000)
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "outfit_shop")
	var btn := _button_for(panel, "hat_copper_t2")
	t.assert_true(btn != null and not btn.disabled, "unowned piece is buyable")
	btn.pressed.emit()  # buy
	var cb := _confirm_buy(panel)
	t.assert_true(cb != null, "the buy must ask through the confirm dialog")
	if cb != null:
		cb.pressed.emit()
	btn = _button_for(panel, "hat_copper_t2")
	t.assert_true(btn != null and not btn.disabled, "owned piece becomes wearable")
	btn.pressed.emit()  # wear
	var worn: Dictionary = O.equipped(FS.section("outfits"))
	t.assert_eq(str(worn.get("hat", "")), "hat_copper_t2", "hat slot set")
	btn = _button_for(panel, "hat_copper_t2")
	t.assert_true(btn != null and btn.disabled, "worn piece is disabled ('Wearing')")
	_drop(panel)
	_unguard(snap)


# --- 5. Unaffordable stock is disabled; activating it changes nothing -------

func test_unaffordable_disabled(t) -> void:
	var snap := _guard()
	var panel := _fresh_panel(t, 10)
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "outfit_shop")
	var list := panel.get_node_or_null("OutfitBox/VBox/CatalogScroll/CatalogList")
	var enabled := 0
	for ch in list.get_children():
		var b := ch as Button
		if b != null and not b.disabled:
			enabled += 1
	t.assert_eq(enabled, 0, "nothing is buyable with 10 coins")
	panel.call("activate_selection")
	var st: Dictionary = FS.section("outfits")
	t.assert_eq(int(st.get("money", -1)), 10, "money untouched")
	t.assert_true((st.get("owned_outfits", []) as Array).is_empty(), "no ownership recorded")
	_drop(panel)
	_unguard(snap)


# --- 6. Keyboard navigation reaches the buy path (move/activate) ------------

func test_keyboard_selection_activates(t) -> void:
	var snap := _guard()
	var panel := _fresh_panel(t, 5000)
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "outfit_shop")
	panel.call("move_selection", 0)
	var sel: Button = panel.call("selected_button")
	t.assert_true(sel != null, "a button is selected")
	if sel == null:
		_drop(panel)
		_unguard(snap)
		return
	t.assert_true(sel.has_meta("piece_id"), "selection is a piece button")
	panel.call("activate_selection")
	var cb := _confirm_buy(panel)
	t.assert_true(cb != null, "the keyboard purchase must ask through the dialog")
	if cb != null:
		cb.pressed.emit()
	var st: Dictionary = FS.section("outfits")
	t.assert_eq((st.get("owned_outfits", []) as Array).size(), 1, "keyboard activation bought one piece")
	_drop(panel)
	_unguard(snap)


# --- 7. Purchases live in FeatureStore: they survive a save round trip -----

func test_state_saves_through_feature_store(t) -> void:
	var snap := _guard()
	var panel := _fresh_panel(t, 5000)
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "outfit_shop")
	_button_for(panel, "shirt_cotton_t1").pressed.emit()
	var cb := _confirm_buy(panel)
	if cb != null:
		cb.pressed.emit()
	var blob: Dictionary = FS.to_dict()
	var sec: Dictionary = blob.get("outfits", {}) as Dictionary
	t.assert_true((sec.get("owned_outfits", []) as Array).has("shirt_cotton_t1"), "save blob carries the purchase")
	t.assert_eq(int(sec.get("money", -1)), 5000 - 160, "save blob carries the purse")
	FS.from_dict(blob)  # restore path (Game.apply_state does the same)
	t.assert_true((FS.section("outfits").get("owned_outfits", []) as Array).has("shirt_cotton_t1"),
			"restored section keeps ownership")
	_drop(panel)
	_unguard(snap)


# --- 8. The panel fits 800x600 (centred, clamped to the viewport) ----------

func test_panel_fits_800x600(t) -> void:
	var snap := _guard()
	var panel := _fresh_panel(t, 100)
	if panel == null:
		_unguard(snap)
		return
	var win := _root() as Window
	var prev_size := win.size
	win.size = Vector2i(800, 600)
	panel.call("open", "outfit_shop")
	var box := panel.get_node_or_null("OutfitBox") as Control
	t.assert_true(box != null, "OutfitBox must exist")
	if box != null:
		# The rect _fit_box controls: centred anchors + offsets (post-layout
		# size converges to the same rect one frame later).
		var w := box.offset_right - box.offset_left
		var h := box.offset_bottom - box.offset_top
		t.assert_true(w <= 800.0 and h <= 600.0 and w > 0.0 and h > 0.0,
				"panel fits 800x600 (got %dx%d)" % [int(w), int(h)])
	win.size = prev_size
	_drop(panel)
	_unguard(snap)


# --- 9. Business + npc records: the record points at this panel, the keeper
#       shop_role equals the business id, the business runs in "town", and
#       her sprite assets exist ---------------------------------------------

func test_business_and_keeper_records(t) -> void:
	var biz_parsed: Variant = JSON.parse_string(
			FileAccess.get_file_as_string("res://data/businesses/keeper_outfit.json"))
	t.assert_true(biz_parsed is Dictionary, "businesses/keeper_outfit.json must parse")
	if not (biz_parsed is Dictionary):
		return
	var biz := biz_parsed as Dictionary
	t.assert_true(str(biz.get("id", "")) != "", "business needs an id")
	t.assert_true(str(biz.get("title", "")) != "", "business needs a title")
	t.assert_eq(str(biz.get("panel", "")), PANEL_SCENE, "business panel must be the outfit panel scene")
	t.assert_eq(str(biz.get("area_id", "")), "town", "the outfit shop business runs in town")
	var keeper := str(biz.get("keeper", ""))
	t.assert_true(keeper != "", "business needs a keeper")
	t.assert_true(FileAccess.file_exists("res://data/npc/%s.json" % keeper), "keeper npc json must exist")
	# The keeper scan that AreaBase._spawn_npcs uses must find her for town.
	var biz_script := load(BUS_SCRIPT) as GDScript
	t.assert_true(biz_script != null, "businesses.gd must load")
	if biz_script != null:
		var keepers: Array = (biz_script.new() as RefCounted).call("keepers_for_area", "town")
		t.assert_true(keepers.has(keeper), "keepers_for_area('town') must include %s" % keeper)
	var npc_parsed: Variant = JSON.parse_string(
			FileAccess.get_file_as_string("res://data/npc/%s.json" % keeper))
	t.assert_true(npc_parsed is Dictionary, "npc json must parse")
	if npc_parsed is Dictionary:
		var npc := npc_parsed as Dictionary
		t.assert_eq(str(npc.get("shop_role", "")), str(biz.get("id", "")),
				"npc shop_role must equal the business id")
		t.assert_true(str(npc.get("name", "")) != "", "npc needs a name")
		var spawn: Variant = npc.get("spawn", null)
		t.assert_true(spawn is Array and (spawn as Array).size() == 3, "npc needs a 3-value spawn")
		var sp := spawn as Array
		t.assert_true(Vector2(float(sp[0]), float(sp[2])).distance_to(L10_DOOR) <= 1.0,
				"Rin stands at the lot L10 door")
	t.assert_true(FileAccess.file_exists("res://game/assets/characters/keeper_outfit/manifest.json"),
			"keeper_outfit sprite assets must exist")


# --- 10. The real reachability path: the town area spawns the business
#       keeper at L10 and _open_business opens the outfit panel from the
#       business record (no direct instantiation anywhere) -------------------

func test_town_spawns_keeper_and_opens_panel(t) -> void:
	var snap := _guard()
	var s := load(AREA_SCRIPT) as GDScript
	t.assert_true(s != null, "area_base.gd must load")
	if s == null:
		_unguard(snap)
		return
	var area := ClassDB.instantiate("Node3D") as Node3D
	if area == null:
		t.assert_true(false, "Node3D must instantiate")
		_unguard(snap)
		return
	area.set_script(s)
	area.set("area_id", "town")
	_root().add_child(area)  # _ready builds town and runs the keeper scan
	var rin := area.get_node_or_null("Npc_keeper_outfit")
	t.assert_true(rin != null, "the business keeper scan spawns Rin for town")
	if rin != null:
		t.assert_true(Vector2(rin.global_position.x, rin.global_position.z)
				.distance_to(L10_DOOR) <= 1.5, "Rin spawns at the lot L10 door")
	# The business record's panel field opens the outfit panel through
	# AreaBase._open_business (the path the talk/B keys ride).
	var biz_script := load(BUS_SCRIPT) as GDScript
	var biz: Dictionary = (biz_script.new() as RefCounted).call("for_id", "outfit_shop")
	t.assert_true(not biz.is_empty(), "the outfit_shop business record must exist")
	area.call("_open_business", biz)
	var inst := area.get_node_or_null("BusinessPanel_outfit_shop")
	t.assert_true(inst != null, "_open_business instances the outfit panel scene")
	if inst != null:
		t.assert_true(bool(inst.call("is_open")), "the outfit panel is open after open(id)")
		t.assert_true(bool(area.call("_any_modal_open")), "the open outfit panel counts as a modal")
		t.assert_true(bool(area.call("_close_biz_panels")), "the pause close path closes the outfit panel")
		t.assert_true(not bool(inst.call("is_open")), "the outfit panel closes")
	area.free()
	_unguard(snap)