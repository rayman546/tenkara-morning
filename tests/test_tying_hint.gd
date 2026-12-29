extends RefCounted
## Tying-bench hints (playtest fix): a short row's shortfall is shown where the
## player can reach it — the status line when the row is selected by keyboard or
## Enter is pressed on it (real InputEvents, no un-disabling); an empty net says
## how to get insects ('Press E beside water to net insects or flip rocks.',
## E = interact). Fits 800x600. Placeholder names only.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")

const HINT := "Press E beside water to net insects or flip rocks."
const BWO_FLY := "fly_bwo_t1"      # cost: bwo 2 — one short when the net holds 1


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _make_panel() -> CanvasLayer:
	var scene := load("res://game/ui/tying_panel.tscn") as PackedScene
	assert(scene != null)
	var p := scene.instantiate() as CanvasLayer
	_root().add_child(p)
	return p


func _fly_list(p: CanvasLayer) -> VBoxContainer:
	return p.get_node("TyingBox/VBox/RecipeScroll/RecipeList") as VBoxContainer


func _fly_button(p: CanvasLayer, fly_id: String) -> Button:
	for ch in _fly_list(p).get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("fly_id")) == fly_id:
			return b
	return null


func _msg_label(p: CanvasLayer) -> Label:
	return p.get_node("TyingBox/VBox/MessageLabel") as Label


func _insects_label(p: CanvasLayer) -> Label:
	return p.get_node("TyingBox/VBox/InsectsLabel") as Label


func _drop(p: Node) -> void:
	_root().remove_child(p)
	p.free()


func _set_counts(counts: Dictionary) -> void:
	var sec := FeatureStore.section("insects")
	sec["insects"] = counts.duplicate(true)


func _dispatch(p: CanvasLayer, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	p.call("_unhandled_input", ev)


## An empty net must say how the player gets insects, not just "none".
func test_empty_net_shows_how_to_get_insects(t) -> void:
	_set_counts({})
	var p := _make_panel()
	p.call("open", "tying_bench")
	t.assert_eq(_insects_label(p).text, HINT, "empty net shows the how-to hint")
	p.call("close")
	_drop(p)
	FeatureStore.clear()


## Zero-valued entries are still "none" — the hint must show, not "×0".
func test_zero_count_entries_show_hint(t) -> void:
	_set_counts({"bwo": 0})
	var p := _make_panel()
	p.call("open", "tying_bench")
	t.assert_eq(_insects_label(p).text, HINT, "zero counts show the how-to hint")
	p.call("close")
	_drop(p)
	FeatureStore.clear()


## A short row's shortfall must be reachable: select it with keyboard moves, then
## press Enter — both real input paths, no disabled-button hacking.
func test_short_row_shortfall_via_real_selection(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	_set_counts({"bwo": 1})  # recipe wants 2 bwo: one short
	var p := _make_panel()
	p.call("open", "tying_bench")
	var idx := 0
	for i in _fly_list(p).get_child_count():
		if str((_fly_list(p).get_child(i) as Button).get_meta("fly_id")) == BWO_FLY:
			idx = i
			break
	for _i in range(idx):
		_dispatch(p, "move_down")
	t.assert_eq(str((p.call("selected_button") as Button).get_meta("fly_id")), BWO_FLY,
			"selection walked onto the short bwo row")
	var msg := _msg_label(p).text
	t.assert_true(msg.begins_with("Not enough"), "selection reports the shortfall: %s" % msg)
	t.assert_true(msg.contains("Blue-Winged Olive ×1"), "names the missing insect and count: %s" % msg)
	_dispatch(p, "ui_accept")
	t.assert_true(not g.get("owned_items").has(BWO_FLY), "Enter on a grey row ties nothing")
	t.assert_true(_msg_label(p).text.contains("Blue-Winged Olive ×1"),
			"Enter reports the shortfall: %s" % _msg_label(p).text)
	p.call("close")
	_drop(p)
	FeatureStore.clear()


## The hint and the panel still fit an 800x600 window.
func test_hint_fits_800x600(t) -> void:
	var win := _root() as Window
	var saved_size := win.size
	win.size = Vector2i(800, 600)
	_set_counts({})
	var p := _make_panel()
	p.call("open", "tying_bench")
	_settle(p, win)
	var vp := p.get_viewport().get_visible_rect()
	var box := p.get_node("TyingBox") as Control
	t.assert_true(box != null, "TyingBox present")
	t.assert_true(_inside(box.get_global_rect(), vp), "box inside the viewport at 800x600")
	t.assert_true(_inside(_insects_label(p).get_global_rect(), vp), "hint label inside the viewport")
	p.call("close")
	_drop(p)
	FeatureStore.clear()
	win.size = saved_size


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
