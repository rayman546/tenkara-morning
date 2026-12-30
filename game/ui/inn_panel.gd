extends CanvasLayer
# Inn screen (skeleton): open(id)/close()/is_open(), mouse + keyboard +
# controller (game/ui/panel_nav.gd: ui_up/ui_down/ui_accept/ui_cancel carry
# the joypad d-pad and stick), fits an 800x600 window. Recipe state lives in FeatureStore.section(<id>) and goes
# through the static helpers in features/recipes.gd; coins are charged off the
# real Game.money balance. Placeholder names and prices only; no autoloads.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Recipes := preload("res://game/scripts/features/recipes.gd")


## The inn's PanelNav subclass: every selection change (including the ones
## bind()/select() cause) is reported to the owner so the panel syncs its
## _sel, scrolls the recipe list to keep the row in view and refreshes the
## dish details (game/ui/panel_nav.gd owns ui_up/ui_down/ui_accept/ui_cancel,
## which already carry the joypad d-pad and stick).
class _InnNav extends PanelNav:
	## The owning inn panel (notified on every selection change).
	var owner_panel: Node = null

	func _refresh() -> void:
		super._refresh()
		if owner_panel != null and is_instance_valid(owner_panel):
			owner_panel.call("_on_nav_moved")

const _SECTION_DEFAULT := "inn_recipes"
## The shared confirm dialog (game/ui/confirm_dialog.tscn): every purchase
## asks first, so a stray click never charges coins. Built in _ready (the
## scene has no confirm node), so every caller gets the dialog.
const _CONFIRM_SCENE := "res://game/ui/confirm_dialog.tscn"

@onready var _panel: PanelContainer = $InnBox
@onready var _coins_label: Label = $InnBox/VBox/Header/CoinsLabel
@onready var _recipe_scroll: ScrollContainer = $InnBox/VBox/RecipeScroll
@onready var _recipe_list: VBoxContainer = $InnBox/VBox/RecipeScroll/RecipeList
@onready var _detail_label: Label = $InnBox/VBox/DetailsLabel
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
## The selection helper (game/ui/panel_nav.gd) bound to all_buttons(): owns
## the ui_up/ui_down/ui_accept/ui_cancel handling (joypad d-pad + stick ride
## the built-in actions), so a controller can work the whole inn. Created in
## _ready under InnBox; _sel stays the programmatic mirror for keybot and the
## move_selection()/selected_button()/activate_selection() API.
var _nav: PanelNav = null

## Plain-word phrasing of each meal buff stat (shared with kitchen_panel.gd).
const _EFFECT_WORDS := {
	"bite_window": "Stays in the bite window longer",
	"carry_capacity": "Carry more fish home",
	"sell_price": "Sell the catch for more",
	"move_speed": "Walk a little faster",
	"idle_rate_mul": "Bites come faster while idling",
	"reach_m": "Reach a little farther with the cast",
	"line_length_m": "Longer line out on the water",
	"idle_size_cap": "Idle fish can grow bigger",
}

## Lazy species id -> name map from data/species.json (shared with kitchen).
static var _species_names: Dictionary = {}


## Species display name for an id (falls back to the id itself).
static func _species_name(species_id: String) -> String:
	if _species_names.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/species.json")) \
				if FileAccess.file_exists("res://data/species.json") else null
		if parsed is Dictionary:
			for raw in (parsed as Dictionary).get("species", []):
				if raw is Dictionary:
					_species_names[str((raw as Dictionary).get("id", ""))] = \
							str((raw as Dictionary).get("name", ""))
	return str(_species_names.get(species_id, species_id))


## The meal effect of a dish in plain words (shared with kitchen_panel.gd).
static func _effect_text(row: Dictionary) -> String:
	var b: Variant = row.get("buff", {})
	if typeof(b) != TYPE_DICTIONARY:
		return ""
	var stat := str((b as Dictionary).get("stat", ""))
	var op := str((b as Dictionary).get("op", ""))
	var value := float((b as Dictionary).get("value", 0.0))
	var words := str(_EFFECT_WORDS.get(stat, stat))
	if op == "mul":
		return "%s (x%.2f)" % [words, value]
	if op == "add":
		return "%s (+%s)" % [words, str(value)]
	return words


## The fish a dish needs, in plain words (shared with kitchen_panel.gd).
static func _needs_text(row: Dictionary) -> String:
	var species: Variant = row.get("species", [])
	if typeof(species) != TYPE_ARRAY or (species as Array).is_empty():
		return "Needs no fish."
	var names: Array[String] = []
	for sid in (species as Array):
		names.append(_species_name(str(sid)))
	return "Needs: %s." % ", ".join(names)


