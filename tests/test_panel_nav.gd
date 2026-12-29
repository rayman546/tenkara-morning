extends RefCounted
# Panel-nav tests (job "panel-nav"): game/ui/panel_nav.gd gives a list of
# buttons a highlighted selection driven by the built-in ui_up, ui_down,
# ui_accept and ui_cancel actions (they already include the joypad; the job
# adds no input actions). Disabled rows are skipped when moving, and the
# selection survives the list being rebuilt. The helper is applied to
# game/ui/confirm_dialog so Buy/Cancel work from a controller. New APIs are
# reached dynamically so a missing method FAILS instead of raising a script
# error (test_confirm_buy pattern).


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


## Load the helper script; FAILS (never raises) when it is missing.
func _nav_script(t) -> GDScript:
	var scr = load("res://game/ui/panel_nav.gd")
	t.assert_true(scr != null and scr is GDScript, "res://game/ui/panel_nav.gd must exist")
	return scr if scr is GDScript else null


## Mount a bare PanelNav under the root; caller frees.
func _make_nav(t) -> Control:
	var scr := _nav_script(t)
	if scr == null:
		return null
	var nav = scr.new()
	t.assert_true(nav is Control, "PanelNav must extend Control (input rides _unhandled_input)")
	if not (nav is Control):
		return null
	_root().add_child(nav as Control)
	return nav as Control


func _drop(nav: Control) -> void:
	if nav != null and nav.get_parent() != null:
		nav.get_parent().remove_child(nav)
		nav.free()


## n plain buttons (all enabled unless the index list says otherwise).
func _buttons(t, count: int, disabled: Array = []) -> Array[Button]:
	var out: Array[Button] = []
	for i in range(count):
		var b := Button.new()
		b.text = "row %d" % i
		if disabled.has(i):
			b.disabled = true
		out.append(b)
	return out


