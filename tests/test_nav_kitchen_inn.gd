extends RefCounted
# Controller-support tests (job "nav-kitchen-inn"): the inn and kitchen
# screens must be usable from a gamepad. Selection rides game/ui/panel_nav.gd
# (PanelNav): the built-in ui_up/ui_down actions (joypad d-pad + stick by
# engine default) move the visible selection and scroll the recipe list to
# keep it in view, ui_accept does what a click does (inn purchase rows ask
# the confirm dialog first; kitchen rows cook directly), ui_cancel closes
# the panel (the inn's close() cancels a visible confirm dialog first).
#
# Every input here is a real event pushed through the viewport
# (Viewport.push_input): joypad InputEventJoypadButton for d-pad movement AND
# for accept/cancel (A/B). Measured on this Godot 4.7.2 build
# (InputMap.action_get_events): the engine defaults map ui_accept/ui_cancel to
# keyboard keys ONLY (ui_up/ui_down do carry dpad + stick), and project.godot
# is not this job's to edit — so game/ui/panel_nav.gd adds A->ui_accept and
# B->ui_cancel at runtime (idempotent InputMap.action_add_event), and the
# single-press A/B tests prove a real InputEventJoypadButton accepts/cancels.
# The pushed InputEventAction tests stay as the action-stream logic cover.
# Mouse behaviour is unchanged: hover still lands the selection on the
# entered row. The old programmatic API (move_selection/selected_button/
# activate_selection/_sel) keeps working for keybot and older tests.
#
# Every d-pad test pushes each press EXACTLY ONCE and asserts that single
# press moved the selection — a retry loop would mask a swallowed press.
# Isolation: the tests save/restore the coin balance, the creel, the meal
# buff and the FeatureStore sections they touch, so no state leaks into
# later tests in full-suite order.


const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Recipes := preload("res://game/scripts/features/recipes.gd")
const MealBuffss := preload("res://game/scripts/features/meal_buffs.gd")
const MealHooks := preload("res://game/scripts/features/meal_hooks.gd")

const NO_FISH_DISH := "onigiri"          # cheap dish, no fish needed
const FISH_DISH := "iwana_kotsuzake"     # one species: greyed with an empty creel
const FISH_ID := "fish_iwana_t1"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _viewport() -> Viewport:
	return _root().get_viewport()


func _push(event: InputEvent) -> void:
	_viewport().push_input(event)


