extends CanvasLayer

const Pets := preload("res://game/scripts/features/pets.gd")
const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Museum := preload("res://game/scripts/features/museum.gd")
const Businesses := preload("res://game/scripts/features/businesses.gd")
const PetFollower := preload("res://game/scripts/features/pet_follower.gd")
## The shared confirm dialog (game/ui/confirm_dialog.tscn): every purchase
## asks first, so a stray click never charges coins. Built in _ready (the
## scene has no confirm node), so every caller gets the dialog.
const _CONFIRM_SCENE := "res://game/ui/confirm_dialog.tscn"

@onready var _panel: PanelContainer = $PetBox
@onready var _title_label: Label = $PetBox/VBox/Header/TitleLabel
@onready var _coins_label: Label = $PetBox/VBox/Header/CoinsLabel
@onready var _keeper_line: Label = $PetBox/VBox/Body/LeftCol/KeeperLineScroll/KeeperLine
@onready var _pet_list: VBoxContainer = $PetBox/VBox/Body/LeftCol/PetScroll/PetList
@onready var _pick_btn: Button = $PetBox/VBox/Body/RightCol/PickButton
@onready var _rename_field: LineEdit = $PetBox/VBox/Body/RightCol/RenameField
@onready var _rename_btn: Button = $PetBox/VBox/Body/RightCol/RenameButton
@onready var _info_label: Label = $PetBox/VBox/Body/RightCol/InfoLabel
@onready var _msg_label: Label = $PetBox/VBox/MessageScroll/MessageLabel

## The business record this panel was opened with ({} when opened bare).
var _biz: Dictionary = {}
## The pet row Pick/Rename target when the nav selection sits on those action
## buttons themselves: the last row the player pressed or hovered.
var _pet_idx := 0
## The selection helper (game/ui/panel_nav.gd): owns the pet rows and their
## highlight; parented hidden (silent, freed with the panel).
var _nav: PanelNav = null
## The confirm dialog built in _ready() (null in a bare harness that cannot
## load the scene: the direct buy path then runs, so no caller gets stuck).
var _confirm: PanelContainer = null


func is_open() -> bool:
	return _panel != null and _panel.visible


## Open the panel for a business id: the record's title and keeper line, then the
## pet list. An unknown id opens the panel with the scene's own defaults.
func open(biz_id: String = "") -> void:
	_biz = Businesses.new().for_id(biz_id)
	var title := str(_biz.get("title", ""))
	if title != "" and _title_label != null:
		_title_label.text = title
	var keeper := str(_biz.get("keeper", ""))
	if keeper != "" and _keeper_line != null:
		var npc: Dictionary = _npc_of(keeper)
		_keeper_line.text = "%s: %s %s" % [str(npc.get("name", keeper)), str(npc.get("persona", "")), _name_roll()]
	if _panel != null:
		_panel.visible = true
	_fit_box()
	refresh()


func close() -> void:
	if _panel != null:
		_panel.visible = false
	if _confirm != null and _confirm.visible:
		_confirm.call("cancel")


func _npc_of(npc_id: String) -> Dictionary:
	var path := "res://data/npc/%s.json" % npc_id
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _ready() -> void:
	_nav = PanelNav.new()
	_nav.visible = false  # silent: the panel drives it; freed with the panel
	add_child(_nav)
	var close_btn := get_node_or_null("PetBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	var scene := load(_CONFIRM_SCENE) as PackedScene
	if scene != null:
		_confirm = scene.instantiate() as PanelContainer
		if _confirm != null:
			_confirm.name = "ConfirmDialog"
			add_child(_confirm)
	if _pick_btn != null:
		_pick_btn.pressed.connect(_on_pick_pressed)
		_pick_btn.mouse_entered.connect(_select_nav_row.bind(_pick_btn))
	if _rename_btn != null:
		_rename_btn.pressed.connect(_on_rename_pressed)
		_rename_btn.mouse_entered.connect(_select_nav_row.bind(_rename_btn))
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit_box)
	_fit_box()


## Panel stays inside the viewport at its scene size (800x600), clamped down only
## when the window is smaller.
func _fit_box() -> void:
	if _panel == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vs := vp.get_visible_rect().size
	if vs.x <= 0.0 or vs.y <= 0.0:
		return
	var w := minf(800.0, maxf(240.0, vs.x - 24.0))
	var h := minf(600.0, maxf(160.0, vs.y - 24.0))
	_panel.offset_left = -w * 0.5
	_panel.offset_top = -h * 0.5
	_panel.offset_right = w * 0.5
	_panel.offset_bottom = h * 0.5