## The detail block for a dish row: description, effect, fish needed.
static func _detail_text(row: Dictionary) -> String:
	return "%s\nEffect: %s\n%s" % [
			str(row.get("description", "")), _effect_text(row), _needs_text(row)]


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
			_confirm.confirmed.connect(_rebind_nav)
			_confirm.cancelled.connect(_rebind_nav)
	if _panel != null and _nav == null:
		_nav = _InnNav.new()
		_nav.name = "PanelNav"
		_nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nav.owner_panel = self
		_panel.add_child(_nav)
		_nav.accepted.connect(_on_nav_accepted)
		_nav.cancelled.connect(_on_nav_cancelled)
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
	# refresh() -> bind() + _sync_nav_to_sel() land _sel on the nav's actual
	# landing (the first enabled row), so the initial screen always agrees with
	# PanelNav — even when the first rows are disabled (a disabled row is never
	# selectable, and the first controller move starts from the landed row).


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
		# While the dialog waits, the inn's nav goes silent (no rows bound):
		# the dialog resolves ui_accept/ui_cancel itself, and a stray inn
		# movement must not move the hidden selection out from under it.
		if _nav != null:
			_nav.bind([])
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
	_sync_nav_to_sel()
	_update_selection_highlight()


## Push _sel into the PanelNav and follow its landing: PanelNav always skips
## disabled rows, so _sel, the highlight, the details and activate_selection()
## can never sit on a row the nav is not on (reviewer 2026-12-24: no lenient
## early-return — visible selection and nav stay consistent everywhere).
func _sync_nav_to_sel() -> void:
	if _nav == null:
		return
	_nav.select(_sel)
	var landed := _nav.selected_index()
	if landed >= 0:
		_sel = landed


## PanelNav-driven movement: _sel follows the nav selection (the nav always
## lands on an enabled row), then the recipe list scrolls and the details
## update. A nav with no selection (-1: rows unbound, e.g. while the confirm
## dialog is open) leaves _sel, the highlight and the details untouched.
func _on_nav_moved() -> void:
	if _nav == null:
		return
	var idx := _nav.selected_index()
	if idx < 0:
		return
	_sel = idx
	_update_selection_highlight()


## ui_accept on the inn's selection: same as a click (dish rows ask the
## confirm dialog first). The press is consumed here: PanelNav deliberately
## does not consume ui_accept/ui_cancel, and an unconsumed ui_accept would
## reach the freshly opened confirm dialog in the same event (resolving it
## immediately).
func _on_nav_accepted(_index: int) -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()
	if _confirm != null and _confirm.visible:
		return
	activate_selection()


## ui_cancel: close the inn (close() cancels a visible confirm dialog first).
## Consumed here so the press never falls through to AreaBase's pause action
## (Esc also maps to pause, which would open the pause menu behind the inn).
func _on_nav_cancelled() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()
	close()


## Re-bind the inn's nav rows (the dialog resolved and the inn is again the
## only keyboard/controller surface).
func _rebind_nav() -> void:
	if _nav == null:
		return
	_nav.bind(all_buttons())
	_sync_nav_to_sel()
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
	var btns := all_buttons()
	for i in btns.size():
		var b := btns[i] as Button
		b.modulate = Color(1.25, 1.25, 1.05) if i == _sel else Color(0.78, 0.78, 0.78)
	var sel_b := selected_button()
	if sel_b != null and _recipe_scroll != null and _recipe_list != null and sel_b.get_parent() == _recipe_list:
		# The real ScrollContainer scrolls the selected row into view.
		_recipe_scroll.ensure_control_visible(sel_b)
	_update_details()


## Details of the hovered/selected dish: description, plain-word effect and
## the fish it needs (blank when Close is selected or there is no dish).
func _update_details() -> void:
	if _detail_label == null:
		return
	var rid := ""
	var btn := selected_button()
	if btn != null and btn.has_meta("recipe_id"):
		rid = str(btn.get_meta("recipe_id"))
	var row := Recipes.recipe_of(rid) if rid != "" else {}
	_detail_label.text = _detail_text(row) if not row.is_empty() else ""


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
			_sync_nav_to_sel()
			_update_selection_highlight()
		)
		_recipe_list.add_child(btn)
	_sel = clampi(_sel, 0, maxi(0, all_buttons().size() - 1))
	if _nav != null:
		_nav.bind(all_buttons())
		_sync_nav_to_sel()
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
