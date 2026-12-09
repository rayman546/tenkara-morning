extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func test_aiming_10s_adds_zero_wariness_and_zero_false_casts(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream")
	g.assists["relaxed_cast"] = false
	f.reset()

	var angler_pos := Vector3(0.0, 0.0, 0.1)
	f.start_aim(angler_pos)
	f.update_aim(angler_pos, Vector3(0.0, -0.04, -2.7))
	f.advance_time(10.0)

	var ph: Dictionary = f.get_cast_phase()
	t.assert_eq(f.get_state(), "AIMING", "aiming 10s must stay AIMING")
	t.assert_eq(int(ph.get("strokes", -1)), 0, "aiming 10s must have 0 strokes")
	t.assert_eq(int(ph.get("false_casts", -1)), 0, "aiming 10s must have 0 false_casts")
	t.assert_near(f.cast_tracker.get_wariness("mid_seam", f._clock_s), 0.0, 0.001, "aiming 10s adds 0 wariness")
	f.reset()


func test_two_taps_on_beat_is_valid_and_tighter_than_uneven_taps(t) -> void:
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
	var beat_s := float(g.tuning.get("cast_beat_seconds", 0.65))

	f.start_aim(angler_pos)
	f.update_aim(angler_pos, aim_target)
	var r1: Dictionary = f.tap_cast_stroke(angler_pos, false)
	t.assert_true(not bool(r1.get("delivered", true)), "1st tap (back stroke) must not deliver")
	f.advance_time(beat_s)
	var res_perf: Dictionary = f.tap_cast_stroke(angler_pos, false)

	t.assert_true(bool(res_perf.get("delivered", false)), "2nd tap (forward stroke) must deliver")
	t.assert_eq(str(res_perf.get("grade", "")), "perfect", "on-beat 2nd tap must be perfect")
	var perf_scatter := float(res_perf.get("scatter_m", 99.0))
	t.assert_true(perf_scatter <= 0.26, "perfect scatter <= 0.26 m, got %s" % str(perf_scatter))
	t.assert_near(float(res_perf.get("splash_wariness", 1.0)), 0.0, 0.001, "perfect 2-tap cast has 0 splash wariness")
	t.assert_eq(f.get_state(), "CASTING", "2-tap cast enters CASTING")

	f.reset()
	f.start_aim(angler_pos)
	f.update_aim(angler_pos, aim_target)
	f.tap_cast_stroke(angler_pos, false)
	f.advance_time(0.25) # uneven interval
	var res_sloppy: Dictionary = f.tap_cast_stroke(angler_pos, false)
	t.assert_true(bool(res_sloppy.get("delivered", false)), "uneven 2nd tap still delivers")
	t.assert_eq(str(res_sloppy.get("grade", "")), "sloppy", "uneven 2nd tap must be sloppy")
	t.assert_true(float(res_sloppy.get("scatter_m", 0.0)) > perf_scatter, "uneven scatter must exceed on-beat scatter")
	t.assert_true(float(res_sloppy.get("splash_wariness", 0.0)) > 0.0, "uneven cast adds splash wariness")
	f.reset()


func test_extra_false_cast_by_taps_tightens_and_third_adds_wariness(t) -> void:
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
	var beat_s := float(g.tuning.get("cast_beat_seconds", 0.65))
	var base_perf_scatter := float(g.tuning.get("cast_perfect_scatter_m", 0.25))

	f.start_aim(angler_pos)
	f.update_aim(angler_pos, aim_target)
	f.tap_cast_stroke(angler_pos, false) # 1: back (fc=1)
	f.advance_time(beat_s)
	f.tap_cast_stroke(angler_pos, true)  # 2: forward, hold to continue
	f.advance_time(beat_s)
	f.tap_cast_stroke(angler_pos, false) # 3: back (fc=2)
	t.assert_near(f.cast_tracker.get_wariness("mid_seam", f._clock_s), 0.0, 0.001, "2nd false cast adds no wariness")
	f.advance_time(beat_s)
	var res_2fc: Dictionary = f.tap_cast_stroke(angler_pos, false) # 4: forward deliver
	t.assert_true(float(res_2fc.get("scatter_m", 1.0)) < base_perf_scatter, "2nd false cast tightens scatter")

	f.reset()
	f.start_aim(angler_pos)
	f.update_aim(angler_pos, aim_target)
	f.tap_cast_stroke(angler_pos, false) # 1: back (fc=1)
	f.advance_time(beat_s)
	f.tap_cast_stroke(angler_pos, true)  # 2: forward continue
	f.advance_time(beat_s)
	f.tap_cast_stroke(angler_pos, false) # 3: back (fc=2)
	f.advance_time(beat_s)
	f.tap_cast_stroke(angler_pos, true)  # 4: forward continue
	f.advance_time(beat_s)
	f.tap_cast_stroke(angler_pos, false) # 5: back (fc=3)
	t.assert_true(f.cast_tracker.get_wariness("mid_seam", f._clock_s) > 0.0, "3rd false cast by taps adds wariness")
	t.assert_true(f.cast_tracker.spook_multiplier("mid_seam", f._clock_s) >= 0.5, "spook_multiplier stays >= 0.5")
	f.reset()


func test_rhythm_resets_quietly_after_long_pause(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream")
	g.assists["relaxed_cast"] = false
	f.reset()

	var angler_pos := Vector3(0.0, 0.0, 0.1)
	var beat_s := float(g.tuning.get("cast_beat_seconds", 0.65))
	f.start_aim(angler_pos)
	f.update_aim(angler_pos, Vector3(0.0, -0.04, -2.7))
	f.tap_cast_stroke(angler_pos, false)
	t.assert_eq(int(f.get_cast_phase().get("strokes", 0)), 1, "1 stroke recorded")
	f.advance_time(beat_s * 2.2)

	var ph: Dictionary = f.get_cast_phase()
	t.assert_eq(f.get_state(), "AIMING", "long pause stays AIMING (no cast)")
	t.assert_eq(int(ph.get("strokes", -1)), 0, "long pause resets strokes to 0")
	t.assert_eq(int(ph.get("false_casts", -1)), 0, "long pause resets false_casts to 0")
	t.assert_near(f.cast_tracker.get_wariness("mid_seam", f._clock_s), 0.0, 0.001, "long pause adds 0 wariness")
	f.reset()


func test_five_clean_casts_same_lane_do_not_halve_bites(t) -> void:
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
	var beat_s := float(g.tuning.get("cast_beat_seconds", 0.65))
	for _i in range(5):
		f.start_aim(angler_pos)
		f.update_aim(angler_pos, aim_target)
		f.tap_cast_stroke(angler_pos, false)
		f.advance_time(beat_s)
		f.tap_cast_stroke(angler_pos, false)
		f.advance_time(0.5)
		f.cancel_aim()

	t.assert_near(f.cast_tracker.spook_multiplier("mid_seam", f._clock_s), 1.0, 0.001, "5 clean casts in <30s must NOT halve bites")
	f.reset()


func test_relaxed_cast_still_works(t) -> void:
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
	t.assert_eq(str(res.get("grade", "")), "good", "relaxed_cast produces good grade")
	t.assert_eq(f.get_state(), "CASTING", "relaxed_cast enters CASTING")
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
	f.tap_cast_stroke(angler_pos, false)
	f.advance_time(beat_s)
	f.tap_cast_stroke(angler_pos, false)
	f.advance_time(0.4)
	var db_perf: float = sfx.last_plop_db
	var pitch_perf: float = sfx.last_plop_pitch

	f.reset()
	f.start_aim(angler_pos)
	f.update_aim(angler_pos, Vector3(0.0, -0.04, -2.7))
	f.tap_cast_stroke(angler_pos, false)
	f.advance_time(0.25)
	f.tap_cast_stroke(angler_pos, false)
	f.advance_time(0.4)
	var db_sloppy: float = sfx.last_plop_db
	var pitch_sloppy: float = sfx.last_plop_pitch

	t.assert_true(db_sloppy > db_perf, "sloppy splash louder than perfect (%s > %s)" % [str(db_sloppy), str(db_perf)])
	t.assert_true(pitch_sloppy < pitch_perf, "sloppy splash lower pitch than perfect (%s < %s)" % [str(pitch_sloppy), str(pitch_perf)])
	f.reset()
