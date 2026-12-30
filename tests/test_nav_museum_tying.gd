extends RefCounted
# Controller-support tests (job nav-museum-tying): game/ui/museum_panel.gd and
# game/ui/tying_panel.gd must ride game/ui/panel_nav.gd so the built-in ui_up /
# ui_down actions move a highlighted selection (the joypad d-pad and stick reach
# them through the engine defaults; PanelNav maps joypad A/B onto ui_accept /
# ui_cancel at runtime — project.godot is off-limits), ui_accept does what a
# click does, and ui_cancel closes. Driven by REAL InputEvents through the
# viewport pipeline: joypad button events for movement AND accept/cancel (the
# job asks for real joypad presses, not only keys). Mouse behaviour must stay
# unchanged.
#
# Controller-test rule: every step pushes exactly ONE joypad event and asserts
# that single press did it — no retry, no re-send.
#
# New APIs are reached dynamically / by node lookup so a missing PanelNav FAILS
# instead of raising a script error (test_confirm_buy pattern). The PanelNav
# lives under the panel box (MuseumBox/PanelNav, TyingBox/PanelNav): a hidden
# box silences it, so a closed panel never swallows input.


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _vp() -> Viewport:
	return _root().get_viewport()


func _autoload(name: String) -> Node:
	return _root().get_node_or_null(name)


func _feature_store() -> GDScript:
	var s: GDScript = load("res://game/scripts/features/feature_store.gd")
	return s if s is GDScript else null


func _tier_species(t, tier: int) -> String:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/species.json"))
	var rows: Variant = (parsed as Dictionary).get("species", []) if parsed is Dictionary else []
	for row in (rows as Array):
		if int((row as Dictionary).get("tier", 0)) == tier:
			return str((row as Dictionary).get("id", ""))
	t.assert_true(false, "no tier %d species in data/species.json" % tier)
	return ""


# --- joypad / key events -----------------------------------------------------

## A joypad button press through the real viewport. 11 = d-pad up, 12 = d-pad
## down (ui_up/ui_down via the engine defaults); 0 = A (ui_accept) and 1 = B
## (ui_cancel) ride PanelNav's runtime InputMap mapping.
func _joy_button(t, index: int) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = index
	ev.pressed = true
	_vp().push_input(ev)


func _joy_dpad_down(t) -> void:
	_joy_button(t, JOY_BUTTON_DPAD_DOWN)


func _joy_dpad_up(t) -> void:
	_joy_button(t, JOY_BUTTON_DPAD_UP)


func _joy_a(t) -> void:
	_joy_button(t, JOY_BUTTON_A)


func _joy_b(t) -> void:
	_joy_button(t, JOY_BUTTON_B)


## A raw Esc press through the viewport (ui_cancel / pause ride the defaults).
func _key_esc(t) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_ESCAPE
	ev.keycode = KEY_ESCAPE
	ev.pressed = true
	_vp().push_input(ev)


## Stands in for AreaBase (the panel's area parent): watches cancel/pause so a
## leaked cancel press is caught (test_nav_wardrobe pattern).
class _AreaSentinel extends Control:
	var pauses := 0
	var cancels := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("pause"):
			pauses += 1
		if event.is_action_pressed("ui_cancel"):
			cancels += 1


# --- panels ------------------------------------------------------------------

func _fresh_museum(t) -> CanvasLayer:
	var scene := load("res://game/ui/museum_panel.tscn") as PackedScene
	t.assert_true(scene != null, "museum_panel.tscn must load")
	if scene == null:
		return null
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	return panel


func _fresh_tying(t) -> CanvasLayer:
	var scene := load("res://game/ui/tying_panel.tscn") as PackedScene
	t.assert_true(scene != null, "tying_panel.tscn must load")
	if scene == null:
		return null
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	return panel


func _drop(panel: CanvasLayer) -> void:
	if panel != null and panel.get_parent() != null:
		panel.get_parent().remove_child(panel)
		panel.free()


