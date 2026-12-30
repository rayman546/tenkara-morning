extends CanvasLayer

# Skeleton museum screen: the custom-panel contract open(id)/close()/is_open()
# (area_base._open_business instances this scene for a business record whose
# "panel" names it). Donations run through the Museum helpers over
# FeatureStore.section(id): the donated fish leaves the Creel autoload, the
# tier coins land on Game.money, and the panel lists donated species with the
# biggest. Keyboard (move_up/move_down/ui_accept) and mouse (button press)
# reach the same donation path. All names, lines and prices are placeholders
# from data/businesses, data/npc and data/museum.json. No autoloads, no
# class_name: FeatureStore/Museum/businesses are preloaded; autoload nodes are
# looked up by name.

const _MuseumScript := preload("res://game/scripts/features/museum.gd")
const _FeatureStoreScript := preload("res://game/scripts/features/feature_store.gd")
const _BusinessesScript := preload("res://game/scripts/features/businesses.gd")
const _KeeperSpritePath := "res://game/assets/characters/keeper_museum/idle.png"
const _KeeperManifestPath := "res://game/assets/characters/keeper_museum/manifest.json"
const _KeeperNpcPath := "res://data/npc/keeper_museum.json"

## The museum's PanelNav subclass: every selection change (including the ones
## bind()/select() cause) is reported to the owner so the panel syncs its _sel
## and scrolls the creel list to keep the row in view (game/ui/panel_nav.gd
## owns ui_up/ui_down/ui_accept/ui_cancel, which already carry the joypad
## d-pad and stick; PanelNav maps joypad A/B at runtime).
class _MuseumNav extends PanelNav:
	## The owning museum panel (notified on every selection change).
	var owner_panel: Node = null

	func _refresh() -> void:
		super._refresh()
		if owner_panel != null and is_instance_valid(owner_panel):
			owner_panel.call("_on_nav_moved")

@onready var _box: PanelContainer = $MuseumBox
@onready var _title_label: Label = $MuseumBox/VBox/Header/TitleLabel
@onready var _coins_label: Label = $MuseumBox/VBox/Header/CoinsLabel
@onready var _keeper_icon: TextureRect = $MuseumBox/VBox/Body/KeeperCol/KeeperIcon
@onready var _keeper_name: Label = $MuseumBox/VBox/Body/KeeperCol/KeeperName
@onready var _keeper_line: Label = $MuseumBox/VBox/Body/KeeperCol/KeeperLineScroll/KeeperLine
@onready var _creel_label: Label = $MuseumBox/VBox/Body/RightCol/CreelLabel
@onready var _creel_list: VBoxContainer = $MuseumBox/VBox/Body/RightCol/CreelScroll/CreelList
@onready var _museum_label: Label = $MuseumBox/VBox/Body/RightCol/MuseumLabel
@onready var _museum_list: VBoxContainer = $MuseumBox/VBox/Body/RightCol/MuseumScroll/MuseumList
@onready var _msg_label: Label = $MuseumBox/VBox/MessageScroll/MessageLabel

## The FeatureStore section the current open(id) writes (default "museum").
var _section_id := "museum"
## Keyboard selection index over the creel fish buttons.
var _sel := 0
## The selection helper (game/ui/panel_nav.gd): controller/keyboard nav.
var _nav: PanelNav = null
## The last row scrolled into view (scroll-into-view poll).
var _scrolled: Button = null
## The scene rect of MuseumBox (800x600), captured before any fit.
var _box_full := Rect2()


## The Businesses data helper (data/businesses folder-scan records).
func _businesses() -> RefCounted:
	var inst: RefCounted = get_meta("_biz_data") if has_meta("_biz_data") else null
	if inst == null:
		inst = _BusinessesScript.new()
		set_meta("_biz_data", inst)
	return inst


## The live FeatureStore section for the current open(id).
func _state() -> Dictionary:
	return _FeatureStoreScript.section(_section_id)


func _creel() -> Node:
	return get_tree().root.get_node_or_null("Creel") if get_tree() != null else null


