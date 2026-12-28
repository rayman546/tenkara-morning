extends RefCounted

const BiteStyles := preload("res://game/scripts/features/bite_styles.gd")


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


# Real player path: load the stream area, reset Fishing, cast_to() a point
# inside the lane, then advance_time() until the state is DRIFTING (the cast
# timer is 0.35 s, so at most ~3 s of stepping is enough).
func _begin(t, f: Node) -> bool:
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return false
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return false
	g.load_area("stream2")
	f.natural_bites_enabled = false # tests force rises via trigger_rise()
	f.reset()
	return true


func _end(f: Node) -> void:
	f.natural_bites_enabled = true
	f.reset()


# boulder_pocket lane position from data/areas/stream.json.
func _cast_to_boulder_pocket(f: Node, t) -> bool:
	f.cast_to(Vector3(-2.2, -0.04, -2.3))
	for _i in range(60): # at most ~3 s at dt 0.05
		f.advance_time(0.05)
		if f.get_state() == "DRIFTING":
			return true
	t.assert_true(false, "cast_to should reach DRIFTING, state is %s" % str(f.get_state()))
	return false


func test_late_strike_misses(t) -> void:
	var f := _autoload("Fishing")
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return
	if not _begin(t, f):
		return
	var escaped_reasons: Array[String] = []
	var hooked_ids: Array[String] = []
	var on_esc := func(r: String) -> void: escaped_reasons.append(r)
	var on_hook := func(id: String) -> void: hooked_ids.append(id)
	f.escaped.connect(on_esc)
	f.hooked.connect(on_hook)

	if not _cast_to_boulder_pocket(f, t):
		return
	f.trigger_rise("fish_iwana_t1", false)
	# Iwana has a 1.2 s species bite window (data/bite_styles.json); a late
	# strike must advance past the window, read from BiteStyles.window_for.
	f.advance_time(BiteStyles.window_for("fish_iwana_t1", 0.6) + 0.5)
	var did_hook: bool = f.strike()

	f.escaped.disconnect(on_esc)
	f.hooked.disconnect(on_hook)
	t.assert_true(not did_hook, "late strike should not hook")
	t.assert_true(hooked_ids.is_empty(), "hooked signal should not fire on late strike")
	t.assert_true(escaped_reasons.has("late"), "escaped('late') should fire")
	_end(f)


func test_strike_in_window_hooks(t) -> void:
	var f := _autoload("Fishing")
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return
	var hooked_ids: Array[String] = []
	var on_hook := func(id: String) -> void: hooked_ids.append(id)
	f.hooked.connect(on_hook)
	if not _begin(t, f):
		return

	if not _cast_to_boulder_pocket(f, t):
		return
	f.trigger_rise("fish_iwana_t1", false)
	f.advance_time(0.3)
	var ok1: bool = f.strike()
	t.assert_true(ok1, "strike at 0.3s within 0.6s window should hook")

	# Matched fly extends window to 0.6 * 1.5 = 0.9s -> 0.75s should hook
	f.reset()
	if not _cast_to_boulder_pocket(f, t):
		return
	f.trigger_rise("fish_yamame_t2", true)
	f.advance_time(0.75)
	var ok2: bool = f.strike()
	t.assert_true(ok2, "matched fly strike at 0.75s within 0.9s window should hook")

	f.hooked.disconnect(on_hook)
	t.assert_eq(hooked_ids.size(), 2, "both in-window strikes should emit hooked")
	_end(f)


func test_tension_snaps_tippet(t) -> void:
	var fight := FishingFight.new()
	fight.start("fish_koi_trophy_t4", 4, 2, {"snap_sustain_seconds": 0.4}, 1.0, 1)
	for i in range(40):
		if fight.outcome != "":
			break
		fight.step(0.1, -float(fight.run_dir))
	t.assert_eq(fight.outcome, "snapped", "sustained >1.0 load for >=0.4s should snap tippet")


func test_fight_ends_within_25s(t) -> void:
	var fight := FishingFight.new()
	fight.start("fish_iwana_t1", 1, 2, {}, 0.8, 1)
	for i in range(250):
		if fight.outcome != "":
			break
		var rod := 0.0 if fight.is_surging else -float(fight.run_dir)
		fight.step(0.1, rod)
	t.assert_eq(fight.outcome, "landed", "opposite rod fight should land fish")
	t.assert_true(fight.elapsed <= 25.0, "fight must finish within 25s, took %s" % str(fight.elapsed))


func test_spook_lowers_chance(t) -> void:
	var fc := FishingCast.new()
	t.assert_near(fc.spook_multiplier("mid_seam", 10.0), 1.0, 0.001, "initial spook multiplier")
	fc.add_wariness("mid_seam", 1.0, 10.0, 11.0)
	t.assert_near(fc.spook_multiplier("mid_seam", 10.5, 0.5, 11.0), 0.52, 0.05, "high wariness lowers bite chance")
	t.assert_near(fc.spook_multiplier("mid_seam", 22.0, 0.5, 11.0), 1.0, 0.001, "wariness recovers after 11s")


func test_drag_refused(t) -> void:
	var fd := FishingDrift.new()
	var lane := {"id": "mid_seam", "pos": [-0.5, 0.0, -2.5], "current_speed": 1.0}
	fd.start(lane, 1.6)
	fd.step(0.2, 1.4)
	t.assert_true(fd.drag_refused, "fly speed > 1.4x current speed must be refused")
	t.assert_true(fd.is_drag_refused(1.45, 1.0, 1.4), "1.45 > 1.4*1.0 refused")
	t.assert_true(not fd.is_drag_refused(1.2, 1.0, 1.4), "1.2 <= 1.4*1.0 accepted")


func test_gear_tier_caps_landable_fish(t) -> void:
	var fight := FishingFight.new()
	# Tier-2 rod vs Tier-4 fish -> overwhelms tippet and snaps
	fight.start("fish_sakuramasu_t4", 4, 2, {"snap_sustain_seconds": 0.4}, 1.0, 1)
	for i in range(40):
		if fight.outcome != "":
			break
		fight.step(0.1, 0.0)
	t.assert_eq(fight.outcome, "snapped", "tier-2 gear vs tier-4 fish should snap tippet")