func _nav_museum(panel: CanvasLayer) -> Control:
	return panel.get_node_or_null("MuseumBox/PanelNav") as Control


func _nav_tying(panel: CanvasLayer) -> Control:
	return panel.get_node_or_null("TyingBox/PanelNav") as Control


func _creel_buttons(panel: CanvasLayer) -> Array:
	var list := panel.get_node_or_null("MuseumBox/VBox/Body/RightCol/CreelScroll/CreelList")
	var out: Array = []
	if list != null:
		for ch in list.get_children():
			if ch is Button:
				out.append(ch)
	return out


## The tying bench's buttons in keyboard order (fly rows, then Close) via the
## panel's own all_buttons().
func _tying_buttons(panel: CanvasLayer) -> Array:
	return panel.call("all_buttons") as Array


static func _refresh_autowrap_min(node: Node) -> void:
	if node is Label and (node as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		node.call("update_minimum_size")
	for c in node.get_children():
		_refresh_autowrap_min(c)


## Force a real layout pass at the given window size so the ScrollContainer
## has a viewport to scroll (test_nav_wardrobe / test_ui_fit pattern): set the
## size, propagate sort-children notifications + refresh autowrap minimums +
## a 1px nudge, then restore the saved size.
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


# 1) Museum: the joypad d-pad moves the selection (PanelNav present under the
# box, real d-pad presses, one per step).
func test_museum_joypad_moves_selection(t) -> void:
	var cr := _autoload("Creel")
	t.assert_true(cr != null, "Creel autoload must exist")
	if cr == null:
		return
	cr.clear()
	var sid := _tier_species(t, 1)
	if sid == "":
		return
	cr.add({"species_id": sid, "length_cm": 10.0})
	cr.add({"species_id": sid, "length_cm": 20.0})
	var panel := _fresh_museum(t)
	if panel == null:
		return
	var nav := _nav_museum(panel)
	t.assert_true(nav != null, "the museum panel must carry a PanelNav child under MuseumBox")
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "museum_joy_move")
	var btns := _creel_buttons(panel)
	t.assert_eq(btns.size(), 2, "two creel rows")
	if btns.size() != 2:
		_drop(panel)
		return
	_joy_dpad_down(t)  # ONE d-pad down press
	var sel = nav.call("selected")
	t.assert_true(sel == btns[1], "one joypad d-pad down must move the selection to row 1")
	t.assert_eq(int(panel.get("_sel")), 1, "_sel must follow the nav selection")
	_joy_dpad_up(t)  # ONE d-pad up press
	t.assert_true(nav.call("selected") == btns[0], "one joypad d-pad up must move back to row 0")
	panel.call("close")
	_drop(panel)
	cr.clear()
	_feature_store().call("clear")


# 2) Museum: moving keeps the selection scrolled into view (overflow list).
# Seven real d-pad presses (one per step) reach the last row; the engine's own
# scroll offset then proves the list scrolled (the global rects only refresh on
# the next frame — test_nav_wardrobe asserts the offset the same way).
func test_museum_joypad_scroll_keeps_selection_visible(t) -> void:
	var cr := _autoload("Creel")
	if cr == null:
		return
	cr.clear()
	var sid := _tier_species(t, 1)
	if sid == "":
		return
	for i in range(8):
		cr.add({"species_id": sid, "length_cm": 10.0 + float(i)})
	var panel := _fresh_museum(t)
	if panel == null:
		return
	var nav := _nav_museum(panel)
	t.assert_true(nav != null, "the museum panel must carry a PanelNav child")
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "museum_joy_scroll")
	var btns := _creel_buttons(panel)
	t.assert_true(btns.size() == 8, "eight creel rows for the overflow list")
	if btns.size() != 8:
		_drop(panel)
		return
	_settle(panel, Vector2i(800, 600))
	for i in range(7):
		_joy_dpad_down(t)  # ONE press per step
	var sel = nav.call("selected")
	t.assert_true(sel == btns[7], "seven d-pad downs reach the last row")
	var sc := panel.get_node_or_null(
			"MuseumBox/VBox/Body/RightCol/CreelScroll") as ScrollContainer
	t.assert_true(sc != null, "CreelScroll must exist")
	if sc != null:
		t.assert_true(sc.scroll_vertical > 0,
				"moving to the last row must scroll the creel list (offset %d)" % sc.scroll_vertical)
	panel.call("close")
	_drop(panel)
	cr.clear()
	_feature_store().call("clear")