func _game() -> Node:
	return get_tree().root.get_node_or_null("Game") if get_tree() != null else null


## True while the panel is visible (the custom-panel modal contract).
func is_open() -> bool:
	return _box != null and _box.visible


## Open the panel for a business id: the section name is the id (state lives
## in FeatureStore.section(id)); the title rides the business record when it
## exists, else the default museum title.
func open(biz_id: String = "museum") -> void:
	_section_id = biz_id if biz_id != "" else "museum"
	var biz: Dictionary = _businesses().for_id(_section_id)
	if _title_label != null:
		_title_label.text = str(biz.get("title", "Cedar Town Museum")) if not biz.is_empty() else "Cedar Town Museum"
	if _box != null:
		_box.visible = true
	_fit_box()
	refresh()


func close() -> void:
	if _box != null:
		_box.visible = false


## Donate the creel fish at this index: the fish leaves the creel through the
## public Creel.remove_at (positional, never a private-field poke) and the tier
## coins land on Game.money. The donation aborts — no pay, no record — when the
## creel is missing, the index is stale or remove_at fails; a rejected donation
## (Museum.can_donate false) moves nothing either.
func _donate_at(index: int) -> void:
	var cr := _creel()
	if cr == null:
		_msg_label.text = "The creel is unavailable."
		return
	var items: Array = cr.call("items") as Array
	if index < 0 or index >= items.size():
		_msg_label.text = "No fish selected."
		return
	var fish := items[index] as Dictionary
	var sid := str(fish.get("species_id", ""))
	var length_cm := float(fish.get("length_cm", 0.0))
	var st := _state()
	if not _MuseumScript.can_donate(st, sid, length_cm):
		# Rejected: donate() leaves the state untouched and supplies the message.
		var rej: Dictionary = _MuseumScript.donate(st, sid, length_cm)
		_msg_label.text = str(rej.get("message", ""))
		return
	if not bool(cr.call("remove_at", index)):
		_msg_label.text = "The fish could not leave the creel."
		return
	var res: Dictionary = _MuseumScript.donate(st, sid, length_cm)
	if bool(res.get("ok", false)):
		var g := _game()
		if g != null:
			g.set("money", int(g.get("money")) + int(res.get("coins", 0)))
	_msg_label.text = str(res.get("message", ""))
	refresh()


## All creel fish buttons (keyboard selection order = list order).
func _donate_buttons() -> Array:
	var out: Array = []
	if _creel_list != null:
		for ch in _creel_list.get_children():
			if ch is Button:
				out.append(ch)
	return out


func _update_selection_highlight() -> void:
	var btns: Array = _donate_buttons()
	for i in btns.size():
		var b := btns[i] as Button
		b.modulate = Color(1.25, 1.25, 1.05) if i == _sel else Color(0.78, 0.78, 0.78)
	var sel_b := _selected_button()
	if sel_b != null and _creel_list != null:
		_creel_list.get_parent().call("ensure_control_visible", sel_b)


func _selected_button() -> Button:
	var btns := _donate_buttons()
	if btns.is_empty():
		return null
	return btns[clampi(_sel, 0, btns.size() - 1)] as Button


func move_selection(delta: int) -> void:
	var n: int = _donate_buttons().size()
	if n == 0:
		_sel = 0
		return
	_sel = clampi(_sel + delta, 0, n - 1)
	if _nav != null:
		_nav.select(_sel)
	_sync_scroll()


## ui_accept (PanelNav) does what a click does on the selected row. The press
## is consumed here (PanelNav deliberately does not consume it): an
## unconsumed accept would keep travelling to surfaces behind the panel.
func _on_nav_accepted(_index: int) -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()
	if not is_open():
		return
	# Act on the panel's visible selection (_sel), not the nav's row: the nav
	# and the visible selection must never disagree about what accept does.
	activate_selection()


## PanelNav-driven movement: _sel follows the nav selection (the nav is the
## source of truth — it skips disabled rows and survives rebuilds), then the
## highlight and the creel scroll keep up.
func _on_nav_moved() -> void:
	if _nav == null:
		return
	var idx := _nav.selected_index()
	if idx < 0:
		return
	_sel = idx
	_update_selection_highlight()


