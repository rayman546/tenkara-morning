extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func test_lock_and_hold_20s_zero_wariness(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream2")
	g.assists["relaxed_cast"] = false
	f.reset()

	var angler_pos := Vector3(0.0, 0.0, 0.1)
	f.lock_aim(angler_pos, Vector3(0.0, -0.04, -2.7))
	f.start_swing()
	f.advance_time(20.0)

	var ph: Dictionary = f.get_cast_phase()
	t.assert_eq(f.get_state(), "AIMING", "holding swing 20s stays AIMING")
	t.assert_true(bool(ph.get("swinging", false)), "still swinging after 20s")
	t.assert_near(f.cast_tracker.get_wariness("mid_seam", f._clock_s), 0.0, 0.001, "holding swing 20s adds 0 wariness")
	f.reset()


func test_release_in_green_perfect_back_sloppy_first_instant_sloppy(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream2")
	g.assists["relaxed_cast"] = false
	f.set_seed(1)
	var angler_pos := Vector3(0.0, 0.0, 0.1)
	var target := Vector3(0.0, -0.04, -2.7)
	var beat_s := float(g.tuning.get("cast_beat_seconds", 0.65))

	# First instant (< beat_s) -> sloppy
	f.reset()
	f.lock_aim(angler_pos, target)
	f.start_swing()
	f.advance_time(0.10)
	var r_inst: Dictionary = f.release_swing(angler_pos)
	t.assert_eq(str(r_inst.get("grade", "")), "sloppy", "first-instant release must be sloppy")
	t.assert_true(float(r_inst.get("scatter_m", 0.0)) >= 1.0, "sloppy scatter >= 1.0")
	t.assert_true(float(r_inst.get("splash_wariness", 0.0)) > 0.0, "sloppy splash wariness > 0")

	# Forward green window (2 * beat_s) -> perfect
	f.reset()
	f.lock_aim(angler_pos, target)
	f.start_swing()
	f.advance_time(beat_s * 2.0)
	var r_perf: Dictionary = f.release_swing(angler_pos)
	t.assert_eq(str(r_perf.get("grade", "")), "perfect", "forward green release must be perfect")
	t.assert_true(float(r_perf.get("scatter_m", 99.0)) <= 0.26, "perfect scatter <= 0.26")
	t.assert_near(float(r_perf.get("splash_wariness", 1.0)), 0.0, 0.001, "perfect splash wariness == 0")

	# Back half (3 * beat_s) -> sloppy
	f.reset()
	f.lock_aim(angler_pos, target)
	f.start_swing()
	f.advance_time(beat_s * 3.0)
	var r_back: Dictionary = f.release_swing(angler_pos)
	t.assert_eq(str(r_back.get("grade", "")), "sloppy", "back-half release must be sloppy")
	t.assert_true(float(r_back.get("scatter_m", 0.0)) >= 1.0, "back-half scatter >= 1.0")
	f.reset()


func test_relaxed_cast_locks_and_casts_on_press_release(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream2")
	g.assists["relaxed_cast"] = true
	f.reset()
	var angler_pos := Vector3(0.0, 0.0, 0.1)
	f.lock_aim(angler_pos, Vector3(0.0, -0.04, -2.7))
	f.start_swing()
	var res: Dictionary = f.release_swing(angler_pos)
	t.assert_eq(str(res.get("grade", "")), "good", "relaxed_cast produces good grade")
	t.assert_eq(f.get_state(), "CASTING", "relaxed_cast enters CASTING")
	g.assists["relaxed_cast"] = false
	f.reset()


func test_fight_opposite_faster_than_centered(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1"
	g.load_area("stream2")

	f.set_seed(7)
	f.reset()
	f.cast_to(Vector3(0.0, -0.04, -2.7))
	f.advance_time(0.4)
	f.trigger_rise("fish_iwana_t1", true)
	t.assert_true(f.strike(), "strike hooks iwana")
	for _i in range(400):
		if f.get_state() != "FIGHTING":
			break
		var rod := 0.0 if f.is_fish_surging() else -float(f.get_fish_run_dir())
		f.advance_time(0.1, rod)
	var t_opp: float = f.fight.elapsed
	t.assert_true(f.get_state() == "NETTING" or f.get_state() == "CAUGHT", "opposite rod lands iwana")

	f.set_seed(7)
	f.reset()
	f.cast_to(Vector3(0.0, -0.04, -2.7))
	f.advance_time(0.4)
	f.trigger_rise("fish_iwana_t1", true)
	f.strike()
	for _i in range(400):
		if f.get_state() != "FIGHTING":
			break
		f.advance_time(0.1, 0.0)
	var t_center: float = f.fight.elapsed
	t.assert_true(f.get_state() == "NETTING" or f.get_state() == "CAUGHT", "centered rod eventually lands iwana")
	t.assert_true(t_opp < t_center, "opposite rod (%s s) must land faster than centered (%s s)" % [str(t_opp), str(t_center)])
	f.reset()


func test_fight_same_direction_runs_out_line(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1"
	g.load_area("stream2")
	f.set_seed(3)
	f.reset()
	f.cast_to(Vector3(0.0, -0.04, -2.7))
	f.advance_time(0.4)
	# Tier 3 fish (gear tier 2): the +1-tier 1.45x load multiplier keeps a
	# partial same-direction follow (0.3) at load 0.16*0.7*1.45 ~= 0.162, at or
	# above fight_slip_tension 0.12, so no slack accrues and the fish really can
	# run the line out before any hook-slip timer fires.
	f.trigger_rise("fish_rainbow_trout_t3", true)
	f.strike()
	for _i in range(150):
		if f.get_state() != "FIGHTING":
			break
		f.advance_time(0.1, 0.3 * float(f.get_fish_run_dir()))
	t.assert_eq(f.fight.outcome, "line_out", "same-direction rod lets fish run past end of line")
	t.assert_true(f.last_escape_message.contains("end of your line"), "escape message explains line_out: " + f.last_escape_message)
	f.reset()


func test_fight_plus_one_tier_ease_lands_hard_hold_snaps(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1" # gear tier 2
	g.load_area("pond")

	# +1 tier (carp tier 3) with easing on surges -> lands!
	f.set_seed(11)
	f.reset()
	f.cast_to(Vector3(-2.5, -0.04, -2.4))
	f.advance_time(0.4)
	f.trigger_rise("fish_carp_t3", true)
	f.strike()
	for _i in range(600):
		if f.get_state() != "FIGHTING":
			break
		var rod := 0.0 if f.is_fish_surging() else -float(f.get_fish_run_dir())
		f.advance_time(0.1, rod)
	t.assert_eq(f.fight.outcome, "landed", "+1 tier fish should land when easing on surges, got " + f.fight.outcome)

	# +1 tier holding hard opposite through surges -> snaps!
	f.set_seed(11)
	f.reset()
	f.cast_to(Vector3(-2.5, -0.04, -2.4))
	f.advance_time(0.4)
	f.trigger_rise("fish_carp_t3", true)
	f.strike()
	for _i in range(400):
		if f.get_state() != "FIGHTING":
			break
		f.advance_time(0.1, -float(f.get_fish_run_dir()))
	t.assert_eq(f.fight.outcome, "snapped", "holding hard opposite through +1 tier surges must snap")
	t.assert_true(f.last_escape_message.to_lower().contains("surge"), "snap reason mentions surge: " + f.last_escape_message)
	g.load_area("stream2")
	f.reset()


func test_fight_plus_two_tier_snaps_with_reason(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1" # tier 2
	g.load_area("pond")
	f.set_seed(5)
	f.reset()
	f.cast_to(Vector3(-2.5, -0.04, -2.4))
	f.advance_time(0.4)
	f.trigger_rise("fish_koi_trophy_t4", true) # tier 4 (+2)
	f.strike()
	for _i in range(100):
		if f.get_state() != "FIGHTING":
			break
		f.advance_time(0.1, 0.0)
	t.assert_eq(f.fight.outcome, "snapped", "+2 tier fish must snap")
	t.assert_true(f.last_escape_message.length() > 10, "plain-English reason shown")
	g.load_area("stream2")
	f.reset()


func test_space_does_nothing_in_fight(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.load_area("stream2")
	f.set_seed(1)
	f.reset()
	f.cast_to(Vector3(0.0, -0.04, -2.7))
	f.advance_time(0.4)
	f.trigger_rise("fish_iwana_t1", true)
	f.strike()
	f.rod_angle_input = 0.0
	Input.action_press("cast")
	f._process(0.1)
	Input.action_release("cast")
	t.assert_near(f.fight.rod_angle, 0.0, 0.001, "Space/cast must not move fight rod_angle")
	f.reset()


func test_save_roundtrips_assists(t) -> void:
	var s := _autoload("Save")
	var g := _autoload("Game")
	t.assert_true(s != null and g != null, "Save/Game autoload missing")
	if s == null or g == null:
		return
	g.assists["relaxed_cast"] = true
	g.assists["show_tension_meter"] = false
	t.assert_true(s.write(98), "Save.write(98) should succeed")
	g.assists["relaxed_cast"] = false
	g.assists["show_tension_meter"] = true
	g.apply_state(s.read(98))
	t.assert_true(bool(g.assists.get("relaxed_cast", false)), "relaxed_cast roundtrips")
	t.assert_true(not bool(g.assists.get("show_tension_meter", true)), "show_tension_meter roundtrips")
	g.assists["relaxed_cast"] = false
	g.assists["show_tension_meter"] = true
	if FileAccess.file_exists("user://save_98.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://save_98.json"))


func test_splash_varies_plop_sfx(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	var sfx := _autoload("Sfx")
	t.assert_true(g != null and f != null and sfx != null, "Game/Fishing/Sfx autoload missing")
	if g == null or f == null or sfx == null:
		return
	g.load_area("stream2")
	g.assists["relaxed_cast"] = false
	var angler_pos := Vector3(0.0, 0.0, 0.1)
	var beat_s := float(g.tuning.get("cast_beat_seconds", 0.65))

	f.reset()
	f.lock_aim(angler_pos, Vector3(0.0, -0.04, -2.7))
	f.start_swing()
	f.advance_time(beat_s * 2.0)
	f.release_swing(angler_pos)
	f.advance_time(0.4)
	var db_perf: float = sfx.last_plop_db
	var pitch_perf: float = sfx.last_plop_pitch

	f.reset()
	f.lock_aim(angler_pos, Vector3(0.0, -0.04, -2.7))
	f.start_swing()
	f.advance_time(0.10)
	f.release_swing(angler_pos)
	f.advance_time(0.4)
	var db_sloppy: float = sfx.last_plop_db
	var pitch_sloppy: float = sfx.last_plop_pitch

	t.assert_true(db_sloppy > db_perf, "sloppy splash louder than perfect")
	t.assert_true(pitch_sloppy < pitch_perf, "sloppy splash lower pitch than perfect")
	f.reset()
