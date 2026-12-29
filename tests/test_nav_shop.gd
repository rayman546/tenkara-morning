extends RefCounted
# Controller-support tests (job "nav-shop"): the tackle shop and fish market
# screens must be usable from a gamepad. Selection rides game/ui/panel_nav.gd
# (PanelNav): the built-in ui_up/ui_down actions (joypad d-pad + stick by
# engine default) move the visible selection and scroll the catalog to keep it
# in view, ui_accept does what a click does (catalog rows open the confirm
# dialog; the dialog resolves accept itself), ui_cancel closes the shop (or
# cancels the open dialog first, and never falls through to AreaBase's pause).
#
# Every input here is a real event pushed through the viewport
# (Viewport.push_input): joypad InputEventJoypadButton for d-pad movement,
# InputEventKey for ui_accept/ui_cancel (Enter/Escape — the events the built-in
# actions resolve; the project maps no joypad button to accept/cancel, so the
# controller paths are exercised through the same actions). Mouse behaviour is
# unchanged: hover still lands the selection on the entered row. The old
# programmatic API (move_selection/selected_button/activate_selection/_sel)
# keeps working for keybot and older tests.
#
# Every d-pad test pushes each press EXACTLY ONCE and asserts that single press
# moved the selection — a retry loop would mask a swallowed press. Isolation
# note: test_art3_ui instances title.tscn and queue_free()s it; the frameless
# runner never processes the deferred delete, so the TitleScreen leaks into
# later tests, and its _unhandled_input (which consumes ui_up/ui_down with no
# visibility guard) eats the shop's first d-pad press in full-suite order.
# _drop_leaked_title() scrubs that leak before any d-pad push (the clean fix
# is a synchronous free in test_art3_ui.gd, filed as a NEEDS).


## Test isolation: free a leaked TitleScreen (test_art3_ui's queue_free is
## never processed by the frameless runner). Its _unhandled_input consumes
## ui_up/ui_down regardless of visibility, so a leftover would eat the first
## d-pad press this file pushes (suite-order cause of the old "dpad up does
## nothing" failure the _push_dpad_landed retry was masking).
func _drop_leaked_title() -> void:
	var title := _root().get_node_or_null("TitleScreen")
	if title != null:
		title.get_parent().remove_child(title)
		title.free()


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _viewport() -> Viewport:
	return _root().get_viewport()


func _push(event: InputEvent) -> void:
	_viewport().push_input(event)


func _game() -> Node:
	return _root().get_node_or_null("Game")


## A real joypad d-pad press (the engine default maps dpad to ui_up/ui_down).
func _dpad(button_index: int) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button_index
	ev.pressed = true
	return ev


## A real key press (ui_accept/ui_cancel resolve from keys + joypad; the
## project maps no joypad button to accept/cancel, so keys drive them).
func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = true
	return ev


## Stands in for AreaBase (the shop's area parent): ancestors see input only
## after the shop's whole subtree (the dialog-before-shop-panel ordering), and
## AreaBase opens its pause menu on the "pause" action (Esc).
class _AreaSentinel extends Control:
	var pauses := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("pause"):
			pauses += 1


## Full gear-state snapshot (test_confirm_buy pattern): buy_item equips the
## item and syncs modifiers, so the loadout is part of what a purchase leaks.
func _save_gear(g: Node) -> Dictionary:
	var f := _root().get_node_or_null("Fishing")
	return {
		"money": int(g.get("money")),
		"owned": (g.get("owned_items") as Array).duplicate(),
		"loadout": (g.get("active_loadout") as Loadout).to_dict(),
		"index": int(g.get("active_loadout_index")),
		"fishing_state": str(f.get("state")) if f != null else "IDLE",
	}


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


## Run body(t) with the gear state a purchase would touch saved and restored,
## so the tests never leak into later tests in the suite.
func _with_clean_state(t, method: String) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload must exist")
	if g == null:
		return
	var saved := _save_gear(g)
	call(method, t)
	_restore_gear(g, saved)


