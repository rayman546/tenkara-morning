extends CanvasLayer

# Catch records (skeleton): the catalog reads per-species counts and biggest
# lengths from the save's feature store (no autoloads, no class_name).
const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const CatchRecords := preload("res://game/scripts/features/catch_records.gd")

@onready var _box: PanelContainer = $NotebookBox
@onready var _tabs: TabContainer = $NotebookBox/VBox/Tabs
@onready var _net_decor: TextureRect = $NotebookBox/VBox/Tabs/Gear/GearScroll/VBox/TopRow/NetDecor
@onready var _gear_label: Label = $NotebookBox/VBox/Tabs/Gear/GearScroll/VBox/TopRow/GearLabel
@onready var _gear_icons: Container = $NotebookBox/VBox/Tabs/Gear/GearScroll/VBox/GearIcons
@onready var _equip_rows: VBoxContainer = $NotebookBox/VBox/Tabs/Gear/GearScroll/VBox/EquipRows
@onready var _equip_msg: Label = $NotebookBox/VBox/Tabs/Gear/GearScroll/VBox/EquipRows/EquipMsg
@onready var _flybox_decor: TextureRect = $NotebookBox/VBox/Tabs/Gear/GearScroll/VBox/FlyBoxRow/FlyBoxDecor
@onready var _flybox_label: Label = $NotebookBox/VBox/Tabs/Gear/GearScroll/VBox/FlyBoxRow/FlyBoxLabel
@onready var _stream_label: Label = $NotebookBox/VBox/Tabs/Stream/VBox/StreamLabel
@onready var _hatch_icons: Container = $NotebookBox/VBox/Tabs/Stream/VBox/HatchIcons
@onready var _creel_decor: TextureRect = $NotebookBox/VBox/Tabs/Creel/VBox/HeaderRow/CreelDecor
@onready var _creel_label: Label = $NotebookBox/VBox/Tabs/Creel/VBox/HeaderRow/CreelLabel
@onready var _creel_list: VBoxContainer = $NotebookBox/VBox/Tabs/Creel/VBox/CreelScroll/CreelList
@onready var _catalog_label: Label = $NotebookBox/VBox/Tabs/Catalog/VBox/CatalogLabel
@onready var _catalog_grid: GridContainer = $NotebookBox/VBox/Tabs/Catalog/VBox/CatalogScroll/CatalogGrid

var is_open: bool = false
## Last fitted panel width (px); 0 before the first _fit_box().
var _fit_w := 0.0


func _ready() -> void:
	var close_btn := get_node_or_null("NotebookBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.pressed.connect(close)
	_gear_icons = _row_to_flow(_gear_icons)
	_hatch_icons = _row_to_flow(_hatch_icons)
	for page_name in ["Gear", "Stream", "Creel", "Catalog"]:
		_scroll_tab_page(_tabs.get_node_or_null(page_name))
	_tabs.tab_changed.connect(_on_tab_changed)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_fit_box)
	_fit_box()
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
		if _is_gear_tab(_tabs.current_tab):
			_focus_first_equip_button()


func open() -> void:
	is_open = true
	if _box != null:
		_box.visible = true
	if get_tree() != null and get_tree().root.has_node("Clock"):
		get_tree().root.get_node("Clock").paused = true
	refresh()
	if _tabs != null and _is_gear_tab(_tabs.current_tab):
		_focus_first_equip_button()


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


## Fixed-width card rows (180-220 px cards) push the panel off a narrow window
## (docs/design/2026-12-18-ui-fit.md): swap the row for an HFlowContainer so the
## cards wrap to more lines instead of widening the panel.
func _row_to_flow(row: Container) -> HFlowContainer:
	if row == null or row.get_parent() == null:
		return null
	var parent := row.get_parent()
	var idx := row.get_index()
	var flow := HFlowContainer.new()
	flow.name = row.name
	var sep := row.get_theme_constant("separation")
	if sep <= 0:
		sep = 18
	# HFlowContainer spaces with h_separation/v_separation, not "separation"
	# (a "separation" override on a FlowContainer is ignored), so wrapped rows
	# keep the original 18 px card gaps (docs/design/2026-12-18-ui-fit.md).
	flow.add_theme_constant_override("h_separation", sep)
	flow.add_theme_constant_override("v_separation", sep)
	var kids := row.get_children()
	parent.remove_child(row)
	for k in kids:
		row.remove_child(k)
		flow.add_child(k)
	parent.add_child(flow)
	parent.move_child(flow, idx)
	row.queue_free()
	return flow


