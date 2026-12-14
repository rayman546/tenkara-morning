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
		g.call("load_area", "stream2")


func _expected_hatch_text(area_id: String) -> String:
	var h := _autoload("Hatch")
	var clk := _autoload("Clock")
	if h == null or clk == null:
		return "none"
	var names: Array = h.call("active_display_names", area_id, clk.get("season_id"), clk.get("hour"))
	return ", ".join(names) if not names.is_empty() else "none"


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
	var g := _autoload("Game")
	var fishing := _autoload("Fishing")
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

	# The status label must be populated from the real area data, not empty:
	# load "stream2", select a real lane ("cliff_seam"), refresh, and compare
	# against the Game.lane_display_name() delegation result.
	g.call("load_area", "stream2")
	fishing.set("active_lane_id", "cliff_seam")
	hud.call("refresh")
	var expected_name: String = g.call("lane_display_name", "cliff_seam")
	t.assert_true(status.text.contains(expected_name), "status label must contain Game.lane_display_name(\"cliff_seam\"), got <%s>" % status.text)

	_cleanup(hud)


func test_dead_make_opaque_panel_style_removed(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload must exist")
	t.assert_true(not g.has_method("make_opaque_panel_style"), "Game.make_opaque_panel_style() is dead code and must be removed")


func test_hud_cache_counters_observable_and_invalidate_per_input(t) -> void:
	var g := _autoload("Game")
	var fishing := _autoload("Fishing")
	var hud := _hud()

	# 1) Caching must be observable: the fixed HUD exposes int write counters.
	var sw: Variant = hud.get("_status_writes")
	var hr: Variant = hud.get("_hatch_resolves")
	t.assert_true(sw != null and typeof(sw) == TYPE_INT, "HUD must expose an int _status_writes counter (got %s)" % str(sw))
	t.assert_true(hr != null and typeof(hr) == TYPE_INT, "HUD must expose an int _hatch_resolves counter (got %s)" % str(hr))
	if typeof(sw) != TYPE_INT or typeof(hr) != TYPE_INT:
		_cleanup(hud)
		return

	# Warm the cache: load "stream2", pick a real lane, one refresh.
	var money_before: int = g.get("money")
	g.call("load_area", "stream2")
	fishing.set("active_lane_id", "cliff_seam")
	hud.call("refresh")
	var w0: int = hud.get("_status_writes")
	var h0: int = hud.get("_hatch_resolves")

	# 2) 30 refreshes with unchanged state: no extra writes at all.
	# (No sentinel overwrites here: rely on the counter deltas only.)
	for i in 30:
		hud.call("refresh")
		t.assert_eq(hud.get("_status_writes"), w0, "unchanged state must not add status writes (iteration %d)" % i)
		t.assert_eq(hud.get("_hatch_resolves"), h0, "unchanged state must not add hatch resolves (iteration %d)" % i)

	# 3) Money is not a status/hatch input: coin label may update, counters must not.
	g.set("money", money_before + 1234)
	hud.call("refresh")
	t.assert_eq(hud.get("_status_writes"), w0, "money change must not invalidate the status cache")
	t.assert_eq(hud.get("_hatch_resolves"), h0, "money change must not invalidate hatch resolves")

	# 4) Lane change invalidates exactly one status write.
	fishing.set("active_lane_id", "tailout")
	hud.call("refresh")
	t.assert_eq(hud.get("_status_writes"), w0 + 1, "lane change must add exactly one status write")

	# 5) Fly/bait change invalidates exactly one more status write.
	var fly_before: String = g.get("active_loadout").fly_or_bait_id
	g.get("active_loadout").fly_or_bait_id = "fly_futsuu_kebari"
	hud.call("refresh")
	t.assert_eq(hud.get("_status_writes"), w0 + 2, "fly change must add exactly one more status write")
	g.get("active_loadout").fly_or_bait_id = fly_before

	# 6) Hatch resolution: moving to another area must resolve hatch text once,
	# and the world label must match the independently computed expectation.
	g.call("load_area", "pond")
	hud.call("refresh")
	t.assert_eq(hud.get("_hatch_resolves"), h0 + 1, "area change must resolve hatch text exactly once")
	var world_label: Label = hud.get("_world_label")
	var expected_hatch: String = _expected_hatch_text("pond")
	t.assert_eq(world_label.text, expected_hatch, "world label must match Hatch.active_display_names(\"pond\", ...)")

	# Restore mutated autoload state.
	g.set("money", money_before)
	fishing.set("active_lane_id", "")
	_cleanup(hud)


func test_inplace_lane_name_mutation_invalidates_status(t) -> void:
	var g := _autoload("Game")
	var fishing := _autoload("Fishing")
	var hud := _hud()
	var status: Label = hud.get("_status_label")

	# The old "stream" area is retired: use "stream2" and its first real lane id.
	g.call("load_area", "stream2")
	var lanes: Array = (g.get("current_area_data") as Dictionary)["lanes"]
	t.assert_true(lanes.size() > 0, "stream2 area must have lanes")
	var first_lane: Dictionary = lanes[0]
	var first_id: String = str(first_lane.get("id", ""))
	var original_name: String = str(first_lane.get("name", ""))
	fishing.set("active_lane_id", first_id)
	hud.call("refresh")

	# Mutate the lane record IN PLACE: no whole-Dictionary reassignment. A cache
	# keyed only on lane id would keep serving the stale name and fail this.
	((g.get("current_area_data") as Dictionary)["lanes"][0])["name"] = "Renamed Seam"
	hud.call("refresh")
	t.assert_true(status.text.contains("Renamed Seam"), "in-place lane rename must be visible in the status label, got <%s>" % status.text)

	# Restore, then clean up.
	((g.get("current_area_data") as Dictionary)["lanes"][0])["name"] = original_name
	fishing.set("active_lane_id", "")
	_cleanup(hud)


func test_each_cached_input_change_updates_matching_label(t) -> void:
	var g := _autoload("Game")
	var fishing := _autoload("Fishing")
	var clock := _autoload("Clock")
	var creel := _autoload("Creel")
	var hud := _hud()
	var status: Label = hud.get("_status_label")
	var time_label: Label = hud.get("_time_label")
	var creel_label: Label = hud.get("_creel_label")
	var coin_label: Label = hud.get("_coin_label")

	# Baseline refresh on "stream2".
	var money_before: int = g.get("money")
	var lane_before: String = fishing.get("active_lane_id")
	var hour_before: float = clock.get("hour")
	var fly_before: String = g.get("active_loadout").fly_or_bait_id
	g.call("load_area", "stream2")
	fishing.set("active_lane_id", "cliff_seam")
	hud.call("refresh")

	# 1) Fishing.active_lane_id flips the status label.
	var status_before: String = status.text
	fishing.set("active_lane_id", "tailout")
	hud.call("refresh")
	t.assert_true(status.text != status_before, "lane change must change the status label")

	# 2) The fly/bait id flips the status label (and restore it).
	status_before = status.text
	g.get("active_loadout").fly_or_bait_id = "fly_futsuu_kebari"
	hud.call("refresh")
	t.assert_true(status.text != status_before, "fly change must change the status label")
	g.get("active_loadout").fly_or_bait_id = fly_before
	hud.call("refresh")

	# 3) Clock.hour flips the time label (and restore it).
	var time_before: String = time_label.text
	clock.set("hour", hour_before + 1.0)
	hud.call("refresh")
	t.assert_true(time_label.text != time_before, "hour change must change the time label")
	clock.set("hour", hour_before)
	hud.call("refresh")

	# 4) Creel count flips the creel label with the exact "%d/%d" format.
	creel.call("clear")
	hud.call("refresh")
	var creel_before: String = creel_label.text
	t.assert_true(creel.call("add", {"species_id": "fish_iwana_t1", "name": "Iwana Char", "tier": 1, "length_cm": 20.0}), "adding a fish to an empty creel must succeed")
	hud.call("refresh")
	t.assert_eq(creel_label.text, "%d/%d" % [creel.call("count"), creel.call("capacity")], "creel label must show count/capacity after adding a fish")
	t.assert_true(creel_label.text != creel_before, "creel change must change the creel label")
	creel.call("clear")

	# 5) Money flips the coin label (and restore it).
	var coin_before: String = coin_label.text
	g.set("money", money_before + 777)
	hud.call("refresh")
	t.assert_true(coin_label.text != coin_before, "money change must change the coin label")

	# Restore all mutated autoload state.
	g.set("money", money_before)
	fishing.set("active_lane_id", lane_before)
	clock.set("hour", hour_before)
	creel.call("clear")
	_cleanup(hud)