extends RefCounted
# Controller-support tests (job "nav-loadout"): the Tackle Box loadout screen
# must be usable from a gamepad. Selection rides game/ui/panel_nav.gd
# (PanelNav): the built-in ui_up/ui_down actions (joypad d-pad + stick by
# engine default) move the visible selection, ui_accept does what a click does
# (a slot press saves/applies through the one equip path; on Close it closes),
# ui_cancel closes. The loadout carries no confirm dialog (a slot press
# applies straight away), so "does what a click does" is the slot/Close press
# itself; the shared confirm dialog stays the shop's.
#
# Every input here is a real event pushed through the viewport
# (Viewport.push_input): InputEventJoypadButton for d-pad movement AND for
# accept/cancel (JOY_BUTTON_A / JOY_BUTTON_B), InputEventKey for the keyboard
# paths. The engine defaults map ui_up/ui_down to d-pad + stick; ui_accept/
# ui_cancel are keys only in the engine defaults, but game/ui/panel_nav.gd
# adds JOY_BUTTON_A/JOY_BUTTON_B to those two actions at runtime in
# PanelNav._init(), so every panel that owns a PanelNav is joypad-ready with
# no project.godot change. Mouse behaviour is unchanged: hover still lands
# the selection on the entered row, and a click (Button.pressed) still
# presses the slot.
#
# Every d-pad test pushes each press EXACTLY ONCE and asserts that single
# press moved the selection — a retry loop would mask a swallowed press.
# Isolation: every panel is freed synchronously (remove_child + free — the
# frameless runner never processes queue_free), so no loadout/PanelNav can
# leak into later tests and eat their first d-pad press in full-suite order.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Presets := preload("res://game/scripts/features/loadouts.gd")


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _viewport() -> Viewport:
	return _root().get_viewport()


func _push(event: InputEvent) -> void:
	_viewport().push_input(event)


func _game() -> Node:
	return _root().get_node_or_null("Game")


## A real joypad button press. The engine default maps the d-pad to
## ui_up/ui_down; PanelNav._init() maps JOY_BUTTON_A to ui_accept and
## JOY_BUTTON_B to ui_cancel at runtime (game/ui/panel_nav.gd).
func _pad(button_index: int) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.button_index = button_index
	ev.pressed = true
	return ev