## Tab pages without their own ScrollContainer get one, so tall content scrolls
## instead of forcing the panel past a short window. Pages that already scroll
## (Creel, Catalog) keep their VBox as a direct child: node paths stay intact.
func _scroll_tab_page(page: Node) -> void:
	if page == null or not (page is MarginContainer):
		return
	for c: Node in page.find_children("*", "ScrollContainer", true, false):
		if c is ScrollContainer:
			return
	var scroll := ScrollContainer.new()
	scroll.name = "TabScroll"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var kids := page.get_children()
	for k: Node in kids:
		page.remove_child(k)
		scroll.add_child(k)
		# Without EXPAND_FILL the ScrollContainer keeps the child at its minimum
		# width, so labels wrap into narrow columns and cards stack vertically.
		if k is Control:
			(k as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(scroll)


## Centred box capped at the viewport minus a margin, so the panel (and its
## Close button and tab buttons) stays fully inside at 800x600 and tall-narrow
## windows; unchanged 1040x600 at 1600x900.
func _fit_box() -> void:
	if _box == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vs := vp.get_visible_rect().size
	var w := minf(1040.0, maxf(320.0, vs.x - 24.0))
	var h := minf(600.0, maxf(240.0, vs.y - 24.0))
	_box.anchor_left = 0.5
	_box.anchor_right = 0.5
	_box.anchor_top = 0.5
	_box.anchor_bottom = 0.5
	_box.offset_left = -w * 0.5
	_box.offset_top = -h * 0.5
	_box.offset_right = w * 0.5
	_box.offset_bottom = h * 0.5
	_fit_w = w
	_apply_catalog_card_width()
	_sort_current_page()


## Catalog inner width: panel width minus the panel stylebox margins, the width
## the grid actually gets inside CatalogScroll (cards wider than this show a
## horizontal scrollbar).
func _catalog_avail_width() -> float:
	var w := _fit_w if _fit_w > 0.0 else 1040.0
	if _box != null:
		var sb := _box.get_theme_stylebox("panel")
		if sb != null:
			w -= sb.content_margin_left + sb.content_margin_right
	return w


## Card width for 4 columns + 3x14 px separation, clamped to the 160 px icon
## and the original 220 px (unchanged at 1600x900).
func _catalog_card_width() -> float:
	return clampf((_catalog_avail_width() - 3.0 * 14.0) / 4.0, 160.0, 220.0)


## Catalog keeps its 4 columns; the cards shrink (down to the 160 px icon) so
## the grid fits a narrow window — unchanged 220 px cards at 1600x900.
func _apply_catalog_card_width() -> void:
	if _catalog_grid == null:
		return
	var cw := _catalog_card_width()
	for ch in _catalog_grid.get_children():
		ch.custom_minimum_size = Vector2(cw, 118.0)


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
				str(fly_item.get("description", "")),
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
				card.custom_minimum_size = Vector2(190, 0)
				var tex: Texture2D = g.get_item_texture(str(s[1]))
				var icon := TextureRect.new()
				icon.name = "Icon"
				icon.texture = tex
				if tex != null:
					# Icons may scale down to fit (docs/design/2026-12-18-ui-fit.md):
					# nearest filtering keeps pixel art crisp at the smaller size.
					var iscale := minf(1.0, 64.0 / maxf(tex.get_size().x, tex.get_size().y))
					icon.custom_minimum_size = tex.get_size() * iscale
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
		_build_equip_rows(g, reg, lo)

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
				# Catch records (skeleton): a landed fish counts as caught even when
				# it was abandoned before resolve_catch (idle/reset fish never reach
				# the journal), so the records count alongside Journal.has_caught.
				var recs: Dictionary = FeatureStore.section("records")
				var n_caught := CatchRecords.count(recs, sid)
				var caught: bool = n_caught > 0 or j.has_caught(sid)
				var card := VBoxContainer.new()
				card.name = sid
				card.custom_minimum_size = Vector2(_catalog_card_width(), 118.0)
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
					# Catch records (skeleton): count + biggest per species from
					# the feature store; journal-only catches (old saves without
					# records) fall back to the journal's single biggest.
					if n_caught > 0:
						lbl.text = "%s ×%d · biggest %.1f cm" % [
								str(sp.get("name", "Fish")), n_caught, CatchRecords.biggest(recs, sid)]
					else:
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

	if _equip_msg != null and _equip_msg.text == "":
		_equip_msg.text = "Equip owned gear by tapping one below."


## One row per slot (Rod/Line/Tippet/Fly, docs/design/2026-12-18-gear-equip.md):
## every owned item of that type is a button; the equipped one is marked
## "Equipped" and disabled. Rows are HFlowContainers so they wrap inside narrow
## windows (docs/design/2026-12-18-ui-fit.md).
func _build_equip_rows(g: Node, reg: Node, lo: Loadout) -> void:
	if _equip_rows == null or g == null or reg == null:
		return
	for ch in _equip_rows.get_children():
		if ch == _equip_msg:
			continue
		_equip_rows.remove_child(ch)
		ch.queue_free()
	var slot_ids: Array = ["rod", "line", "tippet", "fly"]
	var slot_titles: Array = ["Rod", "Line", "Tippet", "Fly"]
	var equipped_ids: Array = [lo.rod_id, lo.line_id, lo.tippet_id, lo.fly_or_bait_id]
	for i in slot_ids.size():
		var row := HFlowContainer.new()
		row.name = "Row_%s" % str(slot_ids[i])
		row.add_theme_constant_override("h_separation", 8)
		row.add_theme_constant_override("v_separation", 4)
		var title := Label.new()
		title.theme_type_variation = &"DarkLabel"
		title.text = "%s:" % str(slot_titles[i])
		title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		row.add_child(title)
		var any_owned := false
		for raw in reg.items_of_type(str(slot_ids[i])):
			var item := raw as Dictionary
			var iid := str(item.get("id", ""))
			if not (g.owned_items as Array).has(iid):
				continue
			any_owned = true
			var btn := Button.new()
			var equipped := iid == str(equipped_ids[i])
			btn.text = "%s (Equipped)" % str(item.get("name", iid)) if equipped else str(item.get("name", iid))
			btn.disabled = equipped
			btn.set_meta("item_id", iid)
			btn.pressed.connect(_on_equip_pressed.bind(iid))
			row.add_child(btn)
		if not any_owned:
			var none_lbl := Label.new()
			none_lbl.theme_type_variation = &"DarkLabel"
			none_lbl.text = "none owned"
			none_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			row.add_child(none_lbl)
		# Rows append after the message line (the tscn child, index 0).
		_equip_rows.add_child(row)


func _on_equip_pressed(item_id: String) -> void:
	if get_tree() == null or not get_tree().root.has_node("Game"):
		return
	# Keyboard/gamepad focus must survive the rebuild: remember which equip
	# button had focus and re-focus the matching new one.
	var focus_id := ""
	var focus_owner := get_viewport().gui_get_focus_owner() if get_viewport() != null else null
	if focus_owner is Button and (focus_owner as Button).has_meta("item_id"):
		focus_id = str((focus_owner as Button).get_meta("item_id"))
	var res: Dictionary = get_tree().root.get_node("Game").call("equip_item", item_id)
	if _equip_msg != null:
		_equip_msg.text = str(res.get("message", ""))
	refresh()
	if focus_id != "":
		_refocus_equip_button(focus_id)


## Keyboard/gamepad focus for the equip rows: the world layer swallows UI
## input, so nothing else acquires focus on the Gear tab. Focus the first
## enabled equip button when the tab opens or becomes current (rebuilds after
## a press keep focus via _refocus_equip_button).
func _is_gear_tab(idx: int) -> bool:
	return _tabs != null and _tabs.get_tab_title(idx) == "Gear"


func _focus_first_equip_button() -> void:
	if _equip_rows != null:
		for b in _equip_rows.find_children("*", "Button", true, false):
			var btn := b as Button
			if not btn.disabled:
				btn.grab_focus()
				return
	# Default Gear-tab state (one owned item per slot, all equipped/disabled):
	# fall back to the Close button so keyboard/gamepad users can still act.
	var close_btn := get_node_or_null("NotebookBox/VBox/Header/CloseButton") as Button
	if close_btn != null:
		close_btn.grab_focus()


func _on_tab_changed(_idx: int) -> void:
	if _tabs != null and _is_gear_tab(_tabs.current_tab):
		_focus_first_equip_button()


## Re-focus the equip button for `item_id` after a rebuild; when that button
## is now the equipped (disabled) one, fall back to an enabled button in the
## same row so keyboard/gamepad navigation is not dropped.
func _refocus_equip_button(item_id: String) -> void:
	var buttons := _equip_rows.find_children("*", "Button", true, false)
	var equipped_btn: Button = null
	for b in buttons:
		var btn := b as Button
		if str(btn.get_meta("item_id")) != item_id:
			continue
		if not btn.disabled:
			btn.grab_focus()
			return
		equipped_btn = btn
		break
	if equipped_btn == null:
		return
	for b in buttons:
		var btn := b as Button
		if btn.get_parent() == equipped_btn.get_parent() and not btn.disabled:
			btn.grab_focus()
			return


## The TabContainer page rect is only written by its own _change_tab, which a
## propagate-only layout settle never triggers; size the current page under
## the tab bar explicitly (same rect TabContainer would give it).
func _sort_current_page() -> void:
	if _tabs == null:
		return
	var page := _tabs.get_current_tab_control()
	if page == null:
		return
	var tab_size := _tabs.get_size()
	var bar_h := 0.0
	var bar := _tabs.get_tab_bar()
	if bar != null:
		bar_h = bar.get_size().y if bar.get_size().y > 0.0 else bar.get_combined_minimum_size().y
	page.set_position(Vector2(0.0, bar_h))
	page.set_size(Vector2(tab_size.x, maxf(0.0, tab_size.y - bar_h)))
