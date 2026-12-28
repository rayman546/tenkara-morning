extends RefCounted
# Town smoke test (end-to-end, real area path): load Cedar Town, open EVERY
# data/businesses record through area_base._open_business(), prove the panel is
# visible, close it, then prove the pause key still opens the pause menu. Same
# for every data/areas/player_house.json station through area_base._open_station().
# Nothing is fixed here: a broken shop/station/pause path shows up as a FAIL line.

const TOWN_SCENE := "res://game/scenes/town.tscn"
const HOUSE_SCENE := "res://game/scenes/player_house.tscn"
const BIZ_DIR := "res://data/businesses"
const HOUSE_AREA_JSON := "res://data/areas/player_house.json"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _instantiate_area(t, path: String) -> Node3D:
	if not FileAccess.file_exists(path):
		t.assert_true(false, "%s must exist" % path)
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % path)
		return null
	var area := scene.instantiate() as Node3D
	if area == null:
		t.assert_true(false, "%s must instantiate" % path)
		return null
	_root().add_child(area)
	return area


func _drop(area: Node3D) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


func _json(t, path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		t.assert_true(false, "%s must exist" % path)
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


## Every business record in the folder (id + panel), scanned for real.
func _business_records(t) -> Array[Dictionary]:
	var dir := DirAccess.open("res://data/businesses")
	t.assert_true(dir != null, "res://data/businesses must open")
	var out: Array[Dictionary] = []
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var rec := _json(t, BIZ_DIR + "/" + fname)
			if not rec.is_empty() and str(rec.get("id", "")) != "":
				out.append(rec)
		fname = dir.get_next()
	dir.list_dir_end()
	return out


## Every station record in the player house area data.
func _station_records(t) -> Array[Dictionary]:
	var data := _json(t, HOUSE_AREA_JSON)
	var out: Array[Dictionary] = []
	var stations: Variant = data.get("stations", null)
	if not (stations is Array):
		t.assert_true(false, "player_house.json must list stations")
		return out
	for raw in stations as Array:
		if not (raw is Dictionary):
			continue
		var st := raw as Dictionary
		if str(st.get("id", "")) != "" and str(st.get("panel", "")) != "":
			out.append(st)
	return out


## True when the panel the business/station opened is visibly open. The shared
## shop panel (panel "shop" or empty) rides ShopBox; a custom panel scene is
## instanced as BusinessPanel_<id> and must report is_open().
func _panel_visible(t, area: Node3D, biz_id: String, kind: String) -> bool:
	var shop_panel: Node = area.get("_shop_panel") as Node
	var custom: Node = area.get_node_or_null("BusinessPanel_" + biz_id)
	if kind == "shop":
		if shop_panel == null:
			t.assert_true(false, "%s: the area must mount the shop panel" % biz_id)
			return false
		var box := shop_panel.get_node_or_null("ShopBox") as Control
		if box == null:
			t.assert_true(false, "%s: ShopBox missing on the shop panel" % biz_id)
			return false
		return box.visible
	if custom == null:
		t.assert_true(false, "%s: a custom panel scene must be instanced" % biz_id)
		return false
	if not custom.has_method("is_open"):
		t.assert_true(false, "%s: panel scene violates open/close/is_open" % biz_id)
		return false
	var open := bool(custom.call("is_open"))
	var root_ctl: Control = null
	for ch in custom.get_children():
		if ch is Control:
			root_ctl = ch as Control
			break
	if root_ctl == null or not root_ctl.visible:
		t.assert_true(false, "%s: the panel must be visible once open" % biz_id)
		return false
	return open


## The pause key press, as a real InputEventAction through the area's handler.
func _press_pause(area: Node3D) -> void:
	var ev := InputEventAction.new()
	ev.action = "pause"
	ev.pressed = true
	area.call("_unhandled_input", ev)


func _pause_open(area: Node3D) -> bool:
	var pm: Node = area.get("_pause_menu") as Node
	if pm == null:
		return false
	return bool(pm.get("is_open"))


## Close an opened panel through the area's real close path, then prove the
## pause key opens the pause menu afterwards (and reset the menu).
func _close_and_check_pause(t, area: Node3D, biz_id: String, kind: String) -> void:
	if kind == "shop":
		var shop_panel: Node = area.get("_shop_panel") as Node
		if shop_panel != null:
			shop_panel.call("close")
	else:
		area.call("_close_biz_panels")
	t.assert_true(not bool(area.call("_any_modal_open")), "%s: closed panel must leave no modal" % biz_id)
	_press_pause(area)
	t.assert_true(_pause_open(area), "%s: the pause key must open the pause menu after closing" % biz_id)
	_press_pause(area)  # leave the menu closed for the next record


## 1) Every business record opens through the real area path, is visible,
## closes, and the pause key still opens the pause menu afterwards.
func test_every_business_opens_and_closes(t) -> void:
	var recs := _business_records(t)
	t.assert_true(recs.size() >= 9, "data/businesses must hold at least 9 records (got %d)" % recs.size())
	var area := _instantiate_area(t, TOWN_SCENE)
	if area == null:
		return
	for biz in recs:
		var biz_id := str(biz.get("id", ""))
		var panel := str(biz.get("panel", "shop"))
		var kind := "shop" if panel == "" or panel == "shop" else "custom"
		area.call("_open_business", biz)
		t.assert_true(_panel_visible(t, area, biz_id, kind), "%s: opening must show the panel" % biz_id)
		_close_and_check_pause(t, area, biz_id, kind)
	_drop(area)


## 2) Every player house station opens through the real area path, is visible,
## closes, and the pause key still opens the pause menu afterwards.
func test_every_station_opens_and_closes(t) -> void:
	var recs := _station_records(t)
	t.assert_true(recs.size() >= 4, "player_house.json must list at least 4 stations (got %d)" % recs.size())
	var area := _instantiate_area(t, HOUSE_SCENE)
	if area == null:
		return
	var stations: Array = area.get("_stations")
	t.assert_eq(stations.size(), recs.size(),
			"every station with a real panel resource must be built (data vs _stations)")
	for st in recs:
		var st_id := str(st.get("id", ""))
		var panel := str(st.get("panel", ""))
		area.call("_open_station", st)
		t.assert_true(_panel_visible(t, area, st_id, "custom"), "%s: opening must show the panel" % st_id)
		_close_and_check_pause(t, area, st_id, "custom")
	_drop(area)


## 3) The town's own shop key path still works end to end: B opens the town's
## business panel and the pause key closes it before anything else.
func test_town_shop_key_and_pause_order(t) -> void:
	var area := _instantiate_area(t, TOWN_SCENE)
	if area == null:
		return
	var shop_panel: Node = area.get("_shop_panel") as Node
	t.assert_true(shop_panel != null, "Cedar Town must mount a shop panel")
	if shop_panel == null:
		_drop(area)
		return
	area.call("_shop_action")
	t.assert_true(bool(shop_panel.call("is_open")), "the town shop key opens the panel")
	t.assert_true(bool(area.call("_any_modal_open")), "an open shop panel is a modal")
	_press_pause(area)
	t.assert_true(not bool(shop_panel.call("is_open")), "the pause key closes the shop panel first")
	t.assert_true(not bool(area.call("_any_modal_open")), "no modal left after the pause close")
	_press_pause(area)
	t.assert_true(_pause_open(area), "the next pause press opens the pause menu")
	_press_pause(area)
	_drop(area)