## ui_cancel: close the museum, consuming the press so it never falls through
## to the area behind the panel (wardrobe idiom).
func _on_nav_cancelled() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()
	close()


## Keep the selected row scrolled into view inside the creel scroll.
func _sync_scroll() -> void:
	if _nav == null or _creel_list == null:
		return
	var sel := _nav.selected()
	if sel == null:
		return
	var sc := _creel_list.get_parent() as ScrollContainer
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


func activate_selection() -> void:
	var b := _selected_button()
	if b != null and not b.disabled:
		b.pressed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _box == null or not _box.visible:
		return
	if event.is_action_pressed("move_up"):
		move_selection(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down"):
		move_selection(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		# The panel owns the accept press (consumed here, before PanelNav sees
		# it): ui_accept does what a click does on the panel's selection.
		activate_selection()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		# Fallback for when PanelNav cannot answer ui_cancel (zero bound rows —
		# an empty creel leaves the museum with nothing to donate: the nav
		# returns early before ui_cancel): close the museum anyway (shop idiom)
		# and consume, so the press never reaches AreaBase's pause action.
		close()
		get_viewport().set_input_as_handled()


func _ready() -> void:
	var close_btn := get_node_or_null("MuseumBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	if _box != null and _nav == null:
		_nav = _MuseumNav.new()
		_nav.name = "PanelNav"
		_nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_nav.owner_panel = self
		# Under the box: a hidden box silences the nav (is_visible_in_tree),
		# so a closed panel never swallows joypad/key input (wardrobe idiom).
		_box.add_child(_nav)
		_nav.accepted.connect(_on_nav_accepted)
		_nav.cancelled.connect(_on_nav_cancelled)
	if _box != null:
		_box_full = Rect2(_box.offset_left, _box.offset_top,
				_box.offset_right - _box.offset_left, _box.offset_bottom - _box.offset_top)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit_box)
	if _msg_label != null:
		_msg_label.resized.connect(_queue_message_fit)
	if _keeper_icon != null and FileAccess.file_exists(_KeeperSpritePath):
		# idle.png is the whole 4-frame x 5-view sheet (manifest cell 64x64):
		# show one frame (front, idle 0) via AtlasTexture, never the contact sheet.
		var sheet := load(_KeeperSpritePath) as Texture2D
		if sheet != null:
			var cell := Vector2i(64, 64)
			var man: Variant = JSON.parse_string(FileAccess.get_file_as_string(_KeeperManifestPath)) \
					if FileAccess.file_exists(_KeeperManifestPath) else null
			if man is Dictionary and (man as Dictionary).get("cell") is Array:
				var c: Array = (man as Dictionary).get("cell")
				if c.size() == 2:
					cell = Vector2i(int(c[0]), int(c[1]))
			var atlas := AtlasTexture.new()
			atlas.atlas = sheet
			atlas.region = Rect2(0, 0, cell.x, cell.y)
			_keeper_icon.texture = atlas
	_refresh_keeper()
	_fit_box()
	refresh()
	_fit_message.call_deferred()


## Keeper name and persona line from data/npc/keeper_museum.json (placeholders).
func _refresh_keeper() -> void:
	if _keeper_name == null:
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_KeeperNpcPath)) \
			if FileAccess.file_exists(_KeeperNpcPath) else null
	var npc := parsed as Dictionary
	_keeper_name.text = str(npc.get("name", "Dr. Kuroda")) if npc != null else "Dr. Kuroda"
	_keeper_line.text = str(npc.get("persona", "")) if npc != null else ""


## Detach-then-free so a rebuild never stacks stale rows in one frame
## (queue_free alone defers the removal; shop_panel does remove_child first).
func _list_remove(ch: Node) -> void:
	if ch != null and ch.get_parent() != null:
		ch.get_parent().remove_child(ch)
		ch.queue_free()