func _state() -> Dictionary:
	return FeatureStore.section("pets")


## Rebuild the pet list, the coins line and the selection highlight.
func refresh() -> void:
	var state := _state()
	var unlocked: Array = Museum.unlocked_pets(FeatureStore.section("museum"))
	var game := get_tree().root.get_node_or_null("Game") if get_tree() != null else null
	if _coins_label != null and game != null:
		_coins_label.text = "Coins: %d" % game.money
	for ch in _pet_list.get_children():
		_pet_list.remove_child(ch)
		ch.queue_free()
	for row in Pets.load_rows():
		var r := row as Dictionary
		if r == null:
			continue
		var pet_id := str(r.get("id", ""))
		var owned: bool = (state.get("pets", []) as Array).has(pet_id)
		var locked: bool = str(r.get("unlock", "")) != "" and not unlocked.has(pet_id)
		var btn := Button.new()
		var label := _display_name(state, pet_id)
		if owned:
			btn.text = "%s — owned" % label
		elif locked:
			btn.text = "%s — locked (%s)" % [label, str(r.get("unlock", ""))]
		else:
			btn.text = "%s — %s" % [label,
				"free (unlocked)" if str(r.get("unlock", "")) != "" else "%d coins" % int(r.get("price", 0))]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.set_meta("pet_id", pet_id)
		var captured_idx := _pet_list.get_child_count()
		btn.mouse_entered.connect(func() -> void:
			_nav.select(captured_idx)
			_pet_idx = captured_idx
			_scroll_selection())
		btn.pressed.connect(func() -> void: _on_row_pressed(pet_id))
		_pet_list.add_child(btn)
	_nav.bind(_nav_rows())
	_scroll_selection()


## The nav row list: every pet row followed by Pick and Rename, so the
## controller can reach the action buttons too (they are FOCUS_NONE like the
## rows and ride the same ui_up/ui_down/ui_accept path).
func _nav_rows() -> Array:
	var out: Array = []
	for ch in _pet_list.get_children():
		if ch is Button:
			out.append(ch)
	if _pick_btn != null:
		out.append(_pick_btn)
	if _rename_btn != null:
		out.append(_rename_btn)
	return out


## Mouse hover on Pick/Rename moves the nav selection onto that button.
func _select_nav_row(btn: Button) -> void:
	var i := _nav_rows().find(btn)
	if i >= 0:
		_nav.select(i)
		_scroll_selection()


## Display name: the caller's override, else the data name.
func _display_name(state: Dictionary, pet_id: String) -> String:
	var names: Variant = state.get("pet_names", {})
	if typeof(names) == TYPE_DICTIONARY and (names as Dictionary).has(pet_id):
		var over := str((names as Dictionary)[pet_id])
		if over != "":
			return over
	return str(Pets.row_of(pet_id).get("name", pet_id))


func _selected_pet_id() -> String:
	var btn := _nav.selected()
	if btn != null and _pet_list != null and btn.get_parent() == _pet_list:
		return str(btn.get_meta("pet_id", ""))
	# The selection sits on Pick/Rename: act on the last pressed/hovered row.
	if _pet_list != null and _pet_list.get_child_count() > 0:
		var i: int = clampi(_pet_idx, 0, _pet_list.get_child_count() - 1)
		var fb := _pet_list.get_child(i) as Button
		if fb != null:
			return str(fb.get_meta("pet_id", ""))
	return ""


## Keep the selected row in view inside the pet scroll.
func _scroll_selection() -> void:
	var b := _nav.selected()
	if b == null or _pet_list == null or b.get_parent() != _pet_list:
		return
	var scroll := _pet_list.get_parent() as ScrollContainer
	if scroll != null:
		scroll.ensure_control_visible(b)


func move_selection(delta: int) -> void:
	if delta != 0:
		var steps: int = absi(delta)
		for i in steps:
			if delta > 0:
				_nav.move_down()
			else:
				_nav.move_up()
	elif _nav.selected_index() < 0:
		_nav.select(0)
	_scroll_selection()


