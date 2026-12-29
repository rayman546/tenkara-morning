extends RefCounted
## B9 item 4: the whole game must be playable by keys only.


func _root() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func test_shop_panel_has_keyboard_selection(t) -> void:
	var panel_scene: PackedScene = load("res://game/ui/shop_panel.tscn")
	t.assert_true(panel_scene != null, "shop_panel.tscn missing")
	if panel_scene == null:
		return
	var panel := panel_scene.instantiate()
	_root().root.add_child(panel)
	panel.call("open")
	t.assert_true(panel.has_method("move_selection"), "shop panel needs move_selection(delta) for keyboard play")
	t.assert_true(panel.has_method("selected_button"), "shop panel needs selected_button() for keyboard play")
	t.assert_true(panel.has_method("activate_selection"), "shop panel needs activate_selection() for keyboard play")
	if panel.has_method("move_selection"):
		panel.call("move_selection", 99)
		var btn := panel.call("selected_button") as Button
		t.assert_true(btn != null, "selected_button must return a button (the first catalog row: no sell button outside Hana's counter)")
		t.assert_eq(int(panel.get("_sel")), panel.call("all_buttons").size() - 1, "selection must clamp at the last button")
		panel.call("move_selection", -99)
		t.assert_eq(int(panel.get("_sel")), 0, "selection must clamp at 0 (first catalog row)")
	panel.queue_free()


func test_shop_activate_sell_on_empty_creel_reports_no_fish(t) -> void:
	var panel_scene: PackedScene = load("res://game/ui/shop_panel.tscn")
	if panel_scene == null:
		return
	var panel := panel_scene.instantiate()
	_root().root.add_child(panel)
	var cr := _root().root.get_node_or_null("Creel")
	if cr != null:
		cr.call("clear")
	# Selling only exists at Hana's counter (dot-beginner): park the clock
	# inside the market hours BEFORE opening, so refresh() leaves the Sell All
	# button enabled; then take selection 0 (the Sell All button).
	var clk := _root().root.get_node_or_null("Clock")
	var saved_hour: float = float(clk.get("hour")) if clk != null else 6.0
	if clk != null:
		clk.set("hour", 10.0)
	panel.call("open_mode", "fish_market")
	panel.call("activate_selection") # _sel 0 == sell button at Hana's counter
	var msg: String = str(panel.get_node("ShopBox/VBox/MessageLabel").text)
	t.assert_true(msg.contains("No fish"), "selling an empty creel must say so, got: %s" % msg)
	if clk != null:
		clk.set("hour", saved_hour)
	panel.queue_free()


func test_keybot_autoload_present(t) -> void:
	var r := _root().root
	t.assert_true(r.has_node("KeyBot"), "KeyBot autoload must exist to drive the keys-only loop")
	if r.has_node("KeyBot"):
		t.assert_true(r.get_node("KeyBot").has_method("start"), "KeyBot needs start()")