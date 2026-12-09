extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func test_items_have_lengths_and_level_lines(t) -> void:
	var reg := _autoload("Registry")
	t.assert_true(reg != null, "Registry autoload missing")
	if reg == null:
		return
	for raw in reg.items_of_type("rod"):
		var item := raw as Dictionary
		t.assert_true(float(item.get("length_m", 0.0)) > 0.0, "rod %s must have length_m > 0" % str(item.get("id", "?")))
	for raw in reg.items_of_type("line"):
		var item := raw as Dictionary
		t.assert_true(float(item.get("length_m", 0.0)) > 0.0, "line %s must have length_m > 0" % str(item.get("id", "?")))
	var starter: Dictionary = reg.get_item("line_level_t1")
	t.assert_true(str(starter.get("name", "")).contains("3.0m"), "starter line name should show 3.0m")
	t.assert_true(reg.get_item("line_level_30").is_empty(), "duplicate line_level_30 must be removed")
	for line_id in ["line_level_36", "line_level_45"]:
		var it: Dictionary = reg.get_item(line_id)
		t.assert_true(not it.is_empty(), "%s must exist in Registry" % line_id)
		t.assert_eq(int(it.get("tier", 0)), 1, "%s should be tier 1" % line_id)
		t.assert_true(int(it.get("price", 0)) > 0, "%s should have shop price > 0" % line_id)


func test_old_save_with_line_level_30_maps_to_starter(t) -> void:
	var s := _autoload("Save")
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(s != null and g != null and f != null, "Save/Game/Fishing autoload missing")
	if s == null or g == null or f == null:
		return
	var migrated: Dictionary = s.migrate({
		"version": 1,
		"owned_items": ["rod_bamboo_t1", "line_level_30", "tippet_4x_t1", "fly_kebari_t1"],
		"loadouts": [{"rod_id": "rod_bamboo_t1", "line_id": "line_level_30", "tippet_id": "tippet_4x_t1", "fly_or_bait_id": "fly_kebari_t1"}],
	})
	t.assert_eq(str(migrated["loadouts"][0]["line_id"]), "line_level_t1", "migrated loadout maps line_level_30 to line_level_t1")
	t.assert_true(migrated["owned_items"].has("line_level_t1") and not migrated["owned_items"].has("line_level_30"), "owned_items maps line_level_30")
	g.apply_state(migrated)
	t.assert_eq(g.active_loadout.line_id, "line_level_t1", "applied loadout uses line_level_t1")
	t.assert_true(f.get_reach() > 3.0, "reach valid after line_level_30 migration")


