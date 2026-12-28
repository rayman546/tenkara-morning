extends RefCounted
# Wardrobe (skeleton): game/ui/wardrobe_panel.tscn satisfies the custom-panel
# contract open(id)/close()/is_open() that area_base._open_business rides for
# the player_house "wardrobe" station, equips OWNED outfit pieces per slot
# over FeatureStore.section("outfits") (the state the outfit shop saves, so a
# save round trip keeps it), and never buys. Keyboard is the panel's own
# selection through _unhandled_input — every button is FOCUS_NONE. The 800x600
# fit is tested with rows populated and a long message after layout settles,
# driven the way tests/test_ui_fit.gd drives it (NOTIFICATION_SORT_CHILDREN +
# autowrap min refresh + a 1 px window nudge). No await anywhere.

const FS := preload("res://game/scripts/features/feature_store.gd")
const O := preload("res://game/scripts/features/outfits.gd")
const PANEL_SCENE := "res://game/ui/wardrobe_panel.tscn"
const AREA_SCRIPT := "res://game/scripts/area_base.gd"
const HOUSE_JSON := "res://data/areas/player_house.json"

## Placeholder message long enough to wrap several lines at 800x600.
const LONG_MSG := "Placeholder line: the wardrobe only dresses pieces you already own, and nothing you pick here changes how the angler looks yet — that is the shop's job, and this line exists to wrap."

var _saved_root_size := Vector2i.ZERO


func _init() -> void:
	_saved_root_size = _root().size


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _vp_rect() -> Rect2:
	var vp := _root().get_viewport()
	return vp.get_visible_rect() if vp != null else Rect2()


func _restore_root() -> void:
	_root().size = _saved_root_size


# --- FeatureStore/Game snapshot guards ---------------------------------------

func _guard() -> Dictionary:
	var g := _root().get_node_or_null("Game")
	return {"store": FS.to_dict(), "money": int(g.money) if g != null else 0}


func _unguard(snap: Dictionary) -> void:
	FS.from_dict(snap.get("store", {}) as Dictionary)
	var g := _root().get_node_or_null("Game")
	if g != null:
		g.money = int(snap.get("money", 0))


## Fresh panel instance attached to the tree (the way area_base instancing
## adds it), with the outfits section seeded to the given owned pieces.
func _fresh_panel(t, owned: Array) -> CanvasLayer:
	var scene: PackedScene = load(PANEL_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % PANEL_SCENE)
		return null
	var panel := scene.instantiate() as CanvasLayer
	if panel == null:
		t.assert_true(false, "wardrobe panel must instantiate")
		return null
	_root().add_child(panel)
	FS.clear()
	var st := FS.section("outfits")
	st["owned_outfits"] = owned
	st["money"] = 500
	return panel


func _drop(panel: CanvasLayer) -> void:
	if panel != null and panel.get_parent() != null:
		panel.get_parent().remove_child(panel)
		panel.free()


func _button_for(panel: CanvasLayer, piece_id: String) -> Button:
	var list := panel.get_node_or_null("WardrobeBox/VBox/PieceScroll/PieceList")
	if list == null:
		return null
	for ch in list.get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("piece_id", "")) == piece_id:
			return b
	return null


func _msg_label(panel: CanvasLayer) -> Label:
	return panel.get_node_or_null("WardrobeBox/VBox/MessageLabel") as Label


func _key(action: String) -> InputEventAction:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	return ev


# --- Layout settling (mirrors tests/test_ui_fit.gd) ---------------------------

func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x \
			and inner.position.y >= outer.position.y \
			and inner.end.x <= outer.end.x \
			and inner.end.y <= outer.end.y


func _refresh_autowrap_min(node: Node) -> void:
	if node is Label and (node as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		node.call("update_minimum_size")
	for c in node.get_children():
		_refresh_autowrap_min(c)


## Drive the engine's real layout for the panel at window size size, exactly
## like tests/test_ui_fit.gd: propagate SORT_CHILDREN, refresh the autowrap
## min caches, nudge the window by a pixel and back so anchored sizes
## re-resolve. Nothing about the panel geometry is written by hand.
func _settle(root_node: Node, size: Vector2i) -> void:
	for _i in range(4):
		root_node.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		_refresh_autowrap_min(root_node)
	var win := _root()
	win.size = size + Vector2i(1, 1)
	win.size = size
	root_node.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	_refresh_autowrap_min(root_node)
	root_node.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)


# --- 1. The custom-panel contract: open(id)/close()/is_open() ----------------

func test_open_close_contract(t) -> void:
	_restore_root()
	var snap := _guard()
	var scene: PackedScene = load(PANEL_SCENE) as PackedScene
	t.assert_true(scene != null, "wardrobe_panel.tscn must exist and load")
	if scene == null:
		_unguard(snap)
		return
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	t.assert_true(not bool(panel.call("is_open")), "panel starts closed")
	panel.call("open", "wardrobe")
	t.assert_true(bool(panel.call("is_open")), "open(id) shows the panel")
	panel.call("close")
	t.assert_true(not bool(panel.call("is_open")), "close() hides the panel")
	_drop(panel)
	_unguard(snap)
	_restore_root()