func _make_shop(t) -> CanvasLayer:
	var scene := load("res://game/ui/shop_panel.tscn") as PackedScene
	t.assert_true(scene != null, "shop_panel.tscn must load")
	if scene == null:
		return null
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	panel.call("open_mode", "full")
	return panel


func _drop(panel: CanvasLayer) -> void:
	if panel != null:
		_root().remove_child(panel)
		panel.free()


func _nav_of(panel: CanvasLayer) -> Control:
	# The shop's own nav lives under ShopBox (the ConfirmDialog carries its
	# own PanelNav child — find_child would grab that one instead).
	return panel.get_node_or_null("ShopBox/PanelNav") as Control


## The catalog row buttons in list order.
func _catalog_buttons(panel: CanvasLayer) -> Array:
	var list := panel.get_node_or_null(
			"ShopBox/VBox/Body/LeftCol/CatalogScroll/CatalogList") as Node
	var out: Array = []
	if list != null:
		for ch in list.get_children():
			if ch is Button:
				out.append(ch)
	return out


## 1) The shop panel owns a PanelNav bound to its buttons (the helper is the
## selection owner, not a private index).
func test_shop_owns_panel_nav(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var nav := _nav_of(panel)
	t.assert_true(nav != null, "shop panel must own a PanelNav child")
	if nav != null:
		t.assert_true(nav.has_method("bind") and nav.has_method("selected"),
				"the shop's nav must be a game/ui/panel_nav.gd PanelNav")
		var rows := _catalog_buttons(panel)
		var first_enabled := -1
		for i in rows.size():
			if not (rows[i] as Button).disabled:
				first_enabled = i
				break
		t.assert_true(first_enabled >= 0, "the catalog must carry a buyable row")
		if first_enabled >= 0:
			t.assert_eq(int(nav.call("selected_index")), first_enabled,
					"PanelNav must select the first buyable row on open")
	_drop(panel)


## 2) Joypad d-pad down/up moves the selection through the real action map
## (InputEventJoypadButton pushed through the viewport, not a key), skipping
## owned (disabled) rows and wrapping at the ends; the highlight follows.
## Each press is pushed exactly once and the assertion proves that single
## press moved the selection — no retry can mask a swallowed press.
func test_joypad_dpad_moves_selection(t) -> void:
	_drop_leaked_title()
	var panel := _make_shop(t)
	if panel == null:
		return
	var nav := _nav_of(panel)
	var rows := _catalog_buttons(panel)
	t.assert_true(nav != null and rows.size() > 2, "need a PanelNav and catalog rows")
	if nav == null or rows.size() <= 2:
		_drop(panel)
		return
	# The suite can leave items owned (earlier tests equip gear), so the
	# expected target is "first enabled row", not a fixed index.
	var first_enabled := -1
	var last_enabled := -1
	for i in rows.size():
		if not (rows[i] as Button).disabled:
			if first_enabled < 0:
				first_enabled = i
			last_enabled = i
	t.assert_true(first_enabled >= 0, "the catalog must carry a buyable row")
	if first_enabled < 0:
		_drop(panel)
		return
	var sel0: int = int(panel.get("_sel"))
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	var sel1: int = int(panel.get("_sel"))
	t.assert_true(sel1 > sel0,
			"dpad down must move the selection forward (was %d, now %d)" % [sel0, sel1])
	t.assert_true(not (rows[sel1] as Button).disabled,
			"dpad down must skip disabled (owned) rows")
	t.assert_eq(int(nav.call("selected_index")), sel1, "PanelNav selection must follow _sel")
	t.assert_true((rows[sel1] as Button).modulate.r > (rows[sel0] as Button).modulate.r,
			"the selected row must be brighter than the others")
	# One up press steps back to the row just left (disabled rows between are
	# skipped); the second wraps from the first row to the last enabled row.
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	t.assert_eq(int(panel.get("_sel")), sel0, "dpad up must move the selection back")
	t.assert_eq(int(nav.call("selected_index")), sel0,
			"PanelNav selection must follow _sel back")
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	t.assert_eq(int(panel.get("_sel")), last_enabled,
			"dpad up from the first row must wrap to the last enabled row")
	t.assert_eq(int(nav.call("selected_index")), last_enabled,
			"the wrapped selection must stay in sync with PanelNav")
	_drop(panel)


## 2b) The selection survives the catalog being rebuilt (refresh()): ONE
## ui_up press right after the rebuild moves the selection onto a NEW row
## object and _sel follows where the nav lands — the single press is the
## proof (no retry), so a dropped or lost post-rebuild selection fails here.
## No product change is needed for the rebuild path: the old full-suite
## failure ("ui_up after refresh does nothing") was the leaked TitleScreen
## eating the press (suite-order cause, see _drop_leaked_title), not the
## rebuild losing the selection — with the leak scrubbed, the single post-
## rebuild press lands every time.
func test_selection_survives_rebuild_then_dpad(t) -> void:
	_drop_leaked_title()
	var panel := _make_shop(t)
	if panel == null:
		return
	var nav := _nav_of(panel)
	var rows := _catalog_buttons(panel)
	t.assert_true(nav != null and rows.size() > 2, "need a PanelNav and catalog rows")
	if nav == null or rows.size() <= 2:
		_drop(panel)
		return
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	var sel_before: int = int(panel.get("_sel"))
	t.assert_true(sel_before > 0, "dpad down must move off the first row")
	# Rebuild the catalog (new row Button objects replace the old ones).
	panel.call("refresh")
	var rows2 := _catalog_buttons(panel)
	t.assert_eq(rows2.size(), rows.size(), "the rebuild must keep the same row count")
	# One press, pushed once: it must land on a row that is not sel_before.
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	var sel_after: int = int(panel.get("_sel"))
	# The step back lands on the nearest enabled row above sel_before (the
	# suite can own the row just below, so it is not always sel_before - 1);
	# with none above, the wrap lands on the last enabled row.
	var expect_up := -1
	var last_up := -1
	for i in rows2.size():
		if not (rows2[i] as Button).disabled:
			last_up = i
			if i < sel_before:
				expect_up = i
	t.assert_eq(sel_after, expect_up if expect_up >= 0 else last_up,
			"ui_up after the rebuild must step back to the nearest enabled row (was %d, now %d)" % [sel_before, sel_after])
	t.assert_eq(int(nav.call("selected_index")), sel_after,
			"_sel must follow PanelNav after the rebuild")
	t.assert_true(not (rows2[sel_after] as Button).disabled,
			"the landed row after the rebuild must be buyable")
	_drop(panel)


## 3) Selecting a row below the fold moves the selection + highlight to it and
## the shop asks its real catalog ScrollContainer to keep that row in view.
## NOTE: the runner is synchronous and headless — ScrollContainer.
## ensure_control_visible is a no-op without a real layout pass (no frames
## ever run inside a test), so the actual pixel offset is UNVERIFIED here
## (visual/gshot territory); this test proves the selection contract the
## scroll call rides on: the selected row is the one the shop scrolls to.
func test_selection_scrolls_into_view(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var scroll := panel.get_node_or_null(
			"ShopBox/VBox/Body/LeftCol/CatalogScroll") as ScrollContainer
	var rows := _catalog_buttons(panel)
	t.assert_true(scroll != null and rows.size() > 3, "need a scroll + rows")
	if scroll == null or rows.size() <= 3:
		_drop(panel)
		return
	# Force the last row buyable so the move is deterministic under suite state.
	(rows[rows.size() - 1] as Button).disabled = false
	panel.call("move_selection", (rows.size() - 1) - int(panel.get("_sel")))
	var nav := _nav_of(panel)
	var sel: int = int(panel.get("_sel"))
	t.assert_eq(sel, rows.size() - 1, "selection must reach the last (off-screen) row")
	t.assert_eq(int(nav.call("selected_index")), sel, "PanelNav must be the source of truth")
	t.assert_true(scroll.is_ancestor_of(rows[sel]),
			"the selected row must live inside the shop's catalog scroll")
	t.assert_true((rows[sel] as Button).modulate.r > 1.0,
			"the off-screen selected row must be highlighted")
	_drop(panel)


## 4) ui_accept (Enter pushed through the viewport) on the selection does what
## a click does: the catalog row opens the confirm dialog, the same event does
## NOT resolve it (the shop consumes its own accept), nothing is charged — and
## a second accept confirms and charges exactly once.
func test_accept_opens_confirm_dialog(t) -> void:
	_with_clean_state(t, "_run_accept_dialog")


func _run_accept_dialog(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var nav := _nav_of(panel)
	var g := _game()
	t.assert_true(nav != null and g != null, "need a PanelNav and Game")
	if nav == null or g == null:
		_drop(panel)
		return
	var rows := _catalog_buttons(panel)
	var sel: int = int(panel.get("_sel"))
	t.assert_true(sel >= 0 and sel < rows.size() and not (rows[sel] as Button).disabled,
			"the opened shop must select a buyable row")
	if sel < 0 or sel >= rows.size():
		_drop(panel)
		return
	var iid := str((rows[sel] as Button).get_meta("item_id"))
	g.set("money", 999999)
	var before: int = int(g.get("money"))
	_push(_key(KEY_ENTER))
	var dialog := panel.get_node_or_null("ConfirmDialog") as Control
	t.assert_true(dialog != null and dialog.visible,
			"ui_accept on a catalog row must open the confirm dialog")
	if dialog == null:
		_drop(panel)
		return
	var msg := dialog.get_node_or_null("VBox/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.begins_with("Buy "),
			"the dialog must ask before charging (got '%s')" % (msg.text if msg != null else ""))
	t.assert_eq(int(g.get("money")), before, "ui_accept must not charge before confirm")
	t.assert_true(dialog.visible,
			"the same ui_accept must not resolve the dialog it just opened (consumed)")
	# Second accept: the dialog resolves it and charges once.
	_push(_key(KEY_ENTER))
	t.assert_true(not dialog.visible, "the second ui_accept must confirm the dialog")
	t.assert_true(int(g.get("money")) < before, "confirming must charge exactly the item price")
	t.assert_true((g.get("owned_items") as Array).has(iid),
			"confirming must add the item to the owned set")
	_drop(panel)


## 5) ui_cancel (Escape pushed through the viewport) closes the shop.
func test_cancel_closes_shop(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	t.assert_true(bool(panel.call("is_open")), "the shop must be open")
	_push(_key(KEY_ESCAPE))
	t.assert_true(not bool(panel.call("is_open")), "ui_cancel must close the shop")
	_drop(panel)


## 5b) An unbound nav (zero rows) cannot answer ui_cancel — PanelNav returns
## early on an empty row list — so the shop keeps its own fallback cancel path.
func test_unbound_nav_fallback_cancel(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var nav := _nav_of(panel)
	t.assert_true(nav != null, "need a PanelNav")
	if nav == null:
		_drop(panel)
		return
	nav.call("bind", [])
	_push(_key(KEY_ESCAPE))
	t.assert_true(not bool(panel.call("is_open")),
			"Esc must close the shop even when the nav cannot handle it")
	_drop(panel)


## 6) While the confirm dialog is open, the shop's nav stays silent: d-pad
## movement does not move the shop selection, and Escape cancels the dialog
## (the dialog resolves it itself), keeping the shop open.
func test_dialog_open_silences_shop_nav(t) -> void:
	_drop_leaked_title()
	var panel := _make_shop(t)
	if panel == null:
		return
	var rows := _catalog_buttons(panel)
	t.assert_true(rows.size() > 1, "need catalog rows")
	if rows.size() <= 1:
		_drop(panel)
		return
	# Open the dialog on the first buyable row (suite state may own row 0).
	var opened := false
	for raw in rows:
		var btn := raw as Button
		if not btn.disabled:
			btn.pressed.emit()
			opened = true
			break
	t.assert_true(opened, "the catalog must carry a buyable row")
	var dialog := panel.get_node_or_null("ConfirmDialog") as Control
	if dialog == null or not bool(dialog.visible):
		_drop(panel)
		return
	var sel_before: int = int(panel.get("_sel"))
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	t.assert_eq(int(panel.get("_sel")), sel_before,
			"dpad must not move the shop selection while the dialog is open")
	_push(_key(KEY_ESCAPE))
	t.assert_true(not bool(dialog.visible), "ui_cancel must cancel the open dialog")
	t.assert_true(bool(panel.call("is_open")), "ui_cancel on the dialog must keep the shop open")
	_drop(panel)


## 7) Mouse behaviour is unchanged: hovering a row lands the selection on it.
func test_mouse_hover_still_selects(t) -> void:
	var panel := _make_shop(t)
	if panel == null:
		return
	var rows := _catalog_buttons(panel)
	t.assert_true(rows.size() > 1, "need catalog rows")
	if rows.size() <= 1:
		_drop(panel)
		return
	# Hover the first buyable row (suite state may own earlier rows).
	var idx := -1
	for i in rows.size():
		if not (rows[i] as Button).disabled:
			idx = i
			break
	t.assert_true(idx >= 0, "the catalog must carry a buyable row")
	if idx >= 0:
		(rows[idx] as Button).mouse_entered.emit()
		t.assert_eq(int(panel.get("_sel")), idx, "hover must land the selection on the row")
	_drop(panel)


## 8) PanelNav is the source of truth when it lands: asking for an owned
## (disabled) row must never put _sel there — the selection, the highlight and
## the next d-pad move all continue from the row the nav actually landed on.
func test_selection_skips_owned_row(t) -> void:
	_drop_leaked_title()
	var panel := _make_shop(t)
	if panel == null:
		return
	var rows := _catalog_buttons(panel)
	var nav := _nav_of(panel)
	t.assert_true(nav != null and rows.size() > 3, "need a PanelNav and rows")
	if nav == null or rows.size() <= 3:
		_drop(panel)
		return
	var target := 2
	(rows[target] as Button).disabled = true
	panel.call("move_selection", target - int(panel.get("_sel")))
	var sel: int = int(panel.get("_sel"))
	t.assert_true(sel != target, "selection must not land on the owned (disabled) row")
	t.assert_eq(int(nav.call("selected_index")), sel, "PanelNav must be the source of truth")
	t.assert_true(not (rows[sel] as Button).disabled, "the landed row must be buyable")
	t.assert_true((rows[sel] as Button).modulate.r > 1.0, "the landed row must be highlighted")
	# A d-pad press continues from where the nav actually is (no divergence).
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	t.assert_eq(int(panel.get("_sel")), int(nav.call("selected_index")),
			"_sel must follow the nav after the next move")
	t.assert_true(int(panel.get("_sel")) != target,
			"the next move must never land back on the owned row")
	_drop(panel)


## 9) The shop consumes its own ui_cancel: after it closes the shop with
## Escape, the press must never reach AreaBase (whose "pause" action is also
## Esc), or the pause menu would open behind the shop. The sentinel stands in
## for AreaBase as the shop's ancestor (ancestors see input last).
func test_escape_consumed_before_area_pause(t) -> void:
	var sentinel := _AreaSentinel.new()
	_root().add_child(sentinel)
	var scene := load("res://game/ui/shop_panel.tscn") as PackedScene
	if scene == null:
		_root().remove_child(sentinel)
		sentinel.free()
		return
	var panel := scene.instantiate() as CanvasLayer
	sentinel.add_child(panel)
	panel.call("open_mode", "full")
	_push(_key(KEY_ESCAPE))
	t.assert_true(not bool(panel.call("is_open")), "Esc must close the shop")
	t.assert_eq(sentinel.pauses, 0,
			"the consumed Esc must never reach the area's pause action")
	# Control: with the shop closed, Esc does reach the area (pipeline works).
	_push(_key(KEY_ESCAPE))
	t.assert_eq(sentinel.pauses, 1, "with the shop closed, Esc must reach the area")
	sentinel.remove_child(panel)
	panel.free()
	_root().remove_child(sentinel)
	sentinel.free()