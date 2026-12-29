extends RefCounted
# Controller-nav tests (job "nav-outfit-pet"): the outfit shop and pet store
# ride game/ui/panel_nav.gd — ui_up/ui_down move a visible highlight (driven
# with real joypad InputEvents pushed through the viewport pipeline, so the
# InputMap mapping and engine routing are exercised), ui_accept does what a
# click does (the confirm dialog included, its own selection moves with the
# joypad), ui_cancel closes. Mouse behaviour unchanged.

const FS := preload("res://game/scripts/features/feature_store.gd")
const OUTFIT_SCENE := "res://game/ui/outfit_panel.tscn"
const PET_SCENE := "res://game/ui/pet_panel.tscn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _viewport() -> Viewport:
	return _root() as Viewport


## Snapshot FeatureStore + Game.money so a test cannot leak into the suite.
func _guard() -> Dictionary:
	var g := _root().get_node_or_null("Game")
	return {"store": FS.to_dict(), "money": int(g.money) if g != null else 0}


func _unguard(snap: Dictionary) -> void:
	FS.from_dict(snap.get("store", {}) as Dictionary)
	var g := _root().get_node_or_null("Game")
	if g != null:
		g.money = int(snap.get("money", 0))


## The joypad button the engine's InputMap maps to an action (read from the
## map, never hard-coded, so the event exercises the real mapping).
func _joy_button(action: String) -> int:
	for e in InputMap.action_get_events(action):
		if e is InputEventJoypadButton:
			return (e as InputEventJoypadButton).button_index
	return -1


## Push a real joypad button event through the viewport pipeline.
func _joy(action: String) -> bool:
	var idx := _joy_button(action)
	if idx < 0:
		return false
	var ev := InputEventJoypadButton.new()
	ev.button_index = idx
	ev.pressed = true
	ev.device = 0
	_viewport().push_input(ev)
	return true


