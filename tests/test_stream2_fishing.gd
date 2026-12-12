extends RefCounted

# stream2 end-to-end fishing tests: lanes sit on the real water, a cast into
# the deep pool drifts on level 0.0 water, a riffle cast advects downstream
# along the sloped water plane, and the autoplay bot can run the whole area.
# GODOT axes: x right (downstream), y up, z toward the camera.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _begin(t, f: Node) -> bool:
	var g := _autoload("Game")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return false
	g.load_area("stream2")
	f.natural_bites_enabled = false # tests force rises via trigger_rise()
	f.reset()
	f.set_seed(7)
	return true


func test_lanes_all_on_real_water(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var g := _autoload("Game")
	var area: Dictionary = g.current_area_data
	var lanes: Array = area.get("lanes", [])
	t.assert_true(not lanes.is_empty(), "stream2 area must have lanes")
	for raw in lanes:
		var lane := raw as Dictionary
		var lid := str(lane.get("id", "?"))
		var p_arr: Array = lane.get("pos", [0.0, 0.0, 0.0])
		var pos := Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
		t.assert_true(f.is_in_water(pos), "lane %s pos %s must be in water" % [lid, str(pos)])
		t.assert_near(pos.y, f.water_y_at(pos.x, pos.z), 0.01, "lane %s pos y matches water_y_at" % lid)
		for pt_raw in lane.get("points", []):
			var pt: Array = pt_raw
			var wy: float = f.water_y_at(float(pt[0]), float(pt[1]))
			t.assert_true(not is_nan(wy), "lane %s point %s must be wet (water_y_at not NAN)" % [lid, str(pt)])


func test_deep_pool_cast_drifts_and_lands_fish(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	f.cast_to(Vector3(5.0, 0.0, -0.5))
	for _i in range(10):
		f.advance_time(0.1)
	t.assert_eq(f.get_state(), "DRIFTING", "cast to deep pool should be DRIFTING after the cast timer")
	t.assert_near(f.drift.fly_pos.y, 0.0, 0.02, "deep pool fly should sit on the 0.0 water level")

	f.trigger_rise("fish_iwana_t1", true)
	f.advance_time(0.3)
	var hooked: bool = f.strike()
	t.assert_true(hooked, "in-window strike should hook")

	for _i in range(300):
		if f.fight.outcome != "":
			break
		f.advance_time(0.1, 0.0 if f.fight.is_surging else -float(f.fight.run_dir))
	t.assert_eq(f.fight.outcome, "landed", "opposite rod fight should land the fish")


func test_riffle_cast_drifts_downstream_on_slope(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var wy: float = f.water_y_at(-4.6, -1.0)
	f.cast_to(Vector3(-4.6, wy, -1.0))
	for _i in range(10):
		f.advance_time(0.1)
	t.assert_true(f.drift.fly_pos.x > -4.5, "fly moved downstream on the riffle (x > -4.5), got %s" % str(f.drift.fly_pos.x))
	t.assert_near(f.drift.fly_pos.y, f.water_y_at(f.drift.fly_pos.x, f.drift.fly_pos.z), 0.02, "fly rides the sloped riffle water surface")


func test_autoplay_stream2(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var r: Dictionary = g.autoplay("stream2", 1, "balanced")
	var stuck: Array = r.get("stuck", [])
	if not stuck.is_empty():
		print("stream2 autoplay stuck: ", JSON.stringify(stuck))
	t.assert_true(stuck.is_empty(), "stream2 autoplay should finish without getting stuck")