extends RefCounted
# Failing-first test: the AskPanel talk button must name the business per kind,
# not a generic "Open Shop". Museum -> "Visit museum", tackle -> "Open shop";
# the panel's initial button text must not be the uppercase generic either.


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _fresh_panel() -> CanvasLayer:
	var scene: PackedScene = load("res://game/ui/ask_panel.tscn")
	if scene == null:
		return null
	var panel := scene.instantiate() as CanvasLayer
	_root().add_child(panel)
	return panel


func _shop_button(panel: CanvasLayer) -> Button:
	return panel.get_node_or_null("AskBox/VBox/ShopButton") as Button


## --- 1. Initial button text is not the uppercase generic "Open Shop" --------

func test_default_button_text_is_open_shop_lowercase(t) -> void:
	var panel := _fresh_panel()
	t.assert_true(panel != null, "ask_panel.tscn should instantiate")
	if panel == null:
		return
	var btn := _shop_button(panel)
	t.assert_true(btn != null, "ShopButton node missing")
	if btn != null:
		t.assert_eq(btn.text, "Open shop", "initial button text should be 'Open shop', not 'Open Shop'")
	_root().remove_child(panel)
	panel.free()


## --- 2. Museum keeper gets per-kind wording ---------------------------------

func test_museum_button_says_visit_museum(t) -> void:
	var panel := _fresh_panel()
	t.assert_true(panel != null, "ask_panel.tscn should instantiate")
	if panel == null:
		return
	panel.call("open_for", "keeper_museum")
	var btn := _shop_button(panel)
	t.assert_true(btn != null and btn.visible, "museum talk should show the button")
	if btn != null:
		t.assert_eq(btn.text, "Visit museum", "museum keeper must say 'Visit museum', not a shop")
	_root().remove_child(panel)
	panel.free()


## --- 3. Tackle keeper gets the generic wording -------------------------------

func test_tackle_button_says_open_shop(t) -> void:
	var panel := _fresh_panel()
	t.assert_true(panel != null, "ask_panel.tscn should instantiate")
	if panel == null:
		return
	panel.call("open_for", "shopkeeper")
	var btn := _shop_button(panel)
	t.assert_true(btn != null and btn.visible, "tackle talk should show the button")
	if btn != null:
		t.assert_eq(btn.text, "Open shop", "tackle shop button should be 'Open shop'")
	_root().remove_child(panel)
	panel.free()
