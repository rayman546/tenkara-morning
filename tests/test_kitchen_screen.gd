extends RefCounted
## Kitchen screen (skeleton): open(id)/close()/is_open(), mouse + keyboard.
## Recipe ownership is shared with the inn (open("inn") writes section("inn")),
## so a dish bought at Fumi's inn shows up as a Cook row at the home kitchen
## station (open("kitchen")); the kitchen cooks owned dishes from the real
## Creel through Recipes/MealBuffss, the buff expires on Clock.day_changed and
## is re-applied by Game.apply_state through meal_hooks.gd (no panel needed).
## Tests drive the REAL UI path: actual recipe Buttons (pressed = what a mouse
## click emits) and real InputEvents through _unhandled_input. Placeholder
## names/prices only.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Recipes := preload("res://game/scripts/features/recipes.gd")
const MealBuffss := preload("res://game/scripts/features/meal_buffs.gd")
const MealHooks := preload("res://game/scripts/features/meal_hooks.gd")

const FISH_DISH := "iwana_kotsuzake"  # one species, buff carry_capacity +2
const NO_FISH_DISH := "onigiri"       # cheap dish, no fish needed
const FISH_ID := "fish_iwana_t1"
## The section the inn's real path (open("inn")) writes — shared ownership.
const OWN_SECTION := "inn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _creel() -> Node:
	return _root().get_node_or_null("Creel")


func _mods() -> Node:
	return _root().get_node_or_null("Modifiers")


func _make_panel() -> CanvasLayer:
	var scene := load("res://game/ui/kitchen_panel.tscn") as PackedScene
	assert(scene != null)
	var p := scene.instantiate() as CanvasLayer
	_root().add_child(p)
	return p


func _recipe_list(p: CanvasLayer) -> VBoxContainer:
	return p.get_node("KitchenBox/VBox/RecipeScroll/RecipeList") as VBoxContainer


func _dish_button(p: CanvasLayer, dish_id: String) -> Button:
	for ch in _recipe_list(p).get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("recipe_id")) == dish_id:
			return b
	return null


func _msg_label(p: CanvasLayer) -> Label:
	return p.get_node("KitchenBox/VBox/MessageLabel") as Label


func _make_inn() -> CanvasLayer:
	var scene := load("res://game/ui/inn_panel.tscn") as PackedScene
	assert(scene != null)
	var p := scene.instantiate() as CanvasLayer
	_root().add_child(p)
	return p


func _inn_list(p: CanvasLayer) -> VBoxContainer:
	return p.get_node("InnBox/VBox/RecipeScroll/RecipeList") as VBoxContainer


func _inn_button(p: CanvasLayer, dish_id: String) -> Button:
	for ch in _inn_list(p).get_children():
		var b := ch as Button
		if b != null and str(b.get_meta("recipe_id")) == dish_id:
			return b
	return null


func _inn_msg(p: CanvasLayer) -> Label:
	return p.get_node("InnBox/VBox/MessageLabel") as Label


## The shared confirm dialog's Buy button (job "confirm-others": every purchase
## asks first, so a test that buys must confirm the dialog).
func _confirm_buy(p: CanvasLayer) -> Button:
	var dlg := p.get_node_or_null("ConfirmDialog") as Control
	if dlg == null:
		return null
	return dlg.get_node_or_null("VBox/Buttons/BuyButton") as Button


## Own a dish through the public Recipes.buy_recipe (local money, no Game):
## the kitchen's ownership section is the inn's.
func _own(dish_id: String) -> void:
	Recipes.buy_recipe(FeatureStore.section(OWN_SECTION), dish_id, 99999.0)


func _dispatch(p: CanvasLayer, action: String) -> void:
	var ev := InputEventAction.new()
	ev.action = action
	ev.pressed = true
	p.call("_unhandled_input", ev)


func _drop(p: Node) -> void:
	_root().remove_child(p)
	p.free()


## Undo everything a test may have touched: recipe/meal state, the live
## Modifiers entries, the creel and the coin balance.
func _cleanup(p: CanvasLayer, saved_money: int, saved_fish: Array) -> void:
	var g := _game()
	if g != null:
		g.set("money", saved_money)
	var cr := _creel()
	if cr != null:
		cr.call("clear")
		for f in saved_fish:
			cr.call("add", f)
	var mods := _mods()
	if mods != null:
		MealBuffss.expire(FeatureStore.section(MealHooks.SECTION), mods)
	FeatureStore.clear()
	if p != null:
		_drop(p)


