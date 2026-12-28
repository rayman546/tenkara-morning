extends RefCounted
## Bug catching skeleton: catch_flying nets only net_drift insects that hatch now,
## counts land in state["insects"]; non-nettable and out-of-window calls return "".

const Bug := preload("res://game/scripts/features/bug_catching.gd")

const HATCHES_PATH := "res://data/hatches.json"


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
	var seen: Array = []
	for i in range(12):
		var iid := Bug.catch_flying(state, "stream", "spring", 8.0, _rng(i))
		seen.append(iid)
		t.assert_true(iid == "bwo" or iid == "midge", "unexpected catch " + iid)
	var total := Bug.caught_count(state, "bwo") + Bug.caught_count(state, "midge")
	t.assert_eq(total, 12, "inventory totals")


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