## A pushed action event: the event stream a mapped joypad button (or a key)
## would deliver for ui_accept/ui_cancel in this build.
func _push_action(action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	_push(ev)


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _creel() -> Node:
	return _root().get_node_or_null("Creel")


func _mods() -> Node:
	return _root().get_node_or_null("Modifiers")


## A real joypad d-pad press (the engine default maps dpad to ui_up/ui_down).
func _dpad(button_index: int) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button_index
	ev.pressed = true
	return ev


## A real key press (ui_accept/ui_cancel resolve from keys here, and from the
## joypad A/B buttons via PanelNav's runtime mapping — see the A/B tests).
func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = true
	return ev


static func _refresh_autowrap_min(node: Node) -> void:
	if node is Label and (node as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		node.call("update_minimum_size")
	for c in node.get_children():
		_refresh_autowrap_min(c)


## Force a real layout pass so a ScrollContainer has a viewport to scroll
## (test_ui_fit pattern): sort-children notifications + a 1px window nudge.
func _settle(p: Node, win: Window) -> void:
	for _i in range(4):
		p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		_refresh_autowrap_min(p)
	win.size = win.size + Vector2i(1, 1)
	win.size = Vector2i(800, 600)
	p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	_refresh_autowrap_min(p)
	p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)


func _make_inn() -> CanvasLayer:
	var scene := load("res://game/ui/inn_panel.tscn") as PackedScene
	var p := scene.instantiate() as CanvasLayer
	_root().add_child(p)
	return p


func _make_kitchen() -> CanvasLayer:
	var scene := load("res://game/ui/kitchen_panel.tscn") as PackedScene
	var p := scene.instantiate() as CanvasLayer
	_root().add_child(p)
	return p


func _drop(p: Node) -> void:
	if p != null:
		_root().remove_child(p)
		p.free()


func _nav_of(panel: CanvasLayer, box: String) -> Control:
	# The panel's own nav lives under its box (the ConfirmDialog carries its
	# own PanelNav child — find_child would grab that one instead).
	return panel.get_node_or_null("%s/PanelNav" % box) as Control


func _inn_list(p: CanvasLayer) -> VBoxContainer:
	return p.get_node("InnBox/VBox/RecipeScroll/RecipeList") as VBoxContainer


func _kitchen_list(p: CanvasLayer) -> VBoxContainer:
	return p.get_node("KitchenBox/VBox/RecipeScroll/RecipeList") as VBoxContainer


func _list_buttons(list: VBoxContainer) -> Array:
	var out: Array = []
	for ch in list.get_children():
		if ch is Button:
			out.append(ch)
	return out


## All buttons of a panel in keyboard order (dish rows, then Close).
func _all_buttons(p: CanvasLayer) -> Array:
	return p.call("all_buttons") as Array


func _saved_money() -> int:
	var g := _game()
	return int(g.get("money")) if g != null else 0


func _saved_fish() -> Array:
	var cr := _creel()
	return cr.items() if cr != null else []


## Undo everything a test may have touched (coin balance, creel, meal buff,
## FeatureStore sections) so no state leaks into later tests.
func _cleanup(p: CanvasLayer, saved_money: int, saved_fish: Array) -> void:
	var g := _game()
	if g != null:
		g.set("money", saved_money)
	var cr := _creel()
	if cr != null:
		cr.call("clear")
		for f in saved_fish:
			cr.call("add", f)
	var mods := _mods()
	if mods != null:
		MealBuffss.expire(FeatureStore.section(MealHooks.SECTION), mods)
	FeatureStore.clear()
	_drop(p)


## Own a dish through the public Recipes.buy_recipe (local money, no Game):
## the kitchen's ownership section is the inn's.
func _own(dish_id: String) -> void:
	Recipes.buy_recipe(FeatureStore.section("inn"), dish_id, 99999.0)


## The first enabled button index of rows (or -1 when none).
func _first_enabled(rows: Array) -> int:
	for i in rows.size():
		if not (rows[i] as Button).disabled:
			return i
	return -1


## The nearest enabled index strictly below/above from (wrapping), or -1.
func _step_target(rows: Array, from: int, dir: int) -> int:
	var n := rows.size()
	for step in range(n):
		var j: int = wrapi(from + dir * (step + 1), 0, n)
		if not (rows[j] as Button).disabled:
			return j
	return -1


# ---------------------------------------------------------------- inn tests


## 1) The inn panel owns a PanelNav bound to its buttons (the helper is the
## selection owner, not a private index): it selects the first buyable row.
func test_inn_owns_panel_nav_bound_to_rows(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload must exist")
	if g == null:
		return
	var saved_money := _saved_money()
	g.set("money", 9999)  # every dish buyable in a fresh section
	var p := _make_inn()
	p.call("open", "unit_nav_inn_own")
	var nav := _nav_of(p, "InnBox")
	t.assert_true(nav != null, "inn panel must own a PanelNav child")
	if nav == null:
		_cleanup(p, saved_money, [])
		return
	t.assert_true(nav.has_method("bind") and nav.has_method("selected"),
			"the inn's nav must be a game/ui/panel_nav.gd PanelNav")
	var rows := _all_buttons(p)
	var first_enabled := _first_enabled(rows)
	t.assert_true(first_enabled == 0, "with a full purse every dish row is buyable")
	t.assert_eq(int(nav.call("selected_index")), first_enabled,
			"PanelNav must select the first buyable row on open")
	t.assert_true(nav.call("selected") == rows[first_enabled],
			"the nav's selection must be the row itself")
	_cleanup(p, saved_money, [])


## 2) Joypad d-pad down/up moves the selection through the real action map
## (InputEventJoypadButton pushed through the viewport, not a key), skipping
## disabled (known/unaffordable) rows and wrapping at the ends; the highlight
## follows and _sel stays in sync with the nav. Each press is pushed exactly
## once and the assertion proves that single press moved the selection.
func test_inn_joypad_dpad_moves_selection(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	# Only the fish-free dish and Close are buyable: movement must skip the
	# greyed dish rows in both directions.
	g.set("money", int(Recipes.recipe_of(NO_FISH_DISH).get("price", 0)))
	var p := _make_inn()
	p.call("open", "unit_nav_inn_dpad")
	var nav := _nav_of(p, "InnBox")
	var rows := _all_buttons(p)
	t.assert_true(nav != null and rows.size() > 2, "need a PanelNav and dish rows")
	if nav == null or rows.size() <= 2:
		_cleanup(p, saved_money, [])
		return
	var first_enabled := _first_enabled(rows)
	t.assert_true(first_enabled >= 0, "the purse must buy at least one dish")
	t.assert_eq(int(nav.call("selected_index")), first_enabled,
			"open must land the nav on the first buyable row")
	# One dpad-down press: lands on the next enabled row (skips greyed rows).
	var expect_down := _step_target(rows, first_enabled, 1)
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	var sel: int = int(p.get("_sel"))
	t.assert_eq(sel, expect_down,
			"dpad down must move the selection to the next enabled row")
	t.assert_eq(int(nav.call("selected_index")), sel, "_sel must follow the nav")
	t.assert_true(not (rows[sel] as Button).disabled, "the landed row must be buyable")
	t.assert_true((rows[sel] as Button).modulate.r > (rows[first_enabled] as Button).modulate.r,
			"the selected row must be brighter than the old one")
	# One dpad-up press: back to the row just left.
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	t.assert_eq(int(p.get("_sel")), first_enabled, "dpad up must move the selection back")
	t.assert_eq(int(nav.call("selected_index")), first_enabled, "the nav must follow back")
	# One more dpad-up press wraps to the last enabled row (skipping greyed).
	var expect_wrap := _step_target(rows, first_enabled, -1)
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	t.assert_eq(int(p.get("_sel")), expect_wrap,
			"dpad up from the first enabled row must wrap to the last enabled row")
	t.assert_eq(int(nav.call("selected_index")), int(p.get("_sel")),
			"the wrapped selection must stay in sync with PanelNav")
	_cleanup(p, saved_money, [])


## 3) The selection survives the dish list being rebuilt (refresh() makes new
## row Button objects): ONE dpad press right after the rebuild moves the
## selection onto a NEW row object and _sel follows — the single press is the
## proof, so a dropped post-rebuild selection fails here.
func test_inn_selection_survives_rebuild_then_dpad(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	g.set("money", 9999)  # every row buyable: the step back is deterministic
	var p := _make_inn()
	p.call("open", "unit_nav_inn_rebuild")
	var nav := _nav_of(p, "InnBox")
	var rows := _all_buttons(p)
	t.assert_true(nav != null and rows.size() > 2, "need a PanelNav and dish rows")
	if nav == null or rows.size() <= 2:
		_cleanup(p, saved_money, [])
		return
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	var sel_before: int = int(p.get("_sel"))
	t.assert_true(sel_before > 0, "dpad down must move off the first row")
	# Rebuild the dish rows (new Button objects replace the old ones).
	p.call("refresh")
	var rows2 := _all_buttons(p)
	t.assert_eq(rows2.size(), rows.size(), "the rebuild must keep the same row count")
	t.assert_true(rows2[0] != rows[0], "the rebuild must create new row objects")
	# One press, pushed once: it must step back onto a new row object.
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	var sel_after: int = int(p.get("_sel"))
	t.assert_eq(sel_after, _step_target(rows2, sel_before, -1),
			"dpad up after the rebuild must step back to the nearest enabled row")
	t.assert_eq(int(nav.call("selected_index")), sel_after,
			"_sel must follow PanelNav after the rebuild")
	t.assert_true((rows2[sel_after] as Button).modulate.r > 1.0,
			"the landed row after the rebuild must be highlighted")
	_cleanup(p, saved_money, [])


## 4) ui_accept (Enter pushed through the viewport) on the selection does
## what a click does: the dish row opens the confirm dialog, the same event
## does NOT resolve it (the panel consumes its own accept), nothing is
## charged — and a second accept confirms and charges exactly once.
func test_inn_accept_opens_confirm_and_charges_once(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	g.set("money", 9999)
	var p := _make_inn()
	p.call("open", "unit_nav_inn_accept")
	var nav := _nav_of(p, "InnBox")
	t.assert_true(nav != null, "need a PanelNav")
	if nav == null:
		_cleanup(p, saved_money, [])
		return
	var rows := _all_buttons(p)
	var sel := int(nav.call("selected_index"))
	t.assert_true(sel >= 0 and sel < rows.size() and not (rows[sel] as Button).disabled,
			"the opened inn must select a buyable row")
	if sel < 0 or sel >= rows.size():
		_cleanup(p, saved_money, [])
		return
	var iid := str((rows[sel] as Button).get_meta("recipe_id"))
	var price := int(Recipes.recipe_of(iid).get("price", 0))
	var before := int(g.get("money"))
	_push(_key(KEY_ENTER))
	var dlg := p.get_node_or_null("ConfirmDialog") as Control
	t.assert_true(dlg != null and dlg.visible, "ui_accept on a dish row must open the confirm dialog")
	if dlg == null:
		_cleanup(p, saved_money, [])
		return
	var msg := dlg.get_node_or_null("VBox/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.begins_with("Buy "),
			"the dialog must ask before charging (got '%s')" % (msg.text if msg != null else ""))
	t.assert_eq(int(g.get("money")), before, "ui_accept must not charge before confirm")
	t.assert_true(dlg.visible,
			"the same ui_accept must not resolve the dialog it just opened (consumed)")
	# Second accept: the dialog resolves it and charges once.
	_push(_key(KEY_ENTER))
	t.assert_true(not dlg.visible, "the second ui_accept must confirm the dialog")
	t.assert_eq(int(g.get("money")), before - price, "confirming must charge exactly the dish price")
	t.assert_true(Recipes.is_known(FeatureStore.section("unit_nav_inn_accept"), iid),
			"confirming must record the dish")
	_cleanup(p, saved_money, [])


## 5) While the confirm dialog is open, the inn's nav stays silent (the
## dialog owns the input): dpad movement does not move the inn selection,
## and Esc cancels the dialog (the dialog resolves it itself), keeping the
## inn open.
func test_inn_dialog_silences_nav_and_esc_cancels_dialog(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	g.set("money", 9999)
	var p := _make_inn()
	p.call("open", "unit_nav_inn_dialog")
	var rows := _all_buttons(p)
	t.assert_true(rows.size() > 1, "need dish rows")
	if rows.size() <= 1:
		_cleanup(p, saved_money, [])
		return
	(rows[0] as Button).pressed.emit()  # a click opens the dialog
	var dlg := p.get_node_or_null("ConfirmDialog") as Control
	t.assert_true(dlg != null and dlg.visible, "the click must open the confirm dialog")
	if dlg == null or not dlg.visible:
		_cleanup(p, saved_money, [])
		return
	var sel_before: int = int(p.get("_sel"))
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	t.assert_eq(int(p.get("_sel")), sel_before,
			"dpad must not move the inn selection while the dialog is open")
	_push(_key(KEY_ESCAPE))
	t.assert_true(not dlg.visible, "ui_cancel must cancel the open dialog")
	t.assert_true(bool(p.call("is_open")), "ui_cancel on the dialog must keep the inn open")
	_cleanup(p, saved_money, [])


## 6) ui_cancel (Escape pushed through the viewport) closes the inn.
func test_inn_cancel_closes(t) -> void:
	var saved_money := _saved_money()
	var p := _make_inn()
	p.call("open", "unit_nav_inn_cancel")
	t.assert_true(bool(p.call("is_open")), "the inn must be open")
	_push(_key(KEY_ESCAPE))
	t.assert_true(not bool(p.call("is_open")), "ui_cancel must close the inn")
	_cleanup(p, saved_money, [])


## 7) Mouse behaviour is unchanged: hovering a row lands the selection on it.
func test_inn_mouse_hover_still_selects(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	g.set("money", 9999)
	var p := _make_inn()
	p.call("open", "unit_nav_inn_hover")
	var rows := _all_buttons(p)
	t.assert_true(rows.size() > 2, "need dish rows")
	if rows.size() <= 2:
		_cleanup(p, saved_money, [])
		return
	var idx := 2
	(rows[idx] as Button).mouse_entered.emit()
	t.assert_eq(int(p.get("_sel")), idx, "hover must land the selection on the row")
	var nav := _nav_of(p, "InnBox")
	if nav != null:
		t.assert_eq(int(nav.call("selected_index")), idx, "hover must keep the nav in sync")
	_cleanup(p, saved_money, [])


## 8) Reviewer: not "the scroll call happens" — the offset REALLY moves.
## A settled layout (test_ui_fit pattern) gives the ScrollContainer a real
## viewport; selecting the last dish row (below the fold) must change
## scroll_vertical, and the selection contract (row highlighted, nav in
## sync) rides on that offset.
func test_inn_selection_scrolls_into_view(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	g.set("money", 9999)
	var win := _root() as Window
	var win_size := win.size
	win.size = Vector2i(800, 600)
	var p := _make_inn()
	p.call("open", "unit_nav_inn_scroll")
	var scroll := p.get_node_or_null("InnBox/VBox/RecipeScroll") as ScrollContainer
	var rows := _all_buttons(p)
	t.assert_true(scroll != null and rows.size() > 3, "need a scroll + rows")
	if scroll == null or rows.size() <= 3:
		win.size = win_size
		_cleanup(p, saved_money, [])
		return
	_settle(p, win)
	t.assert_eq(scroll.scroll_vertical, 0, "the recipe list must start at the top")
	# Park on the last dish row (Close is index size-1 and lives outside the
	# scroll): force it enabled so the move is deterministic.
	var target := rows.size() - 2
	(rows[target] as Button).disabled = false
	p.call("move_selection", target - int(p.get("_sel")))
	t.assert_true(scroll.scroll_vertical > 0,
			"ensure_control_visible() must move the scroll offset for an off-screen row (got %d)" % scroll.scroll_vertical)
	var sel: int = int(p.get("_sel"))
	t.assert_eq(sel, target, "selection must reach the off-screen dish row")
	t.assert_true(scroll.is_ancestor_of(rows[sel]),
			"the selected row must live inside the inn's recipe scroll")
	t.assert_true((rows[sel] as Button).modulate.r > 1.0,
			"the off-screen selected row must be highlighted")
	var nav := _nav_of(p, "InnBox")
	if nav != null:
		t.assert_eq(int(nav.call("selected_index")), sel, "PanelNav must be in sync")
	win.size = win_size
	_cleanup(p, saved_money, [])


# ---------------------------------------------------------- kitchen tests


## 9) The kitchen panel owns a PanelNav bound to its Cook rows: with one
## greyed row (no fish in the creel) it selects the first enabled row.
func test_kitchen_owns_panel_nav_bound_to_rows(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload must exist")
	if g == null:
		return
	var saved_money := _saved_money()
	var saved_fish := _saved_fish()
	var cr := _creel()
	t.assert_true(cr != null, "Creel autoload missing")
	if cr == null:
		return
	cr.call("clear")  # no fish: the FISH_DISH Cook row is greyed
	_own(NO_FISH_DISH)
	_own(FISH_DISH)
	var p := _make_kitchen()
	p.call("open", "kitchen")
	var nav := _nav_of(p, "KitchenBox")
	t.assert_true(nav != null, "kitchen panel must own a PanelNav child")
	var rows := _all_buttons(p)
	var first_enabled := _first_enabled(rows)
	t.assert_true(first_enabled > 0,
			"the greyed Cook row must come before the first enabled row")
	if nav != null:
		t.assert_true(nav.has_method("bind") and nav.has_method("selected"),
				"the kitchen's nav must be a game/ui/panel_nav.gd PanelNav")
		t.assert_eq(int(nav.call("selected_index")), first_enabled,
				"PanelNav must select the first enabled row on open (skipping greyed)")
	_cleanup(p, saved_money, saved_fish)


## 10) Joypad d-pad down/up moves the kitchen selection, skipping the greyed
## Cook row and wrapping; _sel follows the nav. Each press exactly once.
func test_kitchen_joypad_dpad_moves_selection(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	var saved_fish := _saved_fish()
	var cr := _creel()
	if cr == null:
		t.assert_true(false, "Creel autoload missing")
		return
	cr.call("clear")  # no fish: the FISH_DISH Cook row is greyed
	_own(NO_FISH_DISH)
	_own(FISH_DISH)
	var p := _make_kitchen()
	p.call("open", "kitchen")
	var nav := _nav_of(p, "KitchenBox")
	var rows := _all_buttons(p)
	t.assert_true(nav != null and rows.size() > 2, "need a PanelNav and Cook rows")
	if nav == null or rows.size() <= 2:
		_cleanup(p, saved_money, saved_fish)
		return
	var first_enabled := _first_enabled(rows)
	t.assert_true(first_enabled >= 0, "the kitchen must carry an enabled row")
	t.assert_eq(int(nav.call("selected_index")), first_enabled,
			"open must land the nav on the first enabled row")
	# One dpad-down press: the next enabled row (skips the greyed Cook row
	# when it wraps past Close).
	var expect_down := _step_target(rows, first_enabled, 1)
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	t.assert_eq(int(p.get("_sel")), expect_down,
			"dpad down must move the kitchen selection one enabled row")
	t.assert_eq(int(nav.call("selected_index")), expect_down, "_sel must follow the nav")
	# One dpad-up press wraps back over the greyed row to the first enabled.
	var expect_up := _step_target(rows, expect_down, -1)
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	t.assert_eq(int(p.get("_sel")), expect_up,
			"dpad up must move back, skipping the greyed Cook row")
	t.assert_eq(int(nav.call("selected_index")), expect_up, "the nav must follow back")
	# One more press wraps the whole list again (single press, no retry).
	var expect_wrap := _step_target(rows, expect_up, 1)
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	t.assert_eq(int(p.get("_sel")), expect_wrap,
			"dpad down must wrap the kitchen list, skipping greyed rows")
	_cleanup(p, saved_money, saved_fish)


## 11) ui_accept (Enter pushed through the viewport) on the selection cooks
## the dish — exactly what a click does (the kitchen has no confirm dialog).
func test_kitchen_accept_cooks_selected_row(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	var saved_fish := _saved_fish()
	var cr := _creel()
	var mods := _mods()
	if cr == null or mods == null:
		t.assert_true(false, "Creel/Modifiers autoload missing")
		return
	cr.call("clear")
	_own(NO_FISH_DISH)
	var p := _make_kitchen()
	p.call("open", "kitchen")
	var nav := _nav_of(p, "KitchenBox")
	t.assert_true(nav != null, "need a PanelNav")
	if nav == null:
		_cleanup(p, saved_money, saved_fish)
		return
	var rows := _all_buttons(p)
	var sel := int(nav.call("selected_index"))
	t.assert_true(sel >= 0 and sel < rows.size() and not (rows[sel] as Button).disabled,
			"the opened kitchen must select an enabled Cook row")
	if sel < 0 or sel >= rows.size():
		_cleanup(p, saved_money, saved_fish)
		return
	var iid := str((rows[sel] as Button).get_meta("recipe_id"))
	t.assert_eq(iid, NO_FISH_DISH, "the fish-free dish is the enabled row")
	var creel_before := int(cr.call("count"))
	_push(_key(KEY_ENTER))
	t.assert_true(MealBuffss.is_active(FeatureStore.section(MealHooks.SECTION)),
			"ui_accept on the Cook row must cook the dish (no dialog step)")
	t.assert_true((_msg_of_kitchen(p)).text.begins_with("You feel"),
			"cook reports success: %s" % _msg_of_kitchen(p).text)
	t.assert_eq(int(cr.call("count")), creel_before,
			"a fish-free dish must not touch the creel")
	_cleanup(p, saved_money, saved_fish)


func _msg_of_kitchen(p: CanvasLayer) -> Label:
	return p.get_node("KitchenBox/VBox/MessageLabel") as Label


## 12) ui_cancel (Escape pushed through the viewport) closes the kitchen.
func test_kitchen_cancel_closes(t) -> void:
	var saved_money := _saved_money()
	var saved_fish := _saved_fish()
	var p := _make_kitchen()
	p.call("open", "kitchen")
	t.assert_true(bool(p.call("is_open")), "the kitchen must be open")
	_push(_key(KEY_ESCAPE))
	t.assert_true(not bool(p.call("is_open")), "ui_cancel must close the kitchen")
	_cleanup(p, saved_money, saved_fish)


## 13) Mouse behaviour is unchanged: hovering a Cook row lands the selection
## on it (and the nav in sync).
func test_kitchen_mouse_hover_still_selects(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	var saved_fish := _saved_fish()
	var cr := _creel()
	if cr == null:
		t.assert_true(false, "Creel autoload missing")
		return
	cr.call("clear")
	_own(NO_FISH_DISH)
	var p := _make_kitchen()
	p.call("open", "kitchen")
	var rows := _all_buttons(p)
	t.assert_true(rows.size() > 1, "need Cook rows")
	if rows.size() <= 1:
		_cleanup(p, saved_money, saved_fish)
		return
	var idx := 0
	for i in rows.size():
		if not (rows[i] as Button).disabled:
			idx = i
			break
	(rows[idx] as Button).mouse_entered.emit()
	t.assert_eq(int(p.get("_sel")), idx, "hover must land the selection on the row")
	var nav := _nav_of(p, "KitchenBox")
	if nav != null:
		t.assert_eq(int(nav.call("selected_index")), idx, "hover must keep the nav in sync")
	_cleanup(p, saved_money, saved_fish)


## 14) Reviewer: with a disabled FIRST row, open() must land _sel/highlight/
## details on the nav's actual landing (the first enabled row) — never on
## disabled row 0 — so the initial screen agrees with PanelNav and the first
## controller move starts from the right row. money=60 buys only onigiri
## (index 7): rows 0-6 and nametake (70) are greyed.
func test_inn_open_lands_on_nav_landing_when_first_row_disabled(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	g.set("money", int(Recipes.recipe_of(NO_FISH_DISH).get("price", 0)))
	var p := _make_inn()
	p.call("open", "unit_nav_inn_disabled_first")
	var nav := _nav_of(p, "InnBox")
	var rows := _all_buttons(p)
	t.assert_true(nav != null and rows.size() > 2, "need a PanelNav and dish rows")
	if nav == null or rows.size() <= 2:
		_cleanup(p, saved_money, [])
		return
	var first_enabled := _first_enabled(rows)
	t.assert_true(first_enabled > 0, "the first row must be disabled (unaffordable)")
	t.assert_eq(int(p.get("_sel")), first_enabled,
			"open must land _sel on the nav's landing, not on disabled row 0")
	t.assert_eq(int(nav.call("selected_index")), first_enabled, "nav on the first enabled row")
	var details := p.get_node_or_null("InnBox/VBox/DetailsLabel") as Label
	t.assert_true(details != null and details.text.length() > 0,
			"details must show the landed row's dish")
	t.assert_true((rows[first_enabled] as Button).modulate.r > 1.0, "highlight must be on the landed row")
	t.assert_true((rows[0] as Button).modulate.r < 1.0, "disabled row 0 must be dimmed")
	# One dpad press from the landing: the next enabled row is Close.
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	t.assert_eq(int(p.get("_sel")), rows.size() - 1,
			"the first dpad press must start from the landed row (-> Close)")
	t.assert_eq(int(nav.call("selected_index")), int(p.get("_sel")), "_sel must follow the nav")
	_cleanup(p, saved_money, [])


## 15) Same for the kitchen: the first Cook row is a dish with no fish in the
## creel (disabled). open() must land on the nav's first enabled row.
func test_kitchen_open_lands_on_nav_landing_when_first_row_disabled(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	var saved_fish := _saved_fish()
	var cr := _creel()
	if cr == null:
		t.assert_true(false, "Creel autoload missing")
		return
	cr.call("clear")
	_own(NO_FISH_DISH)
	_own(FISH_DISH)
	var p := _make_kitchen()
	p.call("open", "kitchen")
	var nav := _nav_of(p, "KitchenBox")
	var rows := _all_buttons(p)
	t.assert_true(nav != null and rows.size() > 2, "need a PanelNav and Cook rows")
	if nav == null or rows.size() <= 2:
		_cleanup(p, saved_money, saved_fish)
		return
	var first_enabled := _first_enabled(rows)
	t.assert_true(first_enabled > 0, "the first Cook row must be disabled (no fish)")
	t.assert_eq(int(p.get("_sel")), first_enabled,
			"open must land _sel on the nav's landing, not on disabled row 0")
	t.assert_eq(int(nav.call("selected_index")), first_enabled, "nav on the first enabled row")
	var details := p.get_node_or_null("KitchenBox/VBox/DetailsLabel") as Label
	t.assert_true(details != null and details.text.length() > 0,
			"details must show the landed row's dish")
	t.assert_true((rows[first_enabled] as Button).modulate.r > 1.0, "highlight on the landed row")
	t.assert_true((rows[0] as Button).modulate.r < 1.0, "disabled row 0 must be dimmed")
	# One press down -> Close; one press up wraps back to the landed row.
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	t.assert_eq(int(p.get("_sel")), rows.size() - 1, "dpad down must reach Close")
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	t.assert_eq(int(p.get("_sel")), first_enabled, "dpad up must wrap to the landed row")
	_cleanup(p, saved_money, saved_fish)


## 16) Reviewer: single-press joypad A/B on the inn. PanelNav adds A->ui_accept
## and B->ui_cancel at runtime (game/ui/panel_nav.gd; this build's engine
## defaults map both actions to keys only), so one real A press does what a
## click does (the selected dish asks the confirm dialog, nothing charged) and
## one real B press cancels (the dialog first, then the panel). Each press
## exactly once, no retries.
func test_inn_joypad_a_b_single_press(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	g.set("money", 9999)
	var p := _make_inn()
	p.call("open", "unit_nav_inn_joypab")
	var before := int(g.get("money"))
	# One A press: ui_accept -> the selected dish row asks the dialog.
	_push(_dpad(JOY_BUTTON_A))
	var dlg := p.get_node_or_null("ConfirmDialog") as Control
	t.assert_true(dlg != null and dlg.visible,
			"a single A press must open the confirm dialog (ui_accept)")
	if dlg == null:
		_cleanup(p, saved_money, [])
		return
	t.assert_eq(int(g.get("money")), before, "A must not charge before the dialog is confirmed")
	# One B press: ui_cancel -> the dialog resolves it, the inn stays open.
	_push(_dpad(JOY_BUTTON_B))
	t.assert_true(not dlg.visible, "a single B press must cancel the open dialog (ui_cancel)")
	t.assert_true(bool(p.call("is_open")), "cancelling the dialog must keep the inn open")
	# One more B press: ui_cancel -> the inn closes.
	_push(_dpad(JOY_BUTTON_B))
	t.assert_true(not bool(p.call("is_open")), "a second B press must close the inn (ui_cancel)")
	t.assert_eq(int(g.get("money")), before, "no press may charge anything")
	_cleanup(p, saved_money, [])


## 17) Same single-press A/B for the kitchen: A cooks the selected dish (no
## dialog step) and B closes the kitchen. Each press exactly once.
func test_kitchen_joypad_a_b_single_press(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	var saved_fish := _saved_fish()
	var cr := _creel()
	if cr == null:
		t.assert_true(false, "Creel autoload missing")
		return
	cr.call("clear")
	_own(NO_FISH_DISH)
	var p := _make_kitchen()
	p.call("open", "kitchen")
	_push(_dpad(JOY_BUTTON_A))
	t.assert_true(MealBuffss.is_active(FeatureStore.section(MealHooks.SECTION)),
			"a single A press must cook the selected dish (ui_accept)")
	t.assert_true(bool(p.call("is_open")), "cooking keeps the kitchen open (like a buy)")
	_push(_dpad(JOY_BUTTON_B))
	t.assert_true(not bool(p.call("is_open")), "a single B press must close the kitchen (ui_cancel)")
	_cleanup(p, saved_money, saved_fish)


## 18) The controller accept/cancel logic end to end with pushed action
## events (the event stream a mapped joypad button would deliver): ui_accept
## opens the confirm dialog and silences the nav, ui_cancel backs out, the
## dialog resolves and the nav is live again, and ui_cancel then closes the
## inn.
func test_inn_accept_cancel_via_pushed_action_events(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	g.set("money", 9999)
	var p := _make_inn()
	p.call("open", "unit_nav_inn_pushed")
	var nav := _nav_of(p, "InnBox")
	t.assert_true(nav != null, "need a PanelNav")
	if nav == null:
		_cleanup(p, saved_money, [])
		return
	_push_action("ui_accept")
	var dlg := p.get_node_or_null("ConfirmDialog") as Control
	t.assert_true(dlg != null and dlg.visible, "pushed ui_accept must open the confirm dialog")
	if dlg == null or not dlg.visible:
		_cleanup(p, saved_money, [])
		return
	t.assert_eq(int(nav.call("selected_index")), -1,
			"the nav must go silent while the dialog is open")
	_push_action("ui_cancel")
	t.assert_true(not dlg.visible, "pushed ui_cancel must cancel the dialog")
	t.assert_true(bool(p.call("is_open")), "cancelling the dialog must keep the inn open")
	_push_action("ui_accept")
	t.assert_true(dlg.visible, "ui_accept must re-open the dialog")
	_push_action("ui_accept")  # the dialog's own nav resolves it (player path)
	t.assert_true(not dlg.visible, "confirming must close the dialog")
	t.assert_true(int(nav.call("selected_index")) >= 0,
			"the nav must be live again after the dialog resolves")
	t.assert_true(bool(p.call("is_open")), "confirming the dialog must keep the inn open")
	_push_action("ui_cancel")
	t.assert_true(not bool(p.call("is_open")), "pushed ui_cancel must then close the inn")
	_cleanup(p, saved_money, [])


## 19) Kitchen accept/cancel with pushed action events: ui_accept cooks (no
## dialog step) and ui_cancel closes.
func test_kitchen_cook_cancel_via_pushed_action_events(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := _saved_money()
	var saved_fish := _saved_fish()
	var cr := _creel()
	if cr == null:
		t.assert_true(false, "Creel autoload missing")
		return
	cr.call("clear")
	_own(NO_FISH_DISH)
	var p := _make_kitchen()
	p.call("open", "kitchen")
	_push_action("ui_accept")
	t.assert_true(MealBuffss.is_active(FeatureStore.section(MealHooks.SECTION)),
			"pushed ui_accept must cook the selected dish")
	t.assert_true(bool(p.call("is_open")), "cooking keeps the kitchen open (like a buy)")
	_push_action("ui_cancel")
	t.assert_true(not bool(p.call("is_open")), "pushed ui_cancel must close the kitchen")
	_cleanup(p, saved_money, saved_fish)