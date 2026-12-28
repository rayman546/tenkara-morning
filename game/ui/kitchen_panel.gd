extends CanvasLayer
# Kitchen screen (skeleton): open(id)/close()/is_open(), mouse + keyboard,
# fits an 800x600 window. Recipe state lives in FeatureStore.section(<id>) and
# goes through the static helpers in features/recipes.gd; cooking takes fish
# out of the real Creel via its public remove_at(index) and applies the dish
# buff with features/meal_buffs.gd; features/meal_hooks.gd expires it on
# Clock.day_changed and re-applies it after a load. Placeholder names and
# prices only; no autoloads of its own.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Recipes := preload("res://game/scripts/features/recipes.gd")
const MealBuffss := preload("res://game/scripts/features/meal_buffs.gd")
const MealHooks := preload("res://game/scripts/features/meal_hooks.gd")

const _SECTION_DEFAULT := "kitchen"

@onready var _panel: PanelContainer = $KitchenBox
@onready var _coins_label: Label = $KitchenBox/VBox/Header/CoinsLabel
@onready var _meal_label: Label = $KitchenBox/VBox/Header/MealLabel
@onready var _recipe_scroll: ScrollContainer = $KitchenBox/VBox/RecipeScroll
@onready var _recipe_list: VBoxContainer = $KitchenBox/VBox/RecipeScroll/RecipeList
@onready var _msg_label: Label = $KitchenBox/VBox/MessageLabel

## FeatureStore section the recipes live in (open(id) may rename it).
var _section := _SECTION_DEFAULT
## Keyboard selection index into all_buttons().
var _sel := 0
## Scene rect of KitchenBox (full size); _fit_panel() clamps it to the window.
var _box_full := Rect2()


func _ready() -> void:
	var close_btn := get_node_or_null("KitchenBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	if _panel != null:
		_box_full = Rect2(_panel.offset_left, _panel.offset_top,
				_panel.offset_right - _panel.offset_left,
				_panel.offset_bottom - _panel.offset_top)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit_panel)
	_attach_hooks()
	_fit_panel()
	refresh()


## Wire the day-changed expiry through meal_hooks.gd. The hooks are static:
## the hook outlives this panel (custom business panels are freed when the
## player leaves an area), so the meal keeps expiring. A bare harness without
## Clock/Modifiers simply wires nothing.
func _attach_hooks() -> void:
	var root := get_tree().root if get_tree() != null else null
	if root != null:
		MealHooks.attach(root.get_node_or_null("Clock"), root.get_node_or_null("Modifiers"))


## True while the panel is visible (open(id)/close()/is_open() contract).
func is_open() -> bool:
	return _panel != null and _panel.visible


## Open the panel. id names the FeatureStore section the recipes live in
## (default "kitchen"), so several callers can share one panel.
func open(id: String = "") -> void:
	if id != "":
		_section = id
	if _panel != null:
		_panel.visible = true
	_sel = 0
	_set_msg("")  # a stale status line must not carry over between opens
	# Re-apply the stored meal after a save load restored the FeatureStore
	# (no-op when no meal is recorded); then repaint.
	MealHooks.restore_after_load()
	_fit_panel()
	refresh()


func close() -> void:
	if _panel != null:
		_panel.visible = false


## The live FeatureStore section for the current id.
func _state() -> Dictionary:
	return FeatureStore.section(_section)


func _root() -> Node:
	return get_tree().root if get_tree() != null else null


func _game() -> Node:
	var root := _root()
	return root.get_node_or_null("Game") if root != null else null


func _creel() -> Node:
	var root := _root()
	return root.get_node_or_null("Creel") if root != null else null


func _modifiers() -> Node:
	var root := _root()
	return root.get_node_or_null("Modifiers") if root != null else null


## The coins on hand (0 when no Game node exists in a bare harness).
func _money() -> int:
	var g := _game()
	return int(g.get("money")) if g != null else 0


func _set_msg(text: String) -> void:
	if _msg_label != null:
		_msg_label.text = text


## Buy a dish: costs coins off the real Game.money balance (Recipes.buy_recipe).
func buy_recipe(recipe_id: String) -> void:
	var g := _game()
	if g == null:
		_set_msg("No Game — nothing to buy.")
		return
	var row := Recipes.recipe_of(recipe_id)
	if row.is_empty():
		_set_msg("No such dish.")
		return
	if Recipes.is_known(_state(), recipe_id):
		_set_msg("Already know %s." % str(row.get("name", recipe_id)))
		return
	var price := int(row.get("price", 0))
	var res := Recipes.buy_recipe(_state(), recipe_id, float(_money()))
	if not bool(res.get("ok", false)):
		_set_msg("Not enough coins for %s (%d needed)." % [str(row.get("name", recipe_id)), price])
		return
	g.set("money", int(res.get("money", _money())))
	_set_msg("Bought %s for %d coins." % [str(row.get("name", recipe_id)), price])
	refresh()


