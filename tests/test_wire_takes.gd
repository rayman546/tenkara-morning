extends RefCounted
# Wire-takes: bite_styles drive the strike window, false_takes drive fake-outs,
# a failed strike always shows why, and auto-strike only runs when the existing
# assists dictionary has auto_strike true (default off). Exercises the real
# call paths: cast_to -> advance_time natural bites and trigger_rise -> strike.

const BiteStyles := preload("res://game/scripts/features/bite_styles.gd")


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _begin(t, f: Node) -> bool:
	t.assert_true(f != null, "Fishing autoload missing")
	if f == null:
		return false
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return false
	g.load_area("stream2")
	f.natural_bites_enabled = false
	f.reset()
	return true


func _end(f: Node) -> void:
	f.natural_bites_enabled = true
	f.reset()


func _cast_to_boulder_pocket(f: Node, t) -> bool:
	f.cast_to(Vector3(-2.2, -0.04, -2.3))
	for _i in range(60):
		f.advance_time(0.05)
		if f.get_state() == "DRIFTING":
			return true
	t.assert_true(false, "cast_to should reach DRIFTING, state is %s" % str(f.get_state()))
	return false


## Drives a natural bite (the path the game really uses) with a fixed rng and
## returns true when a RISING state was reached.
func _natural_rise(t, f: Node, t_seed: int) -> bool:
	f.set_seed(t_seed)
	if not _cast_to_boulder_pocket(f, t):
		return false
	f.natural_bites_enabled = true # the natural bite path is the one under test
	f._drift_bite_timer = 0.01
	for _i in range(20):
		f.advance_time(0.05)
		if f.get_state() == "RISING":
			return true
	return false


func _base_window(f: Node) -> float:
	return float(f._tuning().get("strike_window_seconds", 0.6))


func _default_style_window() -> float:
	return BiteStyles.window_for("", -1.0)


# --- strike window comes from the species bite style ---

