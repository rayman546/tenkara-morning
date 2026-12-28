extends RefCounted
## Fly tying bench (skeleton): open(id)/close()/is_open(), mouse + keyboard,
## fits 800x600. Tying ties a fly through the real fly_tying helpers over the
## live FeatureStore.section("insects") (the bug net's counts) and adds the fly
## to Game.owned_items when not already owned; an owned fly is reported and
## never consumed. Tests drive the REAL UI path: actual recipe Buttons (pressed
## = what a mouse click emits) and real InputEvents through _unhandled_input.
## Placeholder names only.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const FlyTying := preload("res://game/scripts/features/fly_tying.gd")

const BWO_FLY := "fly_bwo_t1"      # cost: bwo 2 — not owned at start
const KEBA_FLY := "fly_kebari_t1"  # owned from the start (Game.owned_items)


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


func _dispatch(p: CanvasLayer, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	p.call("_unhandled_input", ev)


func _drop(p: Node) -> void:
	_root().remove_child(p)
	p.free()


## Overwrite the live section's counts (the bug net's layout: section["insects"]).
func _set_counts(counts: Dictionary) -> void:
	var sec := FeatureStore.section("insects")
	sec["insects"] = counts.duplicate(true)


func _restore_owned(g: Node, saved: Array[String]) -> void:
	g.get("owned_items").clear()
	for id in saved:
		g.get("owned_items").append(str(id))


func test_scene_loads_and_open_close_contract(t) -> void:
	var p := _make_panel()
	t.assert_true(not p.is_open(), "closed before open()")
	p.call("open", "tying_bench")
	t.assert_true(p.is_open(), "open() shows the panel")
	_msg_label(p).text = "stale"
	p.call("close")
	t.assert_true(not p.is_open(), "close() hides the panel")
	p.call("open", "tying_bench")
	t.assert_eq(_msg_label(p).text, "", "open() clears the stale status line")
	p.call("close")
	_drop(p)
	FeatureStore.clear()


func test_tie_adds_fly_to_owned_items(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved: Array[String] = (g.get("owned_items") as Array[String]).duplicate()
	_set_counts({"bwo": 2})
	var p := _make_panel()
	p.call("open", "tying_bench")
	var btn := _fly_button(p, BWO_FLY)
	t.assert_true(btn != null and not btn.disabled, "the bwo row is tieable with 2 bwo")
	btn.pressed.emit()
	t.assert_true(g.get("owned_items").has(BWO_FLY), "tying added the fly to owned_items")
	var inv := FeatureStore.section("insects").get("insects", {}) as Dictionary
	t.assert_true(inv.is_empty() or not inv.has("bwo"), "the bwo cost was consumed")
	var flies := FeatureStore.section("insects").get("flies", {}) as Dictionary
	t.assert_eq(int(flies.get(BWO_FLY, 0)), 1, "one bwo fly counted in the section")
	t.assert_true(_msg_label(p).text.begins_with("Tied"), "tie reports success: %s" % _msg_label(p).text)
	p.call("close")
	_drop(p)
	_restore_owned(g, saved)
	FeatureStore.clear()


func test_owned_fly_is_reported_and_not_consumed(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved: Array[String] = (g.get("owned_items") as Array[String]).duplicate()
	_set_counts({"caddis": 2, "midge": 1})  # kebari would be tieable
	var p := _make_panel()
	p.call("open", "tying_bench")
	var btn := _fly_button(p, KEBA_FLY)
	t.assert_true(btn != null, "the kebari row exists")
	btn.pressed.emit()
	t.assert_true(_msg_label(p).text.begins_with("Already"), "owned fly is reported: %s" % _msg_label(p).text)
	var inv := FeatureStore.section("insects").get("insects", {}) as Dictionary
	t.assert_eq(int(inv.get("caddis", 0)), 2, "owned fly consumed nothing (caddis)")
	t.assert_eq(int(inv.get("midge", 0)), 1, "owned fly consumed nothing (midge)")
	p.call("close")
	_drop(p)
	_restore_owned(g, saved)
	FeatureStore.clear()


func test_tie_refuses_when_short(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved: Array[String] = (g.get("owned_items") as Array[String]).duplicate()
	_set_counts({})
	var p := _make_panel()
	p.call("open", "tying_bench")
	var btn := _fly_button(p, BWO_FLY)
	t.assert_true(btn != null and btn.disabled, "a short recipe row is greyed out")
	btn.set("disabled", false)  # force the press: the tie path must refuse
	btn.pressed.emit()
	t.assert_true(not g.get("owned_items").has(BWO_FLY), "the refused fly stays unowned")
	t.assert_true(_msg_label(p).text.begins_with("Not enough"), "refusal message: %s" % _msg_label(p).text)
	var flies := FeatureStore.section("insects").get("flies", {}) as Dictionary
	t.assert_true(flies.is_empty(), "nothing tied on a refused tie")
	p.call("close")
	_drop(p)
	_restore_owned(g, saved)
	FeatureStore.clear()


func test_real_button_and_input_events(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved: Array[String] = (g.get("owned_items") as Array[String]).duplicate()
	_set_counts({"bwo": 2})
	var p := _make_panel()
	p.call("open", "tying_bench")
	var idx := 0
	for i in _fly_list(p).get_child_count():
		if str((_fly_list(p).get_child(i) as Button).get_meta("fly_id")) == BWO_FLY:
			idx = i
			break
	t.assert_true(idx >= 1, "the bwo row sits below another row")
	# Walk the keyboard selection down onto the bwo row, then up and back.
	p.call("move_selection", idx - 1)
	_dispatch(p, "move_down")
	t.assert_eq((p.call("selected_button") as Button).text, _fly_button(p, BWO_FLY).text,
			"move_down selected the bwo row")
	_dispatch(p, "move_up")
	t.assert_true((p.call("selected_button") as Button).text != _fly_button(p, BWO_FLY).text,
			"move_up left the bwo row")
	_dispatch(p, "move_down")
	_dispatch(p, "ui_accept")
	t.assert_true(g.get("owned_items").has(BWO_FLY), "ui_accept tied the selected fly")
	t.assert_true(_msg_label(p).text.begins_with("Tied"), "ui_accept reports the tie: %s" % _msg_label(p).text)
	p.call("close")
	_drop(p)
	_restore_owned(g, saved)
	FeatureStore.clear()


func test_keyboard_navigation(t) -> void:
	var p := _make_panel()
	p.call("open", "tying_bench")
	var btns: Array = p.call("all_buttons")
	t.assert_true(btns.size() >= 2, "recipe rows plus a Close button exist")
	var n: int = btns.size()
	for i in n + 2:
		p.call("move_selection", 1)
		p.call("move_selection", -1)
	t.assert_true(p.call("selected_button") != null, "selection stays valid after wrap-around")
	p.call("move_selection", n)
	var last: Button = p.call("selected_button")
	t.assert_eq(last.text, "Close", "last button is Close")
	p.call("activate_selection")
	t.assert_true(not p.is_open(), "activating Close closes the panel")
	_drop(p)
	FeatureStore.clear()


func test_fits_800x600(t) -> void:
	# Window sizing follows tests/test_ui_fit.gd: root is the Window; set the
	# size, then read the viewport's visible rect. Layout settling drives the
	# engine's real sort (no hand-written geometry) with rows populated and a
	# genuinely long message (measured against a one-line message).
	var win := _root() as Window
	var saved_size := win.size
	win.size = Vector2i(800, 600)
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		win.size = saved_size
		return
	var saved: Array[String] = (g.get("owned_items") as Array[String]).duplicate()
	_set_counts({})  # every row short: rows populated and greyed
	var p := _make_panel()
	p.call("open", "tying_bench")
	var first := _fly_button(p, KEBA_FLY)
	t.assert_true(first != null and first.disabled, "short rows are populated and greyed")
	first.set("disabled", false)
	first.pressed.emit()
	var msg := _msg_label(p)
	# A long multi-sentence status line: it must wrap, not run off the window.
	msg.text = ("Not enough insects for %s. The bench is quiet today — the net "
			+ "only holds what the drift offered, and a fly needs more than one "
			+ "pattern's worth before the thread will take it; come back when "
			+ "the hatch thickens and the counts climb.") % "Placeholder Fly"
	_settle(p, win)
	var long_h := msg.get_global_rect().size.y
	msg.text = "Short."
	_settle(p, win)
	var short_h := msg.get_global_rect().size.y
	msg.text = ("Not enough insects for %s. The bench is quiet today — the net "
			+ "only holds what the drift offered, and a fly needs more than one "
			+ "pattern's worth before the thread will take it; come back when "
			+ "the hatch thickens and the counts climb.") % "Placeholder Fly"
	_settle(p, win)
	t.assert_true(long_h > short_h * 1.5,
			"the long message wraps to multiple lines (long %.1f px vs one line %.1f px)" % [long_h, short_h])
	var vp := p.get_viewport().get_visible_rect()
	var box := p.get_node("TyingBox") as Control
	t.assert_true(box != null, "TyingBox present")
	t.assert_true(_inside(box.get_global_rect(), vp), "box inside the viewport at 800x600")
	t.assert_true(box.size.x <= 800.0 and box.size.y <= 600.0, "box stays within 800x600")
	for btn in p.call("all_buttons"):
		var b := btn as Control
		t.assert_true(_inside(b.get_global_rect(), vp),
				"button rect %s inside the viewport at 800x600" % str(b.get_global_rect()))
	t.assert_true(_inside(msg.get_global_rect(), vp), "wrapped message inside the viewport")
	p.call("close")
	_drop(p)
	_restore_owned(g, saved)
	FeatureStore.clear()
	win.size = saved_size


## The real save path: a tie survives Game.serialize_state() -> FeatureStore.clear()
## -> Game.apply_state() (owned_items and the insect counts both ride the blob).
func test_tie_survives_save_round_trip(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved: Array[String] = (g.get("owned_items") as Array[String]).duplicate()
	_set_counts({"bwo": 2})
	var p := _make_panel()
	p.call("open", "tying_bench")
	_fly_button(p, BWO_FLY).pressed.emit()
	var blob: Dictionary = g.call("serialize_state")
	p.call("close")
	_drop(p)
	FeatureStore.clear()
	g.call("apply_state", blob)
	t.assert_true(g.get("owned_items").has(BWO_FLY), "the tied fly survived the save round trip")
	var inv := FeatureStore.section("insects").get("insects", {}) as Dictionary
	t.assert_true(not inv.has("bwo") or int(inv.get("bwo", 0)) == 0, "the consumed counts survived")
	var p2 := _make_panel()
	p2.call("open", "tying_bench")
	t.assert_true((_fly_button(p2, BWO_FLY) as Button).disabled, "the spent row is greyed after restore")
	p2.call("close")
	_drop(p2)
	_restore_owned(g, saved)
	FeatureStore.clear()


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
