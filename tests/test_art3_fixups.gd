extends RefCounted

# ART-3 review follow-ups: HUD lane fallback, type guard, caching, dead helper.
# These tests are written against the FIXED behaviour and FAIL on current code.


func _root() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _autoload(name: String) -> Node:
	var st := _root()
	if st == null or st.root == null:
		return null
	return st.root.get_node_or_null(name)


func _hud() -> CanvasLayer:
	var st := _root()
	var scene := load("res://game/ui/fishing_hud.tscn") as PackedScene
	assert(scene != null)
	var hud := scene.instantiate() as CanvasLayer
	st.root.add_child(hud)
	return hud


func _cleanup(hud: CanvasLayer) -> void:
	hud.queue_free()
	var g := _autoload("Game")
	if g != null:
		g.call("load_area", "stream")


func test_hud_lane_fallback_matches_game_lane_display_name(t) -> void:
	var g := _autoload("Game")
	var fishing := _autoload("Fishing")
	var hud := _hud()

	# Lane record without a "name" key must fall back via Game.lane_display_name().
	g.set("current_area_data", {"lanes": [{"id": "unnamed_riffle"}]})
	fishing.set("active_lane_id", "unnamed_riffle")
	hud.call("refresh")

	var expected: String = g.call("lane_display_name", "unnamed_riffle")
	t.assert_eq(expected, "Unnamed Riffle", "lane_display_name must capitalise the id fallback")
	var status: Label = hud.get("_status_label")
	t.assert_true(status.text.contains("Unnamed Riffle"), "status label must show the delegated fallback name, got <%s>" % status.text)
	t.assert_true(not status.text.contains(" - "), "status label must not use the bare '-' fallback, got <%s>" % status.text)

	# Empty lanes list: still must delegate, not fall back to "-".
	g.set("current_area_data", {"lanes": []})
	hud.call("refresh")
	t.assert_true(status.text.contains("Unnamed Riffle"), "empty lanes must still delegate to lane_display_name, got <%s>" % status.text)

	_cleanup(hud)


func test_hud_refresh_survives_non_dict_lane_entry(t) -> void:
	var g := _autoload("Game")
	var fishing := _autoload("Fishing")
	var hud := _hud()
	var status: Label = hud.get("_status_label")
	var coin: Label = hud.get("_coin_label")

	var lanes := ["bad_entry", 42, null, [], {"id": "mid_seam", "name": "Mid Seam"}]
	g.set("current_area_data", {"lanes": lanes})
	g.set("money", 4321)
	fishing.set("active_lane_id", "mid_seam")

	# Sentinel values: if refresh() aborts midway (unguarded cast) they survive.
	status.text = "SENTINEL_STATUS"
	coin.text = "SENTINEL_COIN"
	hud.call("refresh")

	t.assert_true(status.text.contains("Mid Seam"), "refresh must complete past non-dict lane entries, status got <%s>" % status.text)
	t.assert_eq(coin.text, "4321", "coin label must be set, proving refresh ran to completion")

	var lanes_after: Array = (g.get("current_area_data") as Dictionary)["lanes"]
	t.assert_eq(lanes_after.size(), 5, "refresh must not mutate area data (size)")
	t.assert_eq(lanes_after[0], "bad_entry", "refresh must not mutate area data (first entry)")

	# Restore, then clean up.
	g.set("money", 0)
	fishing.set("active_lane_id", "")
	_cleanup(hud)


func test_hud_refresh_uses_lane_display_name_and_caches(t) -> void:
	var hud := _hud()
	var status: Label = hud.get("_status_label")

	# Static check: refresh() must delegate to Game.lane_display_name() and must
	# not read the lanes array itself (one source of truth).
	var f := FileAccess.open("res://game/ui/fishing_hud.gd", FileAccess.READ)
	t.assert_true(f != null, "fishing_hud.gd must be readable")
	var in_refresh := false
	var body_lines: PackedStringArray = PackedStringArray()
	if f != null:
		while not f.eof_reached():
			var line := f.get_line()
			var trimmed := line.strip_edges()
			if trimmed.begins_with("func refresh("):
				in_refresh = true
				continue
			elif in_refresh and trimmed.begins_with("func "):
				break
			elif in_refresh and not trimmed.begins_with("#"):
				body_lines.append(line)
		f.close()
	var body := "\n".join(body_lines)
	t.assert_true(body.contains("lane_display_name("), "refresh() must delegate lane naming to Game.lane_display_name()")
	t.assert_true(not body.contains("\"lanes\""), "refresh() must not read the lanes array itself")

	# Two refreshes with unchanged state must yield identical label text.
	var first := status.text
	hud.call("refresh")
	var second := status.text
	hud.call("refresh")
	var third := status.text
	t.assert_eq(third, second, "repeated refresh with unchanged state must be a no-op on label text")
	t.assert_true(first != "", "status label must be populated after refresh")

	_cleanup(hud)


func test_dead_make_opaque_panel_style_removed(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload must exist")
	t.assert_true(not g.has_method("make_opaque_panel_style"), "Game.make_opaque_panel_style() is dead code and must be removed")