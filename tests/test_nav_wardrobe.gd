extends RefCounted
# Controller-support tests (job "nav-wardrobe"): the wardrobe screen must be
# usable from a gamepad. Selection rides game/ui/panel_nav.gd (PanelNav): the
# built-in ui_up/ui_down actions (joypad d-pad + stick by engine default) move
# the visible selection and scroll the piece list to keep it in view,
# ui_accept does what a click does (equips the selected owned piece),
# ui_cancel closes the panel. The wardrobe never buys, so no confirm dialog
# is involved.
#
# Every input here is a real event pushed through the viewport
# (Viewport.push_input): joypad InputEventJoypadButton for d-pad movement AND
# for accept/cancel (A/B). This Godot build maps ui_accept/ui_cancel to keys
# only, and game/ui/panel_nav.gd adds A->ui_accept and B->ui_cancel at runtime
# (idempotent InputMap.action_add_event), so the single-press A/B tests prove
# a real InputEventJoypadButton accepts/cancels. Mouse behaviour is unchanged:
# hover still lands the selection on the entered row. The old programmatic
# API (move_selection/selected_button/activate_selection/_sel) keeps working
# for keybot and older tests.
#
# Every d-pad test pushes each press EXACTLY ONCE and asserts that single
# press moved the selection — a retry loop would mask a swallowed press.
# Isolation: the tests snapshot and restore the FeatureStore (the outfits
# section they equip through) and drop their panel, so no state leaks into
# later tests in full-suite order.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Outfits := preload("res://game/scripts/features/outfits.gd")

const PANEL_SCENE := "res://game/ui/wardrobe_panel.tscn"

## data/outfits.json piece order (index -> id): row 0 hat_straw_t1 ... row 9
## pants_river_t2, then CloseButton at the end of all_buttons().
const P_STRAW := "hat_straw_t1"
const P_COPPER := "hat_copper_t2"
const P_VEST := "vest_linen_t1"
const P_SHIRT := "shirt_cotton_t1"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _viewport() -> Viewport:
	return _root().get_viewport()


func _push(event: InputEvent) -> void:
	_viewport().push_input(event)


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


## FeatureStore snapshot guard: equipping leaks into the shared "outfits"
## section, so every test restores the full store around its work.
func _snap() -> Dictionary:
	return {"store": FeatureStore.to_dict()}


func _restore(snap: Dictionary) -> void:
	FeatureStore.from_dict(snap.get("store", {}) as Dictionary)


## Fresh panel instance attached to the tree, outfits section seeded to the
## given owned pieces (test_wardrobe pattern).
func _make_panel(t, owned: Array) -> CanvasLayer:
	var scene := load(PANEL_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % PANEL_SCENE)
	if scene == null:
		return null
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	FeatureStore.clear()
	var st := FeatureStore.section("outfits")
	st["owned_outfits"] = owned
	return panel


func _drop(panel: CanvasLayer) -> void:
	if panel != null and panel.get_parent() != null:
		panel.get_parent().remove_child(panel)
		panel.free()


## The piece rows in list order (CloseButton excluded).
func _piece_rows(panel: CanvasLayer) -> Array:
	var list := panel.get_node_or_null(
			"WardrobeBox/VBox/PieceScroll/PieceList") as Node
	var out: Array = []
	if list != null:
		for ch in list.get_children():
			if ch is Button:
				out.append(ch)
	return out


## All buttons of the panel in keyboard order (piece rows, then Close).
func _all_buttons(panel: CanvasLayer) -> Array:
	return panel.call("all_buttons") as Array


func _nav_of(panel: CanvasLayer) -> Control:
	return panel.get_node_or_null("WardrobeBox/PanelNav") as Control


## Stands in for AreaBase (the wardrobe's area parent): ancestors see input
## only after the panel's whole subtree, and AreaBase opens its pause menu on
## the "pause" action (Esc). It also watches ui_cancel itself, so a cancel
## press that leaks past the panel is caught even where it is not "pause".
class _AreaSentinel extends Control:
	var pauses := 0
	var cancels := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("pause"):
			pauses += 1
		if event.is_action_pressed("ui_cancel"):
			cancels += 1