func test_style_window_used_directly(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	# The helper contract: window_for returns the style's window in seconds;
	# base_window is a fallback only. fish_iwana_t1 maps to sharp_tap (1.2 s),
	# not the 0.6 s base tuning.
	var style_win := BiteStyles.window_for("fish_iwana_t1", -1.0)
	f.trigger_rise("fish_iwana_t1", false)
	t.assert_near(float(f.bite.window_seconds), style_win, 0.001,
		"strike window is the style's window in seconds")
	t.assert_true(style_win > _base_window(f), "sharp_tap window differs from the base tuning")
	# Matched-fly multiplier and Modifiers apply on top of the style window.
	f.trigger_rise("fish_iwana_t1", true)
	var mul := float(f._tuning().get("matched_fly_window_mul", 1.5))
	t.assert_near(float(f.bite.window_seconds), style_win * mul, 0.001,
		"matched-fly window multiplier still applies")
	# Mapped non-default styles land on their own windows.
	f.trigger_rise("fish_minnow_t1", false)
	t.assert_near(float(f.bite.window_seconds), BiteStyles.window_for("fish_minnow_t1", -1.0), 0.001,
		"sip style window in seconds")
	f.trigger_rise("fish_carp_t3", false)
	t.assert_near(float(f.bite.window_seconds), BiteStyles.window_for("fish_carp_t3", -1.0), 0.001,
		"violent_pull style window in seconds")
	_end(f)


func test_bite_window_modifiers_still_apply(t) -> void:
	var f := _autoload("Fishing")
	var mods := _autoload("Modifiers")
	if not _begin(t, f) or mods == null:
		return
	mods.clear()
	mods.add("wire_takes_test", "bite_window", "mul", 1.2)
	f.trigger_rise("fish_iwana_t1", false)
	t.assert_near(float(f.bite.window_seconds), BiteStyles.window_for("fish_iwana_t1", -1.0) * 1.2, 0.001,
		"Modifiers bite_window still scales the style window")
	mods.remove("wire_takes_test")
	_end(f)


# --- failed strikes always show why ---

func test_late_strike_shows_reason(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	if not _cast_to_boulder_pocket(f, t):
		return
	var reasons: Array[String] = []
	var on_esc := func(r: String) -> void: reasons.append(r)
	f.escaped.connect(on_esc)
	f.trigger_rise("fish_iwana_t1", false)
	f.advance_time(float(f.bite.window_seconds) + 0.2)
	t.assert_eq(f.get_state(), "IDLE", "expired rise must return to IDLE")
	t.assert_true(f.last_escape_message != "", "an expired rise must show why")
	f.escaped.disconnect(on_esc)
	t.assert_true(reasons.has("late"), "expired rise emits escaped('late')")
	_end(f)


func test_strike_after_expiry_shows_reason(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	if not _cast_to_boulder_pocket(f, t):
		return
	f.trigger_rise("fish_iwana_t1", false)
	f.bite.elapsed = float(f.bite.window_seconds) + 0.1 # window gone, state still RISING
	t.assert_true(not f.strike(), "strike on a gone window must not hook")
	t.assert_true(f.last_escape_message != "", "a failed strike must show why")
	_end(f)


# --- false takes are fake-outs on the natural bite path ---

func test_false_take_strike_fails_with_reason(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	# Find a seed whose natural bite is a false take, then strike it.
	var found := false
	for t_seed in range(1, 300):
		f.reset()
		if not _natural_rise(t, f, t_seed):
			continue
		if bool(f._false_take):
			found = true
			var reasons: Array[String] = []
			var on_esc := func(r: String) -> void: reasons.append(r)
			f.escaped.connect(on_esc)
			t.assert_true(not f.strike(), "a false take must not hook")
			t.assert_true(reasons.has("false_take"), "false take emits escaped('false_take')")
			f.escaped.disconnect(on_esc)
			t.assert_true(f.last_escape_message != "", "a false take must show why")
			t.assert_eq(f.get_state(), "IDLE", "false take returns to IDLE")
			break
	t.assert_true(found, "no false-take seed found in 1..300")
	_end(f)


func test_real_take_hooks_with_reason_empty_path(t) -> void:
	var f := _autoload("Fishing")
	if not _begin(t, f):
		return
	var found := false
	for t_seed in range(1, 300):
		f.reset()
		if not _natural_rise(t, f, t_seed):
			continue
		if not bool(f._false_take):
			found = true
			t.assert_true(f.strike(), "a real take must hook")
			t.assert_eq(f.get_state(), "FIGHTING", "real take strike fights")
			break
	t.assert_true(found, "no real-take seed found in 1..300")
	_end(f)


# --- auto-strike assist (default off) ---

func test_auto_strike_off_by_default(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, f) or g == null:
		return
	t.assert_true(not bool((g.assists as Dictionary).get("auto_strike", false)),
		"auto_strike must default off in assists")
	if not _cast_to_boulder_pocket(f, t):
		return
	f.trigger_rise("fish_iwana_t1", false)
	f.advance_time(0.4)
	t.assert_eq(f.get_state(), "RISING", "no auto-strike without the assist")
	_end(f)


func test_auto_strike_fires_when_assist_on(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, f) or g == null:
		return
	var assists := g.assists as Dictionary
	assists["auto_strike"] = true
	if not _cast_to_boulder_pocket(f, t):
		assists.erase("auto_strike")
		return
	f.set_seed(3)
	f.trigger_rise("fish_iwana_t1", false)
	var win := float(f.bite.window_seconds)
	for _i in range(40): # step past the clamped assist delay, still in window
		f.advance_time(0.05)
		if f.get_state() != "RISING":
			break
	t.assert_eq(f.get_state(), "FIGHTING", "auto-strike must hook without a manual strike")
	t.assert_true(win > 0.0, "bite window must be positive")
	assists.erase("auto_strike")
	_end(f)


# --- false takes on shadowed water (reed_marsh carries fish_shadows: true) ---

func test_false_take_on_shadowed_water(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, f) or g == null:
		return
	g.load_area("reed_marsh")
	f.reset()
	f.natural_bites_enabled = true
	# Cast inside a real lane of the area (natural bites need an active lane).
	var lane_pos := Vector3(-2.2, -0.04, -2.3)
	for raw in (g.current_area_data as Dictionary).get("lanes", []):
		if typeof(raw) == TYPE_DICTIONARY:
			var lp: Array = (raw as Dictionary).get("pos", [])
			if lp.size() >= 3:
				lane_pos = Vector3(float(lp[0]), float(lp[1]), float(lp[2]))
				break
	# Force hidden-fish rises: hide every shadow, then hidden_bite_chance 1.0.
	f.ensure_shadows(g.current_area_data)
	if f.shadows == null:
		t.assert_true(false, "reed_marsh must activate fish shadows")
		_end(f)
		return
	for s_raw in f.shadows.shadows():
		var s := s_raw as Dictionary
		f.shadows.scare(int(s["id"]), 300.0)
	var tuning_backup: Variant = g.tuning.get("hidden_bite_chance", null)
	g.tuning["hidden_bite_chance"] = 1.0
	var found_false := false
	var found_real := false
	for t_seed in range(1, 300):
		f.reset()
		f.natural_bites_enabled = true
		for s_raw in f.shadows.shadows():
			var s := s_raw as Dictionary
			f.shadows.scare(int(s["id"]), 300.0)
		f.cast_to(lane_pos)
		for _i in range(60):
			f.advance_time(0.05)
			if f.get_state() == "DRIFTING":
				break
		f._drift_bite_timer = 0.01
		for _i in range(20):
			f.advance_time(0.05)
			if f.get_state() == "RISING":
				break
		if f.get_state() != "RISING":
			continue
		if bool(f._false_take) and not found_false:
			found_false = true
			var reasons: Array[String] = []
			var on_esc := func(r: String) -> void: reasons.append(r)
			f.escaped.connect(on_esc)
			t.assert_true(not f.strike(), "a shadowed-water false take must not hook")
			t.assert_true(reasons.has("false_take"), "shadowed false take emits escaped('false_take')")
			f.escaped.disconnect(on_esc)
			t.assert_true(f.last_escape_message != "", "shadowed false take must show why")
		elif not bool(f._false_take) and not found_real:
			found_real = true
			t.assert_true(f.strike(), "a shadowed real take must hook")
			t.assert_eq(f.get_state(), "FIGHTING", "shadowed real take strike fights")
		if found_false and found_real:
			break
	if tuning_backup == null:
		g.tuning.erase("hidden_bite_chance")
	else:
		g.tuning["hidden_bite_chance"] = tuning_backup
	t.assert_true(found_false, "shadowed water must produce false takes (hidden bite path)")
	t.assert_true(found_real, "shadowed water must produce real takes too")
	_end(f)
