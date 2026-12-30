extends RefCounted
## Inn screen (skeleton): open(id)/close()/is_open(), mouse + keyboard, buys
## recipes for coins out of the Game money balance into a FeatureStore.section
## through the real Recipes.buy_recipe path. Tests drive the REAL UI path:
## actual recipe Buttons (pressed = what a mouse click emits) and real
## InputEvents through _unhandled_input. Placeholder names/prices only.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Recipes := preload("res://game/scripts/features/recipes.gd")
const Businesses := preload("res://game/scripts/features/businesses.gd")

const DISH := "onigiri"               # cheap dish, no fish needed
const CHEAP_DISH := "sansai_tempura"  # cheapest dish in data/recipes.json


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _make_panel() -> CanvasLayer:
	var scene := load("res://game/ui/inn_panel.tscn") as PackedScene
	assert(scene != null)
	var p := scene.instantiate() as CanvasLayer
	_root().add_child(p)
	return p


func _recipe_list(p: CanvasLayer) -> VBoxContainer:
	return p.get_node("InnBox/VBox/RecipeScroll/RecipeList") as VBoxContainer


func _dish_button(p: CanvasLayer, dish_id: String) -> Button:
	for ch in _recipe_list(p).get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("recipe_id")) == dish_id:
			return b
	return null


func _msg_label(p: CanvasLayer) -> Label:
	return p.get_node("InnBox/VBox/MessageLabel") as Label


## The shared confirm dialog's Buy button (job "confirm-others": every purchase
## asks first, so a test that buys must confirm the dialog).
func _confirm_buy(p: CanvasLayer) -> Button:
	var dlg := p.get_node_or_null("ConfirmDialog") as Control
	if dlg == null:
		return null
	return dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button


