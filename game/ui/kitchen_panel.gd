extends CanvasLayer
# Kitchen screen (skeleton): open(id)/close()/is_open(), mouse + keyboard,
# fits an 800x600 window. Recipe ownership is SHARED with the inn: the real inn
# path (_open_business / open("inn")) writes FeatureStore.section("inn"), so
# dishes bought from Fumi show here as Cook rows whatever id the caller passes.
# The kitchen cooks only owned recipes and never sells. Cooking takes fish out
# of the real Creel via its public remove_at(index) and applies the dish buff
# with features/meal_buffs.gd; features/meal_hooks.gd (wired from Game's
# load/start path) expires it on Clock.day_changed and re-applies after a load.
# Placeholder names and prices only; no autoloads of its own.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Recipes := preload("res://game/scripts/features/recipes.gd")
const MealBuffss := preload("res://game/scripts/features/meal_buffs.gd")
const MealHooks := preload("res://game/scripts/features/meal_hooks.gd")
## The inn panel script: shared dish-detail wording (description, plain-word
## effect, fish needed) so both screens phrase a dish the same way.
const InnPanelScript := preload("res://game/ui/inn_panel.gd")

## The recipe-ownership section the inn's real path (open("inn")) writes.
const _OWN_SECTION := "inn"

@onready var _panel: PanelContainer = $KitchenBox
@onready var _coins_label: Label = $KitchenBox/VBox/Header/CoinsLabel
@onready var _meal_label: Label = $KitchenBox/VBox/Header/MealLabel
@onready var _recipe_scroll: ScrollContainer = $KitchenBox/VBox/RecipeScroll
@onready var _recipe_list: VBoxContainer = $KitchenBox/VBox/RecipeScroll/RecipeList
@onready var _empty_label: Label = $KitchenBox/VBox/EmptyLabel
@onready var _detail_label: Label = $KitchenBox/VBox/DetailsLabel
@onready var _msg_label: Label = $KitchenBox/VBox/MessageLabel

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
	_fit_panel()
	refresh()


## True while the panel is visible (open(id)/close()/is_open() contract).
func is_open() -> bool:
	return _panel != null and _panel.visible


## Open the panel. id is accepted for the station/business contract but the
## recipe-ownership section is the inn's ("inn"), so the caller's id never
## renames where the dishes live. The meal re-apply is wired from the game's
## load path (Game.apply_state), not from this open.
func open(_id: String = "") -> void:
	if _panel != null:
		_panel.visible = true
	_sel = 0
	_set_msg("")  # a stale status line must not carry over between opens
	_fit_panel()
	refresh()


func close() -> void:
	if _panel != null:
		_panel.visible = false


## The live recipe-ownership section — the inn's own section (section("inn")).
func _state() -> Dictionary:
	return FeatureStore.section(_OWN_SECTION)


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
	_update_details()


## Details of the hovered/selected dish: description, plain-word effect and
## the fish it needs (same wording as the inn, via inn_panel.gd's helpers).
func _update_details() -> void:
	if _detail_label == null:
		return
	var rid := ""
	var btn := selected_button()
	if btn != null and btn.has_meta("recipe_id"):
		rid = str(btn.get_meta("recipe_id"))
	var row := Recipes.recipe_of(rid) if rid != "" else {}
	_detail_label.text = InnPanelScript._detail_text(row) if not row.is_empty() else ""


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


## Rebuild the dish rows from data/recipes.json (placeholder labels: names come
## from the data file, nothing is hard-coded here). Only OWNED dishes are
## listed, as Cook rows live-enabled while the creel satisfies the ingredient
## rule; unknown dishes are not listed here — they are bought at the inn, never
## at home.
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
	var creel := _creel()
	var fish: Array = creel.items() if creel != null else []
	var owned := 0
	for raw in Recipes.load_recipes():
		var row := raw as Dictionary
		if row.is_empty():
			continue
		var rid := str(row.get("id", ""))
		if not Recipes.is_known(_state(), rid):
			continue  # not owned: the inn sells it, the kitchen never does
		var btn := Button.new()
		btn.text = "%s — Cook" % str(row.get("name", rid))
		btn.disabled = not Recipes.can_cook(_state(), rid, fish)
		btn.pressed.connect(cook.bind(rid))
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
		owned += 1
	if _empty_label != null:
		_empty_label.visible = owned == 0  # nothing owned: point at Fumi, not a blank box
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