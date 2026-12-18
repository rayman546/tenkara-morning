extends CanvasLayer

@onready var _box: PanelContainer = $NotebookBox
@onready var _tabs: TabContainer = $NotebookBox/VBox/Tabs
@onready var _net_decor: TextureRect = $NotebookBox/VBox/Tabs/Gear/VBox/TopRow/NetDecor
@onready var _gear_label: Label = $NotebookBox/VBox/Tabs/Gear/VBox/TopRow/GearLabel
@onready var _gear_icons: HBoxContainer = $NotebookBox/VBox/Tabs/Gear/VBox/GearIcons
@onready var _flybox_decor: TextureRect = $NotebookBox/VBox/Tabs/Gear/VBox/FlyBoxRow/FlyBoxDecor
@onready var _flybox_label: Label = $NotebookBox/VBox/Tabs/Gear/VBox/FlyBoxRow/FlyBoxLabel
@onready var _stream_label: Label = $NotebookBox/VBox/Tabs/Stream/VBox/StreamLabel
@onready var _hatch_icons: HBoxContainer = $NotebookBox/VBox/Tabs/Stream/VBox/HatchIcons
@onready var _creel_decor: TextureRect = $NotebookBox/VBox/Tabs/Creel/VBox/HeaderRow/CreelDecor
@onready var _creel_label: Label = $NotebookBox/VBox/Tabs/Creel/VBox/HeaderRow/CreelLabel
@onready var _creel_list: VBoxContainer = $NotebookBox/VBox/Tabs/Creel/VBox/CreelScroll/CreelList
@onready var _catalog_label: Label = $NotebookBox/VBox/Tabs/Catalog/VBox/CatalogLabel
@onready var _catalog_grid: GridContainer = $NotebookBox/VBox/Tabs/Catalog/VBox/CatalogScroll/CatalogGrid

var is_open: bool = false