static func _refresh_autowrap_min(node: Node) -> void:
	if node is Label and (node as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		node.call("update_minimum_size")
	for c in node.get_children():
		_refresh_autowrap_min(c)


## Force a real layout pass at the given window size so the ScrollContainer
## has a viewport to scroll (test_ui_fit pattern): set the size, propagate
## sort-children notifications + a 1px nudge.
func _settle(p: Node, size: Vector2i) -> void:
	var win := _root() as Window
	var s: Vector2i = win.size
	win.size = size
	for _i in range(4):
		p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		_refresh_autowrap_min(p)
	win.size = size + Vector2i(1, 1)
	win.size = size
	p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	_refresh_autowrap_min(p)
	p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	win.size = s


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


## 1) The wardrobe panel owns a PanelNav bound to its buttons (the helper is
## the selection owner, not a private index): with row 0 unowned (disabled)
## it selects the first wearable row on open.
func test_wardrobe_owns_panel_nav_bound_to_rows(t) -> void:
	var snap := _snap()
	var panel := _make_panel(t, [P_COPPER])
	if panel == null:
		_restore(snap)
		return
	panel.call("open", "wardrobe")
	var nav := _nav_of(panel)
	var rows := _all_buttons(panel)
	t.assert_true(nav != null, "the wardrobe must own a PanelNav child")
	t.assert_true(rows.size() > 2, "need piece rows plus Close")
	if nav == null or rows.size() <= 2:
		_drop(panel)
		_restore(snap)
		return
	t.assert_true(nav.has_method("bind") and nav.has_method("selected"),
			"the wardrobe's nav must be a game/ui/panel_nav.gd PanelNav")
	var first_enabled := _first_enabled(rows)
	t.assert_true(first_enabled > 0, "row 0 must be disabled (unowned)")
	t.assert_eq(int(nav.call("selected_index")), first_enabled,
			"PanelNav must select the first wearable row on open")
	t.assert_eq(int(panel.get("_sel")), first_enabled,
			"_sel must agree with the nav's landing")
	t.assert_true((rows[first_enabled] as Button).modulate.r > 1.0,
			"the landed row must be highlighted")
	_drop(panel)
	_restore(snap)


## 2) Joypad d-pad down/up moves the selection through the real action map
## (InputEventJoypadButton pushed through the viewport, not a key), skipping
## unowned (disabled) rows and wrapping at the ends; the highlight follows.
## Each press is pushed exactly once and the assertion proves that single
## press moved the selection — no retry can mask a swallowed press.
func test_wardrobe_joypad_dpad_moves_selection(t) -> void:
	var snap := _snap()
	var panel := _make_panel(t, [P_COPPER, P_VEST, P_SHIRT])
	if panel == null:
		_restore(snap)
		return
	panel.call("open", "wardrobe")
	var nav := _nav_of(panel)
	var rows := _all_buttons(panel)
	t.assert_true(nav != null and rows.size() > 3, "need a PanelNav and rows")
	if nav == null or rows.size() <= 3:
		_drop(panel)
		_restore(snap)
		return
	var sel0: int = int(panel.get("_sel"))
	t.assert_eq(sel0, 1, "open must land on the first owned row (index 1)")
	# One down press: nearest enabled row below (vest, index 3 — the unowned
	# rows between are skipped).
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	var sel1: int = int(panel.get("_sel"))
	t.assert_eq(sel1, 3, "dpad down must move to the next wearable row (skipping unowned)")
	t.assert_eq(int(nav.call("selected_index")), sel1, "PanelNav selection must follow _sel")
	t.assert_true((rows[sel1] as Button).modulate.r > (rows[sel0] as Button).modulate.r,
			"the selected row must be brighter than the others")
	# One up press steps back to the row just left.
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	t.assert_eq(int(panel.get("_sel")), sel0, "dpad up must move the selection back")
	# Up from the first owned row wraps to the last enabled row (Close).
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	t.assert_eq(int(panel.get("_sel")), rows.size() - 1,
			"dpad up from the first row must wrap to the last enabled row (Close)")
	t.assert_eq(int(nav.call("selected_index")), rows.size() - 1,
			"the wrapped selection must stay in sync with PanelNav")
	_drop(panel)
	_restore(snap)


## 3) Selection survives the piece list being rebuilt (refresh()): ONE
## d-pad press right after the rebuild moves the selection onto a NEW row
## object and _sel follows where the nav lands — the single press is the
## proof (no retry), so a dropped or lost post-rebuild selection fails here.
func test_wardrobe_selection_survives_rebuild_then_dpad(t) -> void:
	var snap := _snap()
	var panel := _make_panel(t, [P_COPPER, P_VEST])
	if panel == null:
		_restore(snap)
		return
	panel.call("open", "wardrobe")
	var nav := _nav_of(panel)
	var rows := _all_buttons(panel)
	t.assert_true(nav != null and rows.size() > 3, "need a PanelNav and rows")
	if nav == null or rows.size() <= 3:
		_drop(panel)
		_restore(snap)
		return
	_push(_dpad(JOY_BUTTON_DPAD_DOWN))
	var sel_before: int = int(panel.get("_sel"))
	t.assert_true(sel_before > 1, "dpad down must move off the first row")
	# Rebuild the rows (new row Button objects replace the old ones).
	panel.call("refresh")
	var rows2 := _all_buttons(panel)
	t.assert_eq(rows2.size(), rows.size(), "the rebuild must keep the same row count")
	# One press, pushed once: it must step back to the nearest enabled row.
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	var sel_after: int = int(panel.get("_sel"))
	var expect_up := _step_target(rows2, sel_before, -1)
	t.assert_eq(sel_after, expect_up,
			"ui_up after the rebuild must step back to the nearest enabled row (was %d, now %d)" % [sel_before, sel_after])
	t.assert_eq(int(nav.call("selected_index")), sel_after,
			"_sel must follow PanelNav after the rebuild")
	t.assert_true(not (rows2[sel_after] as Button).disabled,
			"the landed row after the rebuild must be wearable")
	_drop(panel)
	_restore(snap)


## 4) ui_accept (a real joypad A press) on the selection does what a click
## does: the selected owned piece is worn, the panel stays open, money and
## ownership are untouched (the wardrobe never buys). One press, no retry.
func test_wardrobe_joypad_a_equips_selected_piece(t) -> void:
	var snap := _snap()
	var panel := _make_panel(t, [P_COPPER])
	if panel == null:
		_restore(snap)
		return
	panel.call("open", "wardrobe")
	t.assert_true(bool(panel.call("is_open")), "the wardrobe must be open")
	var nav0 := _nav_of(panel)
	t.assert_true(nav0 != null, "the wardrobe must own a PanelNav child")
	if nav0 == null:
		_drop(panel)
		_restore(snap)
		return
	var st := FeatureStore.section("outfits")
	var money_before: int = int(st.get("money", 0))
	_push(_dpad(JOY_BUTTON_A))
	t.assert_eq(str(Outfits.equipped(FeatureStore.section("outfits")).get("hat", "")),
			P_COPPER, "a single A press must equip the selected owned piece (ui_accept)")
	t.assert_true(bool(panel.call("is_open")), "equipping keeps the wardrobe open (like a click)")
	t.assert_eq(int(FeatureStore.section("outfits").get("money", 0)), money_before,
			"the wardrobe never touches money")
	t.assert_eq((FeatureStore.section("outfits").get("owned_outfits", []) as Array).size(), 1,
			"ownership untouched")
	# The worn row is now disabled: the nav must have skipped past it or
	# kept a valid selection (the rebuild rebinds the rows).
	var nav := _nav_of(panel)
	t.assert_eq(int(nav.call("selected_index")), int(panel.get("_sel")),
			"_sel must follow the nav after the equip rebuild")
	_drop(panel)
	_restore(snap)


## 5) ui_cancel consumption, proved with a sentinel that watches BOTH pause
## and ui_cancel: one real B press (and one real Esc press, each with the
## panel open) closes the wardrobe and neither cancel press reaches the
## ancestor (the panel consumes them — a leaked B/Esc would fall through to
## AreaBase's pause). The control: with the wardrobe closed, Esc is NOT
## consumed and reaches the area. Each press exactly once, no retries.
func test_wardrobe_joypad_b_closes_and_consumed(t) -> void:
	var snap := _snap()
	var sentinel := _AreaSentinel.new()
	_root().add_child(sentinel)
	var scene := load(PANEL_SCENE) as PackedScene
	if scene == null:
		_root().remove_child(sentinel)
		sentinel.free()
		_restore(snap)
		return
	var panel := scene.instantiate() as CanvasLayer
	sentinel.add_child(panel)
	FeatureStore.clear()
	FeatureStore.section("outfits")["owned_outfits"] = [P_COPPER]
	# One B press: closes, and the cancel never reaches the sentinel.
	panel.call("open", "wardrobe")
	t.assert_true(bool(panel.call("is_open")), "the wardrobe must be open")
	_push(_dpad(JOY_BUTTON_B))
	t.assert_true(not bool(panel.call("is_open")), "a single B press must close the wardrobe (ui_cancel)")
	t.assert_eq(sentinel.cancels, 0, "the consumed B press must never reach the ancestor's ui_cancel")
	t.assert_eq(sentinel.pauses, 0, "the B press must never open the area's pause menu")
	# One Esc press with the panel open: closes, cancel still consumed.
	panel.call("open", "wardrobe")
	_push(_key(KEY_ESCAPE))
	t.assert_true(not bool(panel.call("is_open")), "Esc with the panel open must close it (ui_cancel)")
	t.assert_eq(sentinel.cancels, 0, "the consumed Esc must never reach the ancestor's ui_cancel")
	t.assert_eq(sentinel.pauses, 0, "the consumed Esc must never open the area's pause menu")
	# Control: with the wardrobe closed, Esc is NOT consumed and reaches the
	# area (the pipeline works — the zeros above are real, not a dead branch).
	_push(_key(KEY_ESCAPE))
	t.assert_eq(sentinel.pauses, 1, "with the wardrobe closed, Esc must reach the area")
	sentinel.remove_child(panel)
	panel.free()
	_root().remove_child(sentinel)
	sentinel.free()
	_restore(snap)


## 6) Escape (a real key) closes the wardrobe too — the keyboard half of the
## same contract; one press, asserted once.
func test_wardrobe_cancel_closes(t) -> void:
	var snap := _snap()
	var panel := _make_panel(t, [P_COPPER])
	if panel == null:
		_restore(snap)
		return
	panel.call("open", "wardrobe")
	t.assert_true(bool(panel.call("is_open")), "the wardrobe must be open")
	_push(_key(KEY_ESCAPE))
	t.assert_true(not bool(panel.call("is_open")), "ui_cancel must close the wardrobe")
	_drop(panel)
	_restore(snap)


## 7) Mouse behaviour is unchanged: hovering a row lands the selection on it
## (and keeps the nav in sync), and hovering a DISABLED (locked) row keeps the
## selection on that row — the old mouse behaviour: the selection never skips
## to another enabled row because of a hover.
func test_wardrobe_mouse_hover_still_selects(t) -> void:
	var snap := _snap()
	var panel := _make_panel(t, [P_COPPER, P_VEST])
	if panel == null:
		_restore(snap)
		return
	panel.call("open", "wardrobe")
	var rows := _piece_rows(panel)
	t.assert_true(rows.size() > 1, "need piece rows")
	if rows.size() <= 1:
		_drop(panel)
		_restore(snap)
		return
	var idx := -1
	for i in rows.size():
		if not (rows[i] as Button).disabled:
			idx = i
			break
	t.assert_true(idx >= 0, "the list must carry a wearable row")
	if idx >= 0:
		(rows[idx] as Button).mouse_entered.emit()
		t.assert_eq(int(panel.get("_sel")), idx, "hover must land the selection on the row")
		var nav := _nav_of(panel)
		if nav != null:
			t.assert_eq(int(nav.call("selected_index")), idx, "hover must keep the nav in sync")
	# Old mouse behaviour preserved: hovering a disabled (locked) row lands the
	# selection on THAT row — it must not skip to another enabled row (and must
	# not jump to Close).
	var locked := 0
	t.assert_true((rows[locked] as Button).disabled, "row 0 must be disabled (unowned)")
	(rows[locked] as Button).mouse_entered.emit()
	t.assert_eq(int(panel.get("_sel")), locked,
			"hovering a locked row must keep the selection on it (old mouse behaviour)")
	_drop(panel)
	_restore(snap)


## 8) Real joypad d-pad presses scroll the overflowing piece list into view:
## the rows are forced tall enough to overflow and the last piece row is made
## wearable, then each step is ONE real JOY_BUTTON_DPAD_DOWN press (no retry):
## every single press must move the selection, and once the selection is below
## the fold the ScrollContainer must have actually scrolled (offset > 0). The
## second half resets the offset and drives ONE real d-pad UP press (a real
## move, not a no-op move_selection(0)) — the scroll must engage again.
## (A call-count spy on ensure_control_visible is not possible: GDScript
## cannot override the native method — the engine dispatches it.)
func test_wardrobe_selection_scrolls_into_view(t) -> void:
	var snap := _snap()
	var panel := _make_panel(t, [P_COPPER, P_VEST, P_SHIRT])
	if panel == null:
		_restore(snap)
		return
	panel.call("open", "wardrobe")
	var scroll := panel.get_node_or_null(
			"WardrobeBox/VBox/PieceScroll") as ScrollContainer
	var rows := _all_buttons(panel)
	var nav := _nav_of(panel)
	t.assert_true(scroll != null and nav != null and rows.size() > 3, "need a scroll, a PanelNav and rows")
	if scroll == null or nav == null or rows.size() <= 3:
		_drop(panel)
		_restore(snap)
		return
	# Force the last piece row wearable and every row tall enough that the
	# list overflows the scroll viewport (row 8 is then below the fold).
	for raw in rows:
		var btn := raw as Button
		btn.custom_minimum_size = Vector2(0, 120)
	(rows[8] as Button).disabled = false
	_settle(panel, Vector2i(800, 600))
	scroll.scroll_vertical = 0
	# Step down with ONE real press per step until the selection reaches the
	# off-screen row: each press must have moved it (no retry, no re-send).
	var prev: int = int(panel.get("_sel"))
	t.assert_true(prev != 8, "open must not already sit on the off-screen row")
	var presses := 0
	while int(panel.get("_sel")) < 8 and presses < 6:
		_push(_dpad(JOY_BUTTON_DPAD_DOWN))
		presses += 1
		var cur := int(panel.get("_sel"))
		t.assert_true(cur != prev, "d-pad press %d must move the selection" % presses)
		prev = cur
	t.assert_eq(int(panel.get("_sel")), 8,
			"real d-pad presses (one per step) must reach the last piece row")
	t.assert_eq(int(nav.call("selected_index")), 8,
			"PanelNav must be the source of truth after the presses")
	t.assert_true((rows[8] as Button).modulate.r > 1.0,
			"the off-screen selected row must be highlighted")
	t.assert_true(scroll.scroll_vertical > 0,
			"real d-pad presses must scroll the list into view (offset %d)" % scroll.scroll_vertical)
	# Second half: from a zero offset, ONE real d-pad UP press (a real move
	# back to the nearest enabled row above, index 6 (shirt)) must scroll again — if
	# ensure_control_visible were removed from the panel's highlight path, this
	# stays 0.
	scroll.scroll_vertical = 0
	_push(_dpad(JOY_BUTTON_DPAD_UP))
	var sel_up: int = int(panel.get("_sel"))
	t.assert_eq(sel_up, 6,
		"a real d-pad up press must step back to the nearest enabled row above")
	t.assert_true(scroll.scroll_vertical > 0,
			"the scroll must re-engage after a real press (offset %d)" % scroll.scroll_vertical)
	_drop(panel)
	_restore(snap)


## 9) ui_accept on the Close row does what a click does: the wardrobe closes.
## One A press on Close, asserted once.
func test_wardrobe_accept_on_close_row_closes(t) -> void:
	var snap := _snap()
	var panel := _make_panel(t, [P_COPPER])
	if panel == null:
		_restore(snap)
		return
	panel.call("open", "wardrobe")
	var rows := _all_buttons(panel)
	var close_idx := rows.size() - 1
	t.assert_true(close_idx >= 0 and not (rows[close_idx] as Button).disabled,
			"Close must be an enabled row")
	panel.call("move_selection", close_idx - int(panel.get("_sel")))
	_push(_dpad(JOY_BUTTON_A))
	t.assert_true(not bool(panel.call("is_open")),
			"A on the Close row must close the wardrobe (ui_accept does what a click does)")
	_drop(panel)
	_restore(snap)