func test_reach_scales_with_rod_and_line(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	var prev_rod: String = g.active_loadout.rod_id
	var prev_line: String = g.active_loadout.line_id

	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.line_id = "line_level_t1"
	var r_base: float = f.get_reach()
	var expected_base: float = (3.3 * 0.55 + 3.0 * 0.70 + 0.40) * 0.85
	t.assert_near(r_base, expected_base, 0.01, "T1 reach formula")

	g.active_loadout.rod_id = "rod_master_t3"
	var r_rod: float = f.get_reach()
	t.assert_true(r_rod > r_base, "longer rod (3.9m) must increase reach (%s > %s)" % [str(r_rod), str(r_base)])

	g.active_loadout.line_id = "line_level_45"
	var r_both: float = f.get_reach()
	t.assert_true(r_both > r_rod, "longer line (4.5m) must increase reach (%s > %s)" % [str(r_both), str(r_rod)])

	g.active_loadout.rod_id = prev_rod
	g.active_loadout.line_id = prev_line
	f.get_reach()


func test_wading_brings_far_zone_in_reach(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	var prev_rod: String = g.active_loadout.rod_id
	var prev_line: String = g.active_loadout.line_id
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.line_id = "line_level_t1"

	var area: Dictionary = g.load_area("stream")
	var reach: float = f.get_reach()
	var far_eddy := Vector3(1.3, 0.0, -4.6)
	var bank_pos := Vector3(1.3, 0.0, 0.0)
	var wade_pos := Vector3(1.3, 0.0, -1.2)
	t.assert_true(bank_pos.distance_to(far_eddy) > reach, "far_eddy should be out of reach from dry bank")
	t.assert_true(wade_pos.distance_to(far_eddy) <= reach, "wading to z=-1.2 should bring far_eddy inside reach")

	var angler_scene: PackedScene = load("res://game/scenes/angler.tscn")
	var angler := angler_scene.instantiate() as Angler
	(Engine.get_main_loop() as SceneTree).root.add_child(angler)
	angler.bounds = area.get("bounds", {})
	angler.wade_bounds = area.get("wade_bounds", {})
	var p_wade: Vector3 = Angler.clamp_to_walkable(Vector3(1.3, 0.0, -1.2), angler.bounds, angler.wade_bounds)
	t.assert_near(p_wade.z, -1.2, 0.001, "wading z=-1.2 must be allowed inside wade_bounds")
	angler.position = p_wade
	angler.update_wading_state()
	t.assert_true(angler.is_wading, "angler at z=-1.2 must be wading")
	var p_deep: Vector3 = Angler.clamp_to_walkable(Vector3(1.3, 0.0, -2.5), angler.bounds, angler.wade_bounds)
	t.assert_near(p_deep.z, float(angler.wade_bounds.get("min_z", -1.35)), 0.001, "deep water z=-2.5 must be clamped to wade_bounds.min_z")
	angler.queue_free()

	g.active_loadout.rod_id = prev_rod
	g.active_loadout.line_id = prev_line


func test_aim_clamps_to_water_and_ring(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream")
	var reach: float = f.get_reach()
	var angler_pos := Vector3(0.0, 0.0, 0.5)

	var p_land: Vector3 = f.clamp_aim_point(angler_pos, Vector3(0.0, 0.0, 2.5), reach)
	t.assert_true(f.is_in_water(p_land), "land aim must clamp into stream water, got %s" % str(p_land))
	t.assert_true(Vector2(p_land.x - angler_pos.x, p_land.z - angler_pos.z).length() <= reach + 0.01, "clamped point must be within reach ring")

	var p_far: Vector3 = f.clamp_aim_point(angler_pos, Vector3(0.0, 0.0, -10.0), reach)
	t.assert_true(f.is_in_water(p_far), "far aim must stay in stream water, got %s" % str(p_far))
	t.assert_true(Vector2(p_far.x - angler_pos.x, p_far.z - angler_pos.z).length() <= reach + 0.01, "far aim must clamp to reach ring")

	g.load_area("pond")
	var p_pond: Vector3 = f.clamp_aim_point(Vector3(0.0, 0.0, 0.2), Vector3(0.0, 0.0, 3.0), reach)
	t.assert_true(f.is_in_water(p_pond), "pond land aim must clamp into pond_lobes, got %s" % str(p_pond))
	t.assert_true(Vector2(p_pond.x, p_pond.z - 0.2).length() <= reach + 0.01, "pond clamped point must be within reach ring")


func test_lane_at_sample_current_and_empty_drift(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream")
	f.reset()
	f.natural_bites_enabled = true

	t.assert_eq(f.lane_at(Vector3(0.0, 0.0, -2.7)), "mid_seam", "mid_seam point")
	t.assert_eq(f.lane_at(Vector3(1.3, 0.0, -4.6)), "far_eddy", "far_eddy point")
	t.assert_eq(f.lane_at(Vector3(0.0, 0.0, -6.1)), "", "open water returns empty lane")

	var cur: Vector2 = f.sample_current(Vector3(0.0, 0.0, -2.7))
	t.assert_near(cur.length(), 1.1, 0.05, "mid_seam sample_current speed")
	t.assert_true(cur.x > 0.9, "mid_seam current flows +x")

	f.cast_to(Vector3(0.0, 0.0, -6.1))
	t.assert_eq(f.get_state(), "CASTING", "cast_to open water enters CASTING")
	t.assert_eq(f.active_lane_id, "", "empty drift active_lane_id must be empty")
	f.advance_time(0.4)
	t.assert_eq(f.get_state(), "DRIFTING", "transitions to DRIFTING")
	for _i in range(30):
		f.advance_time(0.5)
	t.assert_eq(f.get_state(), "DRIFTING", "empty drift outside zones must produce no bites")
	f.reset()


func test_old_save_without_length_m_loads(t) -> void:
	var s := _autoload("Save")
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(s != null and g != null and f != null, "Save/Game/Fishing autoload missing")
	if s == null or g == null or f == null:
		return
	var migrated: Dictionary = s.migrate({
		"version": 0,
		"money": 50,
		"loadouts": [{"rod_id": "rod_bamboo_t1", "line_id": "line_level_t1", "tippet_id": "tippet_4x_t1", "fly_or_bait_id": "fly_kebari_t1"}],
	})
	g.apply_state(migrated)
	t.assert_true(f.get_reach() > 3.0, "old save without length_m must still compute valid reach > 3.0")


func test_cancel_aim_returns_idle(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream")
	f.reset()
	f.start_aim(Vector3(0.0, 0.0, 0.5))
	t.assert_eq(f.get_state(), "AIMING", "start_aim enters AIMING")
	f.cancel_aim()
	t.assert_eq(f.get_state(), "IDLE", "cancel_aim returns to IDLE")