func _ready() -> void:
	var close_btn := get_node_or_null("NotebookBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	refresh()


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func open_tab(idx: int) -> void:
	if not is_open:
		open()
	else:
		refresh()
	if _tabs != null:
		_tabs.current_tab = clampi(idx, 0, _tabs.get_tab_count() - 1)


func open() -> void:
	is_open = true
	if _box != null:
		_box.visible = true
	if get_tree() != null and get_tree().root.has_node("Clock"):
		get_tree().root.get_node("Clock").paused = true
	refresh()


func close() -> void:
	is_open = false
	if _box != null:
		_box.visible = false
	if get_tree() != null and get_tree().root.has_node("Clock"):
		get_tree().root.get_node("Clock").paused = false


func _clear_children(node: Node) -> void:
	if node == null:
		return
	for ch in node.get_children():
		node.remove_child(ch)
		ch.queue_free()


func refresh() -> void:
	if get_tree() == null:
		return
	var root := get_tree().root
	var g := root.get_node_or_null("Game")
	var reg := root.get_node_or_null("Registry")
	var clk := root.get_node_or_null("Clock")
	var h := root.get_node_or_null("Hatch")
	var cr := root.get_node_or_null("Creel")
	var j := root.get_node_or_null("Journal")

	if _gear_label != null and g != null and reg != null:
		var lo: Loadout = g.active_loadout
		var rod_item: Dictionary = reg.get_item(lo.rod_id)
		var line_item: Dictionary = reg.get_item(lo.line_id)
		var tip_item: Dictionary = reg.get_item(lo.tippet_id)
		var fly_item: Dictionary = reg.get_item(lo.fly_or_bait_id)
		_gear_label.text = "Equipped Tenkara Rig · Coins: %d\n• Rod: %s\n• Line: %s · Tippet: %s" % [
			g.money,
			str(rod_item.get("name", "Bamboo Tenkara")),
			str(line_item.get("name", "Level Line")),
			str(tip_item.get("name", "4X Tippet")),
		]
		if _net_decor != null:
			_net_decor.texture = g.get_item_texture("gear_net")
		if _flybox_decor != null:
			_flybox_decor.texture = g.get_item_texture("gear_flybox")
		if _flybox_label != null:
			_flybox_label.text = "Fly Box — Active Fly: %s\n%s" % [
				str(fly_item.get("name", "Sakasa Kebari")),
				str(fly_item.get("description", ""))
			]
		if _gear_icons != null:
			_clear_children(_gear_icons)
			var slots: Array = [
				["Rod", lo.rod_id, str(rod_item.get("name", ""))],
				["Line", lo.line_id, str(line_item.get("name", ""))],
				["Tippet", lo.tippet_id, str(tip_item.get("name", ""))],
				["Fly", lo.fly_or_bait_id, str(fly_item.get("name", ""))],
			]
			for s in slots:
				var card := VBoxContainer.new()
				card.custom_minimum_size = Vector2(210, 0)
				var tex: Texture2D = g.get_item_texture(str(s[1]))
				var icon := TextureRect.new()
				icon.name = "Icon"
				icon.texture = tex
				if tex != null:
					icon.custom_minimum_size = tex.get_size()
				icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				card.add_child(icon)
				var lbl := Label.new()
				lbl.theme_type_variation = &"DarkLabel"
				lbl.text = "%s: %s" % [str(s[0]), str(s[2])]
				lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				card.add_child(lbl)
				_gear_icons.add_child(card)

	if _stream_label != null and clk != null and g != null:
		var area_id: String = g.current_area_id if g.current_area_id != "" else "stream2"
		var area_name := str(g.current_area_data.get("name", "Cedar Brook"))
		var hatch_str := "none"
		var active_ids: Array[String] = []
		if h != null:
			active_ids = h.active(area_id, clk.season_id, clk.hour)
			var names: Array = h.active_display_names(area_id, clk.season_id, clk.hour)
			if not names.is_empty():
				hatch_str = ", ".join(names)
		_stream_label.text = "Location: %s\nSeason: %s (Day %d)\nClock: Paused while reading\nActive Hatch: %s" % [area_name, clk.season_id.capitalize(), clk.day, hatch_str]
		if _hatch_icons != null:
			_clear_children(_hatch_icons)
			if active_ids.is_empty():
				var none_lbl := Label.new()
				none_lbl.theme_type_variation = &"DarkLabel"
				none_lbl.text = "No active insect hatch right now."
				_hatch_icons.add_child(none_lbl)
			elif h != null:
				for iid in active_ids:
					var card := VBoxContainer.new()
					card.custom_minimum_size = Vector2(180, 0)
					var tex: Texture2D = h.insect_texture(iid)
					var icon := TextureRect.new()
					icon.name = "Icon"
					icon.texture = tex
					icon.custom_minimum_size = tex.get_size() if tex != null else Vector2(160, 112)
					icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
					icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
					icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
					icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
					card.add_child(icon)
					var lbl := Label.new()
					lbl.theme_type_variation = &"DarkLabel"
					lbl.text = h.insect_name(iid)
					lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
					lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					card.add_child(lbl)
					_hatch_icons.add_child(card)

	if _creel_decor != null and g != null:
		_creel_decor.texture = g.get_item_texture("gear_creel")

	if _creel_label != null and cr != null:
		_creel_label.text = "Creel: %d / %d" % [cr.count(), cr.capacity()]
		if _creel_list != null:
			_clear_children(_creel_list)
			for raw in cr.items():
				var f := raw as Dictionary
				var row := HBoxContainer.new()
				row.add_theme_constant_override("separation", 10)
				if g != null:
					var tex: Texture2D = g.get_species_texture(str(f.get("species_id", "")))
					if tex != null:
						var icon := TextureRect.new()
						icon.name = "Icon"
						icon.texture = tex
						icon.custom_minimum_size = Vector2(160, 80)
						icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
						icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
						icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
						row.add_child(icon)
				var lbl := Label.new()
				lbl.theme_type_variation = &"DarkLabel"
				lbl.text = "%s (%.1f cm, Tier %d)" % [str(f.get("name", "Fish")), float(f.get("length_cm", 0.0)), int(f.get("tier", 1))]
				lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
				row.add_child(lbl)
				_creel_list.add_child(row)

	if _catalog_label != null and j != null:
		var big_stream: Dictionary = j.biggest("stream")
		var big_pond: Dictionary = j.biggest("pond")
		var s_txt := "%s (%.1f cm)" % [str(big_stream.get("name", "")), float(big_stream.get("length_cm", 0.0))] if not big_stream.is_empty() else "None yet"
		var p_txt := "%s (%.1f cm)" % [str(big_pond.get("name", "")), float(big_pond.get("length_cm", 0.0))] if not big_pond.is_empty() else "None yet"
		_catalog_label.text = "Record Catches — Cedar Brook: %s | Circumference Pond: %s" % [s_txt, p_txt]
		if _catalog_grid != null and g != null:
			_clear_children(_catalog_grid)
			for raw in g.get_species_list():
				var sp := raw as Dictionary
				var sid := str(sp.get("id", ""))
				var caught: bool = j.has_caught(sid)
				var card := VBoxContainer.new()
				card.name = sid
				card.custom_minimum_size = Vector2(220, 118)
				var icon := SwimIcon.new()
				icon.name = "Icon"
				icon.custom_minimum_size = Vector2(160, 80)
				icon.set_species(sid)
				icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
				icon.modulate = Color(1.0, 1.0, 1.0, 1.0) if caught else Color(0.06, 0.06, 0.08, 0.92)
				card.add_child(icon)
				var lbl := Label.new()
				lbl.name = "NameLabel"
				lbl.theme_type_variation = &"DarkLabel"
				lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				if caught:
					var rec: Dictionary = j.species_record(sid)
					lbl.text = "%s (%.1f cm)" % [str(sp.get("name", "Fish")), float(rec.get("length_cm", 0.0))]
					# Stock label suffix for the species' own water
					# (docs/design/2026-12-16-stock-labels.md): nothing
					# when the water has no label for it (trophies).
					var eco: Node = root.get_node_or_null("Ecology")
					var sp_area := str(sp.get("area_id", ""))
					if eco != null and sp_area != "" and eco.has_method("stock_label"):
						var stock_lbl := str(eco.call("stock_label", sp_area, sid))
						if stock_lbl != "":
							lbl.text += " \u00b7 " + stock_lbl.capitalize()
				else:
					lbl.text = "???"
				card.add_child(lbl)
				_catalog_grid.add_child(card)
