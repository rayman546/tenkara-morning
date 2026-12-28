extends RefCounted
## Loadout screen (skeleton): open(id)/close()/is_open(), mouse + keyboard,
## saves the current rod/line/tippet/fly into up to 4 slots in a
## FeatureStore.section and applies a slot through Game.equip_item() — the
## real equip path, using the real Game/Registry autoloads (the unit runner
## loads them headless). Tests drive the REAL UI path: actual slot Buttons
## (pressed = what a mouse click emits) and real InputEvents through
## _unhandled_input (move_up/move_down/ui_accept).

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Presets := preload("res://game/scripts/features/loadouts.gd")


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node("Game")


## The current rod of the real Game, as a String.
func _rod() -> String:
	var lo: Variant = _game().get("active_loadout")
	return str(lo.get("rod_id"))


func _make_panel() -> CanvasLayer:
	var scene := load("res://game/ui/loadout_panel.tscn") as PackedScene
	assert(scene != null)
	var p := scene.instantiate() as CanvasLayer
	_root().add_child(p)
	return p


func _slot_button(p: CanvasLayer, slot: int) -> Button:
	var list := p.get_node("LoadoutBox/VBox/SlotList") as VBoxContainer
	return list.get_child(slot) as Button


func _dispatch(p: CanvasLayer, action: String) -> void:
	# A real InputEventAction through the panel's _unhandled_input handler —
	# the same code the engine calls for key/mouse input.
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
	# Leave a status line behind, then reopen: open() must clear it.
	p.call("press_slot", 0)
	var msg := p.get_node("LoadoutBox/VBox/MessageLabel") as Label
	t.assert_true(msg.text != "", "a slot press leaves a status line")
	p.call("close")
	t.assert_true(not p.is_open(), "close() hides the panel")
	p.call("open", "unit_contract")
	t.assert_eq(msg.text, "", "open() clears the stale status line")
	p.call("close")
	_drop(p)
	FeatureStore.clear()