func _dispatch(p: CanvasLayer, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	p.call("_unhandled_input", ev)


func _drop(p: Node) -> void:
	_root().remove_child(p)
	p.free()


func test_scene_loads_and_open_close_contract(t) -> void:
	var p := _make_panel()
	t.assert_true(not p.is_open(), "closed before open()")
	p.call("open", "unit_contract")
	t.assert_true(p.is_open(), "open() shows the panel")
	_msg_label(p).text = "stale"
	p.call("close")
	t.assert_true(not p.is_open(), "close() hides the panel")
	p.call("open", "unit_contract")
	t.assert_eq(_msg_label(p).text, "", "open() clears the stale status line")
	p.call("close")
	_drop(p)
	FeatureStore.clear()


func test_buy_costs_coins_and_records_once(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	g.set("money", 400)
	var p := _make_panel()
	p.call("open", "unit_buy")
	var btn := _dish_button(p, DISH)
	t.assert_true(btn != null and not btn.disabled, "unbought dish is buyable")
	btn.pressed.emit()
	var cb := _confirm_buy(p)
	t.assert_true(cb != null, "the purchase must ask through the confirm dialog")
	if cb != null:
		cb.pressed.emit()
	var sec: Dictionary = FeatureStore.section("unit_buy")
	t.assert_true(Recipes.is_known(sec, DISH), "buy recorded the dish")
	t.assert_eq(int(g.get("money")), 400 - int(Recipes.recipe_of(DISH).get("price", 0)),
			"coins charged for the dish")
	t.assert_true(_msg_label(p).text.begins_with("Bought"), "buy reports success: %s" % _msg_label(p).text)
	var again := _dish_button(p, DISH)  # refresh() rebuilt the rows
	t.assert_true(again != null and again.disabled, "a bought dish is no longer buyable")
	again.pressed.emit()
	t.assert_true(_msg_label(p).text.begins_with("Already know"), "second buy refused: %s" % _msg_label(p).text)
	p.call("close")
	_drop(p)
	g.set("money", saved_money)
	FeatureStore.clear()


func test_buy_refuses_when_poor(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	var price := int(Recipes.recipe_of(CHEAP_DISH).get("price", 0))
	g.set("money", maxi(0, price - 1))
	var p := _make_panel()
	p.call("open", "unit_poor")
	var btn := _dish_button(p, CHEAP_DISH)
	t.assert_true(btn != null and btn.disabled, "unaffordable dish is greyed out")
	btn.set("disabled", false)  # force the press: the buy path must refuse
	btn.pressed.emit()
	var cb := _confirm_buy(p)
	t.assert_true(cb != null, "the refused purchase must still ask through the dialog")
	if cb != null:
		cb.pressed.emit()
	t.assert_true(not Recipes.is_known(FeatureStore.section("unit_poor"), CHEAP_DISH), "poor buy not recorded")
	t.assert_eq(int(g.get("money")), maxi(0, price - 1), "coins unchanged on a refused buy")
	t.assert_true(_msg_label(p).text.begins_with("Not enough coins"), "refusal message: %s" % _msg_label(p).text)
	p.call("close")
	_drop(p)
	g.set("money", saved_money)
	FeatureStore.clear()


func test_real_button_and_input_events(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	g.set("money", 900)
	var p := _make_panel()
	p.call("open", "unit_ui_path")
	var first := _dish_button(p, DISH)
	t.assert_true(first != null, "the dish row for %s exists" % DISH)
	first.pressed.emit()
	var cb := _confirm_buy(p)
	t.assert_true(cb != null, "the first purchase must ask through the dialog")
	if cb != null:
		cb.pressed.emit()
	t.assert_true(Recipes.is_known(FeatureStore.section("unit_ui_path"), DISH),
			"real button press bought the dish")
	# Walk the keyboard selection around the just-bought (now disabled) row:
	# nav-consistent movement never parks on a disabled row, so move_down from
	# the row above lands on the next ENABLED row (Nametake Miso Soup), move_up
	# snaps back over the disabled row onto the same row, and ui_accept buys it.
	var idx := 0
	for i in _recipe_list(p).get_child_count():
		if str((_recipe_list(p).get_child(i) as Button).get_meta("recipe_id")) == DISH:
			idx = i
			break
	var expect_idx := -1
	for i in range(idx + 1, _recipe_list(p).get_child_count()):
		var below := _recipe_list(p).get_child(i) as Button
		if below != null and not below.disabled:
			expect_idx = i
			break
	t.assert_true(expect_idx >= 0, "there must be an enabled row below the bought dish")
	if expect_idx < 0:
		p.call("close")
		_drop(p)
		g.set("money", saved_money)
		FeatureStore.clear()
		return
	var expect_btn := _recipe_list(p).get_child(expect_idx) as Button
	p.call("move_selection", idx - 1)
	_dispatch(p, "move_down")
	t.assert_eq((p.call("selected_button") as Button).text, expect_btn.text,
			"move_down must skip the disabled bought row onto the next enabled row")
	_dispatch(p, "move_up")
	t.assert_eq((p.call("selected_button") as Button).text, expect_btn.text,
			"move_up must not park on the disabled bought row")
	# ui_accept buys the selected dish: unbuy it through the store first.
	FeatureStore.section("unit_ui_path").erase("recipes_known")
	g.set("money", 900)
	_dispatch(p, "ui_accept")
	var cb2 := _confirm_buy(p)
	t.assert_true(cb2 != null, "the keyboard purchase must ask through the dialog")
	if cb2 != null:
		cb2.pressed.emit()
	t.assert_true(Recipes.is_known(FeatureStore.section("unit_ui_path"),
			str(expect_btn.get_meta("recipe_id"))),
			"ui_accept bought the selected dish")
	p.call("close")
	_drop(p)
	g.set("money", saved_money)
	FeatureStore.clear()


func test_recipes_persist_across_instances(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	g.set("money", 400)
	var p1 := _make_panel()
	p1.call("open", "unit_persist")
	_dish_button(p1, DISH).pressed.emit()
	var cb := _confirm_buy(p1)
	if cb != null:
		cb.pressed.emit()
	p1.call("close")
	_drop(p1)
	var p2 := _make_panel()
	p2.call("open", "unit_persist")
	t.assert_true(_dish_button(p2, DISH).disabled, "bought dish still recorded after reopen")
	t.assert_eq(int(g.get("money")), 400 - int(Recipes.recipe_of(DISH).get("price", 0)),
			"coins still charged after reopen")
	p2.call("close")
	_drop(p2)
	g.set("money", saved_money)
	FeatureStore.clear()


func test_keyboard_navigation(t) -> void:
	var p := _make_panel()
	p.call("open", "unit_keys")
	var btns: Array = p.call("all_buttons")
	t.assert_true(btns.size() >= 2, "dish buttons plus a Close button exist")
	var n: int = btns.size()
	for i in n + 2:
		p.call("move_selection", 1)
		p.call("move_selection", -1)
	t.assert_true(p.call("selected_button") != null, "selection stays valid after wrap-around")
	p.call("move_selection", n)
	var last: Button = p.call("selected_button")
	t.assert_eq(last.text, "Close", "last button is Close")
	p.call("activate_selection")
	t.assert_true(not p.is_open(), "activating Close closes the panel")
	_drop(p)
	FeatureStore.clear()


func test_fits_800x600(t) -> void:
	# Window sizing follows tests/test_ui_fit.gd: root is the Window; set the
	# size, then read the viewport's visible rect. Layout settling drives the
	# engine's real sort (no hand-written geometry) with rows populated and a
	# genuinely long multi-sentence message (measured against a one-line message).
	var win := _root() as Window
	var saved_size := win.size
	win.size = Vector2i(800, 600)
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		win.size = saved_size
		return
	var saved_money := int(g.get("money"))
	g.set("money", 0)  # every dish unaffordable: rows populated and greyed
	var p := _make_panel()
	p.call("open", "unit_fit")
	var first := _dish_button(p, DISH)
	t.assert_true(first != null and first.disabled, "poor rows are populated and greyed")
	first.set("disabled", false)
	first.pressed.emit()
	var cb := _confirm_buy(p)
	if cb != null:
		cb.pressed.emit()
	var msg := _msg_label(p)
	# A long multi-sentence status line: it must wrap, not run off the window.
	msg.text = ("Not enough coins for %s. Fumi keeps the pot warm and the recipes "
			+ "cheap, so come back when the purse is fuller — a cold meal costs more "
			+ "than a bought recipe, and the hearth is lit until the market closes.") % str(Recipes.recipe_of(CHEAP_DISH).get("name", CHEAP_DISH))
	_settle(p, win)
	var long_h := msg.get_global_rect().size.y
	msg.text = "Short."
	_settle(p, win)
	var short_h := msg.get_global_rect().size.y
	msg.text = ("Not enough coins for %s. Fumi keeps the pot warm and the recipes "
			+ "cheap, so come back when the purse is fuller — a cold meal costs more "
			+ "than a bought recipe, and the hearth is lit until the market closes.") % str(Recipes.recipe_of(CHEAP_DISH).get("name", CHEAP_DISH))
	_settle(p, win)
	t.assert_true(long_h > short_h * 1.5,
			"the long message wraps to multiple lines (long %.1f px vs one line %.1f px)" % [long_h, short_h])
	var vp := p.get_viewport().get_visible_rect()
	var box := p.get_node("InnBox") as Control
	t.assert_true(box != null, "InnBox present")
	t.assert_true(_inside(box.get_global_rect(), vp), "box inside the viewport at 800x600")
	t.assert_true(box.size.x <= 800.0 and box.size.y <= 600.0, "box stays within 800x600")
	for btn in p.call("all_buttons"):
		var b := btn as Control
		t.assert_true(_inside(b.get_global_rect(), vp),
				"button rect %s inside the viewport at 800x600" % str(b.get_global_rect()))
	t.assert_true(_inside(msg.get_global_rect(), vp), "wrapped message inside the viewport")
	p.call("close")
	_drop(p)
	g.set("money", saved_money)
	FeatureStore.clear()
	win.size = saved_size


## The real business wiring and the real save path: the inn record points at
## this panel scene, open("inn") buys through the record's section, and the buy
## survives Game.serialize_state() -> FeatureStore.clear() -> Game.apply_state().
func test_business_record_and_save_round_trip(t) -> void:
	var biz: Dictionary = (Businesses.new() as RefCounted).call("for_id", "inn")
	t.assert_true(not biz.is_empty(), "data/businesses/keeper_inn.json must parse with id 'inn'")
	if biz.is_empty():
		FeatureStore.clear()
		return
	t.assert_eq(str(biz.get("panel", "")), "res://game/ui/inn_panel.tscn", "the inn record names this panel scene")
	var biz_id := str(biz.get("id", ""))
	var keeper := str(biz.get("keeper", ""))
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/npc/%s.json" % keeper))
	var npc := parsed as Dictionary
	t.assert_true(npc != null, "keeper npc %s.json must parse" % keeper)
	t.assert_eq(str(npc.get("shop_role", "")), biz_id, "the keeper's shop_role is the business id")
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		FeatureStore.clear()
		return
	var saved_money := int(g.get("money"))
	g.set("money", 400)
	var p := _make_panel()
	p.call("open", biz_id)
	_dish_button(p, DISH).pressed.emit()
	var cb := _confirm_buy(p)
	if cb != null:
		cb.pressed.emit()
	t.assert_true(Recipes.is_known(FeatureStore.section(biz_id), DISH), "the record's section holds the buy")
	var blob: Dictionary = g.call("serialize_state")
	p.call("close")
	_drop(p)
	# Wipe the live state, then restore through the real save path.
	FeatureStore.clear()
	g.set("money", 0)
	g.call("apply_state", blob)
	t.assert_true(Recipes.is_known(FeatureStore.section(biz_id), DISH),
			"the bought dish survived serialize_state -> clear -> apply_state")
	t.assert_eq(int(g.get("money")), 400 - int(Recipes.recipe_of(DISH).get("price", 0)),
			"the charged coins survived the save round trip")
	var p2 := _make_panel()
	p2.call("open", biz_id)
	t.assert_true(_dish_button(p2, DISH).disabled, "the restored dish is still bought in the panel")
	p2.call("close")
	_drop(p2)
	g.set("money", saved_money)
	FeatureStore.clear()


func _refresh_autowrap_min(node: Node) -> void:
	if node is Label and (node as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		node.call("update_minimum_size")
	for c in node.get_children():
		_refresh_autowrap_min(c)


func _settle(p: CanvasLayer, win: Window) -> void:
	for _i in range(4):
		p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		_refresh_autowrap_min(p)
	win.size = win.size + Vector2i(1, 1)
	win.size = Vector2i(800, 600)
	p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	_refresh_autowrap_min(p)
	p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y \
			and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y