# --- 2. Every piece is listed; unowned are locked; nothing takes focus --------

func test_catalog_lists_pieces_with_lock_state(t) -> void:
	_restore_root()
	var snap := _guard()
	var panel := _fresh_panel(t, ["hat_copper_t2", "vest_linen_t1"])
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "wardrobe")
	var list := panel.get_node_or_null("WardrobeBox/VBox/PieceScroll/PieceList")
	t.assert_true(list != null, "PieceList must exist")
	if list == null:
		_drop(panel)
		_unguard(snap)
		return
	t.assert_eq(list.get_child_count(), O.pieces().size(), "one row per piece in data/outfits.json")
	var owned_rows := 0
	var focus_leaks := 0
	for ch in list.get_children():
		var b := ch as Button
		t.assert_true(b != null and b.has_meta("piece_id"), "every row is a Button with a piece_id")
		if b == null:
			continue
		if b.focus_mode != Control.FOCUS_NONE:
			focus_leaks += 1
		if str(b.get_meta("piece_id", "")) == "hat_copper_t2":
			t.assert_true(not b.disabled, "an owned piece is wearable")
			owned_rows += 1
		if str(b.get_meta("piece_id", "")) == "hat_straw_t1":
			t.assert_true(b.disabled, "an unowned piece is locked")
			owned_rows += 1
	var close_b := panel.get_node_or_null("WardrobeBox/VBox/Header/CloseButton") as Button
	t.assert_true(close_b != null and close_b.focus_mode == Control.FOCUS_NONE, "close button is FOCUS_NONE")
	t.assert_eq(focus_leaks, 0, "every catalog button is FOCUS_NONE")
	t.assert_eq(owned_rows, 2, "the fixture's owned/locked pieces are present")
	_drop(panel)
	_unguard(snap)
	_restore_root()


# --- 3. Equipping: owned pieces set their slot; unowned never do; money is
#       untouched (the wardrobe does not buy) -----------------------------------

func test_equip_owned_per_slot(t) -> void:
	_restore_root()
	var snap := _guard()
	var panel := _fresh_panel(t, ["hat_copper_t2", "vest_linen_t1"])
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "wardrobe")
	# Unowned piece: refused with a message, state untouched.
	var unowned := _button_for(panel, "hat_straw_t1")
	t.assert_true(unowned != null and unowned.disabled, "unowned hat_straw_t1 is listed but locked")
	var st := FS.section("outfits")
	var before: Dictionary = O.equipped(st)
	unowned.pressed.emit()  # a disabled button emits nothing on a real click; the panel guards anyway
	t.assert_eq(O.equipped(st), before, "a locked piece equips nothing")
	t.assert_true((st.get("owned_outfits", []) as Array).size() == 2, "ownership untouched")
	t.assert_eq(int(st.get("money", -1)), 500, "the wardrobe never touches money")
	# Owned hat: worn; the worn row becomes disabled.
	_button_for(panel, "hat_copper_t2").pressed.emit()
	t.assert_eq(str(O.equipped(FS.section("outfits")).get("hat", "")), "hat_copper_t2", "hat slot set")
	t.assert_true(_button_for(panel, "hat_copper_t2").disabled, "the worn piece is disabled ('Wearing')")
	# Owned vest in another slot: independent of the hat.
	_button_for(panel, "vest_linen_t1").pressed.emit()
	var worn: Dictionary = O.equipped(FS.section("outfits"))
	t.assert_eq(str(worn.get("hat", "")), "hat_copper_t2", "hat stays worn")
	t.assert_eq(str(worn.get("vest", "")), "vest_linen_t1", "vest slot set independently")
	_drop(panel)
	_unguard(snap)
	_restore_root()


# --- 4. The keyboard path: _unhandled_input rides the panel's own selection --

func test_keyboard_via_unhandled_input(t) -> void:
	_restore_root()
	var snap := _guard()
	var panel := _fresh_panel(t, ["hat_copper_t2"])
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "wardrobe")
	# Walk down until the selection lands on the owned hat.
	var target := ""
	var steps := 0
	while steps <= O.pieces().size():
		var sel: Button = panel.call("selected_button")
		if sel != null and str(sel.get_meta("piece_id", "")) == "hat_copper_t2":
			target = "hat_copper_t2"
			break
		panel.call("_unhandled_input", _key("move_down"))
		steps += 1
	t.assert_eq(target, "hat_copper_t2", "move_down walks the selection to the owned hat")
	panel.call("_unhandled_input", _key("ui_accept"))
	t.assert_eq(str(O.equipped(FS.section("outfits")).get("hat", "")), "hat_copper_t2",
			"ui_accept equips the selected owned piece")
	# No button may hold focus: FOCUS_NONE everywhere keeps the panel the
	# only keyboard path.
	t.assert_true(_root().get_viewport().gui_get_focus_owner() == null, "no button grabs focus")
	# move_up walks back and never leaves the list.
	for _i in range(O.pieces().size() + 2):
		panel.call("_unhandled_input", _key("move_up"))
	var sel2: Button = panel.call("selected_button")
	t.assert_true(sel2 != null, "selection stays valid after moving past the top")
	_drop(panel)
	_unguard(snap)
	_restore_root()


