extends CanvasLayer

@onready var _box: PanelContainer = $NotebookBox
@onready var _tabs: TabContainer = $NotebookBox/VBox/Tabs
@onready var _gear_label: Label = $NotebookBox/VBox/Tabs/Gear/GearLabel
@onready var _stream_label: Label = $NotebookBox/VBox/Tabs/Stream/StreamLabel
@onready var _creel_label: Label = $NotebookBox/VBox/Tabs/Creel/CreelLabel
@onready var _catalog_label: Label = $NotebookBox/VBox/Tabs/Catalog/CatalogLabel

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


func refresh() -> void:
	if get_tree() == null:
		return
	var root := get_tree().root
	var g := root.get_node("Game") if root.has_node("Game") else null
	var reg := root.get_node("Registry") if root.has_node("Registry") else null
	var clk := root.get_node("Clock") if root.has_node("Clock") else null
	var h := root.get_node("Hatch") if root.has_node("Hatch") else null
	var cr := root.get_node("Creel") if root.has_node("Creel") else null
	var j := root.get_node("Journal") if root.has_node("Journal") else null

	if _gear_label != null and g != null and reg != null:
		var lo: Loadout = g.active_loadout
		var rod_name := str(reg.get_item(lo.rod_id).get("name", "Bamboo Tenkara"))
		var line_name := str(reg.get_item(lo.line_id).get("name", "Level Line"))
		var tip_name := str(reg.get_item(lo.tippet_id).get("name", "4X Tippet"))
		var fly_name := str(reg.get_item(lo.fly_or_bait_id).get("name", "Sakasa Kebari"))
		_gear_label.text = "Active Loadout:\n• Rod: %s\n• Line: %s\n• Tippet: %s\n• Fly: %s\n\nCoins: %d" % [rod_name, line_name, tip_name, fly_name, g.money]

	if _stream_label != null and clk != null and g != null:
		var area_name := str(g.current_area_data.get("name", "Cedar Brook"))
		var hatch_str := "none"
		if h != null:
			var names: Array = h.active_display_names(g.current_area_id if g.current_area_id != "" else "stream", clk.season_id, clk.hour)
			if not names.is_empty():
				hatch_str = ", ".join(names)
		_stream_label.text = "Location: %s\nSeason: %s (Day %d)\nClock: Paused while reading\nActive Hatch: %s" % [area_name, clk.season_id.capitalize(), clk.day, hatch_str]

	if _creel_label != null and cr != null:
		var lines: Array[String] = ["Creel: %d / %d" % [cr.count(), cr.capacity()]]
		for raw in cr.items():
			var f := raw as Dictionary
			lines.append("• %s (%.1f cm, Tier %d)" % [str(f.get("name", "Fish")), float(f.get("length_cm", 0.0)), int(f.get("tier", 1))])
		_creel_label.text = "\n".join(lines)

	if _catalog_label != null and j != null:
		var big_stream: Dictionary = j.biggest("stream")
		var big_pond: Dictionary = j.biggest("pond")
		var s_txt := "%s (%.1f cm)" % [str(big_stream.get("name", "")), float(big_stream.get("length_cm", 0.0))] if not big_stream.is_empty() else "None yet"
		var p_txt := "%s (%.1f cm)" % [str(big_pond.get("name", "")), float(big_pond.get("length_cm", 0.0))] if not big_pond.is_empty() else "None yet"
		_catalog_label.text = "Record Catches:\n• Cedar Brook: %s\n• Mirror Pond: %s" % [s_txt, p_txt]