func activate_selection() -> void:
	var b := _nav.selected()
	if b != null and not b.disabled:
		b.pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _panel == null or not _panel.visible:
		return
	if _confirm != null and _confirm.visible:
		return  # the open dialog owns ui_accept / ui_cancel / move
	if event.is_action_pressed("ui_down") or event.is_action_pressed("move_down"):
		move_selection(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("move_up"):
		move_selection(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		activate_selection()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## A row click selects that pet and buys it when it is buyable (owned/locked
## rows stay selectable, they just do not spend money).
func _on_row_pressed(pet_id: String) -> void:
	var idx := _row_index(pet_id)
	if idx >= 0:
		_nav.select(idx)
		_pet_idx = idx
		_scroll_selection()
	var row: Dictionary = Pets.row_of(pet_id)
	var owned: bool = (_state().get("pets", []) as Array).has(pet_id)
	var locked: bool = str(row.get("unlock", "")) != "" \
			and not Museum.unlocked_pets(FeatureStore.section("museum")).has(pet_id)
	if owned or locked:
		if _msg_label != null:
			_msg_label.text = "Selected %s." % _display_name(_state(), pet_id)
		refresh()
		return
	_request_buy(pet_id)


func _row_index(pet_id: String) -> int:
	for i in _pet_list.get_child_count():
		var btn := _pet_list.get_child(i) as Button
		if btn != null and str(btn.get_meta("pet_id", "")) == pet_id:
			return i
	return -1


## Ask-first purchase (job "confirm-others"): a priced pet asks "Buy <name>
## for <price> coins?" through the shared confirm dialog and only the confirmed
## Buy runs _on_buy_pressed. A museum unlock costs nothing, so it is not a
## purchase and needs no confirm; without a dialog node the direct path runs
## (never stuck).
func _request_buy(pet_id: String) -> void:
	var row := Pets.row_of(pet_id)
	var price := int(row.get("price", 0))
	if str(row.get("unlock", "")) != "" or price <= 0:
		_on_buy_pressed(pet_id)
		return
	if _confirm != null and _confirm.has_method("ask"):
		_confirm.ask("Buy %s for %d coins?" % [_display_name(_state(), pet_id), price],
				_on_buy_pressed.bind(pet_id))
		return
	_on_buy_pressed(pet_id)


## Haru introduces every animal by name: the data names in list order.
func _name_roll() -> String:
	var names: Array[String] = []
	for row in Pets.load_rows():
		var r := row as Dictionary
		if r != null:
			names.append(str(r.get("name", "")))
	return "She has: %s." % ", ".join(names) if not names.is_empty() else ""


func _on_buy_pressed(pet_id: String) -> void:
	var game := get_tree().root.get_node_or_null("Game") if get_tree() != null else null
	var money := float(game.money) if game != null else 0.0
	var res: Dictionary = Pets.buy(_state(), pet_id, money,
			Museum.unlocked_pets(FeatureStore.section("museum")))
	if game != null:
		game.money = int(res.get("money", money))
	if _msg_label != null:
		_msg_label.text = str(res.get("message", ""))
	refresh()


## Pick the selected pet. Only an owned pet can become active; picking an
## unowned/locked pet leaves the old active pet in place and the message says
## so (it must never claim the active pet is gone).
func _on_pick_pressed() -> void:
	var pet_id := _selected_pet_id()
	var active := Pets.set_active(_state(), pet_id)
	var msg := ""
	if active != "":
		msg = "Active pet: %s" % _display_name(_state(), active)
	elif pet_id == "":
		msg = "Nothing selected."
	else:
		var cur := str(_state().get("active_pet", ""))
		msg = "%s is not owned — active pet stays %s." % [_display_name(_state(), pet_id),
				_display_name(_state(), cur) if cur != "" else "none"]
	if _msg_label != null:
		_msg_label.text = msg
	refresh()
	PetFollower.refresh(get_parent())


## Rename the selected pet. An empty field never reaches Pets.rename (it would
## store an empty override) and reports "Nothing to rename.".
func _on_rename_pressed() -> void:
	var pet_id := _selected_pet_id()
	var name := _rename_field.text.strip_edges() if _rename_field != null else ""
	if name == "":
		if _msg_label != null:
			_msg_label.text = "Nothing to rename."
		return
	var got := Pets.rename(_state(), pet_id, name)
	if _msg_label != null:
		_msg_label.text = "Renamed to %s." % got if got != "" else "Nothing to rename."
	refresh()
	PetFollower.refresh(get_parent())
