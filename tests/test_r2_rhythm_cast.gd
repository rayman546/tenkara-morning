extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func test_one_back_cast_on_beat_is_perfect_and_tighter_than_sloppy(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream")
	g.assists["relaxed_cast"] = false
	f.set_seed(1)
	f.reset()

	var angler_pos := Vector3(0.0, 0.0, 0.1)
	var aim_target := Vector3(0.0, -0.04, -2.7)
	f.start_aim(angler_pos)
	f.update_aim(angler_pos, aim_target)
	var beat_s := float(g.tuning.get("cast_beat_seconds", 0.65))
	f.advance_time(beat_s * 2.0) # 1 back cast (0.65) + forward to 2 o'clock (1.30)
	var res_perf: Dictionary = f.release_aim(angler_pos)

	t.assert_eq(str(res_perf.get("grade", "")), "perfect", "release at 2*beat_s should be perfect")
	t.assert_eq(int(res_perf.get("false_casts", 0)), 1, "1 back cast should count as 1 false cast")
	t.assert_near(float(res_perf.get("splash_wariness", 1.0)), 0.0, 0.001, "perfect cast has 0 splash wariness")
	var perf_scatter := float(res_perf.get("scatter_m", 99.0))
	t.assert_true(perf_scatter <= 0.26, "perfect scatter <= 0.26 m, got %s" % str(perf_scatter))
	var land_pos: Vector3 = res_perf.get("land_pos", Vector3.ZERO)
	t.assert_true(Vector2(land_pos.x - aim_target.x, land_pos.z - aim_target.z).length() <= perf_scatter + 0.02, "land_pos within scatter")

	f.reset()
	f.start_aim(angler_pos)
	f.update_aim(angler_pos, aim_target)
	f.advance_time(0.35) # mid back-swing (sloppy)
	var res_sloppy: Dictionary = f.release_aim(angler_pos)
	t.assert_eq(str(res_sloppy.get("grade", "")), "sloppy", "off-beat release should be sloppy")
	var sloppy_scatter := float(res_sloppy.get("scatter_m", 0.0))
	t.assert_true(sloppy_scatter > perf_scatter, "sloppy scatter must exceed perfect scatter")
	t.assert_true(float(res_sloppy.get("splash_wariness", 0.0)) > 0.0, "sloppy cast adds splash wariness")
	f.reset()


func test_second_false_cast_tightens_and_adds_no_wariness_third_adds_wariness(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream")
	g.assists["relaxed_cast"] = false
	f.reset()

	var angler_pos := Vector3(0.0, 0.0, 0.1)
	var aim_target := Vector3(0.0, -0.04, -2.7)
	f.start_aim(angler_pos)
	f.update_aim(angler_pos, aim_target)
	var beat_s := float(g.tuning.get("cast_beat_seconds", 0.65))

	f.advance_time(beat_s * 2.0) # 1st 2 o'clock beat
	var p1: Dictionary = f.get_cast_phase()
	var s1 := float(p1.get("scatter_m", 1.0))

	f.advance_time(beat_s) # 2nd back-cast (t = 1.95)
	t.assert_eq(int(f.get_cast_phase().get("false_casts", 0)), 2, "2nd back-cast reached")
	t.assert_near(f.cast_tracker.get_wariness("mid_seam", f._clock_s), 0.0, 0.001, "2nd false cast adds no wariness")

	f.advance_time(beat_s) # 2nd 2 o'clock beat (t = 2.60)
	var p2: Dictionary = f.get_cast_phase()
	var s2 := float(p2.get("scatter_m", 1.0))
	t.assert_true(s2 < s1, "2nd false cast tightens accuracy (%s < %s)" % [str(s2), str(s1)])

	f.advance_time(beat_s) # 3rd back-cast (t = 3.25)
	t.assert_eq(int(f.get_cast_phase().get("false_casts", 0)), 3, "3rd back-cast reached")
	t.assert_true(f.cast_tracker.get_wariness("mid_seam", f._clock_s) > 0.0, "3rd false cast adds gentle wariness")
	t.assert_true(f.cast_tracker.spook_multiplier("mid_seam", f._clock_s) >= 0.5, "spook_multiplier stays >= 0.5")
	f.reset()


func test_relaxed_cast_casts_without_beat(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream")
	g.assists["relaxed_cast"] = true
	f.reset()

	var angler_pos := Vector3(0.0, 0.0, 0.1)
	f.start_aim(angler_pos)
	f.update_aim(angler_pos, Vector3(0.0, -0.04, -2.7))
	f.advance_time(0.05)
	var res: Dictionary = f.release_aim(angler_pos)
	t.assert_eq(str(res.get("grade", "")), "good", "relaxed_cast produces good grade with no beat")
	t.assert_eq(f.get_state(), "CASTING", "relaxed_cast enters CASTING immediately")
	g.assists["relaxed_cast"] = false
	f.reset()


func test_save_roundtrips_relaxed_cast_assist(t) -> void:
	var s := _autoload("Save")
	var g := _autoload("Game")
	t.assert_true(s != null and g != null, "Save/Game autoload missing")
	if s == null or g == null:
		return
	g.assists["relaxed_cast"] = true
	t.assert_true(s.write(98), "Save.write(98) should succeed")
	g.assists["relaxed_cast"] = false
	var loaded: Dictionary = s.read(98)
	g.apply_state(loaded)
	t.assert_true(bool(g.assists.get("relaxed_cast", false)), "relaxed_cast assist must roundtrip through Save")
	g.assists["relaxed_cast"] = false
	if FileAccess.file_exists("user://save_98.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save_98.json"))


func test_splash_varies_plop_sfx(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	var sfx := _autoload("Sfx")
	t.assert_true(g != null and f != null and sfx != null, "Game/Fishing/Sfx autoload missing")
	if g == null or f == null or sfx == null:
		return
	g.load_area("stream")
	g.assists["relaxed_cast"] = false
	f.reset()

	var angler_pos := Vector3(0.0, 0.0, 0.1)
	var beat_s := float(g.tuning.get("cast_beat_seconds", 0.65))
	f.start_aim(angler_pos)
	f.update_aim(angler_pos, Vector3(0.0, -0.04, -2.7))
	f.advance_time(beat_s * 2.0)
	f.release_aim(angler_pos)
	f.advance_time(0.4) # -> DRIFTING
	var db_perf: float = sfx.last_plop_db
	var pitch_perf: float = sfx.last_plop_pitch

	f.reset()
	f.start_aim(angler_pos)
	f.update_aim(angler_pos, Vector3(0.0, -0.04, -2.7))
	f.advance_time(0.35)
	f.release_aim(angler_pos)
	f.advance_time(0.4) # -> DRIFTING
	var db_sloppy: float = sfx.last_plop_db
	var pitch_sloppy: float = sfx.last_plop_pitch

	t.assert_true(db_sloppy > db_perf, "sloppy splash louder than perfect (%s > %s)" % [str(db_sloppy), str(db_perf)])
	t.assert_true(pitch_sloppy < pitch_perf, "sloppy splash lower pitch than perfect (%s < %s)" % [str(pitch_sloppy), str(pitch_perf)])
	f.reset()