func test_save_current_then_apply_slot(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	# Setup through the real equip path (not by writing active_loadout).
	g.owned_items.append("rod_carbon_t2")
	var orig_rod := _rod()
	g.equip_item("rod_carbon_t2")
	var p := _make_panel()
	p.call("open", "unit_presets")
	# First press on an empty slot saves the current gear.
	_slot_button(p, 0).pressed.emit()
	var sec: Dictionary = FeatureStore.section("unit_presets")
	var saved: Dictionary = Presets.get_preset(sec, 0)
	t.assert_eq(saved.get("rod_id"), "rod_carbon_t2", "slot 0 rod saved")
	t.assert_eq(saved.get("line_id"), str(g.get("active_loadout").get("line_id")), "slot 0 line saved")
	t.assert_eq(saved.get("tippet_id"), str(g.get("active_loadout").get("tippet_id")), "slot 0 tippet saved")
	t.assert_eq(saved.get("fly_or_bait_id"), str(g.get("active_loadout").get("fly_or_bait_id")), "slot 0 fly saved")
	# Equip a different rod (real path) so applying is observable, then apply.
	g.equip_item(orig_rod)
	_slot_button(p, 0).pressed.emit()
	t.assert_eq(_rod(), "rod_carbon_t2", "apply re-equipped the saved rod")
	var msg := p.get_node("LoadoutBox/VBox/MessageLabel") as Label
	t.assert_true(msg.text.begins_with("Applied slot 1."), "clean apply reports success")
	# A fourth slot saves too; slots beyond MAX_PRESETS are refused.
	_slot_button(p, 3).pressed.emit()
	t.assert_true(not Presets.get_preset(sec, 3).is_empty(), "slot 3 saves")
	p.call("press_slot", 4)
	t.assert_true(Presets.get_preset(sec, 4).is_empty(), "slot 4 is out of range")
	p.call("close")
	_drop(p)
	# Restore through the real equip path.
	g.equip_item(orig_rod)
	g.owned_items.erase("rod_carbon_t2")
	FeatureStore.clear()


func test_apply_refuses_missing_items(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var sec := FeatureStore.section("unit_missing")
	var reg := _root().get_node("Registry")
	var orig_rod := _rod()
	# Deterministic refusal regardless of suite order: take any rod, make sure
	# it is NOT owned for the duration of this test, then restore. missing_items
	# must refuse the whole slot (no half-apply of the other three ids).
	var rods: Array = reg.call("items_of_type", "rod")
	var target := str((rods[0] as Dictionary).get("id", ""))
	var owned_snapshot: Array = (g.owned_items as Array).duplicate()
	g.owned_items.erase(target)
	Presets.save_preset(sec, 0, {
		"rod_id": target, "line_id": "line_level_t1",
		"tippet_id": "tippet_4x_t1", "fly_or_bait_id": "fly_kebari_t1",
	})
	var p := _make_panel()
	p.call("open", "unit_missing")
	var btn := _slot_button(p, 0)
	t.assert_true(btn.text.begins_with("Slot 1: %s" % target), "missing-item slot still listed")
	btn.pressed.emit()
	var msg := p.get_node("LoadoutBox/VBox/MessageLabel") as Label
	t.assert_true(msg.text.begins_with("Cannot apply slot 1: missing %s." % target),
			"missing item reported, nothing applied: %s" % msg.text)
	t.assert_eq(_rod(), orig_rod, "no partial equip happened")
	p.call("close")
	_drop(p)
	g.owned_items.assign(owned_snapshot)
	FeatureStore.clear()


func test_real_slot_button_and_input_events(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	g.owned_items.append("rod_carbon_t2")
	var orig_rod := _rod()
	g.equip_item("rod_carbon_t2")
	var p := _make_panel()
	p.call("open", "unit_ui_path")
	var btn0 := _slot_button(p, 0)
	# Mouse path: pressing the real Button (what a click emits) saves slot 0.
	btn0.pressed.emit()
	t.assert_eq(Presets.get_preset(FeatureStore.section("unit_ui_path"), 0).get("rod_id"),
			"rod_carbon_t2", "real button press saved the slot")
	# Keyboard path: real InputEvents through _unhandled_input.
	_dispatch(p, "move_down")
	t.assert_eq((p.call("selected_button") as Button).text,
			(_slot_button(p, 1) as Button).text, "move_down selected slot 2")
	_dispatch(p, "move_up")
	t.assert_eq((p.call("selected_button") as Button).text, _slot_button(p, 0).text,
			"move_up returned to slot 1")
	# ui_accept activates the selected button: equip a different rod first,
	# then accept must apply slot 0 through Game.equip_item.
	g.equip_item(orig_rod)
	_dispatch(p, "ui_accept")
	t.assert_eq(_rod(), "rod_carbon_t2", "ui_accept applied the selected slot")
	p.call("close")
	_drop(p)
	g.equip_item(orig_rod)
	g.owned_items.erase("rod_carbon_t2")
	FeatureStore.clear()


func test_presets_persist_across_instances(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	g.owned_items.append("rod_carbon_t2")
	var orig_rod := _rod()
	g.equip_item("rod_carbon_t2")
	var p1 := _make_panel()
	p1.call("open", "unit_persist")
	_slot_button(p1, 0).pressed.emit()  # save the current gear into slot 0
	p1.call("close")
	_drop(p1)
	# Fresh panel instance over the same section: slots stay populated.
	g.equip_item(orig_rod)  # real equip path: rod is back to the original
	var p2 := _make_panel()
	p2.call("open", "unit_persist")
	t.assert_true(_slot_button(p2, 0).text.begins_with("Slot 1: rod_carbon_t2"),
			"slot 1 still populated after reopen")
	_slot_button(p2, 0).pressed.emit()  # saved slot => apply
	t.assert_eq(_rod(), "rod_carbon_t2", "reopened slot applies via equip_item")
	p2.call("close")
	_drop(p2)
	g.equip_item(orig_rod)
	g.owned_items.erase("rod_carbon_t2")
	FeatureStore.clear()


func test_keyboard_navigation(t) -> void:
	var p := _make_panel()
	p.call("open", "unit_keys")
	var btns: Array = p.call("all_buttons")
	t.assert_true(btns.size() >= 2, "slot buttons plus a Close button exist")
	var n: int = btns.size()
	for i in n + 2:
		p.call("move_selection", 1)
		p.call("move_selection", -1)
	var sel: Button = p.call("selected_button")
	t.assert_true(sel != null, "selection stays valid after wrap-around")
	# Walk to the last button (Close) and activate it with Enter/ui_accept.
	p.call("move_selection", n)
	var last: Button = p.call("selected_button")
	t.assert_eq(last.text, "Close", "last button is Close")
	p.call("activate_selection")
	t.assert_true(not p.is_open(), "activating Close closes the panel")
	_drop(p)


func test_fits_800x600(t) -> void:
	# Window sizing follows tests/test_ui_fit.gd: root is the Window; set the
	# size, then read the viewport's visible rect. Layout settling drives the
	# engine's real sort (no hand-written geometry), so the populated slot rows,
	# the failure message and Close are measured as the engine lays them out.
	var win := _root() as Window
	var saved_size := win.size
	win.size = Vector2i(800, 600)
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		win.size = saved_size
		return
	# Populate before measuring: wide slot rows plus an unowned rod so the
	# failure line is a real, long message.
	var sec := FeatureStore.section("unit_fit")
	var reg := _root().get_node("Registry")
	var rods: Array = reg.call("items_of_type", "rod")
	var target := str((rods[0] as Dictionary).get("id", ""))
	var owned_snapshot: Array = (g.owned_items as Array).duplicate()
	g.owned_items.erase(target)
	for slot in Presets.MAX_PRESETS:
		Presets.save_preset(sec, slot, {
			"rod_id": target, "line_id": "line_level_t1",
			"tippet_id": "tippet_4x_t1", "fly_or_bait_id": "fly_kebari_t1",
		})
	var p := _make_panel()
	p.call("open", "unit_fit")
	p.call("press_slot", 0)  # refused: long "missing" failure message
	_settle(p, win)
	var vp := p.get_viewport().get_visible_rect()
	var box := p.get_node("LoadoutBox") as Control
	t.assert_true(box != null, "LoadoutBox present")
	t.assert_true(_inside(box.get_global_rect(), vp), "box inside the viewport at 800x600")
	t.assert_true(box.size.x <= 800.0 and box.size.y <= 600.0, "box stays within 800x600")
	for btn in p.call("all_buttons"):
		var b := btn as Control
		t.assert_true(_inside(b.get_global_rect(), vp),
				"button rect %s inside the viewport at 800x600" % str(b.get_global_rect()))
	var msg := p.get_node("LoadoutBox/VBox/MessageLabel") as Label
	t.assert_true(msg.text.begins_with("Cannot apply slot 1: missing %s." % target),
			"failure message present: %s" % msg.text)
	t.assert_true(_inside(msg.get_global_rect(), vp), "message label inside the viewport")
	p.call("close")
	_drop(p)
	g.owned_items.assign(owned_snapshot)
	FeatureStore.clear()
	win.size = saved_size


## Refresh the minimum-size cache of every autowrap Label under node with the
## engine's own update_minimum_size() (SORT_CHILDREN does not re-measure text).
func _refresh_autowrap_min(node: Node) -> void:
	if node is Label and (node as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		node.call("update_minimum_size")
	for c in node.get_children():
		_refresh_autowrap_min(c)


## Drive the engine's real layout at window size (recipe from
## tests/test_ui_fit.gd): propagate the sort, refresh autowrap minimums, then
## nudge the window by a pixel and back so anchored sizes re-resolve.
func _settle(p: CanvasLayer, win: Window) -> void:
	for _i in range(4):
		p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		_refresh_autowrap_min(p)
	win.size = win.size + Vector2i(1, 1)
	win.size = Vector2i(800, 600)
	p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	_refresh_autowrap_min(p)
	p.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)


## inner fully inside outer.
func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x and inner.position.y >= outer.position.y \
			and inner.end.x <= outer.end.x and inner.end.y <= outer.end.y