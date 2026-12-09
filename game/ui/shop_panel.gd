extends CanvasLayer

@onready var _panel: PanelContainer = $ShopBox
@onready var _coins_label: Label = $ShopBox/VBox/Header/CoinsLabel
@onready var _creel_label: Label = $ShopBox/VBox/SellRow/CreelLabel
@onready var _sell_btn: Button = $ShopBox/VBox/SellRow/SellButton
@onready var _catalog_list: VBoxContainer = $ShopBox/VBox/CatalogList
@onready var _msg_label: Label = $ShopBox/VBox/MessageLabel


func _ready() -> void:
	if _sell_btn != null:
		_sell_btn.pressed.connect(_on_sell_pressed)
	var close_btn := get_node_or_null("ShopBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	refresh()


func open() -> void:
	if _panel != null:
		_panel.visible = true
	refresh()


func close() -> void:
	if _panel != null:
		_panel.visible = false


var _sel: int = 0


func all_buttons() -> Array:
	var out: Array = []
	if _sell_btn != null:
		out.append(_sell_btn)
	for ch in _catalog_list.get_children():
		if ch is Button:
			out.append(ch)
	return out


func _update_selection_highlight() -> void:
	var btns: Array = all_buttons()
	for i in btns.size():
		var b := btns[i] as Button
		b.modulate = Color(1.25, 1.25, 1.05) if i == _sel else Color(0.72, 0.72, 0.72)


func move_selection(delta: int) -> void:
	var n: int = all_buttons().size()
	if n == 0:
		_sel = 0
		return
	_sel = clampi(_sel + delta, 0, n - 1)
	_update_selection_highlight()


func selected_button() -> Button:
	var btns: Array = all_buttons()
	if btns.is_empty():
		return null
	return btns[clampi(_sel, 0, btns.size() - 1)] as Button


func activate_selection() -> void:
	var b := selected_button()
	if b != null and not b.disabled:
		b.pressed.emit()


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


func refresh() -> void:
	var g := get_tree().root.get_node("Game") if get_tree().root.has_node("Game") else null
	var cr := get_tree().root.get_node("Creel") if get_tree().root.has_node("Creel") else null
	var econ := get_tree().root.get_node("Economy") if get_tree().root.has_node("Economy") else null
	if _coins_label != null and g != null:
		_coins_label.text = "Coins: %d" % g.money
	if _creel_label != null and cr != null:
		_creel_label.text = "Fish Market (%d fish in creel)" % cr.count()
	_refresh_creel_icons(cr, g)
	if _catalog_list != null and econ != null and g != null:
		for ch in _catalog_list.get_children():
			ch.queue_free()
		for raw in econ.shop_catalog():
			var item := raw as Dictionary
			var iid := str(item.get("id", ""))
			var owned: bool = g.owned_items.has(iid)
			var btn := Button.new()
			btn.text = "%s (Tier %d) — %s" % [
				str(item.get("name", "")),
				int(item.get("tier", 1)),
				"Owned" if owned else ("%d coins" % int(item.get("price", 0)))
			]
			btn.disabled = owned
			btn.pressed.connect(func() -> void: _on_buy_pressed(iid))
			_catalog_list.add_child(btn)
	_sel = clampi(_sel, 0, maxi(0, all_buttons().size() - 1))
	_update_selection_highlight()


func _on_sell_pressed() -> void:
	if get_tree().root.has_node("Economy"):
		var earned: int = get_tree().root.get_node("Economy").sell_all_creel()
		if _msg_label != null:
			_msg_label.text = "Sold catch for %d coins!" % earned if earned > 0 else "No fish in your creel to sell."
	refresh()


func _on_buy_pressed(item_id: String) -> void:
	if get_tree().root.has_node("Economy"):
		var res: Dictionary = get_tree().root.get_node("Economy").buy_item(item_id)
		if _msg_label != null:
			_msg_label.text = str(res.get("message", ""))
	refresh()


func _refresh_creel_icons(cr: Node, g: Node) -> void:
	var vbox := get_node_or_null("ShopBox/VBox") as VBoxContainer
	if vbox == null:
		return
	var row := vbox.get_node_or_null("CreelIcons") as HBoxContainer
	if row == null:
		row = HBoxContainer.new()
		row.name = "CreelIcons"
		row.add_theme_constant_override("separation", 6)
		vbox.add_child(row)
		var sell_row := vbox.get_node_or_null("SellRow")
		if sell_row != null:
			vbox.move_child(row, sell_row.get_index() + 1)
	for ch in row.get_children():
		ch.queue_free()
	if cr == null or g == null:
		row.visible = false
		return
	var items: Array = cr.items()
	row.visible = not items.is_empty()
	var shown := 0
	for raw in items:
		if shown >= 3:
			break
		var f := raw as Dictionary
		var tex: Texture2D = g.get_species_texture(str(f.get("species_id", "")))
		if tex == null:
			continue
		var icon := TextureRect.new()
		icon.texture = tex
		icon.custom_minimum_size = Vector2(160, 80)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		row.add_child(icon)
		shown += 1
