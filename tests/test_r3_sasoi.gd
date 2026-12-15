extends RefCounted

# R3 sasoi (docs/archive/FISHING-REWORK.md): tap to pulse the kebari; 1-2 pulses boost the
# bite timer in slow pockets (deep_pool, current_speed 0.4), spamming
# spooks the lane via cast_tracker wariness.
# Every test drives the real Fishing code path: Game.load_area("stream2"),
# Fishing.reset(), cast_to(), advance_time(), Fishing.sasoi_pulse().
# The new API (sasoi_pulse, drift.sasoi_bonus, the "sasoi" input action) is
# checked before use so tests FAIL cleanly while the feature is missing.


const BOULDER_POCKET := Vector3(5.0, 0.0, -0.5) # lane "deep_pool" (the slow pocket of stream2)


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _begin(t, g: Node, f: Node) -> bool:
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return false
	g.load_area("stream2")
	f.reset()
	f.set_seed(1)
	# The new sasoi API must exist for the deterministic R3 behaviour.
	var ok := true
	if not f.has_method("sasoi_pulse"):
		t.assert_true(false, "Fishing.sasoi_pulse() must exist")
		ok = false
	if not ("sasoi_bonus" in f.drift):
		t.assert_true(false, "FishingDrift.sasoi_bonus must exist")
		ok = false
	return ok


func _drift_in_pocket(t, f: Node) -> bool:
	f.cast_to(BOULDER_POCKET)
	f.advance_time(0.4) # 0.35 s CASTING -> DRIFTING, then 0.05 s of drift
	t.assert_eq(f.get_state(), "DRIFTING", "fly drifts in deep_pool after cast lands")
	return f.get_state() == "DRIFTING"


func _end(f: Node) -> void:
	f.natural_bites_enabled = true
	f.reset()


func test_sasoi_input_action_defined(t) -> void:
	# docs/archive/FISHING-REWORK.md: sasoi = Q / right mouse button / RB.
	t.assert_true(InputMap.has_action("sasoi"), "InputMap must define the 'sasoi' action")
	if not InputMap.has_action("sasoi"):
		return
	t.assert_true(InputMap.action_get_events("sasoi").size() >= 3,
		"'sasoi' needs >= 3 bindings (Q key, right mouse button, RB joypad button), got %d" % InputMap.action_get_events("sasoi").size())


func test_sasoi_1_to_2_pulses_boost_slow_pocket(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	if not _drift_in_pocket(t, f):
		_end(f)
		return
	var before_timer: float = f._drift_bite_timer
	t.assert_true(before_timer > 0.0, "bite timer is scheduled in a lane, got %s" % str(before_timer))
	var r1: Dictionary = f.sasoi_pulse()
	t.assert_eq(r1.get("ok"), true, "1st sasoi pulse in a slow pocket is ok")
	t.assert_eq(r1.get("spooking"), false, "1st sasoi pulse does not spook")
	f.advance_time(0.5)
	var r2: Dictionary = f.sasoi_pulse()
	t.assert_eq(r2.get("ok"), true, "2nd sasoi pulse in a slow pocket is ok")
	t.assert_eq(r2.get("spooking"), false, "2nd sasoi pulse does not spook")
	t.assert_near(float(f.cast_tracker.get_wariness("deep_pool", f._clock_s)), 0.0, 0.0,
		"two calm pulses add no wariness")
	t.assert_true(float(f.drift.sasoi_bonus) > 0.0,
		"sasoi pulses add a bite bonus in slow water, got %s" % str(f.drift.sasoi_bonus))
	t.assert_true(f._drift_bite_timer < before_timer - 0.5,
		"bite timer shrank by more than the elapsed 0.55 s: %s -> %s" % [str(before_timer), str(f._drift_bite_timer)])
	_end(f)


func test_sasoi_spam_4_pulses_spooks_lane(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	if not _drift_in_pocket(t, f):
		_end(f)
		return
	var r: Dictionary = {}
	for i in range(4):
		r = f.sasoi_pulse()
		if i < 3:
			f.advance_time(0.3)
	t.assert_eq(r.get("spooking"), true, "4th sasoi pulse in quick succession spooks the fish")
	t.assert_true(float(f.cast_tracker.get_wariness("deep_pool", f._clock_s)) > 0.0,
		"spammed sasoi raises lane wariness, got %s" % str(f.cast_tracker.get_wariness("deep_pool", f._clock_s)))
	_end(f)


func test_sasoi_ignored_when_not_drifting(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if not _begin(t, g, f):
		return
	t.assert_eq(f.get_state(), "IDLE", "fresh reset is IDLE")
	var r: Dictionary = f.sasoi_pulse()
	t.assert_eq(r.get("ok"), false, "sasoi is refused outside DRIFTING")
	t.assert_near(float(f.cast_tracker.get_wariness("deep_pool", f._clock_s)), 0.0, 0.0,
		"ignored sasoi pulse adds no wariness")
	_end(f)