# 3) Museum: ui_accept (a real joypad A press) does what a click does — the
# selected fish is donated. One press, asserted once.
func test_museum_joypad_accept_donates(t) -> void:
	var cr := _autoload("Creel")
	var g := _autoload("Game")
	if cr == null or g == null:
		return
	cr.clear()
	var sid_a := _tier_species(t, 1)
	var sid_b := _tier_species(t, 2)
	if sid_a == "" or sid_b == "":
		return
	cr.add({"species_id": sid_a, "length_cm": 18.0})
	cr.add({"species_id": sid_b, "length_cm": 22.0})
	var panel := _fresh_museum(t)
	if panel == null:
		return
	var nav := _nav_museum(panel)
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "museum_joy_accept")
	_joy_dpad_down(t)  # move to the second fish (ONE press)
	_joy_a(t)  # ui_accept via joypad A
	t.assert_eq(cr.count(), 1, "ui_accept donated the selected fish")
	var st := _feature_store().call("section", "museum_joy_accept") as Dictionary
	var by := st.get("by_species", {}) as Dictionary
	t.assert_true(by.has(sid_b), "the moved-to species was donated")
	t.assert_true(not by.has(sid_a), "the first species stayed in the creel")
	panel.call("close")
	_drop(panel)
	cr.clear()
	_feature_store().call("clear")


# 4) Museum: ui_cancel (a real joypad B press) closes. One press, asserted once.
func test_museum_joypad_cancel_closes(t) -> void:
	var cr := _autoload("Creel")
	if cr == null:
		return
	cr.clear()
	var sid := _tier_species(t, 1)
	if sid != "":
		cr.add({"species_id": sid, "length_cm": 18.0})
	var panel := _fresh_museum(t)
	if panel == null:
		return
	panel.call("open", "museum_joy_cancel")
	_joy_b(t)  # ui_cancel via joypad B
	t.assert_true(not bool(panel.call("is_open")), "a joypad B press must close the museum panel")
	panel.call("close")
	_drop(panel)
	cr.clear()
	_feature_store().call("clear")


# 5) Tying: the joypad d-pad moves the selection, skipping greyed rows. With
# insects for the first three recipes, open lands on row 0 (the first enabled
# row); ONE d-pad down lands on row 1, ONE d-pad up returns to row 0.
func test_tying_joypad_moves_selection(t) -> void:
	var g := _autoload("Game")
	if g == null:
		return
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var fs := _feature_store()
	if fs == null:
		return
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"caddis": 1, "midge": 1, "bwo": 3}
	var panel := _fresh_tying(t)
	if panel == null:
		return
	var nav := _nav_tying(panel)
	t.assert_true(nav != null, "the tying panel must carry a PanelNav child under TyingBox")
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "tying_joy_move")
	var btns := _tying_buttons(panel)
	t.assert_eq(btns.size(), 7, "six fly rows plus Close")
	if btns.size() != 7:
		_drop(panel)
		return
	t.assert_eq(int(nav.call("selected_index")), 0,
			"open must land on the first enabled recipe row")
	t.assert_eq(int(panel.get("_sel")), 0, "_sel must agree with the nav's landing")
	_joy_dpad_down(t)  # ONE press
	t.assert_eq(int(nav.call("selected_index")), 1,
			"one joypad d-pad down must move to the next enabled row")
	t.assert_eq(int(panel.get("_sel")), 1, "_sel must follow the nav selection")
	_joy_dpad_up(t)  # ONE press
	t.assert_eq(int(nav.call("selected_index")), 0,
			"one joypad d-pad up must move back to the first enabled row")
	panel.call("close")
	_drop(panel)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 5b) Tying: ONE d-pad press steps onto a greyed row — one selection model:
