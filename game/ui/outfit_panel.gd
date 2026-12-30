extends CanvasLayer

# Outfit shop panel (skeleton): the custom-panel contract open(id)/close()/
# is_open() that area_base._open_business expects for a business whose
# "panel" is a res:// scene. Pieces come from data/outfits.json through
# game/scripts/features/outfits.gd; all state lives in
# FeatureStore.section("outfits") (money, owned_outfits, outfits), which
# Game.serialize_state() already saves. No autoloads, no class_name.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Outfits := preload("res://game/scripts/features/outfits.gd")
const CarryGear := preload("res://game/scripts/features/carry_gear.gd")
## The shared confirm dialog (game/ui/confirm_dialog.tscn): every purchase
## asks first, so a stray click never charges coins. Built in _ready (the
## scene has no confirm node), so every caller gets the dialog.
const _CONFIRM_SCENE := "res://game/ui/confirm_dialog.tscn"

@onready var _panel: PanelContainer = $OutfitBox
@onready var _title_label: Label = $OutfitBox/VBox/Header/TitleLabel
@onready var _coins_label: Label = $OutfitBox/VBox/Header/CoinsLabel
@onready var _keeper_line: Label = $OutfitBox/VBox/KeeperLine
@onready var _catalog_list: VBoxContainer = $OutfitBox/VBox/CatalogScroll/CatalogList
@onready var _msg_label: Label = $OutfitBox/VBox/MessageLabel

## Placeholder keeper line (Rin, keeper_outfit): blunt, stylish, opinionated
## about hats. Real prose is Topher's.
const _KEEPER_LINE := "Rin: \"Fine. Pick something. And yes, I'm looking at your hat.\""

## The business id the panel was opened with (open(id) contract).
var _biz_id := ""
## Keyboard selection index over the catalog buttons (all_buttons()).
var _sel := 0
## The selection helper (game/ui/panel_nav.gd): holds the row list for the
## ui_up/ui_down joypad path; parented hidden (silent, freed with the panel).
var _nav: PanelNav = null
## The carry-gear list built in _ready (one button per gear record).
var _gear_list: VBoxContainer = null
## The confirm dialog built in _ready() (null in a bare harness that cannot
## load the scene: the direct buy path then runs, so no caller gets stuck).
var _confirm: PanelContainer = null


func _ready() -> void:
	_nav = PanelNav.new()
	_nav.visible = false  # silent: the panel drives it; freed with the panel
	add_child(_nav)
	var close_btn := get_node_or_null("OutfitBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	var scene := load(_CONFIRM_SCENE) as PackedScene
	if scene != null:
		_confirm = scene.instantiate() as PanelContainer
		if _confirm != null:
			_confirm.name = "ConfirmDialog"
			add_child(_confirm)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit_box)
	_build_gear_section()
	_fit_box()


## The live outfit state section (created on first access). The purse is
## reconciled with the authoritative Game.money every open/refresh/purchase:
## Game.money wins on the way in, and a purchase writes the deducted purse
## back out, so the section can never hold a stale purse.
func _state() -> Dictionary:
	return FeatureStore.section("outfits")


## Sync the section purse with Game.money (authoritative) and return it. With
## no Game node (bare harness) the section purse stands on its own.
func _purse() -> int:
	var st := _state()
	var g := get_tree().root.get_node_or_null("Game") if get_tree() != null else null
	if g != null:
		st["money"] = int(g.money)
	return int(st.get("money", 0))


## Push the section purse into the Game autoload purse after a purchase.
func _mirror_money(st: Dictionary) -> void:
	var g := get_tree().root.get_node_or_null("Game") if get_tree() != null else null
	if g != null:
		g.money = int(st.get("money", 0))


## True while the panel is visible (the custom-panel modal contract).
func is_open() -> bool:
	return _panel != null and _panel.visible


## Open the panel for a business id: title from the business record when one
## exists, then a fresh catalog from the saved state.
func open(biz_id: String = "") -> void:
	_biz_id = biz_id
	var title := _biz_title(biz_id)
	if title != "" and _title_label != null:
		_title_label.text = title
	if _keeper_line != null:
		_keeper_line.text = _KEEPER_LINE
	if _panel != null:
		_panel.visible = true
	_fit_box()
	refresh()


