extends RefCounted
# Confirm-buy tests (job "confirm-buy"): one click on a catalog row must NOT
# charge coins — the shop opens a small confirm dialog ("Buy <name> for
# <price> coins?" with Buy / Cancel, Esc cancels, mouse + keyboard) and only
# a confirmed Buy spends coins. The direct purchase entry point
# (_on_buy_pressed) stays callable so existing callers and tests keep working.
# The dialog must fit an 800x600 window. New APIs are reached dynamically so
# a missing method FAILS instead of raising a script error.
#
# Leak guard (test_gear_equip pattern): buy_item() also equips the item and
# syncs modifiers, so every test snapshots money / owned_items /
# active_loadout / active_loadout_index / Fishing.state and restores all of
# them on every exit path.
#
# Keyboard tests route through BOTH the dialog's own _unhandled_input and the
# real viewport pipeline (Viewport.push_input -> _unhandled_input), so the
# ordering contract (ConfirmDialog must see Esc/accept before ShopPanel's own
# _unhandled_input) is exercised, not assumed.

const SHOP_SCENE := "res://game/ui/shop_panel.tscn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _reg() -> Node:
	return _root().get_node_or_null("Registry")


## Instantiate + mount the shop panel open on the full catalog; caller frees.
func _make_shop(t) -> CanvasLayer:
	var scene := load(SHOP_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % SHOP_SCENE)
	if scene == null:
		return null
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	panel.call("open_mode", "full")
	return panel


## The first catalog row button (unowned => buyable).
func _first_buy_button(panel: CanvasLayer) -> Button:
	var list := panel.get_node_or_null(
			"ShopBox/VBox/Body/LeftCol/CatalogScroll/CatalogList") as Node
	if list == null:
		return null
	for ch in list.get_children():
		var btn := ch as Button
		if btn != null and btn.has_meta("item_id") and not btn.disabled:
			return btn
	return null


func _confirm_node(panel: CanvasLayer) -> Control:
	return panel.get_node_or_null("ConfirmDialog") as Control


## Unmount and free the shop panel (no ObjectDB leak at exit).
func _drop(panel: CanvasLayer) -> void:
	if panel != null:
		_root().remove_child(panel)
		panel.free()


