extends CanvasLayer

# Wardrobe panel (skeleton): the home wardrobe, opened at the player_house
# "wardrobe" station through the business-panel contract open(id)/close()/
# is_open(). It equips OWNED outfit pieces per slot over
# FeatureStore.section("outfits") — the same state the outfit shop saves —
# and never buys. Pieces come from data/outfits.json via
# game/scripts/features/outfits.gd; all names/lines are placeholders. No
# visual change on the angler yet. No autoloads, no class_name.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Outfits := preload("res://game/scripts/features/outfits.gd")


## The wardrobe's PanelNav subclass: every selection change (including the
## ones bind()/select() cause) is reported to the owner so the panel syncs its
## _sel and scrolls the piece list to keep the row in view (game/ui/panel_nav.gd
## owns ui_up/ui_down/ui_accept/ui_cancel, which already carry the joypad
## d-pad and stick).
class _WardrobeNav extends PanelNav:
	## The owning wardrobe panel (notified on every selection change).
	var owner_panel: Node = null

	func _refresh() -> void:
		super._refresh()
		if owner_panel != null and is_instance_valid(owner_panel):
			owner_panel.call("_on_nav_moved")

@onready var _panel: PanelContainer = $WardrobeBox
@onready var _title_label: Label = $WardrobeBox/VBox/Header/TitleLabel
@onready var _piece_list: VBoxContainer = $WardrobeBox/VBox/PieceScroll/PieceList
@onready var _msg_label: Label = $WardrobeBox/VBox/MessageLabel

## Placeholder empty-closet line; real prose is Topher's.
const _EMPTY_LINE := "Nothing to wear yet. Rin's shop sells clothes."

## Keyboard selection index over the piece buttons (all_buttons()).
var _sel := 0
## The selection helper (game/ui/panel_nav.gd) bound to all_buttons(): owns
## the ui_up/ui_down/ui_accept/ui_cancel handling (joypad d-pad + stick ride
## the built-in actions, and PanelNav maps joypad A/B at runtime), so a
## controller can work the whole wardrobe. Created in _ready under WardrobeBox;
## _sel stays the programmatic mirror for keybot and the
## move_selection()/selected_button()/activate_selection() API.
var _nav: PanelNav = null


func _ready() -> void:
	var close_btn := get_node_or_null("WardrobeBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	if _panel != null and _nav == null:
		_nav = _WardrobeNav.new()
		_nav.name = "PanelNav"
		_nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nav.owner_panel = self
		_panel.add_child(_nav)
		_nav.accepted.connect(_on_nav_accepted)
		_nav.cancelled.connect(_on_nav_cancelled)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit_box)
	_fit_box()


## The live outfit state section (created on first access).
func _state() -> Dictionary:
	return FeatureStore.section("outfits")


## True while the panel is visible (the custom-panel modal contract).
func is_open() -> bool:
	return _panel != null and _panel.visible


## Open the panel for the station/business id: the home wardrobe shows the
## saved state; the id only names the opener (the contract's argument).
func open(biz_id: String = "") -> void:
	if _title_label != null:
		_title_label.text = "Home Wardrobe"
	if _panel != null:
		_panel.visible = true
	_fit_box()
	refresh()


func close() -> void:
	if _panel != null:
		_panel.visible = false


## Every button in keyboard order: the piece rows, then Close. The keyboard
## selection (and the PanelNav) walks this list.
func all_buttons() -> Array:
	var out: Array = []
	if _piece_list != null:
		for ch in _piece_list.get_children():
			if ch is Button:
				out.append(ch)
	var close_btn := get_node_or_null("WardrobeBox/VBox/Header/CloseButton") as Button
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
## disabled rows (unowned / worn), so _sel, the highlight and
## activate_selection() can never sit on a row the nav is not on.
func _sync_nav_to_sel() -> void:
	if _nav == null:
		return
	_nav.select(_sel)
	var landed := _nav.selected_index()
	if landed >= 0:
		_sel = landed


## PanelNav-driven movement: _sel follows the nav selection (the nav always
## lands on an enabled row), then the piece list scrolls to keep it in view.
## A nav with no selection (-1) leaves _sel and the highlight untouched.
func _on_nav_moved() -> void:
	if _nav == null:
		return
	var idx := _nav.selected_index()
	if idx < 0:
		return
	_sel = idx
	_update_selection_highlight()


## ui_accept on the wardrobe's selection: same as a click (the piece rows
## equip directly — the wardrobe never buys, so no confirm dialog). The press
## is consumed here: PanelNav deliberately does not consume ui_accept/ui_cancel,
## and an unconsumed ui_accept would keep travelling to other surfaces.
func _on_nav_accepted(_index: int) -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()
	activate_selection()