# the nav and _sel are the same row, and landing on an unaffordable recipe
# reports its shortfall. With only the kebari recipe affordable, open sits on
# row 0 and ONE d-pad down lands on the greyed futsuu row with _sel equal.
func test_tying_dpad_lands_on_greyed_row_and_reports(t) -> void:
	var g := _autoload("Game")
	if g == null:
		return
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var fs := _feature_store()
	if fs == null:
		return
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"caddis": 1, "midge": 1}
	var panel := _fresh_tying(t)
	if panel == null:
		return
	var nav := _nav_tying(panel)
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "tying_joy_skip")
	var btns := _tying_buttons(panel)
	t.assert_true(btns.size() == 7, "six fly rows plus Close")
	if btns.size() != 7:
		_drop(panel)
		return
	t.assert_eq(int(nav.call("selected_index")), 0, "open lands on row 0")
	t.assert_eq(int(panel.get("_sel")), 0, "_sel agrees with the nav")
	_joy_dpad_down(t)  # ONE press
	t.assert_eq(int(nav.call("selected_index")), 1,
			"one d-pad down steps one row onto the greyed row (no skipping)")
	t.assert_eq(int(panel.get("_sel")), 1, "_sel follows the nav")
	var msg := panel.get_node("TyingBox/VBox/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.begins_with("Not enough"),
			"landing on the greyed row reports its shortfall: %s" % (msg.text if msg != null else ""))
	panel.call("close")
	_drop(panel)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 5c) Tying: one selection model from open on — _sel IS the nav's selection,
# never out of step. Open highlights row 0 (the first row, greyed here: only
# fly_bwo_t1 is affordable) and the nav starts on the SAME row, so controller
# movement begins from the highlight. ONE d-pad down steps onto row 1 with
# _sel equal and the shortfall reported. ONE press.
func test_tying_open_starts_selection_on_first_row(t) -> void:
	var g := _autoload("Game")
	if g == null:
		return
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var fs := _feature_store()
	if fs == null:
		return
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"bwo": 2}  # only fly_bwo_t1 (row 2) is affordable
	var panel := _fresh_tying(t)
	if panel == null:
		return
	var nav := _nav_tying(panel)
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "tying_joy_later")
	var btns := _tying_buttons(panel)
	var bwo_idx := -1
	for i in btns.size():
		var b := btns[i] as Button
		if b != null and str(b.get_meta("fly_id", "")) == "fly_bwo_t1":
			bwo_idx = i
	t.assert_true(bwo_idx >= 0, "the bwo row exists")
	if bwo_idx < 0:
		_drop(panel)
		return
	t.assert_eq(int(nav.call("selected_index")), 0,
			"open lands the nav on row 0 — the one selection starts at the first row")
	t.assert_eq(int(panel.get("_sel")), 0,
			"the visible selection IS the nav's row (no divergence)")
	t.assert_true(nav.call("selected") == btns[0],
			"the nav sits on the highlighted row")
	_joy_dpad_down(t)  # ONE press
	t.assert_eq(int(nav.call("selected_index")), 1,
			"one d-pad down steps one row from the highlight")
	t.assert_eq(int(panel.get("_sel")), 1,
			"_sel must follow the nav movement")
	var msg := panel.get_node("TyingBox/VBox/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.begins_with("Not enough"),
			"landing on the greyed row reports its shortfall: %s" % (msg.text if msg != null else ""))
	panel.call("close")
	_drop(panel)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 5d) Tying: ONE d-pad press steps one row — no skipping, one selection.