func _saved_fish() -> Array:
	var cr := _creel()
	return cr.items() if cr != null else []


func _saved_money() -> int:
	var g := _game()
	return int(g.get("money")) if g != null else 0


func test_scene_loads_and_open_close_contract(t) -> void:
	var saved_money := _saved_money()
	var saved_fish := _saved_fish()
	var p := _make_panel()
	t.assert_true(not p.is_open(), "closed before open()")
	p.call("open", "unit_contract")
	t.assert_true(p.is_open(), "open() shows the panel")
	_msg_label(p).text = "stale"
	p.call("close")
	t.assert_true(not p.is_open(), "close() hides the panel")
	p.call("open", "unit_contract")
	t.assert_eq(_msg_label(p).text, "", "open() clears the stale status line")
	_cleanup(p, saved_money, saved_fish)


func test_buttons_are_focus_none_and_close_is_last(t) -> void:
	var saved_money := _saved_money()
	var p := _make_panel()
	p.call("open", "unit_focus")
	for b in p.call("all_buttons"):
		var btn := b as Button
		t.assert_true(btn != null and btn.focus_mode == Control.FOCUS_NONE,
				"every button is FOCUS_NONE (keyboard selection is the only path)")
	p.call("move_selection", 999)
	var last: Button = p.call("selected_button")
	t.assert_eq(last.text, "Close", "the last button in keyboard order is Close")
	p.call("activate_selection")
	t.assert_true(not p.is_open(), "activating Close closes the panel")
	_cleanup(p, saved_money, [])