## ui_cancel: close the wardrobe. Consumed here so the press never falls
## through to AreaBase's pause action (Esc also maps to pause, which would
## open the pause menu behind the wardrobe).
func _on_nav_cancelled() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()
	close()


func selected_button() -> Button:
	var btns := all_buttons()
	if btns.is_empty():
		return null
	return btns[clampi(_sel, 0, btns.size() - 1)] as Button


func activate_selection() -> void:
	var b := selected_button()
	if b != null and not b.disabled:
		b.pressed.emit()


## The only keyboard path: every button is FOCUS_NONE, so move_up/move_down
## and ui_accept ride the panel's own selection (the shared shop contract).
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


## Rebuild the piece rows from data/outfits.json against the saved state:
## worn rows are disabled ("Wearing"), owned rows are Wear, unowned rows are
## locked. The wardrobe never buys, so money is never read or written.
func refresh() -> void:
	if _piece_list == null:
		return
	for ch in _piece_list.get_children():
		_piece_list.remove_child(ch)
		ch.queue_free()
	var st := _state()
	var worn: Dictionary = Outfits.equipped(st)
	var owned: Array = st.get("owned_outfits", []) if st.get("owned_outfits") is Array else []
	var idx := 0
	for raw in Outfits.pieces():
		var piece := raw as Dictionary
		if piece.is_empty():
			continue
		var pid := str(piece.get("id", ""))
		var is_worn := str(worn.get(str(piece.get("slot", "")), "")) == pid
		var is_owned := owned.has(pid)
		var btn := Button.new()
		btn.text = _piece_text(pid, is_worn, is_owned)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE  # keyboard rides the panel selection
		btn.set_meta("piece_id", pid)
		btn.disabled = is_worn or not is_owned
		var captured_idx := idx
		btn.mouse_entered.connect(func() -> void:
			# Old mouse behaviour: hovering lands the selection on the entered
			# row — even a locked/worn row keeps the highlight where the mouse
			# is (the nav must NOT skip it to another enabled row).
			_sel = captured_idx
			_update_selection_highlight()
			if not btn.disabled:
				# Enabled rows: keep PanelNav in sync (select() cannot skip here).
				_sync_nav_to_sel()
		)
		btn.pressed.connect(_on_piece_pressed.bind(pid))
		_piece_list.add_child(btn)
		idx += 1
	_sel = clampi(_sel, 0, maxi(0, all_buttons().size() - 1))
	if _nav != null:
		_nav.bind(all_buttons())
		_sync_nav_to_sel()
	_update_selection_highlight()
	if owned.is_empty():
		_set_msg(_EMPTY_LINE)


## Row label for one piece (placeholder names; real prose is Topher's).
func _piece_text(pid: String, is_worn: bool, is_owned: bool) -> String:
	if is_worn:
		return "%s — Wearing" % pid
	if is_owned:
		return "%s — Wear" % pid
	return "%s — (not owned)" % pid


## One press: an owned piece is worn into its slot; an unowned row refuses
## (the wardrobe never buys — that is Rin's shop).
func _on_piece_pressed(pid: String) -> void:
	var st := _state()
	var owned: Array = st.get("owned_outfits", []) if st.get("owned_outfits") is Array else []
	if not owned.has(pid):
		_set_msg("You don't own %s yet." % pid)
		refresh()
		return
	if Outfits.equip(st, pid):
		_set_msg("Wearing %s." % pid)
	else:
		_set_msg("Can't wear that.")
	refresh()


func _set_msg(text: String) -> void:
	if _msg_label != null:
		_msg_label.text = text


func _update_selection_highlight() -> void:
	var btns: Array = all_buttons()
	for i in btns.size():
		var b := btns[i] as Button
		b.modulate = Color(1.25, 1.25, 1.05) if i == _sel else Color(0.78, 0.78, 0.78)
	var sel_b := selected_button()
	if sel_b != null and _piece_list != null and sel_b.get_parent() == _piece_list:
		var scroll := _piece_list.get_parent() as ScrollContainer
		if scroll != null:
			scroll.ensure_control_visible(sel_b)


## Panel stays inside the viewport, centred, capped so it fits 800x600.
func _fit_box() -> void:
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
	var w := minf(720.0, maxf(320.0, vs.x - 24.0))
	var h := minf(540.0, maxf(160.0, vs.y - 24.0))
	_panel.offset_left = -w * 0.5
	_panel.offset_top = -h * 0.5
	_panel.offset_right = w * 0.5
	_panel.offset_bottom = h * 0.5