# Rows 0 and 3 are affordable (caddis 2 + midge 1 + mayfly 1), rows 1-2 and
# 4-5 are greyed: open lands on row 0, ONE d-pad down steps onto the greyed
# row 1 with _sel equal and the shortfall reported.
func test_tying_dpad_steps_one_row_onto_greyed(t) -> void:
	var g := _autoload("Game")
	if g == null:
		return
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var fs := _feature_store()
	if fs == null:
		return
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"caddis": 2, "midge": 1, "mayfly": 1}
	var panel := _fresh_tying(t)
	if panel == null:
		return
	var nav := _nav_tying(panel)
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "tying_joy_skip_fly")
	var btns := _tying_buttons(panel)
	t.assert_eq(int(nav.call("selected_index")), 0, "open lands on row 0")
	t.assert_eq(int(panel.get("_sel")), 0, "_sel agrees with the nav")
	_joy_dpad_down(t)  # ONE press
	t.assert_eq(int(nav.call("selected_index")), 1,
			"one d-pad down steps one row (no skipping greyed rows)")
	t.assert_eq(int(panel.get("_sel")), 1,
			"the visible selection equals the nav landing")
	t.assert_true(nav.call("selected") == btns[1],
			"the nav must sit on the stepped-onto row")
	var msg := panel.get_node("TyingBox/VBox/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.begins_with("Not enough"),
			"landing on the greyed row reports its shortfall: %s" % (msg.text if msg != null else ""))
	panel.call("close")
	_drop(panel)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 6) Tying: ui_accept (a real joypad A press) does what a click does — walk
# the selection onto the bwo row with ONE asserted press per step, then ONE A
# press ties it. The first three recipes are affordable, so open sits on row 0
# and the nav selection and _sel never diverge.
func test_tying_joypad_accept_ties(t) -> void:
	var g := _autoload("Game")
	if g == null:
		return
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var fs := _feature_store()
	if fs == null:
		return
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"caddis": 1, "midge": 1, "bwo": 2}
	var panel := _fresh_tying(t)
	if panel == null:
		return
	var nav := _nav_tying(panel)
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "tying_joy_accept")
	var btns := _tying_buttons(panel)
	var bwo_idx := -1
	for i in btns.size():
		var b := btns[i] as Button
		if b != null and str(b.get_meta("fly_id", "")) == "fly_bwo_t1":
			bwo_idx = i
	t.assert_true(bwo_idx >= 0, "the bwo row exists")
	if bwo_idx < 0:
		_drop(panel)
		return
	t.assert_eq(int(nav.call("selected_index")), 0,
			"open must land on the first enabled (affordable) fly row")
	_joy_dpad_down(t)  # ONE press
	t.assert_eq(int(nav.call("selected_index")), 1, "one d-pad down reaches row 1")
	_joy_dpad_down(t)  # ONE press
	t.assert_eq(int(nav.call("selected_index")), bwo_idx, "one d-pad down reaches the bwo row")
	_joy_a(t)  # ONE A press: ui_accept ties the selected fly
	t.assert_true((g.get("owned_items") as Array).has("fly_bwo_t1"),
			"a joypad A press tied the selected fly")
	var msg := panel.get_node("TyingBox/VBox/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.begins_with("Tied"),
			"the tie is reported: %s" % (msg.text if msg != null else ""))
	panel.call("close")
	_drop(panel)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 7) Tying: ui_cancel (a real joypad B press) closes. One press, asserted once.
func test_tying_joypad_cancel_closes(t) -> void:
	var panel := _fresh_tying(t)
	if panel == null:
		return
	panel.call("open", "tying_joy_cancel")
	_joy_b(t)  # ui_cancel via joypad B
	t.assert_true(not bool(panel.call("is_open")), "a joypad B press must close the tying panel")
	panel.call("close")
	_drop(panel)
	_feature_store().call("clear")


