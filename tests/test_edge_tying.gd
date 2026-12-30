extends RefCounted
# Edge cases for game/scripts/features/fly_tying.gd (pure static helpers over a
# caller-owned state Dictionary). Each test pins one edge behavior: empty state,
# unknown fly id, repeat tying, wrong-typed saved-state values, non-positive counts.

const FT := preload("res://game/scripts/features/fly_tying.gd")


## Empty state: no insects key at all. can_tie is false and tie fails without
## adding any key to the state (nothing is created on a failed tie).
func test_empty_state_cant_tie_and_stays_untouched(t) -> void:
	var state: Dictionary = {}
	t.assert_true(not FT.can_tie(state, "fly_kebari_t1"), "empty state cannot tie a known recipe")
	var r := FT.tie(state, "fly_kebari_t1")
	t.assert_true(not bool(r.get("ok", false)), "tie on empty state fails")
	t.assert_eq(str(r.get("fly_id", "")), "", "failed tie reports no fly id")
	t.assert_true(state.is_empty(), "a failed tie leaves the empty state empty")


## Unknown fly id: recipe_of returns {} and both can_tie/tie reject it, even
## with a rich insect inventory, and the state is untouched.
func test_unknown_fly_id_rejected_without_touching_state(t) -> void:
	var state: Dictionary = {"insects": {"caddis": 5, "midge": 5, "bwo": 5}}
	t.assert_true(FT.recipe_of("fly_not_a_recipe").is_empty(), "unknown id has no recipe row")
	t.assert_true(not FT.can_tie(state, "fly_not_a_recipe"), "unknown fly cannot be tied")
	var r := FT.tie(state, "fly_not_a_recipe")
	t.assert_true(not bool(r.get("ok", false)), "unknown fly tie fails")
	t.assert_eq(int((state["insects"] as Dictionary).get("caddis", 0)), 5, "nothing consumed")
	t.assert_true(not state.has("flies"), "no flies recorded on failure")


## Repeat action: tying the same fly twice with enough counts succeeds both
## times (fly count 2, costs consumed each time); the third tie is blocked by
## the remaining counts and the failed tie leaves the state as it was.
func test_repeat_tie_counts_flies_and_blocks_when_costs_run_out(t) -> void:
	var state: Dictionary = {"insects": {"bwo": 5}}
	t.assert_true(bool(FT.tie(state, "fly_bwo_t1").get("ok", false)), "first tie succeeds")
	t.assert_true(bool(FT.tie(state, "fly_bwo_t1").get("ok", false)), "second tie succeeds")
	t.assert_eq(int((state["flies"] as Dictionary).get("fly_bwo_t1", 0)), 2, "two flies counted")
	t.assert_eq(int((state["insects"] as Dictionary).get("bwo", 0)), 1, "four bwo consumed")
	var r := FT.tie(state, "fly_bwo_t1")
	t.assert_true(not bool(r.get("ok", false)), "third tie blocked by remaining counts")
	t.assert_eq(int((state["insects"] as Dictionary).get("bwo", 0)), 1, "blocked tie consumes nothing")
	t.assert_eq(int((state["flies"] as Dictionary).get("fly_bwo_t1", 0)), 2, "blocked tie counts nothing")


## Wrong type in saved state (insects is a String, not a dict): the counts are
## treated as empty, the tie is refused, and the corrupt value is NOT mutated
## (a failed tie never writes state['insects']).
func test_wrong_type_insects_state_is_rejected_not_mutated(t) -> void:
	var state: Dictionary = {"insects": "junk"}
	t.assert_true(not FT.can_tie(state, "fly_kebari_t1"), "string insects counts as no insects")
	t.assert_true(not bool(FT.tie(state, "fly_kebari_t1").get("ok", false)), "tie refused")
	t.assert_eq(str(state["insects"]), "junk", "the corrupt value is left alone")


## Wrong type in saved state (flies is a String): a successful tie replaces the
## corrupt value with a fresh counted dict (the _counts "created on first write"
## contract); insects are still consumed correctly.
func test_wrong_type_flies_state_is_replaced_on_success(t) -> void:
	var state: Dictionary = {"insects": {"caddis": 2, "midge": 1}, "flies": "junk"}
	t.assert_true(bool(FT.tie(state, "fly_kebari_t1").get("ok", false)), "tie succeeds over corrupt flies")
	var flies: Dictionary = state["flies"] as Dictionary
	t.assert_true(flies != null, "flies is a dict after the tie")
	t.assert_eq(int(flies.get("fly_kebari_t1", 0)), 1, "one fly counted")
	t.assert_eq(int((state["insects"] as Dictionary).get("caddis", 0)), 1, "caddis consumed")


## Non-positive counts are not credit: zero or negative insect counts never make
## can_tie true, and a failed tie leaves the counts untouched.
func test_zero_and_negative_counts_are_not_credit(t) -> void:
	var zero: Dictionary = {"insects": {"bwo": 0}}
	t.assert_true(not FT.can_tie(zero, "fly_bwo_t1"), "zero count does not cover a cost of 2")
	t.assert_true(not bool(FT.tie(zero, "fly_bwo_t1").get("ok", false)), "zero-count tie fails")
	var neg: Dictionary = {"insects": {"bwo": -3}}
	t.assert_true(not FT.can_tie(neg, "fly_bwo_t1"), "negative count does not cover a cost of 2")
	t.assert_true(not bool(FT.tie(neg, "fly_bwo_t1").get("ok", false)), "negative-count tie fails")
	t.assert_eq(int((neg["insects"] as Dictionary).get("bwo", 0)), -3, "negative count untouched")