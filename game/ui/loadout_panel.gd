extends CanvasLayer
# Tackle Box loadout screen (skeleton): open(id)/close()/is_open(), mouse +
# keyboard + gamepad, fits an 800x600 window. Preset state lives in
# FeatureStore.section(<id>) and goes through the static helpers in
# features/loadouts.gd; applying a slot rides the one equip path,
# Game.equip_item(). Placeholder item ids only; no new autoloads.
#
# Controller support (job "nav-loadout"): selection rides the reusable
# game/ui/panel_nav.gd helper (PanelNav) bound to all_buttons() — the
# built-in ui_up/ui_down actions already carry the joypad d-pad and stick,
# so no custom input actions are added: ui_up/ui_down move the visible
# selection (kept in view), ui_accept does what a click does (a slot press
# saves/applies; on Close it closes) and ui_cancel closes. Mouse behaviour
# is unchanged: hover still lands the selection, a click still presses.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Presets := preload("res://game/scripts/features/loadouts.gd")

const _SECTION_DEFAULT := "loadouts_presets"


## The loadout's PanelNav subclass: every selection change (including the
## ones bind()/select() cause) is reported to the owner so the panel syncs
## its _sel, keeps the selected row in view and refreshes the highlight
## (game/ui/panel_nav.gd owns ui_up/ui_down/ui_accept/ui_cancel, which
## already carry the joypad d-pad and stick).
class _LoadoutNav extends PanelNav:
	## The owning loadout panel (notified on every selection change).
	var owner_panel: Node = null

	func _refresh() -> void:
		super._refresh()
		if owner_panel != null and is_instance_valid(owner_panel):
			owner_panel.call("_on_nav_moved")

@onready var _panel: PanelContainer = $LoadoutBox
@onready var _slot_list: VBoxContainer = $LoadoutBox/VBox/SlotList
@onready var _msg_label: Label = $LoadoutBox/VBox/MessageLabel

## FeatureStore section the presets live in (open(id) may rename it).
var _section := _SECTION_DEFAULT
## Keyboard selection index into all_buttons().
var _sel := 0
## Scene rect of LoadoutBox (full size); _fit_panel() clamps it to the window.
var _box_full := Rect2()
## The selection helper (game/ui/panel_nav.gd) bound to all_buttons(): owns
## the ui_up/ui_down/ui_accept/ui_cancel handling (joypad-ready), so a
## controller can work the whole panel. Created in _ready under LoadoutBox;
## _sel stays the programmatic mirror for keybot and the
## move_selection()/selected_button()/activate_selection() API.
var _nav: PanelNav = null


func _ready() -> void:
	var close_btn := get_node_or_null("LoadoutBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	if _panel != null:
		_box_full = Rect2(_panel.offset_left, _panel.offset_top,
				_panel.offset_right - _panel.offset_left,
				_panel.offset_bottom - _panel.offset_top)
		if _nav == null:
			_nav = _LoadoutNav.new()
			_nav.name = "PanelNav"
			_nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_nav.owner_panel = self
			_panel.add_child(_nav)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit_panel)
	_fit_panel()
	refresh()


## True while the panel is visible (open(id)/close()/is_open() contract).
func is_open() -> bool:
	return _panel != null and _panel.visible


## Open the panel. id names the FeatureStore section the presets live in
## (default "loadouts_presets"), so several callers can share one panel with
## separate preset tables.
func open(id: String = "") -> void:
	if id != "":
		_section = id
	if _panel != null:
		_panel.visible = true
	_sel = 0
	_set_msg("")  # a stale status line must not carry over between opens
	_fit_panel()
	refresh()
	if _nav != null:
		# A fresh open always starts on the first row: bind() reuses the
		# kept index of the previous open (and _on_nav_moved syncs _sel to
		# it), so the selection must be reset explicitly here.
		_nav.select(0)
		_sync_nav_to_sel()
		_update_selection_highlight()


func close() -> void:
	if _panel != null:
		_panel.visible = false


## The live FeatureStore section for the current id.
func _state() -> Dictionary:
	return FeatureStore.section(_section)


func _game() -> Node:
	var root := get_tree().root if get_tree() != null else null
	return root.get_node_or_null("Game") if root != null else null


## The currently equipped rod/line/tippet/fly, read off Game.active_loadout
## ({} when no Game node exists in a bare harness).
func _current_preset() -> Dictionary:
	var g := _game()
	if g == null:
		return {}
	var lo: Variant = g.get("active_loadout")
	if lo == null:
		return {}
	return {
		"rod_id": str(lo.get("rod_id")),
		"line_id": str(lo.get("line_id")),
		"tippet_id": str(lo.get("tippet_id")),
		"fly_or_bait_id": str(lo.get("fly_or_bait_id")),
	}