# 8) Mouse behaviour unchanged: a direct press still donates / ties.
func test_mouse_donation_and_tie_unchanged(t) -> void:
	var cr := _autoload("Creel")
	var g := _autoload("Game")
	if cr == null or g == null:
		return
	cr.clear()
	var sid := _tier_species(t, 1)
	if sid == "":
		return
	cr.add({"species_id": sid, "length_cm": 20.0})
	var panel := _fresh_museum(t)
	if panel == null:
		return
	panel.call("open", "museum_mouse")
	var btns := _creel_buttons(panel)
	t.assert_true(btns.size() == 1, "one creel fish")
	if btns.size() == 1:
		btns[0].pressed.emit()
	t.assert_eq(cr.count(), 0, "the mouse press still donates")
	panel.call("close")
	_drop(panel)
	cr.clear()
	var fs := _feature_store()
	if fs != null:
		fs.call("clear")
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"bwo": 2}
	var tp := _fresh_tying(t)
	if tp == null:
		return
	tp.call("open", "tying_mouse")
	var list := tp.get_node("TyingBox/VBox/RecipeScroll/RecipeList") as VBoxContainer
	var bwo_btn: Button = null
	for ch in list.get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("fly_id")) == "fly_bwo_t1":
			bwo_btn = b
	if bwo_btn != null:
		bwo_btn.pressed.emit()
	t.assert_true((g.get("owned_items") as Array).has("fly_bwo_t1"), "the mouse press still ties")
	tp.call("close")
	_drop(tp)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 9) Museum with an EMPTY creel: PanelNav has zero bound rows and returns
# early before ui_cancel, so the panel's own ui_cancel fallback must close it
# — one B press, one Esc press, each consumed (the sentinel never sees them);
# with the panel closed, Esc is NOT consumed and reaches the area.
func test_museum_empty_creel_cancel_closes_and_consumed(t) -> void:
	var cr := _autoload("Creel")
	if cr == null:
		return
	cr.clear()
	var sentinel := _AreaSentinel.new()
	_root().add_child(sentinel)
	var panel := _fresh_museum(t)
	if panel == null:
		_root().remove_child(sentinel)
		sentinel.free()
		return
	# under the area-parent stand-in (re-parent: remove from root first)
	_root().remove_child(panel)
	sentinel.add_child(panel)
	panel.call("open", "museum_empty_cancel")
	_joy_b(t)  # ONE B press
	t.assert_true(not bool(panel.call("is_open")),
			"B must close the museum with an empty creel (zero nav rows)")
	t.assert_eq(sentinel.cancels, 0, "the consumed B press must never reach the ancestor")
	t.assert_eq(sentinel.pauses, 0, "the B press must never open the area's pause menu")
	panel.call("open", "museum_empty_cancel_esc")
	_key_esc(t)  # ONE Esc press
	t.assert_true(not bool(panel.call("is_open")), "Esc must close the museum with an empty creel")
	t.assert_eq(sentinel.cancels, 0, "the consumed Esc press must never reach the ancestor")
	t.assert_eq(sentinel.pauses, 0, "the Esc press must never open the area's pause menu")
	_key_esc(t)  # control: panel closed — Esc is not consumed
	t.assert_eq(sentinel.pauses, 1, "with the museum closed, Esc must reach the area")
	_drop(panel)
	_root().remove_child(sentinel)
	sentinel.free()
	_feature_store().call("clear")