## Drive one ui_* action into a node's real _unhandled_input.
func _dispatch(node: Node, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	node.call("_unhandled_input", ev)


## 1) bind() selects the first enabled row and highlights it (brighter than
## the dimmed rows — the panel's modulate-only highlight idiom).
func test_bind_selects_first_enabled_and_highlights(t) -> void:
	var nav := _make_nav(t)
	if nav == null:
		return
	var rows := _buttons(t, 3, [0])  # row 0 disabled
	nav.call("bind", rows)
	var sel = nav.call("selected")
	t.assert_true(sel != null and sel == rows[1],
			"bind must select the first enabled row (row 0 is disabled)")
	var sel_bright: float = (rows[1] as Button).modulate.r
	for i in range(3):
		if i != 1:
			t.assert_true((rows[i] as Button).modulate.r < sel_bright,
					"non-selected row %d must be dimmer than the selection" % i)
	_drop(nav)


## 2) Moving skips disabled rows and wraps at both ends.
func test_move_skips_disabled_and_wraps(t) -> void:
	var nav := _make_nav(t)
	if nav == null:
		return
	var rows := _buttons(t, 3, [0])  # row 0 disabled
	nav.call("bind", rows)
	nav.call("move_down")
	t.assert_true(nav.call("selected") == rows[2], "move_down from row 1 lands on row 2")
	nav.call("move_down")
	t.assert_true(nav.call("selected") == rows[1],
			"move_down past the last row wraps and skips the disabled row")
	nav.call("move_up")
	t.assert_true(nav.call("selected") == rows[2],
			"move_up past the first row wraps and skips the disabled row")
	nav.call("move_up")
	t.assert_true(nav.call("selected") == rows[1], "move_up lands back on row 1")
	_drop(nav)


## 3) The selection survives a rebuild: the same button object wins when it
## is in the new list, otherwise the kept index is reused.
func test_selection_survives_rebuild(t) -> void:
	var nav := _make_nav(t)
	if nav == null:
		return
	var rows := _buttons(t, 3)
	nav.call("bind", rows)
	nav.call("select", 2)
	t.assert_true(nav.call("selected") == rows[2], "select(2) puts the selection on row 2")
	# Rebuild with the same object moved to another index: identity wins.
	nav.call("bind", [rows[2], rows[0], rows[1]])
	t.assert_true(nav.call("selected") == rows[2],
			"a rebuild must keep the selection on the same button object")
	# Rebuild with brand-new buttons: the kept index (0, where the identity
	# rebuild left the selection) is reused.
	var fresh := _buttons(t, 3)
	nav.call("bind", fresh)
	t.assert_true(nav.call("selected") == fresh[0],
			"a rebuild without the old rows must reuse the kept index")
	_drop(nav)


## 4) ui_up / ui_down move the selection and ui_accept / ui_cancel emit the
## helper's signals through the real _unhandled_input path.
func test_ui_actions_move_and_emit(t) -> void:
	var nav := _make_nav(t)
	if nav == null:
		return
	var rows := _buttons(t, 3)
	nav.call("bind", rows)
	var got_accepted: Array[int] = []
	var got_cancelled: Array[int] = []
	nav.accepted.connect(func(i: int) -> void: got_accepted.append(i))
	nav.cancelled.connect(func() -> void: got_cancelled.append(1))
	_dispatch(nav, "ui_down")
	t.assert_true(nav.call("selected") == rows[1], "ui_down moves the selection down")
	_dispatch(nav, "ui_up")
	t.assert_true(nav.call("selected") == rows[0], "ui_up moves the selection up")
	_dispatch(nav, "ui_accept")
	t.assert_eq(got_accepted.size(), 1, "ui_accept must emit accepted() once")
	t.assert_true(got_accepted.is_empty() or got_accepted[0] == 0,
			"accepted() must carry the selected row's index")
	_dispatch(nav, "ui_cancel")
	t.assert_eq(got_cancelled.size(), 1, "ui_cancel must emit cancelled() once")
	_drop(nav)


## 5) confirm_dialog rides the helper: Buy is the default selection, ui_down
## moves to Cancel (then ui_accept cancels), ask() resets to Buy (then
## ui_accept confirms) and ui_cancel on the dialog always cancels.
func test_confirm_dialog_controller_flow(t) -> void:
	var scene = load("res://game/ui/confirm_dialog.tscn")
	t.assert_true(scene != null, "confirm_dialog.tscn must load")
	if scene == null:
		return
	var dlg := scene.instantiate() as PanelContainer
	_root().add_child(dlg)
	var nav := dlg.get_node_or_null("PanelNav") as Control
	t.assert_true(nav != null, "the dialog must carry a PanelNav child")
	var buy_btn := dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button
	var cancel_btn := dlg.get_node_or_null("VBox/Buttons/CancelButton") as Button
	t.assert_true(buy_btn != null and cancel_btn != null, "the dialog needs its two buttons")
	if nav == null or buy_btn == null or cancel_btn == null:
		_root().remove_child(dlg)
		dlg.free()
		return
	var confirmed: Array[int] = []
	var cancelled: Array[int] = []
	dlg.confirmed.connect(func() -> void: confirmed.append(1))
	dlg.cancelled.connect(func() -> void: cancelled.append(1))
	dlg.call("ask", "Buy a rod?", Callable())
	t.assert_true(nav.call("selected") == buy_btn, "the dialog must default to Buy")
	_dispatch(nav, "ui_down")
	t.assert_true(nav.call("selected") == cancel_btn, "ui_down must move the dialog to Cancel")
	_dispatch(dlg, "ui_accept")
	t.assert_true(not bool(dlg.visible), "ui_accept on Cancel must resolve the dialog")
	t.assert_eq(cancelled.size(), 1, "resolving on Cancel must emit cancelled()")
	t.assert_eq(confirmed.size(), 0, "resolving on Cancel must not emit confirmed()")
	dlg.call("ask", "Buy a rod?", Callable())
	t.assert_true(nav.call("selected") == buy_btn, "ask() must reset the selection to Buy")
	_dispatch(dlg, "ui_accept")
	t.assert_true(not bool(dlg.visible), "ui_accept on Buy must resolve the dialog")
	t.assert_eq(confirmed.size(), 1, "resolving on Buy must emit confirmed()")
	dlg.call("ask", "Buy a rod?", Callable())
	_dispatch(dlg, "ui_cancel")
	t.assert_true(not bool(dlg.visible), "ui_cancel must resolve the dialog")
	t.assert_eq(cancelled.size(), 2, "ui_cancel must emit cancelled()")
	_root().remove_child(dlg)
	dlg.free()