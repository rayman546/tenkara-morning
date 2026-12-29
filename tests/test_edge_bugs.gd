extends RefCounted
## Edge-case tests for game/scripts/features/bug_catching.gd.
##
## Pins the quiet corners of the static helpers over a plain state Dictionary:
## empty state, unknown insect id, repeated catches, and saved state holding
## wrong-typed values. JSON-safe values only; no autoloads, no scene access.

const Bug := preload("res://game/scripts/features/bug_catching.gd")


static func _rng(seed: int = 7) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	return r


func test_empty_state_no_candidates_leaves_state_alone(t) -> void:
	var st: Dictionary = {}
	t.assert_eq(Bug.catch_flying(st, "stream", "winter", 8.0, _rng()), "", "no nettable hatch at hour 8")
	t.assert_true(st.is_empty(), "empty result must not create an inventory key")


func test_empty_state_first_catch_starts_count(t) -> void:
	var st: Dictionary = {}
	var iid := Bug.catch_flying(st, "stream", "spring", 8.0, _rng(1))
	t.assert_true(iid == "bwo" or iid == "midge", "unexpected first catch " + iid)
	t.assert_eq(Bug.caught_count(st, iid), 1, "first catch counts one")
	t.assert_true(st.has("insects"), "catch writes the inventory key")


func test_unknown_insect_id_reads_zero(t) -> void:
	var st: Dictionary = {}
	t.assert_eq(Bug.caught_count(st, "no_such_insect"), 0, "unknown id on empty state is 0")
	t.assert_eq(Bug.is_net_drift("no_such_insect"), false, "unknown id is not net_drift")
	Bug.catch_flying(st, "stream", "spring", 8.0, _rng(2))
	t.assert_eq(Bug.caught_count(st, "no_such_insect"), 0, "unknown id stays 0 after real catches")


func test_repeat_catch_accumulates(t) -> void:
	var st: Dictionary = {}
	var total := 0
	for i in range(10):
		var iid := Bug.catch_flying(st, "stream", "spring", 8.0, _rng(i + 1))
		t.assert_true(iid == "bwo" or iid == "midge", "repeat catch out of candidates: " + iid)
		total += 1
	t.assert_eq(total, 10, "ten catches attempted")
	t.assert_eq(Bug.caught_count(st, "bwo") + Bug.caught_count(st, "midge"), 10,
			"repeated catches accumulate to ten")


func test_wrong_type_saved_state_coerces(t) -> void:
	# Saved state may hold the count as a string or float, or the inventory as a
	# non-Dictionary; the helpers coerce/ignore it instead of breaking.
	var st: Dictionary = {"insects": {"bwo": "2"}}
	t.assert_eq(Bug.caught_count(st, "bwo"), 2, "string count coerces to int")
	var st2: Dictionary = {"insects": {"bwo": 3.0}}
	t.assert_eq(Bug.caught_count(st2, "bwo"), 3, "float count coerces to int")
	var st3: Dictionary = {"insects": ["bwo"]}
	t.assert_eq(Bug.caught_count(st3, "bwo"), 0, "non-dict inventory reads as 0")
	var iid := Bug.catch_flying(st3, "stream", "spring", 8.0, _rng(3))
	t.assert_true(iid == "bwo" or iid == "midge", "catch still works on non-dict inventory")
	t.assert_true(st3.get("insects") is Dictionary, "inventory rebuilt as a Dictionary")
	t.assert_eq(Bug.caught_count(st3, iid), 1, "rebuilt inventory counts the catch")


func test_hour_window_bounds_inclusive(t) -> void:
	var st: Dictionary = {}
	t.assert_eq(Bug.net_candidates("stream", "spring", 6.0), ["bwo", "midge"], "start hour is inside")
	t.assert_eq(Bug.net_candidates("stream", "spring", 11.0), ["bwo", "midge"], "end hour is inside")
	t.assert_eq(Bug.net_candidates("stream", "spring", 5.9), [], "just before the window")
	t.assert_eq(Bug.net_candidates("stream", "spring", 11.1), [], "just after the window")
	t.assert_eq(Bug.catch_flying({}, "stream", "spring", 11.1, _rng()), "", "just after window catches nothing")