## One slot press: an empty slot saves the current gear, a saved slot applies
## it through Game.equip_item() (one call per non-empty id, in KEYS order).
func press_slot(slot: int) -> void:
	if slot < 0 or slot >= Presets.MAX_PRESETS:
		return
	var p := Presets.get_preset(_state(), slot)
	if p.is_empty():
		var cur := _current_preset()
		if cur.is_empty():
			_set_msg("No Game — nothing to save.")
			return
		Presets.save_preset(_state(), slot, cur)
		_set_msg("Saved current gear to slot %d." % (slot + 1))
	else:
		var g := _game()
		if g == null:
			_set_msg("No Game — cannot equip.")
			return
		# Pre-check ownership so a half-applicable preset never half-applies.
		var owned: Variant = g.get("owned_items")
		var owned_arr: Array = owned if owned is Array else []
		var missing: Array = Presets.missing_items(p, owned_arr)
		if not missing.is_empty():
			_set_msg("Cannot apply slot %d: missing %s." % [slot + 1, ", ".join(missing)])
			return
		var ok_all := true
		var msgs: Array[String] = []
		for k in Presets.KEYS:
			var iid := str(p.get(k, ""))
			if iid == "":
				continue
			var res: Variant = g.call("equip_item", iid)
			var ok: bool = res is Dictionary and bool((res as Dictionary).get("ok", false))
			if not ok:
				ok_all = false
			msgs.append(str((res as Dictionary).get("message", "Equip failed.")) if res is Dictionary else "Equip failed.")
		if ok_all:
			_set_msg("Applied slot %d." % (slot + 1))
		else:
			_set_msg("Slot %d had failures: %s" % [slot + 1, " ".join(msgs)])
	refresh()


func _set_msg(text: String) -> void:
	if _msg_label != null:
		_msg_label.text = text


## All buttons in keyboard order: the slot buttons, then Close.
func all_buttons() -> Array:
	var out: Array = []
	if _slot_list != null:
		for ch in _slot_list.get_children():
			if ch is Button:
				out.append(ch)
	var close_btn := get_node_or_null("LoadoutBox/VBox/Header/CloseButton") as Button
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


## Push _sel into the PanelNav. PanelNav is the source of truth when it lands
## on a row (it skips disabled rows), so _sel follows where it lands; with
## nothing selectable (index -1) _sel is left alone.
func _sync_nav_to_sel() -> void:
	if _nav == null:
		return
	_nav.select(_sel)
	var landed := _nav.selected_index()
	if landed >= 0:
		_sel = landed


## PanelNav-driven movement: _sel follows the nav selection (the nav always
## lands on an enabled row), then the selection is kept in view.
func _on_nav_moved() -> void:
	if _nav == null:
		return
	var idx := _nav.selected_index()
	if idx < 0:
		return
	_sel = idx
	_update_selection_highlight()
	_scroll_selected_into_view()


## Keep the selected row in view. The loadout's rows always fit the fitted
## panel (4 slots + Close), so there is no ScrollContainer to scroll today;
## the guarded call rides along for when the scene gains one (the shop's
## catalog is the worked example).
func _scroll_selected_into_view() -> void:
	var b := selected_button()
	if b == null:
		return
	var p := b.get_parent()
	while p != null:
		if p is ScrollContainer:
			(p as ScrollContainer).ensure_control_visible(b)
			return
		p = p.get_parent()


func selected_button() -> Button:
	var btns: Array = all_buttons()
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
	# ui_up/ui_down/ui_accept/ui_cancel ride the PanelNav child
	# (joypad-ready); the WASD/stick move_up/move_down aliases keep the
	# clamping API here. PanelNav deliberately does not consume
	# ui_accept/ui_cancel, so this handler resolves them (and consumes, so a
	# stray press never reaches AreaBase's pause action — Esc also maps to
	# pause, which would open the pause menu behind the panel).
	if event.is_action_pressed("move_up"):
		move_selection(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down"):
		move_selection(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		activate_selection()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		# Fallback for when PanelNav cannot answer ui_cancel (unbound rows:
		# it returns early): close the panel anyway and consume.
		close()
		get_viewport().set_input_as_handled()


## Rebuild the slot buttons from the preset table (placeholder labels: raw
## ids and prices are not shown yet — skeleton quality).
func refresh() -> void:
	if _slot_list == null:
		return
	for ch in _slot_list.get_children():
		_slot_list.remove_child(ch)
		ch.queue_free()
	for slot in Presets.MAX_PRESETS:
		var p := Presets.get_preset(_state(), slot)
		var btn := Button.new()
		btn.text = _slot_label(slot, p)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		# Keyboard path only: a click must not leave a button focused, or
		# ui_accept would fire that stale button instead of _sel.
		btn.focus_mode = Control.FOCUS_NONE
		btn.set_meta("slot", slot)
		btn.pressed.connect(press_slot.bind(slot))
		btn.mouse_entered.connect(func() -> void:
			_sel = btn.get_index()
			_sync_nav_to_sel()
			_update_selection_highlight()
		)
		_slot_list.add_child(btn)
	_sel = clampi(_sel, 0, maxi(0, all_buttons().size() - 1))
	if _nav != null:
		_nav.bind(all_buttons())
		_sync_nav_to_sel()
	_update_selection_highlight()


func _slot_label(slot: int, p: Dictionary) -> String:
	if p.is_empty():
		return "Slot %d: empty — saves current gear" % (slot + 1)
	return "Slot %d: %s · %s · %s · %s" % [
		slot + 1,
		str(p.get("rod_id", "")),
		str(p.get("line_id", "")),
		str(p.get("tippet_id", "")),
		str(p.get("fly_or_bait_id", "")),
	]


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