## The business record's title for this id ("" when no record matches).
func _biz_title(biz_id: String) -> String:
	if biz_id == "":
		return ""
	var biz_script := load("res://game/scripts/features/businesses.gd") as GDScript
	if biz_script == null:
		return ""
	var biz: Dictionary = (biz_script.new() as RefCounted).call("for_id", biz_id)
	return str(biz.get("title", ""))


func close() -> void:
	if _panel != null:
		_panel.visible = false
	if _confirm != null and _confirm.visible:
		_confirm.call("cancel")


## Every catalog button (close button excluded), in list order: the keyboard
## selection walks this list, same as the shared shop panel. The carry-gear
## section follows the outfit catalog so keyboard/hover order stays stable.
func all_buttons() -> Array:
	var out: Array = []
	if _catalog_list != null:
		for ch in _catalog_list.get_children():
			if ch is Button:
				out.append(ch)
	if _gear_list != null:
		for ch in _gear_list.get_children():
			if ch is Button:
				out.append(ch)
	return out


func move_selection(delta: int) -> void:
	var n: int = all_buttons().size()
	if n == 0:
		return
	if delta >= n:
		var end := _last_selectable()
		if end >= 0:
			_nav.select(end)  # a jump past the end lands on the last selectable row
	elif delta <= -n:
		var start := _first_selectable()
		if start >= 0:
			_nav.select(start)
	elif delta != 0:
		var steps: int = absi(delta)
		for i in steps:
			if delta > 0:
				_nav.move_down()
			else:
				_nav.move_up()
	elif _nav.selected_index() < 0:
		_nav.select(0)
	_sel = _nav.selected_index()
	_scroll_selection()


## The index of the last selectable row (-1 when every row is disabled).
func _last_selectable() -> int:
	var btns := all_buttons()
	for i in range(btns.size() - 1, -1, -1):
		if not (btns[i] as Button).disabled:
			return i
	return -1


## The index of the first selectable row (-1 when every row is disabled).
func _first_selectable() -> int:
	var btns := all_buttons()
	for i in btns.size():
		if not (btns[i] as Button).disabled:
			return i
	return -1


func selected_button() -> Button:
	return _nav.selected()


func activate_selection() -> void:
	var b := selected_button()
	if b != null and not b.disabled:
		b.pressed.emit()


## Keep the selected row in view inside the catalog scroll.
func _scroll_selection() -> void:
	var b := selected_button()
	if b == null or _catalog_list == null or b.get_parent() != _catalog_list:
		return
	var scroll := _catalog_list.get_parent() as ScrollContainer
	if scroll != null:
		scroll.ensure_control_visible(b)


## Controller/keyboard path: PanelNav holds the selection; ui_up/ui_down move
## it (disabled rows skipped), ui_accept presses the selected row, ui_cancel
## closes. _sel mirrors the nav index; the nav's own highlight stays the only
## modulate writer.
func _unhandled_input(event: InputEvent) -> void:
	if _panel == null or not _panel.visible:
		return
	if _confirm != null and _confirm.visible:
		return  # the open dialog owns ui_accept / ui_cancel / move
	if event.is_action_pressed("ui_down") or event.is_action_pressed("move_down"):
		_nav.move_down()
		_sel = _nav.selected_index()
		_scroll_selection()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_up") or event.is_action_pressed("move_up"):
		_nav.move_up()
		_sel = _nav.selected_index()
		_scroll_selection()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		activate_selection()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


