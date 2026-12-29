extends CanvasLayer
# Fly tying bench (skeleton): open(id)/close()/is_open(), mouse + keyboard, fits
# an 800x600 window. Insect counts live in FeatureStore.section("insects") — the
# bug net's live section, counts at section["insects"][id] — and recipes come
# from the static fly_tying helpers. Tying a fly adds it to Game.owned_items when
# not already owned; an owned fly is reported and never consumed. Placeholder
# names only; no autoloads, no class_name.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const FlyTying := preload("res://game/scripts/features/fly_tying.gd")

## The bug net's live section (counts at section["insects"][id]; fly_tying rides
## the same section for state["flies"]).
const _SECTION := "insects"
## Shown in the header when the net holds nothing: how the player gets insects
## (E is the interact key beside water; rocks hide stoneflies).
const EMPTY_HINT := "Press E beside water to net insects or flip rocks."

@onready var _panel: PanelContainer = $TyingBox
@onready var _insects_label: Label = $TyingBox/VBox/InsectsLabel
@onready var _recipe_list: VBoxContainer = $TyingBox/VBox/RecipeScroll/RecipeList
@onready var _msg_label: Label = $TyingBox/VBox/MessageLabel

## Keyboard selection index into all_buttons().
var _sel := 0
## The selection helper (game/ui/panel_nav.gd): controller/keyboard nav.
var _nav: PanelNav = null
## The last row scrolled into view (scroll-into-view poll).
var _scrolled: Button = null
## Scene rect of TyingBox (full size); _fit_panel() clamps it to the window.
var _box_full := Rect2()
## Placeholder name lookups (id -> name), built once from the data files.
var _insect_names := {}
var _fly_names := {}


func _ready() -> void:
	var close_btn := get_node_or_null("TyingBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	_nav = PanelNav.new()
	_nav.name = "PanelNav"
	add_child(_nav)
	_nav.accepted.connect(_on_nav_accepted)
	_nav.cancelled.connect(close)
	if _panel != null:
		_box_full = Rect2(_panel.offset_left, _panel.offset_top,
				_panel.offset_right - _panel.offset_left,
				_panel.offset_bottom - _panel.offset_top)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit_panel)
	_fit_panel()
	_load_names()
	refresh()


## True while the panel is visible (open(id)/close()/is_open() contract).
func is_open() -> bool:
	return _panel != null and _panel.visible


## Open the panel. The id names the station this bench was opened from (the
## area's station contract); the tying state itself is always the bug net's
## live section, so the id only resets the selection and clears the status line.
func open(id: String = "") -> void:
	if _panel != null:
		_panel.visible = true
	_sel = 0
	_set_msg("")  # a stale status line must not carry over between opens
	_fit_panel()
	refresh()


func close() -> void:
	if _panel != null:
		_panel.visible = false


## The live FeatureStore section (the bug net's counts live here).
func _state() -> Dictionary:
	return FeatureStore.section(_SECTION)


func _game() -> Node:
	var root := get_tree().root if get_tree() != null else null
	return root.get_node_or_null("Game") if root != null else null


## Placeholder names from data/insects.json and data/items.json (fly type only).
func _load_names() -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/insects.json")) \
			if FileAccess.file_exists("res://data/insects.json") else null
	if parsed is Dictionary:
		for raw in (parsed.get("insects", []) as Array):
			if raw is Dictionary:
				_insect_names[str((raw as Dictionary).get("id", ""))] = str((raw as Dictionary).get("name", ""))
	var items: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/items.json")) \
			if FileAccess.file_exists("res://data/items.json") else null
	if items is Dictionary:
		for raw in (items.get("items", []) as Array):
			if raw is Dictionary and str((raw as Dictionary).get("type", "")) == "fly":
				_fly_names[str((raw as Dictionary).get("id", ""))] = str((raw as Dictionary).get("name", ""))


func _set_msg(text: String) -> void:
	if _msg_label != null:
		_msg_label.text = text
		# Autowrap labels keep a stale minimum-size cache until the engine is
		# asked to re-measure (tests/test_ui_fit.gd header); without this the
		# wrapped row sorts at its old 1-px cache and the panel collapses.
		_msg_label.update_minimum_size()


## The insects a refused recipe still lacks: "Name ×n" per shortfall, joined
## with " · " (empty when nothing is missing — e.g. a malformed recipe).
func _missing_text(fly_id: String) -> String:
	var cost: Dictionary = FlyTying.recipe_of(fly_id).get("cost", {}) as Dictionary
	var have := _state().get("insects", {}) as Dictionary
	var parts: Array[String] = []
	for id in cost.keys():
		var need := int(cost[id])
		var held := int(have.get(str(id), 0))
		if need > held:
			parts.append("%s ×%d" % [str(_insect_names.get(str(id), str(id))), need - held])
	return " · ".join(parts)


## Status line for a fly row that cannot be tied right now: an owned fly is
## reported, a short one names what it lacks (plain refusal when nothing is
## missing, e.g. a malformed recipe).
func _short_report(fly_id: String) -> String:
	var name := str(_fly_names.get(fly_id, fly_id))
	var g := _game()
	if g != null and (g.get("owned_items") as Array).has(fly_id):
		return "Already own %s." % name
	var miss := _missing_text(fly_id)
	if miss != "":
		return "Not enough insects for %s — missing %s." % [name, miss]
	return "Not enough insects for %s." % name


