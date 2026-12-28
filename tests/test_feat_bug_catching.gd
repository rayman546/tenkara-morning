extends RefCounted
## Bug catching skeleton: catch_flying nets only net_drift insects that hatch now,
## counts land in state["insects"]; non-nettable and out-of-window calls return "".

const Bug := preload("res://game/scripts/features/bug_catching.gd")

static func _rng(seed: int = 7) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


func test_net_candidates_only_net_drift(t) -> void:
	var cands := Bug.net_candidates("stream", "spring", 8.0)
	t.assert_eq(cands, ["bwo", "midge"], "spring stream morning candidates")
	t.assert_true(Bug.is_net_drift("stonefly") == false, "stonefly is not net_drift")


func test_out_of_window_returns_empty(t) -> void:
	t.assert_eq(Bug.catch_flying({}, "stream", "spring", 12.5, _rng()), "", "midday has no stream hatch")


func test_stonefly_excluded(t) -> void:
	var cands := Bug.net_candidates("stream", "spring", 16.0)
	t.assert_eq(cands, ["caddis"], "stonefly must not be a net candidate")
	t.assert_eq(Bug.catch_flying({}, "stream", "spring", 16.0, _rng()), "caddis", "only nettable insect caught")


func test_catch_counts_in_state(t) -> void:
	var state: Dictionary = {}
	for i in range(12):
		var iid := Bug.catch_flying(state, "stream", "spring", 8.0, _rng(i))
		t.assert_true(iid == "bwo" or iid == "midge", "unexpected catch " + iid)
	var total := Bug.caught_count(state, "bwo") + Bug.caught_count(state, "midge")
	t.assert_eq(total, 12, "inventory totals")


func test_rng_reaches_both_candidates(t) -> void:
	# Several seeds must reach BOTH net candidates, not just membership of one.
	var saw_bwo := false
	var saw_midge := false
	for i in range(64):
		var iid := Bug.catch_flying({}, "stream", "spring", 8.0, _rng(i + 1))
		if iid == "bwo": saw_bwo = true
		elif iid == "midge": saw_midge = true
	t.assert_true(saw_bwo, "rng never reached bwo")
	t.assert_true(saw_midge, "rng never reached midge")


func test_spawn_weights_read_from_bug_spawns(t) -> void:
	# data/bug_spawns.json biases selection: stream bwo weight 3.0, others default 1.0.
	t.assert_near(Bug.spawn_weight("stream", "bwo"), 3.0, 0.001, "stream bwo weight from file")
	t.assert_near(Bug.spawn_weight("stream2", "bwo"), 3.0, 0.001, "stream2 normalizes to stream weights")
	t.assert_near(Bug.spawn_weight("stream", "midge"), 1.0, 0.001, "unset weight defaults to 1.0")
	t.assert_near(Bug.spawn_weight("pond", "mayfly"), 1.0, 0.001, "pond has no weights yet")


func test_other_area_season(t) -> void:
	var state: Dictionary = {}
	var iid := Bug.catch_flying(state, "circumference_pond", "autumn", 8.0, _rng())
	t.assert_true(iid == "midge" or iid == "mayfly", "pond autumn morning candidates")
	t.assert_eq(Bug.catch_flying({}, "stream", "winter", 8.0, _rng()), "", "winter has no hatches")


func test_real_area_ids_normalized(t) -> void:
	# The game passes scene/area ids; Hatch.active normalizes via ecology_id.
	t.assert_eq(Bug.ecology_id("stream2"), "stream", "stream2 ecology")
	t.assert_eq(Bug.ecology_id("circumference_pond"), "pond", "circumference_pond ecology")
	t.assert_eq(Bug.ecology_id("no_such_area"), "no_such_area", "unknown area falls back")
	var state: Dictionary = {}
	t.assert_true(Bug.catch_flying(state, "stream2", "spring", 8.0, _rng()) != "", "stream2 real call path")
	t.assert_true(Bug.catch_flying(state, "circumference_pond", "autumn", 8.0, _rng()) != "", "circumference_pond real call path")
	t.assert_eq(Bug.catch_flying({}, "stream2", "spring", 12.5, _rng()), "", "stream2 midday empty")