## Cook a dish: needs it owned (Recipes.is_known) and its ingredient rule met
## by the creel (Recipes.can_cook). Cooking takes the matching fish out of the
## real Creel with the public remove_at(index), then applies the dish buff with
## meal_buffs.apply_meal into the fixed "meal" section.
func cook(recipe_id: String) -> void:
	var row := Recipes.recipe_of(recipe_id)
	if row.is_empty():
		_set_msg("No such dish.")
		return
	if not Recipes.is_known(_state(), recipe_id):
		_set_msg("You don't know the recipe for %s yet." % str(row.get("name", recipe_id)))
		return
	var creel := _creel()
	var fish: Array = creel.items() if creel != null else []
	if not Recipes.can_cook(_state(), recipe_id, fish):
		_set_msg("Not enough fish in the creel for %s." % str(row.get("name", recipe_id)))
		return
	var mods := _modifiers()
	if mods == null:
		_set_msg("No Modifiers node — the meal cannot take hold.")
		return
	# Recipes.cook removes from the array it is given; hand it a copy and let
	# the real Creel lose the fish through its public remove_at(index).
	var res := Recipes.cook(_state(), recipe_id, fish.duplicate(true))
	if not bool(res.get("ok", false)):
		_set_msg("The creel fish no longer match %s." % str(row.get("name", recipe_id)))
		return
	var used := int(res.get("used_index", -1))
	if used >= 0 and creel != null:
		creel.call("remove_at", used)
	var buff := {"name": str(row.get("name", recipe_id)), "mods": [res.get("buff", {})]}
	var applied := MealBuffss.apply_meal(FeatureStore.section(MealHooks.SECTION), buff, mods)
	_set_msg(str(applied.get("message", "Cooked.")))
	refresh()


## All buttons in keyboard order: the dish rows, then Close.
func all_buttons() -> Array:
	var out: Array = []
	if _recipe_list != null:
		for ch in _recipe_list.get_children():
			if ch is Button:
				out.append(ch)
	var close_btn := get_node_or_null("KitchenBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		out.append(close_btn)
	return out


func move_selection(delta: int) -> void:
	var n: int = all_buttons().size()
	if n == 0:
		_sel = 0
		return
	_sel = clampi(_sel + delta, 0, n - 1)
	_update_selection_highlight()


func selected_button() -> Button:
	var btns := all_buttons()
	if btns.is_empty():
		return null
	return btns[clampi(_sel, 0, btns.size() - 1)] as Button


func activate_selection() -> void:
	var b := selected_button()
	if b != null and not b.disabled:
		b.pressed.emit()


func _update_selection_highlight() -> void:
	for i in all_buttons().size():
		var b := all_buttons()[i] as Button
		b.modulate = Color(1.25, 1.25, 1.05) if i == _sel else Color(0.78, 0.78, 0.78)


func _unhandled_input(event: InputEvent) -> void:
	if _panel == null or not _panel.visible:
		return
	if event.is_action_pressed("move_up"):
		move_selection(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down"):
		move_selection(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		activate_selection()
		get_viewport().set_input_as_handled()


## Rebuild the dish rows from data/recipes.json (placeholder labels: names and
## prices come from the data file, nothing is hard-coded here). Unknown dishes
## are Buy rows; known dishes are Cook rows, live-enabled only while the creel
## still satisfies the ingredient rule.
func refresh() -> void:
	if _coins_label != null:
		_coins_label.text = "Coins: %d" % _money()
	if _meal_label != null:
		var live := MealBuffss.active(FeatureStore.section(MealHooks.SECTION))
		_meal_label.text = "Meal: %s" % str(live.get("name", "none")) if not live.is_empty() else "Meal: none"
	if _recipe_list == null:
		return
	for ch in _recipe_list.get_children():
		_recipe_list.remove_child(ch)
		ch.queue_free()
	var money := _money()
	var creel := _creel()
	var fish: Array = creel.items() if creel != null else []
	for raw in Recipes.load_recipes():
		var row := raw as Dictionary
		if row.is_empty():
			continue
		var rid := str(row.get("id", ""))
		var known: bool = Recipes.is_known(_state(), rid)
		var name_txt := str(row.get("name", rid))
		var btn := Button.new()
		if known:
			btn.text = "%s — Cook" % name_txt
			btn.disabled = not Recipes.can_cook(_state(), rid, fish)
			btn.pressed.connect(cook.bind(rid))
		else:
			var price := int(row.get("price", 0))
			btn.text = "%s — %d coins" % [name_txt, price]
			btn.disabled = money < price
			btn.pressed.connect(buy_recipe.bind(rid))
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Keyboard path only: a click must not leave a button focused, or
		# ui_accept would fire that stale button instead of _sel.
		btn.focus_mode = Control.FOCUS_NONE
		btn.set_meta("recipe_id", rid)
		btn.mouse_entered.connect(func() -> void:
			_sel = btn.get_index()
			_update_selection_highlight()
		)
		_recipe_list.add_child(btn)
	_sel = clampi(_sel, 0, maxi(0, all_buttons().size() - 1))
	_update_selection_highlight()


## Panel stays inside the viewport, centred at its scene size capped to the
## window minus a margin (same shape as ShopPanel._fit_box, docs/design/
## 2026-12-18-ui-fit.md).
func _fit_panel() -> void:
	if _panel == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vs := vp.get_visible_rect().size
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	var pref := _box_full.size if _box_full.size != Vector2.ZERO else Vector2(640.0, 450.0)
	var w := minf(pref.x, maxf(320.0, vs.x - 24.0))
	var h := minf(pref.y, maxf(160.0, vs.y - 24.0))
	_panel.offset_left = -w * 0.5
	_panel.offset_top = -h * 0.5
	_panel.offset_right = w * 0.5
	_panel.offset_bottom = h * 0.5