## The reviewer's path: buy through the inn (open("inn"), the real business
## id), then cook through the real kitchen station (open("kitchen")) — the
## ownership section is shared, so the inn buy shows up as a Cook row at home.
func test_buy_at_inn_then_cook_at_kitchen(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	var saved_fish := _saved_fish()
	var mods := _mods()
	if mods == null:
		t.assert_true(false, "Modifiers autoload missing")
		return
	g.set("money", 400)
	var inn := _make_inn()
	inn.call("open", "inn")
	var buy_btn := _inn_button(inn, NO_FISH_DISH)
	t.assert_true(buy_btn != null and not buy_btn.disabled, "unbought dish is buyable at the inn")
	buy_btn.pressed.emit()
	var cb := _confirm_buy(inn)
	t.assert_true(cb != null, "the inn buy must ask through the confirm dialog")
	if cb != null:
		cb.pressed.emit()
	var sec: Dictionary = FeatureStore.section(OWN_SECTION)
	t.assert_true(Recipes.is_known(sec, NO_FISH_DISH), "the inn buy recorded the dish")
	t.assert_eq(int(g.get("money")), 400 - int(Recipes.recipe_of(NO_FISH_DISH).get("price", 0)),
			"coins charged for the dish")
	t.assert_true(_inn_msg(inn).text.begins_with("Bought"),
			"the inn reports the buy: %s" % _inn_msg(inn).text)
	inn.call("close")
	_drop(inn)
	var p := _make_panel()
	p.call("open", "kitchen")
	var cook_btn := _dish_button(p, NO_FISH_DISH)
	t.assert_true(cook_btn != null and not cook_btn.disabled,
			"the inn-bought dish is a Cook row at home: %s" % (cook_btn.text if cook_btn != null else "<missing>"))
	cook_btn.pressed.emit()
	t.assert_true(MealBuffss.is_active(FeatureStore.section(MealHooks.SECTION)), "the meal buff is recorded")
	t.assert_eq(mods.get_stat("carry_capacity", 5.0), 6.0, "the buff is live on the Modifiers node")
	t.assert_true(_msg_label(p).text.begins_with("You feel"), "cook reports success: %s" % _msg_label(p).text)
	p.call("close")
	_cleanup(p, saved_money, saved_fish)


func test_cook_consumes_creel_fish_and_applies_buff(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	var saved_fish := _saved_fish()
	var mods := _mods()
	if mods == null:
		t.assert_true(false, "Modifiers autoload missing")
		return
	_own(FISH_DISH)
	var cr := _creel()
	t.assert_true(cr != null, "Creel autoload missing")
	if cr == null:
		return
	var fish := {"species_id": FISH_ID}
	cr.call("add", fish)
	var p := _make_panel()
	p.call("open", "kitchen")
	var cook_btn := _dish_button(p, FISH_DISH)
	t.assert_true(cook_btn != null and not cook_btn.disabled, "owned dish is cookable with the fish in the creel")
	t.assert_eq(int(cr.call("count")), 1, "fish still in the creel before cooking")
	cook_btn.pressed.emit()
	t.assert_eq(int(cr.call("count")), 0, "cooking took the fish out of the creel (public remove_at)")
	var meal_sec: Dictionary = FeatureStore.section(MealHooks.SECTION)
	t.assert_true(MealBuffss.is_active(meal_sec), "the meal buff is recorded")
	t.assert_eq(str(MealBuffss.active(meal_sec).get("name", "")), str(Recipes.recipe_of(FISH_DISH).get("name", "")),
			"the meal carries the dish name")
	t.assert_eq(mods.get_stat("carry_capacity", 5.0), 7.0, "the buff is live on the Modifiers node")
	t.assert_true(_msg_label(p).text.begins_with("You feel"), "cook reports success: %s" % _msg_label(p).text)
	p.call("close")
	_cleanup(p, saved_money, saved_fish)


func test_cook_refused_without_fish(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	var saved_fish := _saved_fish()
	_own(FISH_DISH)
	var p := _make_panel()
	p.call("open", "kitchen")
	var cook_btn := _dish_button(p, FISH_DISH)
	t.assert_true(cook_btn != null and cook_btn.disabled, "no matching fish: the Cook row is greyed")
	cook_btn.set("disabled", false)  # force the press: the cook path must refuse
	cook_btn.pressed.emit()
	t.assert_true(not MealBuffss.is_active(FeatureStore.section(MealHooks.SECTION)), "no meal applied")
	t.assert_true(_msg_label(p).text.begins_with("Not enough fish"), "refusal message: %s" % _msg_label(p).text)
	p.call("close")
	_cleanup(p, saved_money, saved_fish)


func test_keyboard_navigation_via_unhandled_input(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	var saved_fish := _saved_fish()
	_own(NO_FISH_DISH)
	var p := _make_panel()
	p.call("open", "kitchen")
	var n: int = (p.call("all_buttons") as Array).size()
	t.assert_true(n >= 2, "dish rows plus a Close button exist")
	_dispatch(p, "move_down")
	t.assert_true((p.call("selected_button") as Button) != null, "move_down keeps a valid selection")
	_dispatch(p, "move_up")
	t.assert_eq((p.call("selected_button") as Button).text, (_dish_button(p, _first_recipe_id(p))).text,
			"move_up returns to the first dish row")
	# ui_accept on Close closes the panel (real InputEvent path).
	p.call("move_selection", n)
	_dispatch(p, "ui_accept")
	t.assert_true(not p.is_open(), "ui_accept on Close closes the panel")
	_cleanup(p, saved_money, saved_fish)


func _first_recipe_id(p: CanvasLayer) -> String:
	var first := _recipe_list(p).get_child(0) as Button
	return str(first.get_meta("recipe_id")) if first != null else ""


func test_day_changed_expires_the_meal(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	var saved_fish := _saved_fish()
	var mods := _mods()
	if mods == null:
		t.assert_true(false, "Modifiers autoload missing")
		return
	_own(NO_FISH_DISH)
	var p := _make_panel()
	p.call("open", "kitchen")
	var cook_btn := _dish_button(p, NO_FISH_DISH)
	t.assert_true(cook_btn != null and not cook_btn.disabled, "fish-free dish is cookable with an empty creel")
	cook_btn.pressed.emit()
	t.assert_true(MealBuffss.is_active(FeatureStore.section(MealHooks.SECTION)), "meal applied before the new day")
	t.assert_true(mods.get_stat("carry_capacity", 5.0) > 5.0, "buff live before the new day")
	# Free the panel (leaving an area frees custom business panels): the expiry
	# hook must outlive it, so the meal still expires after the day rolls over.
	p.call("close")
	_drop(p)
	var clock := _root().get_node_or_null("Clock")
	t.assert_true(clock != null, "Clock autoload missing")
	if clock != null:
		clock.call("emit_signal", "day_changed", 99)
	t.assert_true(not MealBuffss.is_active(FeatureStore.section(MealHooks.SECTION)),
			"day_changed expired the meal record even after the panel was freed")
	t.assert_eq(mods.get_stat("carry_capacity", 5.0), 5.0, "day_changed removed the buff from Modifiers")
	_cleanup(null, saved_money, saved_fish)


func test_restore_after_load_reapplies_the_meal(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var saved_money := int(g.get("money"))
	var saved_fish := _saved_fish()
	var mods := _mods()
	if mods == null:
		t.assert_true(false, "Modifiers autoload missing")
		return
	_own(NO_FISH_DISH)
	var p := _make_panel()
	p.call("open", "kitchen")
	_dish_button(p, NO_FISH_DISH).pressed.emit()  # cook the fish-free dish
	t.assert_true(MealBuffss.is_active(FeatureStore.section(MealHooks.SECTION)), "meal applied")
	var blob: Dictionary = g.call("serialize_state")
	p.call("close")
	_drop(p)
	# Wipe the live state and the live modifiers (a load starts them empty),
	# then restore through the real save path: the load itself re-applies the
	# meal (Game.apply_state wires MealHooks), with no panel ever opened.
	FeatureStore.clear()
	mods.call("clear")
	g.call("apply_state", blob)
	t.assert_true(MealBuffss.is_active(FeatureStore.section(MealHooks.SECTION)),
			"the restored record is in the FeatureStore")
	t.assert_eq(mods.get_stat("carry_capacity", 5.0), 6.0,
			"the load re-applied the meal without opening any panel")
	# The expiry hook is wired from the load path too: a day roll kills it.
	var clock := _root().get_node_or_null("Clock")
	t.assert_true(clock != null, "Clock autoload missing")
	if clock != null:
		clock.call("emit_signal", "day_changed", 99)
	t.assert_true(not MealBuffss.is_active(FeatureStore.section(MealHooks.SECTION)),
			"day_changed expired the restored meal without the kitchen ever opening")
	_cleanup(null, saved_money, saved_fish)


func test_fits_800x600(t) -> void:
	# Window sizing follows tests/test_ui_fit.gd: root is the Window; set the
	# size, then read the viewport's visible rect. Layout settling drives the
	# engine's real sort (no hand-written geometry) with rows populated and a
	# genuinely long multi-sentence message (measured against a one-line one).
	var win := _root() as Window
	var saved_size := win.size
	win.size = Vector2i(800, 600)
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		win.size = saved_size
		return
	var saved_money := int(g.get("money"))
	var saved_fish := _saved_fish()
	g.set("money", 0)
	var cr := _creel()
	if cr != null:
		cr.call("clear")  # no fish: the owned Cook row is greyed
	_own(FISH_DISH)
	var p := _make_panel()
	p.call("open", "kitchen")
	var first := _dish_button(p, FISH_DISH)
	t.assert_true(first != null and first.disabled, "the owned row is populated and greyed without its fish")
	var msg := _msg_label(p)
	# A long multi-sentence status line: it must wrap, not run off the window.
	var long_text := ("Not enough coins for %s. The hearth is lit from dawn to dusk and the "
			+ "pot is always warm, so come back when the purse is fuller — a cold meal "
			+ "costs more than a bought recipe, and the smoke drifts down toward the river "
			+ "where the fish are rising.") % str(Recipes.recipe_of(NO_FISH_DISH).get("name", NO_FISH_DISH))
	msg.text = long_text
	_settle(p, win)
	var long_h := msg.get_global_rect().size.y
	msg.text = "Short."
	_settle(p, win)
	var short_h := msg.get_global_rect().size.y
	msg.text = long_text
	_settle(p, win)
	t.assert_true(long_h > short_h * 1.5,
			"the long message wraps to multiple lines (long %.1f px vs one line %.1f px)" % [long_h, short_h])
	var vp := p.get_viewport().get_visible_rect()
	var box := p.get_node("KitchenBox") as Control
	t.assert_true(box != null, "KitchenBox present")
	t.assert_true(_inside(box.get_global_rect(), vp), "box inside the viewport at 800x600")
	t.assert_true(box.size.x <= 800.0 and box.size.y <= 600.0, "box stays within 800x600")
	for btn in p.call("all_buttons"):
		var b := btn as Control
		t.assert_true(_inside(b.get_global_rect(), vp),
				"button rect %s inside the viewport at 800x600" % str(b.get_global_rect()))
	t.assert_true(_inside(msg.get_global_rect(), vp), "wrapped message inside the viewport")
	p.call("close")
	_cleanup(p, saved_money, saved_fish)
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