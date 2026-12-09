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


func refresh() -> void:
	var g := get_tree().root.get_node("Game") if get_tree().root.has_node("Game") else null
	var cr := get_tree().root.get_node("Creel") if get_tree().root.has_node("Creel") else null
	var econ := get_tree().root.get_node("Economy") if get_tree().root.has_node("Economy") else null
	if _coins_label != null and g != null:
		_coins_label.text = "Coins: %d" % g.money
	if _creel_label != null and cr != null:
		_creel_label.text = "Fish Market (%d fish in creel)" % cr.count()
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