# 10) Tying: A after a mouse hover lands on the HOVERED row (hover syncs the
# nav), not on a stale nav row. Hover row 2 (ONE hover), assert the nav and
# _sel agree, then ONE A press ties that row.
func test_tying_accept_after_hover_ties_hovered_row(t) -> void:
	var g := _autoload("Game")
	if g == null:
		return
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var fs := _feature_store()
	if fs == null:
		return
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"caddis": 1, "midge": 1, "bwo": 3}
	var panel := _fresh_tying(t)
	if panel == null:
		return
	var nav := _nav_tying(panel)
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "tying_joy_hover")
	var btns := _tying_buttons(panel)
	var hover_idx := -1
	for i in btns.size():
		var b := btns[i] as Button
		if b != null and str(b.get_meta("fly_id", "")) == "fly_bwo_t1":
			hover_idx = i
	t.assert_true(hover_idx >= 0, "the bwo row exists")
	if hover_idx < 0:
		_drop(panel)
		return
	(btns[hover_idx] as Button).mouse_entered.emit()  # ONE hover
	t.assert_eq(int(nav.call("selected_index")), hover_idx,
			"hovering an enabled row must sync the nav onto it")
	t.assert_eq(int(panel.get("_sel")), hover_idx, "_sel must agree with the nav after hover")
	_joy_a(t)  # ONE A press
	t.assert_true((g.get("owned_items") as Array).has("fly_bwo_t1"),
			"A after hover ties the HOVERED row, not a stale nav row")
	panel.call("close")
	_drop(panel)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 11) Tying opened with EVERY fly row unaffordable: ONE selection model — _sel
# IS the nav's row, greyed rows are walkable, and every landing plus accept on
# a greyed fly row reports its shortfall (the playtest fix that superseded the
# old never-rest-on-a-greyed-row landing). ONE walk, ONE A press, then B closes.
func test_tying_greyed_rows_walkable_and_report(t) -> void:
	var g := _autoload("Game")
	if g == null:
		return
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var fs := _feature_store()
	if fs == null:
		return
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"bwo": 1}  # every fly row is short (bwo_t1 needs 2)
	var panel := _fresh_tying(t)
	if panel == null:
		return
	var nav := _nav_tying(panel)
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "tying_joy_grey")
	var btns := _tying_buttons(panel)
	var msg := panel.get_node("TyingBox/VBox/MessageLabel") as Label
	t.assert_eq(int(nav.call("selected_index")), 0, "open lands the nav on row 0")
	t.assert_eq(int(panel.get("_sel")), 0, "the visible selection IS the nav's row")
	panel.call("move_selection", 2)  # keyboard walk: rests on a greyed fly row
	t.assert_eq(int(panel.get("_sel")), 2, "the walk rests on the greyed row")
	t.assert_eq(int(nav.call("selected_index")), 2,
			"the nav sits on the SAME row — one selection model")
	t.assert_true(msg != null and msg.text.begins_with("Not enough"),
			"the walk reports the shortfall: %s" % (msg.text if msg != null else ""))
	_joy_a(t)  # ONE A press on the greyed row
	t.assert_true(bool(panel.call("is_open")),
			"A on a greyed row reports the shortfall — it neither ties nor closes")
	t.assert_true(not (g.get("owned_items") as Array).has("fly_bwo_t1"), "nothing was tied")
	_joy_b(t)  # ONE B press: cancel still closes
	t.assert_true(not bool(panel.call("is_open")), "B closes the bench")
	_drop(panel)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 12) Tying: a keyboard walk onto an ENABLED row then A ties THAT row (walk
# syncs the nav). ONE walk, ONE A press.
func test_tying_accept_after_walk_to_enabled_row_ties(t) -> void:
	var g := _autoload("Game")
	if g == null:
		return
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var fs := _feature_store()
	if fs == null:
		return
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"caddis": 1, "midge": 1, "bwo": 3}
	var panel := _fresh_tying(t)
	if panel == null:
		return
	var nav := _nav_tying(panel)
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "tying_joy_walk")
	var btns := _tying_buttons(panel)
	var bwo_idx := -1
	for i in btns.size():
		var b := btns[i] as Button
		if b != null and str(b.get_meta("fly_id", "")) == "fly_bwo_t1":
			bwo_idx = i
	if bwo_idx < 0:
		_drop(panel)
		return
	panel.call("move_selection", bwo_idx)  # keyboard walk onto the bwo row
	t.assert_eq(int(nav.call("selected_index")), bwo_idx, "the walk syncs the nav")
	_joy_a(t)  # ONE A press
	t.assert_true((g.get("owned_items") as Array).has("fly_bwo_t1"),
			"A after the walk ties the walked-to row")
	panel.call("close")
	_drop(panel)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 13) Tying: moving keeps the recipe row scrolled into view (overflow list).