## Report the selected row when it is a disabled fly row, so the shortfall is
## never hidden behind a grey button (reachable via keyboard move / Enter).
func _show_selection_report() -> void:
	var b := selected_button()
	if b != null and b.disabled:
		var fly_id := str(b.get_meta("fly_id", ""))
		if fly_id != "":
			_set_msg(_short_report(fly_id))


## One fly row: tie it through fly_tying over the live section. An owned fly is
## reported and left alone; a short recipe is refused naming what it lacks; a
## success consumes the insects and adds the fly to Game.owned_items.
func tie_fly(fly_id: String) -> void:
	var g := _game()
	if g == null:
		_set_msg("No Game — nothing to tie.")
		return
	var name := str(_fly_names.get(fly_id, fly_id))
	if (g.get("owned_items") as Array).has(fly_id):
		_set_msg("Already own %s." % name)
		return
	var res := FlyTying.tie(_state(), fly_id)
	if not bool(res.get("ok", false)):
		_set_msg(_short_report(fly_id))  # safety net; selection already shows it
		return
	var owned := g.get("owned_items") as Array
	if not owned.has(fly_id):
		owned.append(fly_id)
	_set_msg("Tied %s." % name)
	refresh()


## All buttons in keyboard order: the fly rows, then Close.
func all_buttons() -> Array:
	var out: Array = []
	if _recipe_list != null:
		for ch in _recipe_list.get_children():
			if ch is Button:
				out.append(ch)
	var close_btn := get_node_or_null("TyingBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		out.append(close_btn)
	return out


func move_selection(delta: int) -> void:
	var n: int = all_buttons().size()
	if n == 0:
		_sel = 0
		return
	_sel = clampi(_sel + delta, 0, n - 1)
	if _nav != null:
		_nav.select(_sel)
	_update_selection_highlight()
	_show_selection_report()
	_sync_scroll()


## ui_accept (PanelNav) does what a click does: tie the selected fly, or report
## why a greyed row cannot be tied.
func _on_nav_accepted(index: int) -> void:
	if not is_open():
		return
	var btns := all_buttons()
	if index < 0 or index >= btns.size():
		return
	var b := btns[index] as Button
	if b == null:
		return
	if b.disabled:
		var fly_id := str(b.get_meta("fly_id", ""))
		if fly_id != "":
			_set_msg(_short_report(fly_id))
		return
	b.pressed.emit()


## Keep the selected row scrolled into view inside the recipe scroll.
func _sync_scroll() -> void:
	if _nav == null or _recipe_list == null:
		return
	var sel := _nav.selected()
	if sel == null:
		return
	var sc := _recipe_list.get_parent() as ScrollContainer
	if sc != null:
		sc.ensure_control_visible(sel)


## Scroll-into-view poll: the joypad moves the selection inside PanelNav, which
## the panel never sees, so watch the selection each frame and scroll to it.
func _process(_delta: float) -> void:
	if not is_open() or _nav == null:
		return
	var sel := _nav.selected()
	if sel != null and sel != _scrolled:
		_scrolled = sel
		_sync_scroll()


func selected_button() -> Button:
	var btns := all_buttons()
	if btns.is_empty():
		return null
	return btns[clampi(_sel, 0, btns.size() - 1)] as Button


func activate_selection() -> void:
	var b := selected_button()
	if b == null:
		return
	if b.disabled:
		_show_selection_report()  # grey row: report why instead of a silent no-op
		return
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


## Rebuild the fly rows from the tying recipes (placeholder labels: names and
## costs come from the data files, nothing is hard-coded here) and show the
## insects held in the header.
func refresh() -> void:
	var inv := _state().get("insects", {}) as Dictionary
	var total := 0
	for id in inv.keys():
		total += int(inv[id])
	if _insects_label != null:
		if total <= 0:
			_insects_label.text = EMPTY_HINT
		else:
			var parts: Array[String] = []
			for id in inv.keys():
				parts.append("%s ×%d" % [str(_insect_names.get(str(id), str(id))), int(inv[id])])
			_insects_label.text = "Insects: " + " · ".join(parts)
		if _insects_label != null:
			_insects_label.update_minimum_size()
	if _recipe_list == null:
		return
	for ch in _recipe_list.get_children():
		_recipe_list.remove_child(ch)
		ch.queue_free()
	for raw in FlyTying.load_recipes():
		var row := raw as Dictionary
		if row.is_empty():
			continue
		var fly_id := str(row.get("fly", ""))
		var cost: Dictionary = row.get("cost", {}) as Dictionary
		var cost_text: Array[String] = []
		for id in cost.keys():
			cost_text.append("%s ×%d" % [str(_insect_names.get(str(id), str(id))), int(cost[id])])
		var btn := Button.new()
		btn.text = "%s — %s" % [str(_fly_names.get(fly_id, fly_id)), " · ".join(cost_text)]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Keyboard path only: a click must not leave a button focused, or
		# ui_accept would fire that stale button instead of _sel.
		btn.focus_mode = Control.FOCUS_NONE
		btn.disabled = not FlyTying.can_tie(_state(), fly_id)
		btn.set_meta("fly_id", fly_id)
		btn.pressed.connect(tie_fly.bind(fly_id))
		btn.mouse_entered.connect(func() -> void:
			_sel = btn.get_index()
			_update_selection_highlight()
			_show_selection_report()
		)
		_recipe_list.add_child(btn)
	_sel = clampi(_sel, 0, maxi(0, all_buttons().size() - 1))
	if _nav != null:
		_nav.bind(all_buttons())
	_sync_scroll()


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
