extends CanvasLayer
# Inn screen (skeleton): open(id)/close()/is_open(), mouse + keyboard, fits an
# 800x600 window. Recipe state lives in FeatureStore.section(<id>) and goes
# through the static helpers in features/recipes.gd; coins are charged off the
# real Game.money balance. Placeholder names and prices only; no autoloads.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Recipes := preload("res://game/scripts/features/recipes.gd")

const _SECTION_DEFAULT := "inn_recipes"
## The shared confirm dialog (game/ui/confirm_dialog.tscn): every purchase
## asks first, so a stray click never charges coins. Built in _ready (the
## scene has no confirm node), so every caller gets the dialog.
const _CONFIRM_SCENE := "res://game/ui/confirm_dialog.tscn"

@onready var _panel: PanelContainer = $InnBox
@onready var _coins_label: Label = $InnBox/VBox/Header/CoinsLabel
@onready var _recipe_scroll: ScrollContainer = $InnBox/VBox/RecipeScroll
@onready var _recipe_list: VBoxContainer = $InnBox/VBox/RecipeScroll/RecipeList
@onready var _msg_label: Label = $InnBox/VBox/MessageLabel

## FeatureStore section the bought recipes live in (open(id) may rename it).
var _section := _SECTION_DEFAULT
## Keyboard selection index into all_buttons().
var _sel := 0
## Scene rect of InnBox (full size); _fit_panel() clamps it to the window.
var _box_full := Rect2()
## The confirm dialog built in _ready() (null in a bare harness that cannot
## load the scene: the direct buy path then runs, so no caller gets stuck).
var _confirm: PanelContainer = null


func _ready() -> void:
	var close_btn := get_node_or_null("InnBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	var scene := load(_CONFIRM_SCENE) as PackedScene
	if scene != null:
		_confirm = scene.instantiate() as PanelContainer
		if _confirm != null:
			_confirm.name = "ConfirmDialog"
			add_child(_confirm)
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


## Open the panel. id names the FeatureStore section the recipes live in
## (default "inn_recipes"), so several callers can share one panel.
func open(id: String = "") -> void:
	if id != "":
		_section = id
	if _panel != null:
		_panel.visible = true
	_sel = 0
	_set_msg("")  # a stale status line must not carry over between opens
	_fit_panel()
	refresh()


func close() -> void:
	if _panel != null:
		_panel.visible = false
	if _confirm != null and _confirm.visible:
		_confirm.call("cancel")


## The live FeatureStore section for the current id.
func _state() -> Dictionary:
	return FeatureStore.section(_section)


func _game() -> Node:
	var root := get_tree().root if get_tree() != null else null
	return root.get_node_or_null("Game") if root != null else null


## The coins on hand (0 when no Game node exists in a bare harness).
func _money() -> int:
	var g := _game()
	return int(g.get("money")) if g != null else 0


## Ask-first purchase (job "confirm-others"): an unowned dish asks "Buy <name>
## for <price> coins?" through the shared confirm dialog and only the confirmed
## Buy runs buy_recipe. A known dish is not a purchase, so its refusal is shown
## directly; without a dialog node the direct path runs (never stuck).
func _request_buy(recipe_id: String) -> void:
	if Recipes.is_known(_state(), recipe_id):
		buy_recipe(recipe_id)
		return
	var row := Recipes.recipe_of(recipe_id)
	if _confirm != null and _confirm.has_method("ask"):
		_confirm.ask("Buy %s for %d coins?" % [str(row.get("name", recipe_id)), int(row.get("price", 0))],
				buy_recipe.bind(recipe_id))
		return
	buy_recipe(recipe_id)


## One dish row: buy it for coins through Recipes.buy_recipe, charging the real
## Game.money balance. Known dishes and short purses are refused here.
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


func _set_msg(text: String) -> void:
	if _msg_label != null:
		_msg_label.text = text


## All buttons in keyboard order: the dish rows, then Close.
func all_buttons() -> Array:
	var out: Array = []
	if _recipe_list != null:
		for ch in _recipe_list.get_children():
			if ch is Button:
				out.append(ch)
	var close_btn := get_node_or_null("InnBox/VBox/Header/CloseButton") as Button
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
## prices come from the data file, nothing is hard-coded here).
func refresh() -> void:
	if _coins_label != null:
		_coins_label.text = "Coins: %d" % _money()
	if _recipe_list == null:
		return
	for ch in _recipe_list.get_children():
		_recipe_list.remove_child(ch)
		ch.queue_free()
	var money := _money()
	for raw in Recipes.load_recipes():
		var row := raw as Dictionary
		if row.is_empty():
			continue
		var rid := str(row.get("id", ""))
		var known: bool = Recipes.is_known(_state(), rid)
		var price := int(row.get("price", 0))
		var btn := Button.new()
		btn.text = "%s — %s" % [str(row.get("name", rid)), "Known" if known else "%d coins" % price]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Keyboard path only: a click must not leave a button focused, or
		# ui_accept would fire that stale button instead of _sel.
		btn.focus_mode = Control.FOCUS_NONE
		btn.disabled = known or money < price
		btn.set_meta("recipe_id", rid)
		btn.pressed.connect(_request_buy.bind(rid))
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