## Drive a ui_* action into the dialog's real _unhandled_input.
func _dispatch_dialog(dialog: Node, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	dialog.call("_unhandled_input", ev)


## Full gear-state snapshot (test_gear_equip._save_gear pattern): buy_item
## equips the item and syncs modifiers, so the loadout, the active slot and
## the Fishing state are part of what a purchase leaks.
func _save_gear(g: Node) -> Dictionary:
	var f := _root().get_node_or_null("Fishing")
	return {
		"money": int(g.get("money")),
		"owned": (g.get("owned_items") as Array).duplicate(),
		"loadout": (g.get("active_loadout") as Loadout).to_dict(),
		"index": int(g.get("active_loadout_index")),
		"fishing_state": str(f.get("state")) if f != null else "IDLE",
	}


## Restore every field _save_gear snapshotted, and re-sync the modifiers the
## equip path touched.
func _restore_gear(g: Node, saved: Dictionary) -> void:
	g.set("money", saved.get("money", 0))
	var owned: Array[String] = g.get("owned_items")
	owned.clear()
	for oid in saved.get("owned", []):
		owned.append(str(oid))
	var lo: Loadout = g.get("active_loadout")
	var d := saved.get("loadout", {}) as Dictionary
	lo.rod_id = str(d.get("rod_id", lo.rod_id))
	lo.line_id = str(d.get("line_id", lo.line_id))
	lo.tippet_id = str(d.get("tippet_id", lo.tippet_id))
	lo.fly_or_bait_id = str(d.get("fly_or_bait_id", lo.fly_or_bait_id))
	g.set("active_loadout_index", int(saved.get("index", 0)))
	var f := _root().get_node_or_null("Fishing")
	if f != null:
		f.set("state", str(saved.get("fishing_state", "IDLE")))
	g.call("sync_loadout_modifiers")


## Run body(t) with the full gear state a purchase would touch saved,
## restored afterwards so the test never leaks into later tests in the suite.
func _with_clean_state(t, method: String) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload must exist")
	if g == null:
		return
	var saved := _save_gear(g)
	call(method, t)
	_restore_gear(g, saved)


## 1) Clicking a catalog row opens the confirm dialog and charges nothing.
func test_click_opens_confirm_without_charging(t) -> void:
	_with_clean_state(t, "_run_click_opens")


func _run_click_opens(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var g := _game()
	var btn := _first_buy_button(panel)
	t.assert_true(btn != null, "the full catalog must carry a buyable row")
	if btn == null:
		_drop(panel)
		return
	var iid := str(btn.get_meta("item_id"))
	var item: Dictionary = _reg().call("get_item", iid)
	var price := int(item.get("price", 0))
	g.set("money", 999999)
	var before: int = int(g.get("money"))
	btn.pressed.emit()
	var dialog := _confirm_node(panel)
	t.assert_true(dialog != null and dialog.visible,
			"a catalog click must open the confirm dialog")
	if dialog == null:
		_drop(panel)
		return
	var msg := dialog.get_node_or_null("VBox/MessageLabel") as Label
	t.assert_true(msg != null, "the dialog needs a MessageLabel")
	var want := "Buy %s for %d coins?" % [str(item.get("name", "")), price]
	t.assert_true(msg != null and msg.text == want,
			"dialog text must be '%s' (got '%s')" % [want, msg.text if msg != null else ""])
	t.assert_eq(int(g.get("money")), before,
			"no coins may be charged before the buy is confirmed")
	t.assert_true(not (g.get("owned_items") as Array).has(iid),
			"the item must not be owned before confirmation")
	_drop(panel)


## 2) The Buy button charges the price and closes the dialog.
func test_buy_button_charges_only_after_confirm(t) -> void:
	_with_clean_state(t, "_run_buy_button")


func _run_buy_button(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var g := _game()
	var btn := _first_buy_button(panel)
	if btn == null:
		_drop(panel)
		return
	var iid := str(btn.get_meta("item_id"))
	var price := int((_reg().call("get_item", iid) as Dictionary).get("price", 0))
	g.set("money", 999999)
	var before: int = int(g.get("money"))
	btn.pressed.emit()
	var dialog := _confirm_node(panel)
	t.assert_true(dialog != null and dialog.visible, "confirm dialog must be open")
	if dialog == null:
		_drop(panel)
		return
	var buy_btn := dialog.get_node_or_null("VBox/Buttons/BuyButton") as Button
	t.assert_true(buy_btn != null, "the dialog needs a BuyButton")
	if buy_btn == null:
		_drop(panel)
		return
	buy_btn.pressed.emit()
	t.assert_eq(int(g.get("money")), before - price,
			"confirming the dialog must charge exactly the item price")
	t.assert_true((g.get("owned_items") as Array).has(iid),
			"confirming the dialog must add the item to owned_items")
	t.assert_true(not bool(dialog.visible), "the dialog must close after Buy")
	_drop(panel)


## 3) Cancel closes the dialog and charges nothing.
func test_cancel_button_charges_nothing(t) -> void:
	_with_clean_state(t, "_run_cancel_button")


func _run_cancel_button(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var g := _game()
	var btn := _first_buy_button(panel)
	if btn == null:
		_drop(panel)
		return
	var iid := str(btn.get_meta("item_id"))
	g.set("money", 999999)
	var before: int = int(g.get("money"))
	btn.pressed.emit()
	var dialog := _confirm_node(panel)
	if dialog == null:
		_drop(panel)
		return
	var cancel_btn := dialog.get_node_or_null("VBox/Buttons/CancelButton") as Button
	t.assert_true(cancel_btn != null, "the dialog needs a CancelButton")
	if cancel_btn == null:
		_drop(panel)
		return
	cancel_btn.pressed.emit()
	t.assert_true(not bool(dialog.visible), "Cancel must close the dialog")
	t.assert_eq(int(g.get("money")), before, "Cancel must not charge coins")
	t.assert_true(not (g.get("owned_items") as Array).has(iid),
			"Cancel must not grant the item")
	_drop(panel)


## 4) Esc cancels through the dialog's real _unhandled_input, and the shop
## panel stays open (the dialog consumes the cancel before the panel sees it).
func test_esc_cancels_and_keeps_shop_open(t) -> void:
	_with_clean_state(t, "_run_esc_cancel")


func _run_esc_cancel(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var g := _game()
	var btn := _first_buy_button(panel)
	if btn == null:
		_drop(panel)
		return
	g.set("money", 999999)
	var before: int = int(g.get("money"))
	btn.pressed.emit()
	var dialog := _confirm_node(panel)
	if dialog == null:
		_drop(panel)
		return
	_dispatch_dialog(dialog, "ui_cancel")
	t.assert_true(not bool(dialog.visible), "Esc must cancel the dialog")
	t.assert_eq(int(g.get("money")), before, "Esc must not charge coins")
	t.assert_true(bool(panel.call("is_open")),
			"Esc inside the dialog must not close the shop panel")
	_drop(panel)


## 5) Keyboard: Buy is the default selection, move_up toggles to Cancel
## (ui_accept on Cancel charges nothing), and ui_accept on the Buy selection
## buys. Both buttons stay FOCUS_NONE — the panel owns the keyboard focus
## contract, keys ride _unhandled_input.
func test_keyboard_buy_and_focus_none_buttons(t) -> void:
	_with_clean_state(t, "_run_keyboard_buy")


func _run_keyboard_buy(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var g := _game()
	var btn := _first_buy_button(panel)
	if btn == null:
		_drop(panel)
		return
	var iid := str(btn.get_meta("item_id"))
	var price := int((_reg().call("get_item", iid) as Dictionary).get("price", 0))
	g.set("money", 999999)
	var before: int = int(g.get("money"))
	# --- first dialog: toggle to Cancel with move_up, then ui_accept ---
	btn.pressed.emit()
	var dialog := _confirm_node(panel)
	if dialog == null:
		_drop(panel)
		return
	for path in ["VBox/Buttons/BuyButton", "VBox/Buttons/CancelButton"]:
		var b := dialog.get_node_or_null(path) as Button
		t.assert_true(b != null and b.focus_mode == Control.FOCUS_NONE,
				"%s must be FOCUS_NONE (keys ride _unhandled_input)" % path)
	# Buy is the default selection (brighter than Cancel while open).
	var buy_b := dialog.get_node_or_null("VBox/Buttons/BuyButton") as Button
	var cancel_b := dialog.get_node_or_null("VBox/Buttons/CancelButton") as Button
	t.assert_true(buy_b != null and cancel_b != null
			and buy_b.modulate.r > cancel_b.modulate.r,
			"Buy must be the default keyboard selection")
	_dispatch_dialog(dialog, "move_up")
	_dispatch_dialog(dialog, "ui_accept")
	t.assert_true(not bool(dialog.visible), "ui_accept must resolve the dialog")
	t.assert_eq(int(g.get("money")), before,
			"ui_accept on the Cancel selection must not charge coins")
	t.assert_true(not (g.get("owned_items") as Array).has(iid),
			"ui_accept on the Cancel selection must not grant the item")
	# --- second dialog: default (Buy) selection, ui_accept buys ---
	btn.pressed.emit()
	t.assert_true(dialog.visible, "the second click must reopen the dialog")
	if not bool(dialog.visible):
		_drop(panel)
		return
	_dispatch_dialog(dialog, "ui_accept")
	t.assert_eq(int(g.get("money")), before - price,
			"ui_accept on the default Buy selection must buy the item")
	t.assert_true((g.get("owned_items") as Array).has(iid),
			"ui_accept must grant the item")
	_drop(panel)


## 6) The direct purchase entry point still buys without a dialog (callers
## and older tests keep their one-call purchase).
func test_direct_purchase_function_still_works(t) -> void:
	_with_clean_state(t, "_run_direct_purchase")


func _run_direct_purchase(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var g := _game()
	var btn := _first_buy_button(panel)
	if btn == null:
		_drop(panel)
		return
	var iid := str(btn.get_meta("item_id"))
	var price := int((_reg().call("get_item", iid) as Dictionary).get("price", 0))
	g.set("money", 999999)
	var before: int = int(g.get("money"))
	panel.call("_on_buy_pressed", iid)
	t.assert_eq(int(g.get("money")), before - price,
			"_on_buy_pressed must still purchase directly")
	t.assert_true((g.get("owned_items") as Array).has(iid),
			"_on_buy_pressed must own the item")
	var dialog := _confirm_node(panel)
	t.assert_true(dialog == null or not bool(dialog.visible),
			"the direct path must not open the confirm dialog")
	_drop(panel)


## 7) Viewport-level ordering: with the shop AND the dialog open, real key
## events pushed through the viewport pipeline (Viewport.push_input ->
## _unhandled_input) reach ConfirmDialog BEFORE ShopPanel's own
## _unhandled_input — Esc cancels the dialog without closing the shop, and
## ui_accept buys without the panel stealing the key.
func test_viewport_input_ordering(t) -> void:
	_with_clean_state(t, "_run_viewport_ordering")


func _run_viewport_ordering(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var g := _game()
	var btn := _first_buy_button(panel)
	if btn == null:
		_drop(panel)
		return
	var iid := str(btn.get_meta("item_id"))
	var price := int((_reg().call("get_item", iid) as Dictionary).get("price", 0))
	g.set("money", 999999)
	var vp := _root().get_viewport()
	t.assert_true(vp != null, "the viewport must exist")
	if vp == null:
		_drop(panel)
		return
	var before: int = int(g.get("money"))
	# Esc through the viewport: the dialog consumes it (shop stays open).
	btn.pressed.emit()
	var dialog := _confirm_node(panel)
	if dialog == null or not bool(dialog.visible):
		_drop(panel)
		return
	var esc := InputEventKey.new()
	esc.physical_keycode = KEY_ESCAPE
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	vp.push_input(esc)
	t.assert_true(not bool(dialog.visible),
			"Esc pushed through the viewport must cancel the dialog")
	t.assert_eq(int(g.get("money")), before, "Esc must not charge coins")
	t.assert_true(bool(panel.call("is_open")),
			"the dialog must consume Esc before ShopPanel's _unhandled_input")
	# Enter through the viewport: the dialog buys (panel does not steal it).
	btn.pressed.emit()
	if not bool(dialog.visible):
		_drop(panel)
		return
	var enter := InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	enter.keycode = KEY_ENTER
	enter.pressed = true
	vp.push_input(enter)
	t.assert_true(not bool(dialog.visible),
			"Enter pushed through the viewport must resolve the dialog")
	t.assert_eq(int(g.get("money")), before - price,
			"ui_accept through the viewport must reach the dialog and buy")
	t.assert_true((g.get("owned_items") as Array).has(iid),
			"the viewport Enter path must grant the item")
	t.assert_true(bool(panel.call("is_open")),
			"the dialog must consume Enter before ShopPanel acts on it")
	_drop(panel)


## 8) The dialog fits an 800x600 window (anchored, centred, inside the rect).
func test_dialog_fits_800x600(t) -> void:
	_with_clean_state(t, "_run_dialog_fit")


func _run_dialog_fit(t) -> void:
	var win := _root() as Window
	var saved := win.size
	win.size = Vector2i(800, 600)
	var panel := _make_shop(t)
	if panel == null:
		win.size = saved
		return
	var btn := _first_buy_button(panel)
	if btn == null:
		_drop(panel)
		win.size = saved
		return
	btn.pressed.emit()
	var dialog := _confirm_node(panel)
	if dialog == null or not bool(dialog.visible):
		t.assert_true(false, "the catalog click must open a visible dialog to measure")
		_drop(panel)
		win.size = saved
		return
	for _i in range(4):
		dialog.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	var vp := win.get_viewport().get_visible_rect()
	var r := dialog.get_global_rect()
	t.assert_true(r.position.x >= vp.position.x and r.position.y >= vp.position.y,
			"dialog rect %s must lie inside the 800x600 viewport %s" % [str(r), str(vp)])
	t.assert_true(r.end.x <= vp.end.x and r.end.y <= vp.end.y,
			"dialog rect %s must lie inside the 800x600 viewport %s" % [str(r), str(vp)])
	_drop(panel)
	win.size = saved