## Push a real key event (accept/cancel have no joypad mapping in this map).
func _key(keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	_viewport().push_input(ev)


## The panel's confirm dialog node and its buttons.
func _dialog(panel: CanvasLayer) -> Control:
	return panel.get_node_or_null("ConfirmDialog") as Control


func _buy(panel: CanvasLayer) -> Button:
	var dlg := _dialog(panel)
	if dlg == null:
		return null
	return dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button


func _cancel_btn(panel: CanvasLayer) -> Button:
	var dlg := _dialog(panel)
	if dlg == null:
		return null
	return dlg.get_node_or_null("VBox/Buttons/CancelButton") as Button


## Fresh outfit panel with a set purse, opened.
func _fresh_outfit(t, money: int) -> CanvasLayer:
	var scene: PackedScene = load(OUTFIT_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "outfit_panel.tscn must load")
		return null
	var panel := scene.instantiate() as CanvasLayer
	if panel == null:
		t.assert_true(false, "outfit panel must instantiate")
		return null
	var g := _root().get_node_or_null("Game")
	if g != null:
		g.money = money
	_root().add_child(panel)
	FS.clear()
	FS.section("outfits")["money"] = money
	panel.call("open", "outfit_shop")
	return panel


# --- 1. Outfit: joypad ui_up/ui_down move the highlight, ui_accept opens the
#       dialog, the dialog's joypad move + accept cancels, ui_cancel closes.

func test_outfit_joypad_move_accept_cancel(t) -> void:
	var snap := _guard()
	var panel := _fresh_outfit(t, 5000)
	if panel == null:
		_unguard(snap)
		return
	var list := panel.get_node_or_null("OutfitBox/VBox/CatalogScroll/CatalogList")
	t.assert_true(list != null and list.get_child_count() >= 2, "catalog must list pieces")
	if list == null or list.get_child_count() < 2:
		panel.free()
		_unguard(snap)
		return
	var first := list.get_child(0) as Button
	var second := list.get_child(1) as Button
	t.assert_true(_joy("ui_down"), "ui_down must map to a joypad button")
	t.assert_true(second.modulate.r > first.modulate.r, "joypad ui_down selects the second row")
	t.assert_true(_joy("ui_up"), "ui_up must map to a joypad button")
	t.assert_true(first.modulate.r > second.modulate.r, "joypad ui_up selects the first row")
	_key(KEY_ENTER)
	var dlg := _dialog(panel)
	t.assert_true(dlg != null and bool(dlg.visible), "ui_accept must open the confirm dialog")
	if dlg == null:
		panel.free()
		_unguard(snap)
		return
	var buy := _buy(panel)
	var cancel := _cancel_btn(panel)
	_joy("ui_down")
	t.assert_true(cancel != null and cancel.modulate.r > buy.modulate.r,
			"joypad ui_down moves the dialog selection to Cancel")
	_key(KEY_ENTER)
	t.assert_true(not bool(dlg.visible), "the dialog resolves on accept (Cancel)")
	t.assert_true(bool(panel.call("is_open")), "the panel stays open while the dialog is up")
	_key(KEY_ESCAPE)
	t.assert_true(not bool(panel.call("is_open")), "ui_cancel closes the panel")
	panel.free()
	_unguard(snap)


# --- 2. Outfit: accept on the dialog's Buy confirms the purchase.

func test_outfit_dialog_accept_confirms(t) -> void:
	var snap := _guard()
	var panel := _fresh_outfit(t, 1000)
	if panel == null:
		_unguard(snap)
		return
	_key(KEY_ENTER)
	var dlg := _dialog(panel)
	t.assert_true(dlg != null and bool(dlg.visible), "accept opens the dialog")
	if dlg == null:
		panel.free()
		_unguard(snap)
		return
	_key(KEY_ENTER)
	t.assert_true(not bool(dlg.visible), "the dialog resolves on accept")
	var st: Dictionary = FS.section("outfits")
	t.assert_true((st.get("owned_outfits", []) as Array).size() == 1, "accept bought one piece")
	panel.free()
	_unguard(snap)


# --- 3. Outfit: right after open with nothing buyable there is no selection
#       (a disabled leading row is never highlighted) and accept is inert.

func test_outfit_disabled_rows_skip(t) -> void:
	var snap := _guard()
	var panel := _fresh_outfit(t, 10)
	if panel == null:
		_unguard(snap)
		return
	t.assert_true(panel.call("selected_button") == null,
			"no selection right after open when every row is disabled")
	var list := panel.get_node_or_null("OutfitBox/VBox/CatalogScroll/CatalogList")
	var bright := 0
	for ch in list.get_children():
		if (ch as Button).modulate.r > 1.0:
			bright += 1
	t.assert_eq(bright, 0, "no row is highlighted when every row is disabled")
	_joy("ui_down")
	t.assert_true(panel.call("selected_button") == null, "joypad cannot select a disabled row")
	_key(KEY_ENTER)
	t.assert_true((FS.section("outfits").get("owned_outfits", []) as Array).is_empty(),
			"accept on no selection changes nothing")
	panel.free()
	_unguard(snap)


# --- 4. Outfit: joypad ui_down keeps the selected row in view (the scroll
#       follows the selection).

func test_outfit_scroll_follows_selection(t) -> void:
	var snap := _guard()
	var panel := _fresh_outfit(t, 5000)
	if panel == null:
		_unguard(snap)
		return
	var list := panel.get_node_or_null("OutfitBox/VBox/CatalogScroll/CatalogList")
	var scroll := panel.get_node_or_null("OutfitBox/VBox/CatalogScroll") as ScrollContainer
	t.assert_true(list != null and scroll != null, "catalog + scroll must exist")
	if list == null or scroll == null:
		panel.free()
		_unguard(snap)
		return
	var n := list.get_child_count()
	for i in range(n - 1):
		_joy("ui_down")
	var sel: Button = panel.call("selected_button")
	t.assert_true(sel != null, "a row is selected after walking down")
	if sel != null:
		var top := scroll.scroll_vertical
		var pos: float = sel.position.y
		var vis: float = scroll.size.y
		t.assert_true(pos >= top - 4.0 and pos <= top + vis,
				"selected row stays in view (pos %.1f, scroll %.1f, view %.1f)"
				% [pos, top, vis])
	panel.free()
	_unguard(snap)


# --- 5. Pet: joypad move/accept/cancel, same contract.

func test_pet_joypad_move_accept_cancel(t) -> void:
	var snap := _guard()
	var store: RefCounted = load("res://game/scripts/features/feature_store.gd").new()
	store.call("clear")
	var game := _root().get_node_or_null("Game")
	if game != null:
		game.money = 500
	var scene: PackedScene = load(PET_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "pet_panel.tscn must load")
		_unguard(snap)
		return
	var panel := scene.instantiate()
	_root().add_child(panel)
	panel.call("open", "pet_store")
	var list := panel.get_node_or_null("PetBox/VBox/Body/LeftCol/PetScroll/PetList")
	t.assert_true(list != null and list.get_child_count() >= 2, "PetList must list several pets")
	if list == null or list.get_child_count() < 2:
		panel.free()
		store.call("clear")
		_unguard(snap)
		return
	var first := list.get_child(0) as Button
	var second := list.get_child(1) as Button
	_joy("ui_down")
	t.assert_true(second.modulate.r > first.modulate.r, "joypad ui_down selects the second row")
	_joy("ui_up")
	t.assert_true(first.modulate.r > second.modulate.r, "joypad ui_up selects the first row")
	_key(KEY_ENTER)
	var dlg := _dialog(panel)
	t.assert_true(dlg != null and bool(dlg.visible), "accept opens the confirm dialog")
	if dlg != null:
		var buy := _buy(panel)
		var cancel := _cancel_btn(panel)
		_joy("ui_down")
		t.assert_true(cancel != null and cancel.modulate.r > buy.modulate.r,
				"joypad ui_down moves the dialog selection to Cancel")
		_key(KEY_ESCAPE)
		t.assert_true(not bool(dlg.visible), "the dialog's cancel backs out")
	_key(KEY_ESCAPE)
	t.assert_true(not bool(panel.call("is_open")), "cancel closes the pet panel")
	panel.free()
	store.call("clear")
	_unguard(snap)