## Rebuild the creel fish buttons, the donated-species list and the header
## labels from the live Creel / Game / FeatureStore state.
func refresh() -> void:
	var cr := _creel()
	var g := _game()
	if _coins_label != null and g != null:
		_coins_label.text = "Coins: %d" % int(g.get("money"))
	if _creel_label != null and cr != null:
		_creel_label.text = "Creel (%d fish) — select one to donate" % int(cr.call("count"))
	for ch in (_creel_list.get_children() if _creel_list != null else []):
		_list_remove(ch)
	var items: Array = cr.call("items") if cr != null else []
	for raw in items:
		var f := raw as Dictionary
		var sid := str(f.get("species_id", ""))
		var name := sid
		if g != null:
			var sp: Dictionary = g.call("get_species_data", sid)
			if not sp.is_empty():
				name = str(sp.get("name", sid))
		var btn := Button.new()
		btn.text = "%s — %.1f cm" % [name, float(f.get("length_cm", 0.0))]
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		btn.focus_mode = Control.FOCUS_NONE
		var idx := _creel_list.get_child_count()
		btn.pressed.connect(func() -> void: _donate_at(idx))
		_creel_list.add_child(btn)
	for ch in (_museum_list.get_children() if _museum_list != null else []):
		_list_remove(ch)
	var st := _state()
	var by := st.get("by_species", {}) as Dictionary
	var best_sid := ""
	var best_cm := 0.0
	for k in by.keys():
		var sid := str(k)
		var cm := float(_MuseumScript.best_cm(st, sid))
		var name := sid
		if g != null:
			var sp: Dictionary = g.call("get_species_data", str(sid))
			if not sp.is_empty():
				name = str(sp.get("name", sid))
		var row := Label.new()
		row.theme_type_variation = &"DarkLabel"
		row.text = "%s — best %.1f cm" % [name, cm]
		_museum_list.add_child(row)
		if cm > best_cm:
			best_cm = cm
			best_sid = sid
	if _museum_label != null:
		_museum_label.text = "Donated species (%d)" % by.size()
		if best_sid != "":
			var top := Label.new()
			top.theme_type_variation = &"DarkLabel"
			top.text = "Biggest: %s — %.1f cm" % [_species_name(g, best_sid), best_cm]
			_museum_list.add_child(top)
	_sel = clampi(_sel, 0, maxi(0, _donate_buttons().size() - 1))
	if _nav != null:
		_nav.bind(_donate_buttons())
	_sync_scroll()
	_fit_message.call_deferred()


func _species_name(g: Node, species_id: String) -> String:
	if g == null:
		return species_id
	var sp: Dictionary = g.call("get_species_data", species_id)
	return str(sp.get("name", species_id)) if not sp.is_empty() else species_id


## Grow the message scroll area to the label's full wrapped height so a long
## donation message is never cut off mid-sentence (the ScrollContainer keeps
## its node path for the panel contract; the height simply stops scrolling).
func _fit_message() -> void:
	if _msg_label == null:
		return
	var sc := _msg_label.get_parent() as ScrollContainer
	if sc == null:
		return
	var want := _msg_label.get_combined_minimum_size().y
	if want > sc.custom_minimum_size.y:
		sc.custom_minimum_size = Vector2(sc.custom_minimum_size.x, want)


## The label re-wraps (text set from outside, window resize): re-measure next
## idle step, never mid-layout.
func _queue_message_fit() -> void:
	_fit_message.call_deferred()


## Panel stays inside the viewport: the 800x600 box centred, clamped to the
## window minus a margin (docs/design/2026-12-18-ui-fit.md pattern).
func _fit_box() -> void:
	if _box == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vs := vp.get_visible_rect().size
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 0.5
	_box.anchor_bottom = 0.5
	var pref := _box_full.size if _box_full.size != Vector2.ZERO else Vector2(800.0, 600.0)
	var w := minf(pref.x, maxf(320.0, vs.x - 24.0))
	var h := minf(pref.y, maxf(160.0, vs.y - 24.0))
	_box.offset_left = -w * 0.5
	_box.offset_top = -h * 0.5
	_box.offset_right = w * 0.5
	_box.offset_bottom = h * 0.5
