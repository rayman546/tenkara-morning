extends RefCounted
## Dish descriptions (job "dish-descriptions"): every recipe in
## data/recipes.json carries a one-sentence placeholder description, the inn
## and the kitchen both show — for the hovered/selected dish — its
## description, the meal effect in plain words and the fish it needs, and the
## kitchen shows "No recipes yet. Fumi at the inn sells them." when no recipe
## is owned. This test buys a recipe at the inn through the real UI path and
## then sees it listed and cookable in the kitchen.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Recipes := preload("res://game/scripts/features/recipes.gd")
const MealBuffss := preload("res://game/scripts/features/meal_buffs.gd")
const MealHooks := preload("res://game/scripts/features/meal_hooks.gd")

const DISH := "onigiri"  # cheap fish-free dish, buyable and instantly cookable


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _make_inn() -> CanvasLayer:
	var scene := load("res://game/ui/inn_panel.tscn") as PackedScene
	assert(scene != null)
	var p := scene.instantiate() as CanvasLayer
	_root().add_child(p)
	return p


func _make_kitchen() -> CanvasLayer:
	var scene := load("res://game/ui/kitchen_panel.tscn") as PackedScene
	assert(scene != null)
	var p := scene.instantiate() as CanvasLayer
	_root().add_child(p)
	return p


func _inn_list(p: CanvasLayer) -> VBoxContainer:
	return p.get_node("InnBox/VBox/RecipeScroll/RecipeList") as VBoxContainer


func _kitchen_list(p: CanvasLayer) -> VBoxContainer:
	return p.get_node("KitchenBox/VBox/RecipeScroll/RecipeList") as VBoxContainer


func _list_button(list: VBoxContainer, dish_id: String) -> Button:
	for ch in list.get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("recipe_id")) == dish_id:
			return b
	return null


func _list_index(list: VBoxContainer, dish_id: String) -> int:
	for i in list.get_child_count():
		var b := list.get_child(i) as Button
		if b != null and str(b.get_meta("recipe_id")) == dish_id:
			return i
	return -1


func _confirm_buy(p: CanvasLayer) -> Button:
	var dlg := p.get_node_or_null("ConfirmDialog") as Control
	if dlg == null:
		return null
	return dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button


func _detail(p: CanvasLayer, path: String) -> Label:
	return p.get_node(path) as Label


func _drop(p: Node) -> void:
	_root().remove_child(p)
	p.free()


## Every recipe in the data file carries a non-empty placeholder description.
func test_every_recipe_has_a_description(t) -> void:
	var rows: Array = Recipes.load_recipes()
	t.assert_true(not rows.is_empty(), "data/recipes.json parses with recipes")
	for raw in rows:
		var row := raw as Dictionary
		t.assert_true(not str(row.get("description", "")).strip_edges().is_empty(),
				"recipe %s has a description" % str(row.get("id", "?")))