## Rebuild the catalog from data/outfits.json against the saved state: an
## unowned, affordable piece is a Buy button; an owned piece is Wear (or
## disabled Wearing); an unaffordable unowned piece is disabled.
func refresh() -> void:
	var st := _state()
	var purse := _purse()
	if _coins_label != null:
		_coins_label.text = "Coins: %d" % purse
	if _catalog_list == null:
		return
	for ch in _catalog_list.get_children():
		_catalog_list.remove_child(ch)
		ch.queue_free()
	var worn: Dictionary = Outfits.equipped(st)
	var owned: Array = st.get("owned_outfits", []) if st.get("owned_outfits") is Array else []
	var money: int = purse
	var idx := 0
	for raw in Outfits.pieces():
		var piece := raw as Dictionary
		if piece.is_empty():
			continue
		var pid := str(piece.get("id", ""))
		var price: int = int(piece.get("price", 0))
		var btn := Button.new()
		btn.text = _piece_button_text(pid, piece, worn, owned, money)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE  # keyboard rides move_up/move_down, not focus
		btn.set_meta("piece_id", pid)
		var is_worn: bool = str(worn.get(str(piece.get("slot", "")), "")) == pid
		btn.disabled = is_worn or (not owned.has(pid) and money < price)
		var captured_idx := idx
		btn.mouse_entered.connect(func() -> void:
			_nav.select(captured_idx)
			_sel = _nav.selected_index()
			_scroll_selection()
		)
		btn.pressed.connect(_request_piece.bind(pid))
		_catalog_list.add_child(btn)
		idx += 1
	_refresh_gear(money)
	_nav.bind(all_buttons())
	_sel = _nav.selected_index()
	_scroll_selection()


## The carry-gear section: one button per gear record from data/items.json.
## Owned gear is disabled ("Carried"), unowned affordable gear is a Buy button.
func _build_gear_section() -> void:
	var vbox := get_node_or_null("OutfitBox/VBox") as VBoxContainer
	if vbox == null:
		return
	_gear_list = VBoxContainer.new()
	_gear_list.name = "GearList"
	var msg_idx := maxi(0, vbox.get_child_count() - 1)
	vbox.add_child(_gear_list)
	vbox.move_child(_gear_list, msg_idx)


func _refresh_gear(money: int) -> void:
	if _gear_list == null:
		return
	for ch in _gear_list.get_children():
		_gear_list.remove_child(ch)
		ch.queue_free()
	var g := get_tree().root.get_node_or_null("Game") if get_tree() != null else null
	var owned: Array = (g.get("owned_items") as Array) if g != null else []
	var base_idx := all_buttons().size()
	var idx := base_idx
	for raw in CarryGear.gear_items():
		var d := raw as Dictionary
		var gid := str(d.get("id", ""))
		var price := int(d.get("price", 0))
		var btn := Button.new()
		btn.text = _gear_button_text(gid, int(d.get("carry_bonus", 0)), owned.has(gid), price)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.focus_mode = Control.FOCUS_NONE
		btn.set_meta("gear_id", gid)
		btn.disabled = owned.has(gid) or money < price
		var captured := idx
		btn.mouse_entered.connect(func() -> void:
			_nav.select(captured)
			_sel = _nav.selected_index()
			_scroll_selection()
		)
		btn.pressed.connect(_request_gear.bind(gid))
		_gear_list.add_child(btn)
		idx += 1


## Gear button label: Carried when owned, "Buy (N coins)" otherwise.
func _gear_button_text(gid: String, bonus: int, owned: bool, price: int) -> String:
	if owned:
		return "%s — Carried (+%d cap)" % [gid, bonus]
	return "%s — Buy (%d coins)" % [gid, price]


## One gear press: an unknown id is refused before any charge; a buy charges
## Game.money, records Game.owned_items, puts the best creel + vest bonus live
## on Modifiers, then refreshes the section.
func _on_gear_pressed(gid: String) -> void:
	var g := get_tree().root.get_node_or_null("Game") if get_tree() != null else null
	if g == null:
		_set_msg("Shop unavailable.")
		return
	var record: Dictionary = {}
	for raw in CarryGear.gear_items():
		if str((raw as Dictionary).get("id", "")) == gid:
			record = raw as Dictionary
	if record.is_empty():
		_set_msg("That isn't sold here.")
		return
	var owned: Array = g.get("owned_items") as Array
	if owned.has(gid):
		_set_msg("You already carry that.")
		return
	_on_gear_buy(gid)