# All six fly rows affordable and forced tall; five d-pad presses (one per
# step) reach the last fly row, then the engine's scroll offset proves the
# recipe list scrolled; one up press re-engages the scroll from the top.
func test_tying_joypad_scroll_keeps_selection_visible(t) -> void:
	var g := _autoload("Game")
	if g == null:
		return
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var fs := _feature_store()
	if fs == null:
		return
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"caddis": 2, "midge": 2, "bwo": 3, "mayfly": 2,
			"stonefly": 2, "damselfly": 2}  # every fly row affordable
	var panel := _fresh_tying(t)
	if panel == null:
		return
	var nav := _nav_tying(panel)
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "tying_joy_scroll")
	var btns := _tying_buttons(panel)
	t.assert_true(btns.size() == 7, "six fly rows plus Close")
	if btns.size() != 7:
		_drop(panel)
		return
	for i in range(6):
		(btns[i] as Button).custom_minimum_size = Vector2(0, 120)  # force overflow
	_settle(panel, Vector2i(800, 600))
	var sc := panel.get_node_or_null("TyingBox/VBox/RecipeScroll") as ScrollContainer
	t.assert_true(sc != null, "RecipeScroll must exist")
	if sc == null:
		_drop(panel)
		return
	sc.scroll_vertical = 0
	for i in range(1, 6):
		_joy_dpad_down(t)  # ONE press per step
		t.assert_eq(int(nav.call("selected_index")), i, "one d-pad down reaches row %d" % i)
	t.assert_true(sc.scroll_vertical > 0,
			"moving to the last fly row must scroll the recipe list (offset %d)" % sc.scroll_vertical)
	sc.scroll_vertical = 0
	_joy_dpad_up(t)  # ONE press back onto row 4
	t.assert_eq(int(nav.call("selected_index")), 4, "one d-pad up steps back")
	t.assert_true(sc.scroll_vertical > 0,
			"moving back must keep the selection scrolled into view (offset %d)" % sc.scroll_vertical)
	panel.call("close")
	_drop(panel)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 14) Tying: a B press closes and is consumed (the sentinel never sees it);
# with the bench closed, Esc is not consumed and reaches the area.
func test_tying_cancel_consumed_by_sentinel(t) -> void:
	var sentinel := _AreaSentinel.new()
	_root().add_child(sentinel)
	var panel := _fresh_tying(t)
	if panel == null:
		_root().remove_child(sentinel)
		sentinel.free()
		return
	# under the area-parent stand-in (re-parent: remove from root first)
	_root().remove_child(panel)
	sentinel.add_child(panel)
	panel.call("open", "tying_cancel_sentinel")
	_joy_b(t)  # ONE B press
	t.assert_true(not bool(panel.call("is_open")), "B must close the tying bench")
	t.assert_eq(sentinel.cancels, 0, "the consumed B press must never reach the ancestor")
	t.assert_eq(sentinel.pauses, 0, "the B press must never open the area's pause menu")
	_key_esc(t)  # control: bench closed — Esc is not consumed
	t.assert_eq(sentinel.pauses, 1, "with the bench closed, Esc must reach the area")
	_drop(panel)
	_root().remove_child(sentinel)
	sentinel.free()
	_feature_store().call("clear")