## The inn shows the selected dish's description, plain-word effect and fish.
func test_inn_details_for_selected_dish(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	# With Game.money 0 every row is greyed and the nav lands on Close; fund the
	# purse so the dish row is enabled and move_selection(idx) really parks there.
	g.set("money", 9999)
	var p := _make_inn()
	p.call("open", "unit_dish_detail")
	var list := _inn_list(p)
	var idx := _list_index(list, DISH)
	t.assert_true(idx >= 0, "the dish row exists in the inn list")
	if idx < 0:
		p.call("close")
		_drop(p)
		g.set("money", saved_money)
		FeatureStore.clear()
		return
	p.call("move_selection", idx)
	var label := _detail(p, "InnBox/VBox/DetailsLabel")
	t.assert_true(label != null, "the inn has a details label")
	if label == null:
		p.call("close")
		_drop(p)
		g.set("money", saved_money)
		FeatureStore.clear()
		return
	var row := Recipes.recipe_of(DISH)
	t.assert_true(label.text.contains(str(row.get("description", ""))),
			"details carry the dish description: %s" % label.text)
	t.assert_true(label.text.contains("Effect:"),
			"details carry the meal effect: %s" % label.text)
	t.assert_true(label.text.contains("Needs"),
			"details carry the fish the dish needs: %s" % label.text)
	p.call("close")
	_drop(p)
	g.set("money", saved_money)
	FeatureStore.clear()


## Buy a recipe at the inn through the real UI path, then see it listed and
## cookable in the kitchen with the same details.
func test_buy_at_inn_then_listed_and_cookable_in_kitchen(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	g.set("money", 400)
	var inn := _make_inn()
	inn.call("open", "inn")
	var buy_btn := _list_button(_inn_list(inn), DISH)
	t.assert_true(buy_btn != null and not buy_btn.disabled, "the dish is buyable at the inn")
	if buy_btn == null:
		inn.call("close")
		_drop(inn)
		g.set("money", saved_money)
		FeatureStore.clear()
		return
	buy_btn.pressed.emit()
	var cb := _confirm_buy(inn)
	t.assert_true(cb != null, "the buy asks through the confirm dialog")
	if cb != null:
		cb.pressed.emit()
	t.assert_true(Recipes.is_known(FeatureStore.section("inn"), DISH), "the inn buy recorded the dish")
	inn.call("close")
	_drop(inn)
	# The kitchen lists what the inn sold: a Cook row, enabled (onigiri needs
	# no fish), with the description and effect shown for the selection.
	var k := _make_kitchen()
	k.call("open", "kitchen")
	var cook_btn := _list_button(_kitchen_list(k), DISH)
	t.assert_true(cook_btn != null, "the inn-bought dish is listed in the kitchen")
	if cook_btn == null:
		k.call("close")
		_drop(k)
		g.set("money", saved_money)
		FeatureStore.clear()
		return
	t.assert_true(not cook_btn.disabled, "the dish is cookable in the kitchen")
	var idx := _list_index(_kitchen_list(k), DISH)
	k.call("move_selection", idx)
	var label := _detail(k, "KitchenBox/VBox/DetailsLabel")
	t.assert_true(label != null, "the kitchen has a details label")
	if label != null:
		var row := Recipes.recipe_of(DISH)
		t.assert_true(label.text.contains(str(row.get("description", ""))),
				"kitchen details carry the description: %s" % label.text)
		t.assert_true(label.text.contains("Effect:"),
				"kitchen details carry the effect: %s" % label.text)
	# Cooking works through the listed row.
	var mods: Node = _root().get_node_or_null("Modifiers")
	cook_btn.pressed.emit()
	t.assert_true(MealBuffss.is_active(FeatureStore.section(MealHooks.SECTION)),
			"cooking the inn-bought dish applies the meal")
	k.call("close")
	_drop(k)
	if mods != null:
		MealBuffss.expire(FeatureStore.section(MealHooks.SECTION), mods)
	g.set("money", saved_money)
	FeatureStore.clear()


## With nothing owned the kitchen shows the hint, not a blank box.
func test_kitchen_empty_hint(t) -> void:
	FeatureStore.clear()
	var k := _make_kitchen()
	k.call("open", "kitchen")
	var hint := k.get_node_or_null("KitchenBox/VBox/EmptyLabel") as Label
	t.assert_true(hint != null, "the kitchen has an empty-state label")
	if hint != null:
		t.assert_true(hint.visible, "the empty-state label is visible with no recipes owned")
		t.assert_true(hint.text.contains("No recipes yet"),
				"the hint says there are no recipes: %s" % hint.text)
		t.assert_true(hint.text.contains("Fumi"),
				"the hint points at Fumi at the inn: %s" % hint.text)
	t.assert_eq(_kitchen_list(k).get_child_count(), 0, "no dish rows while nothing is owned")
	k.call("close")
	_drop(k)
	FeatureStore.clear()