# --- 5. State lives in FeatureStore: a save round trip keeps the equips ------

func test_state_saves_through_feature_store(t) -> void:
	_restore_root()
	var snap := _guard()
	var panel := _fresh_panel(t, ["shirt_silk_t2"])
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "wardrobe")
	_button_for(panel, "shirt_silk_t2").pressed.emit()
	var blob: Dictionary = FS.to_dict()
	var sec: Dictionary = blob.get("outfits", {}) as Dictionary
	t.assert_eq(str((sec.get("outfits", {}) as Dictionary).get("shirt", "")), "shirt_silk_t2",
			"save blob carries the equip")
	FS.from_dict(blob)  # the restore path Game.apply_state rides
	t.assert_eq(str(O.equipped(FS.section("outfits")).get("shirt", "")), "shirt_silk_t2",
			"restored section keeps the equip")
	_drop(panel)
	_unguard(snap)
	_restore_root()


# --- 6. The 800x600 fit with rows populated and a long message, measured
#       after layout settles (tests/test_ui_fit.gd driving style) ---------------

func test_fits_800x600_settled(t) -> void:
	_restore_root()
	var snap := _guard()
	var panel := _fresh_panel(t, ["hat_copper_t2", "vest_linen_t1"])
	if panel == null:
		_unguard(snap)
		return
	panel.call("open", "wardrobe")
	var msg := _msg_label(panel)
	t.assert_true(msg != null, "MessageLabel must exist")
	if msg == null:
		_drop(panel)
		_unguard(snap)
		return
	t.assert_eq(int(msg.autowrap_mode), 3, "message label autowraps")
	msg.text = LONG_MSG  # the long line the fit must survive
	for size in [Vector2i(800, 600), Vector2i(1600, 900)]:
		_root().size = size
		_settle(panel, size)
		var vp := _vp_rect()
		var box := panel.get_node_or_null("WardrobeBox") as Control
		t.assert_true(box != null, "WardrobeBox must exist")
		if box == null:
			continue
		var r := box.get_global_rect()
		print("UI_FIT wardrobe @ %dx%d: panel rect %s vs viewport %s" % [size.x, size.y, str(r), str(vp)])
		t.assert_true(_inside(r, vp),
				"wardrobe panel rect %s must lie fully inside viewport %s at %dx%d" % [str(r), str(vp), size.x, size.y])
		var close_b := panel.get_node_or_null("WardrobeBox/VBox/Header/CloseButton") as Control
		t.assert_true(close_b != null and close_b.get_global_rect().size.x > 0.0, "close button has a size")
		if close_b != null:
			t.assert_true(_inside(close_b.get_global_rect(), vp),
					"close button must lie inside the viewport at %dx%d" % [size.x, size.y])
		var msg_r := msg.get_global_rect()
		t.assert_true(_inside(msg_r, vp),
				"wrapped message label must lie inside the viewport at %dx%d (rect %s)" % [size.x, size.y, str(msg_r)])
	_drop(panel)
	_unguard(snap)
	_restore_root()


# --- 7. The path the game really uses: the player_house wardrobe station
#       record rides AreaBase._open_business (instancing the scene, calling
#       open(id), counting it as a modal, closing it on the pause path). -----

func test_station_open_path(t) -> void:
	_restore_root()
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
	area.set("area_id", "no_such_station_fixture_area")  # bare fixture; only _open_business runs
	_root().add_child(area)
	# The real wardrobe record from the house data.
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(HOUSE_JSON))
	var rec: Dictionary = {}
	if parsed is Dictionary:
		for raw in (parsed as Dictionary).get("stations", []):
			if raw is Dictionary and str((raw as Dictionary).get("id", "")) == "wardrobe":
				rec = raw as Dictionary
	t.assert_true(not rec.is_empty(), "player_house.json must carry the wardrobe station")
	if rec.is_empty():
		area.free()
		_unguard(snap)
		return
	area.call("_open_business", rec)
	var inst := area.get_node_or_null("BusinessPanel_wardrobe")
	t.assert_true(inst != null, "_open_business instances the wardrobe panel scene")
	if inst != null:
		t.assert_true(bool(inst.call("is_open")), "the wardrobe is open after open(id)")
		t.assert_true(bool(area.call("_any_modal_open")), "an open wardrobe counts as a modal")
		t.assert_true(bool(area.call("_close_biz_panels")), "the pause close path closes the wardrobe")
		t.assert_true(not bool(inst.call("is_open")), "the wardrobe closes")
	area.free()
	_unguard(snap)
	_restore_root()