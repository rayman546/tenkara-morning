extends RefCounted
# Controller-support tests (job nav-museum-tying): game/ui/museum_panel.gd and
# game/ui/tying_panel.gd must ride game/ui/panel_nav.gd so the built-in ui_up /
# ui_down actions move a highlighted selection (the joypad d-pad and stick reach
# them through the engine defaults), ui_accept does what a click does, and
# ui_cancel closes. Driven by REAL InputEvents through the viewport pipeline:
# joypad button/motion events for movement, key events for accept/cancel (the
# project's input map gives ui_accept/ui_cancel no joypad binding, and
# project.godot is off-limits). Mouse behaviour must stay unchanged.
#
# New APIs are reached dynamically / by node lookup so a missing PanelNav FAILS
# instead of raising a script error (test_confirm_buy pattern).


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

## A joypad d-pad button press (11 = up, 12 = down) through the real viewport.
func _joy_button(t, index: int) -> void:
	var ev := InputEventJoypadButton.new()
	ev.button_index = index
	ev.pressed = true
	_vp().push_input(ev)


## A joypad stick motion (axis 1 = vertical) through the real viewport.
func _joy_axis(t, value: float) -> void:
	var ev := InputEventJoypadMotion.new()
	ev.axis = 1
	ev.axis_value = value
	_vp().push_input(ev)


func _key(t, keycode: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	_vp().push_input(ev)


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


func _nav(panel: CanvasLayer) -> Control:
	return panel.get_node_or_null("PanelNav") as Control


func _creel_buttons(panel: CanvasLayer) -> Array:
	var list := panel.get_node_or_null("MuseumBox/VBox/Body/RightCol/CreelScroll/CreelList")
	var out: Array = []
	if list != null:
		for ch in list.get_children():
			if ch is Button:
				out.append(ch)
	return out


func _scroll_of(panel: CanvasLayer, path: String) -> ScrollContainer:
	return panel.get_node_or_null(path) as ScrollContainer


# Layout settle (tests/test_ui_fit.gd pattern) so rects are real before the
# scroll-into-view assertion.
func _settle(node: Node) -> void:
	for _i in range(4):
		node.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	node.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y \
			and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y


# 1) Museum: the joypad d-pad moves the selection (PanelNav present, ui_down).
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
	var nav := _nav(panel)
	t.assert_true(nav != null, "the museum panel must carry a PanelNav child")
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "museum_joy_move")
	var btns := _creel_buttons(panel)
	t.assert_eq(btns.size(), 2, "two creel rows")
	if btns.size() != 2:
		_drop(panel)
		return
	_joy_button(t, 12)  # d-pad down -> ui_down
	var sel = nav.call("selected")
	t.assert_true(sel == btns[1], "joypad d-pad down must move the selection to row 1")
	_joy_button(t, 11)  # d-pad up -> ui_up
	t.assert_true(nav.call("selected") == btns[0], "joypad d-pad up must move back to row 0")
	panel.call("close")
	_drop(panel)
	cr.clear()
	_feature_store().call("clear")


# 2) Museum: moving keeps the selection scrolled into view (overflow list).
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
	var nav := _nav(panel)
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
	_settle(panel)
	for i in range(7):
		_joy_button(t, 12)  # d-pad down to the last row
	var sel = nav.call("selected")
	t.assert_true(sel == btns[7], "seven d-pad downs reach the last row")
	panel.call("_process", 0.016)  # drive the scroll-into-view poll
	var sc := _scroll_of(panel, "MuseumBox/VBox/Body/RightCol/CreelScroll")
	t.assert_true(sc != null, "CreelScroll must exist")
	if sc != null and sel != null:
		t.assert_true((sel as Control).get_global_rect().intersects(sc.get_global_rect()),
				"the selected row must be scrolled into view inside CreelScroll")
	panel.call("close")
	_drop(panel)
	cr.clear()
	_feature_store().call("clear")


# 3) Museum: ui_accept does what a click does (donates the selected fish).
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
	var nav := _nav(panel)
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "museum_joy_accept")
	_joy_button(t, 12)  # move to the second fish
	_key(t, KEY_ENTER)  # ui_accept
	t.assert_eq(cr.count(), 1, "ui_accept donated the selected fish")
	var st := _feature_store().call("section", "museum_joy_accept") as Dictionary
	var by := st.get("by_species", {}) as Dictionary
	t.assert_true(by.has(sid_b), "the moved-to species was donated")
	t.assert_true(not by.has(sid_a), "the first species stayed in the creel")
	panel.call("close")
	_drop(panel)
	cr.clear()
	_feature_store().call("clear")


# 4) Museum: ui_cancel closes.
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
	_key(t, KEY_ESCAPE)  # ui_cancel
	t.assert_true(not bool(panel.call("is_open")), "ui_cancel must close the museum panel")
	panel.call("close")
	_drop(panel)
	cr.clear()
	_feature_store().call("clear")


# 5) Tying: the joypad d-pad moves the selection (skipping greyed rows).
func test_tying_joypad_moves_selection(t) -> void:
	var g := _autoload("Game")
	if g == null:
		return
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var fs := _feature_store()
	if fs == null:
		return
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"bwo": 2}
	var panel := _fresh_tying(t)
	if panel == null:
		return
	var nav := _nav(panel)
	t.assert_true(nav != null, "the tying panel must carry a PanelNav child")
	if nav == null:
		_drop(panel)
		return
	panel.call("open", "tying_joy_move")
	var list := panel.get_node("TyingBox/VBox/RecipeScroll/RecipeList") as VBoxContainer
	var bwo_btn: Button = null
	for ch in list.get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("fly_id")) == "fly_bwo_t1":
			bwo_btn = b
	t.assert_true(bwo_btn != null, "the bwo row exists")
	if bwo_btn == null:
		_drop(panel)
		return
	_joy_button(t, 12)  # d-pad down: skips the two greyed rows onto bwo
	t.assert_true(nav.call("selected") == bwo_btn, "joypad d-pad down lands on the bwo row")
	panel.call("close")
	_drop(panel)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 6) Tying: ui_accept does what a click does (ties the selected fly).
func test_tying_joypad_accept_ties(t) -> void:
	var g := _autoload("Game")
	if g == null:
		return
	var saved: Array = (g.get("owned_items") as Array).duplicate()
	var fs := _feature_store()
	if fs == null:
		return
	var sec := fs.call("section", "insects") as Dictionary
	sec["insects"] = {"bwo": 2}
	var panel := _fresh_tying(t)
	if panel == null:
		return
	if _nav(panel) == null:
		_drop(panel)
		return
	panel.call("open", "tying_joy_accept")
	_joy_button(t, 12)  # onto the bwo row
	_key(t, KEY_ENTER)  # ui_accept ties it
	t.assert_true((g.get("owned_items") as Array).has("fly_bwo_t1"), "ui_accept tied the selected fly")
	var msg := panel.get_node("TyingBox/VBox/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.begins_with("Tied"), "the tie is reported: %s" % (msg.text if msg != null else ""))
	panel.call("close")
	_drop(panel)
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))
	fs.call("clear")


# 7) Tying: ui_cancel closes.
func test_tying_joypad_cancel_closes(t) -> void:
	var panel := _fresh_tying(t)
	if panel == null:
		return
	panel.call("open", "tying_joy_cancel")
	_key(t, KEY_ESCAPE)  # ui_cancel
	t.assert_true(not bool(panel.call("is_open")), "ui_cancel must close the tying panel")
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