## Ask-first purchase (job "confirm-others"): an unowned gear piece asks "Buy
## <id> for <price> coins?" through the shared confirm dialog and only the
## confirmed Buy runs the purchase. Already-carried and unknown ids are not
## purchases, so they are answered directly; without a dialog node the direct
## path runs (never stuck).
func _request_gear(gid: String) -> void:
	var g := get_tree().root.get_node_or_null("Game") if get_tree() != null else null
	if g == null:
		_on_gear_pressed(gid)
		return
	var owned: Array = g.get("owned_items") as Array
	var record: Dictionary = {}
	for raw in CarryGear.gear_items():
		if str((raw as Dictionary).get("id", "")) == gid:
			record = raw as Dictionary
	if owned.has(gid) or record.is_empty():
		_on_gear_pressed(gid)
		return
	if _confirm != null and _confirm.has_method("ask"):
		_confirm.ask("Buy %s for %d coins?" % [gid, int(record.get("price", 0))], _on_gear_buy.bind(gid))
		return
	_on_gear_buy(gid)


## The confirmed gear purchase: charges Game.money, records Game.owned_items,
## puts the best creel + vest bonus live on Modifiers, then refreshes.
func _on_gear_buy(gid: String) -> void:
	var g := get_tree().root.get_node_or_null("Game") if get_tree() != null else null
	if g == null:
		_set_msg("Shop unavailable.")
		return
	var record: Dictionary = {}
	for raw in CarryGear.gear_items():
		if str((raw as Dictionary).get("id", "")) == gid:
			record = raw as Dictionary
	if record.is_empty():
		_set_msg("That isn't sold here.")
		return
	var price := int(record.get("price", 0))
	if int(g.money) < price:
		_set_msg("Not enough coins.")
		return
	g.money = int(g.money) - price
	var owned: Array = g.get("owned_items") as Array
	owned.append(gid)
	if get_tree() != null and get_tree().root.has_node("Modifiers"):
		CarryGear.apply(get_tree().root.get_node("Modifiers"), owned)
	_set_msg("Bought %s for %d coins." % [gid, price])
	refresh()


## Button label for one piece: Wearing / Wear / "Buy — N coins".
func _piece_button_text(pid: String, piece: Dictionary, worn: Dictionary,
		owned: Array, money: int) -> String:
	var slot := str(piece.get("slot", ""))
	if str(worn.get(slot, "")) == pid:
		return "%s — Wearing" % pid
	if owned.has(pid):
		return "%s — Wear" % pid
	return "%s — Buy (%d coins)" % [pid, int(piece.get("price", 0))]


## One button press: an owned piece is worn, an unowned one is bought (price
## deducted from the section, mirrored into the Game purse so the HUD agrees),
## anything else gets a message line.
func _on_piece_pressed(pid: String) -> void:
	var st := _state()
	_purse()  # the authoritative Game.money wins before the purchase reads it
	var owned: Array = st.get("owned_outfits", []) if st.get("owned_outfits") is Array else []
	if owned.has(pid):
		if Outfits.equip(st, pid):
			_set_msg("Wearing %s." % pid)
		else:
			_set_msg("Can't wear that.")
		refresh()
		return
	_on_piece_buy(pid)


## Ask-first purchase (job "confirm-others"): an unowned piece asks "Buy <id>
## for <price> coins?" through the shared confirm dialog and only the confirmed
## Buy runs the purchase. Wearing an owned piece needs no confirm and is not a
## purchase; without a dialog node the direct path runs (never stuck).
func _request_piece(pid: String) -> void:
	var st := _state()
	var owned: Array = st.get("owned_outfits", []) if st.get("owned_outfits") is Array else []
	if owned.has(pid):
		_on_piece_pressed(pid)
		return
	if _confirm != null and _confirm.has_method("ask"):
		_confirm.ask("Buy %s for %d coins?" % [pid, int(Outfits.piece_of(pid).get("price", 0))],
				_on_piece_buy.bind(pid))
		return
	_on_piece_buy(pid)


## The confirmed piece purchase: the price is deducted from the section and
## mirrored into the Game purse so the HUD agrees, then the list refreshes.
func _on_piece_buy(pid: String) -> void:
	var st := _state()
	_purse()  # the authoritative Game.money wins before the purchase reads it
	if Outfits.buy(st, pid):
		_mirror_money(st)
		_set_msg("Bought %s for %d coins." % [pid, int(Outfits.piece_of(pid).get("price", 0))])
	else:
		_set_msg("Not enough coins.")
	refresh()


func _set_msg(text: String) -> void:
	if _msg_label != null:
		_msg_label.text = text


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