## A real key press: the keyboard path for the same actions (Enter accept,
## Escape cancel).
func _key(keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = keycode
	ev.keycode = keycode
	ev.pressed = true
	return ev


## Stands in for AreaBase (the loadout's area parent): ancestors see input
## only after the panel's whole subtree, and AreaBase opens its pause menu on
## the "pause" action (Esc).
class _AreaSentinel extends Control:
	var pauses := 0

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_action_pressed("pause"):
			pauses += 1


## Full gear-state snapshot (test_nav_shop pattern): equip_item changes the
## loadout and syncs modifiers, so the loadout is part of what a slot apply
## leaks into later tests.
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


## Run body(t) with the gear state a slot apply would touch saved and
## restored, so the tests never leak into later tests in the suite.
func _with_clean_state(t, method: String) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload must exist")
	if g == null:
		return
	var saved := _save_gear(g)
	call(method, t)
	_restore_gear(g, saved)


func _make_panel(t, parent: Node = null) -> CanvasLayer:
	var scene := load("res://game/ui/loadout_panel.tscn") as PackedScene
	t.assert_true(scene != null, "loadout_panel.tscn must load")
	if scene == null:
		return null
	var panel := scene.instantiate() as CanvasLayer
	(parent if parent != null else _root()).add_child(panel)
	return panel


## Synchronous free: the frameless runner never processes queue_free, so a
## deferred delete would leak the panel (its PanelNav would eat the first
## d-pad press of the next test in full-suite order).
func _drop(panel: CanvasLayer) -> void:
	if panel != null:
		var parent := panel.get_parent()
		if parent != null:
			parent.remove_child(panel)
		panel.free()


func _nav_of(panel: CanvasLayer) -> Control:
	return panel.get_node_or_null("LoadoutBox/PanelNav") as Control


## The slot buttons in list order (all_buttons(): slots, then Close).
func _buttons(panel: CanvasLayer) -> Array:
	return panel.call("all_buttons") as Array


## The current rod of the real Game, as a String.
func _rod(g: Node) -> String:
	var lo: Variant = g.get("active_loadout")
	return str(lo.get("rod_id"))


## 1) The loadout panel owns a PanelNav bound to its buttons (the helper is
## the selection owner, not a private index), and open() selects the first
## row.
func test_loadout_owns_panel_nav(t) -> void:
	var p := _make_panel(t)
	if p == null:
		return
	p.call("open", "nav_unit_nav")
	var nav := _nav_of(p)
	t.assert_true(nav != null, "loadout panel must own a PanelNav child")
	if nav != null:
		t.assert_true(nav.has_method("bind") and nav.has_method("selected"),
				"the loadout's nav must be a game/ui/panel_nav.gd PanelNav")
		t.assert_eq(int(nav.call("selected_index")), 0,
				"PanelNav must select the first row on open")
		var btns := _buttons(p)
		t.assert_eq(nav.call("selected"), btns[0],
				"the selected row must be the first slot button")
	_drop(p)
	FeatureStore.clear()


## 2) Joypad d-pad down/up moves the selection through the real action map
## (InputEventJoypadButton pushed through the viewport, not a key), wrapping
## at the ends; the highlight follows. Each press is pushed exactly once and
## the assertion proves that single press moved the selection — no retry can
## mask a swallowed press.
func test_joypad_dpad_moves_selection(t) -> void:
	var p := _make_panel(t)
	if p == null:
		return
	p.call("open", "nav_unit_dpad")
	var nav := _nav_of(p)
	var btns := _buttons(p)
	var n: int = btns.size()
	t.assert_true(nav != null and n >= 3, "need a PanelNav and slot + Close rows")
	if nav == null or n < 3:
		_drop(p)
		FeatureStore.clear()
		return
	t.assert_eq(int(p.get("_sel")), 0, "open() starts on the first row")
	# One down press: selection moves forward by exactly one row.
	_push(_pad(JOY_BUTTON_DPAD_DOWN))
	t.assert_eq(int(p.get("_sel")), 1,
			"one dpad-down press must move the selection forward")
	t.assert_eq(int(nav.call("selected_index")), 1,
			"PanelNav selection must follow _sel")
	t.assert_true((btns[1] as Button).modulate.r > (btns[0] as Button).modulate.r,
			"the selected row must be brighter than the others")
	# One up press: back to the row just left.
	_push(_pad(JOY_BUTTON_DPAD_UP))
	t.assert_eq(int(p.get("_sel")), 0, "one dpad-up press must move the selection back")
	t.assert_eq(int(nav.call("selected_index")), 0,
			"PanelNav selection must follow _sel back")
	# One up press from the first row: wraps to the last row (Close).
	_push(_pad(JOY_BUTTON_DPAD_UP))
	t.assert_eq(int(p.get("_sel")), n - 1,
			"dpad up from the first row must wrap to the last row (Close)")
	t.assert_eq(int(nav.call("selected_index")), n - 1,
			"the wrapped selection must stay in sync with PanelNav")
	_drop(p)
	FeatureStore.clear()


## 3) The selection survives the slot list being rebuilt (refresh()): ONE
## d-pad press right after the rebuild moves onto a NEW row object and _sel
## follows where the nav lands — the single press is the proof (no retry).
func test_selection_survives_refresh_then_dpad(t) -> void:
	var p := _make_panel(t)
	if p == null:
		return
	p.call("open", "nav_unit_rebuild")
	var nav := _nav_of(p)
	t.assert_true(nav != null, "need a PanelNav")
	if nav == null:
		_drop(p)
		FeatureStore.clear()
		return
	_push(_pad(JOY_BUTTON_DPAD_DOWN))
	var sel_before: int = int(p.get("_sel"))
	t.assert_true(sel_before > 0, "dpad down must move off the first row")
	# Rebuild the slot buttons (new Button objects replace the old ones); the
	# pre-rebuild row objects are kept only for the identity check below.
	var old_rows := _buttons(p)
	var old_row: Button = old_rows[sel_before] as Button
	p.call("refresh")
	var btns2 := _buttons(p)
	t.assert_eq(btns2.size(), old_rows.size(), "the rebuild must keep the row count")
	# One press, pushed once: it must step back onto a NEW row object.
	_push(_pad(JOY_BUTTON_DPAD_UP))
	var sel_after: int = int(p.get("_sel"))
	t.assert_eq(sel_after, sel_before - 1,
			"dpad up after the rebuild must step back one row (was %d, now %d)" % [sel_before, sel_after])
	t.assert_eq(int(nav.call("selected_index")), sel_after,
			"_sel must follow PanelNav after the rebuild")
	t.assert_true(btns2[sel_after] != old_row,
			"the landed row after the rebuild must be a NEW button object")
	_drop(p)
	FeatureStore.clear()


## 4) ui_accept (Enter pushed through the viewport) on the selection does
## what a click does: on an empty slot it saves the current gear, and once a
## slot is saved it applies it through Game.equip_item() — each press pushed
## exactly once.
func test_accept_does_what_a_click_does(t) -> void:
	_with_clean_state(t, "_run_accept")


func _run_accept(t) -> void:
	var g := _game()
	if g == null:
		return
	g.owned_items.append("rod_carbon_t2")
	var orig_rod := _rod(g)
	g.equip_item("rod_carbon_t2")
	# Suite state can leave the equipped line/tippet/fly unowned (earlier
	# tests equip through the real path, then erase ownership); own the whole
	# current gear so the slot saved below passes the apply-time ownership
	# pre-check. _restore_gear puts the snapshot back either way.
	var lo: Loadout = g.get("active_loadout")
	for key in ["line_id", "tippet_id", "fly_or_bait_id"]:
		var iid := str(lo.get(key))
		if iid != "" and not (g.owned_items as Array).has(iid):
			g.owned_items.append(iid)
	var p := _make_panel(t)
	if p == null:
		return
	p.call("open", "nav_unit_accept")
	var sec: Dictionary = FeatureStore.section("nav_unit_accept")
	t.assert_true(Presets.get_preset(sec, 0).is_empty(), "slot 0 starts empty")
	# One accept on the empty slot: saves the current gear (what a click does).
	_push(_key(KEY_ENTER))
	var saved: Dictionary = Presets.get_preset(sec, 0)
	t.assert_eq(str(saved.get("rod_id")), "rod_carbon_t2",
			"accept on an empty slot must save the current gear")
	# Change the equipped rod away, then one accept applies the saved slot.
	g.equip_item(orig_rod)
	t.assert_eq(_rod(g), orig_rod, "setup: rod is back to the original")
	_push(_key(KEY_ENTER))
	t.assert_eq(_rod(g), "rod_carbon_t2",
			"accept on a saved slot must apply it through equip_item")
	var msg := p.get_node("LoadoutBox/VBox/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.begins_with("Applied slot 1."),
			"the apply must report on the message line (got '%s')" % (msg.text if msg != null else ""))
	_drop(p)
	g.owned_items.erase("rod_carbon_t2")
	FeatureStore.clear()


## 5) ui_accept on Close does what a click on Close does: closes the panel.
func test_accept_on_close_closes(t) -> void:
	var p := _make_panel(t)
	if p == null:
		return
	p.call("open", "nav_unit_close_accept")
	var btns := _buttons(p)
	var last: Button = btns[btns.size() - 1] as Button
	t.assert_eq(last.text, "Close", "the last row must be Close")
	p.call("move_selection", btns.size() - 1)
	_push(_key(KEY_ENTER))
	t.assert_true(not bool(p.call("is_open")),
			"accept on Close must close the panel (what a click does)")
	_drop(p)
	FeatureStore.clear()


## 6) ui_cancel (Escape pushed through the viewport) closes the panel, and
## the consumed press never reaches AreaBase (whose "pause" action is also
## Esc), or the pause menu would open behind the panel. The sentinel stands
## in for AreaBase as the panel's ancestor (ancestors see input last).
func test_cancel_closes_and_is_consumed(t) -> void:
	var sentinel := _AreaSentinel.new()
	_root().add_child(sentinel)
	var p := _make_panel(t, sentinel)
	if p == null:
		_root().remove_child(sentinel)
		sentinel.free()
		return
	p.call("open", "nav_unit_cancel")
	_push(_key(KEY_ESCAPE))
	t.assert_true(not bool(p.call("is_open")), "ui_cancel must close the panel")
	t.assert_eq(sentinel.pauses, 0,
			"the consumed Esc must never reach the area's pause action")
	# Control: with the panel freed, Esc does reach the area (pipeline works).
	_drop(p)
	_push(_key(KEY_ESCAPE))
	t.assert_eq(sentinel.pauses, 1, "with the panel gone, Esc must reach the area")
	_root().remove_child(sentinel)
	sentinel.free()
	FeatureStore.clear()


## 7) Mouse behaviour is unchanged: hovering a row lands the selection on it
## (and the PanelNav follows), and a click (Button.pressed) still presses the
## slot directly.
func test_mouse_still_selects_and_clicks(t) -> void:
	var p := _make_panel(t)
	if p == null:
		return
	p.call("open", "nav_unit_mouse")
	var nav := _nav_of(p)
	var btns := _buttons(p)
	t.assert_true(nav != null and btns.size() >= 3, "need a PanelNav and rows")
	if nav == null or btns.size() < 3:
		_drop(p)
		FeatureStore.clear()
		return
	(btns[1] as Button).mouse_entered.emit()
	t.assert_eq(int(p.get("_sel")), 1, "hover must land the selection on the row")
	t.assert_eq(int(nav.call("selected_index")), 1,
			"PanelNav must follow the hover selection")
	# A click still presses the slot: slot 0 is empty, so it saves.
	(btns[0] as Button).pressed.emit()
	var sec: Dictionary = FeatureStore.section("nav_unit_mouse")
	t.assert_true(not Presets.get_preset(sec, 0).is_empty(),
			"a click on a slot must still press it")
	_drop(p)
	FeatureStore.clear()


## 8) Reopen regression: moving the selection, closing, then opening again
## must land on the FIRST row — open() resets the selection; bind()'s kept
## index from the previous open must not carry over.
func test_reopen_selects_first_row(t) -> void:
	var p := _make_panel(t)
	if p == null:
		return
	p.call("open", "nav_unit_reopen")
	var nav := _nav_of(p)
	t.assert_true(nav != null, "need a PanelNav")
	if nav == null:
		_drop(p)
		FeatureStore.clear()
		return
	# Move off the first row (one d-pad press, asserted once).
	_push(_pad(JOY_BUTTON_DPAD_DOWN))
	t.assert_eq(int(p.get("_sel")), 1, "dpad down must move to the second row")
	p.call("close")
	p.call("open", "nav_unit_reopen")
	t.assert_eq(int(p.get("_sel")), 0, "reopen must reset the selection to the first row")
	t.assert_eq(int(nav.call("selected_index")), 0,
			"PanelNav selection must reset to the first row on reopen")
	var btns := _buttons(p)
	t.assert_eq(nav.call("selected"), btns[0],
			"the first row must be the selected button after reopen")
	t.assert_true((btns[0] as Button).modulate.r > (btns[1] as Button).modulate.r,
			"the first row must be highlighted after reopen")
	_drop(p)
	FeatureStore.clear()


## 9) JOY_BUTTON_A (mapped to ui_accept by PanelNav at runtime) does what a
## click on the selected row does: one press on the empty first slot saves the
## current gear through the one preset path.
func test_joypad_a_activates_selection(t) -> void:
	var p := _make_panel(t)
	if p == null:
		return
	p.call("open", "nav_unit_pad_a")
	var sec: Dictionary = FeatureStore.section("nav_unit_pad_a")
	t.assert_true(Presets.get_preset(sec, 0).is_empty(), "slot 0 starts empty")
	_push(_pad(JOY_BUTTON_A))
	var saved: Dictionary = Presets.get_preset(sec, 0)
	t.assert_true(not saved.is_empty(),
			"one JOY_BUTTON_A press must activate the selected row (save the current gear)")
	var msg := p.get_node("LoadoutBox/VBox/MessageLabel") as Label
	t.assert_true(msg != null and msg.text.begins_with("Saved current gear to slot 1."),
			"the activation must report on the message line (got '%s')" % (msg.text if msg != null else ""))
	_drop(p)
	FeatureStore.clear()


## 10) JOY_BUTTON_B (mapped to ui_cancel by PanelNav at runtime) closes the
## panel in one press; the consumed press never reaches the area's pause
## action (also mapped, but on a different button, so nothing double-fires).
func test_joypad_b_closes(t) -> void:
	var sentinel := _AreaSentinel.new()
	_root().add_child(sentinel)
	var p := _make_panel(t, sentinel)
	if p == null:
		_root().remove_child(sentinel)
		sentinel.free()
		return
	p.call("open", "nav_unit_pad_b")
	_push(_pad(JOY_BUTTON_B))
	t.assert_true(not bool(p.call("is_open")),
			"one JOY_BUTTON_B press must close the panel")
	t.assert_eq(sentinel.pauses, 0,
			"the consumed B press must not reach the area's pause action")
	_drop(p)
	_root().remove_child(sentinel)
	sentinel.free()
	FeatureStore.clear()
