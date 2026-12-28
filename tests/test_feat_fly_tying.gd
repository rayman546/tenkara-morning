extends RefCounted
# Fly tying: recipe lookup over data/tying.json, can_tie/tie over state['insects']
# counts, tied flies recorded in state['flies'][id], recipe ids valid against
# data/items.json and data/insects.json.

const FT := preload("res://game/scripts/features/fly_tying.gd")


func _keys(name: String) -> Array[String]:
	var out: Array[String] = [name]
	return out


func _items_by_id(type: String) -> Dictionary:
	var parsed: Dictionary = load("res://game/scripts/data_loader.gd").load_dict("res://data/items.json", _keys("items"))
	var out := {}
	for row in parsed.get("items", []) as Array:
		if row is Dictionary and str((row as Dictionary).get("type", "")) == type:
			out[str((row as Dictionary).get("id", ""))] = true
	return out


func _insect_ids() -> Dictionary:
	var parsed: Dictionary = load("res://game/scripts/data_loader.gd").load_dict("res://data/insects.json", _keys("insects"))
	var out := {}
	for row in parsed.get("insects", []) as Array:
		if row is Dictionary:
			out[str((row as Dictionary).get("id", ""))] = true
	return out


func test_can_tie_is_true_when_counts_cover_the_recipe(t) -> void:
	var state := {"insects": {"caddis": 2, "midge": 1}}
	t.assert_true(FT.can_tie(state, "fly_kebari_t1"), "kebari should be tieable")
	t.assert_true(not FT.can_tie(state, "fly_stonefly_nymph"), "no stonefly caught")


func test_tie_consumes_insects_and_counts_the_fly(t) -> void:
	var state := {"insects": {"caddis": 2, "midge": 1}}
	var r := FT.tie(state, "fly_kebari_t1")
	t.assert_true(bool(r.get("ok", false)), "tie failed")
	t.assert_eq(str(r.get("fly_id", "")), "fly_kebari_t1", "tied fly id")
	var inv := state["insects"] as Dictionary
	t.assert_eq(int(inv.get("caddis", 0)), 1, "caddis left")
	t.assert_eq(int(inv.get("midge", 0)), 0, "midge left")
	var flies := state["flies"] as Dictionary
	t.assert_eq(int(flies.get("fly_kebari_t1", 0)), 1, "one kebari tied")


func test_tie_fails_without_consuming(t) -> void:
	var state := {"insects": {"caddis": 1}}
	var r := FT.tie(state, "fly_kebari_t1")
	t.assert_true(not bool(r.get("ok", false)), "tie should fail")
	t.assert_eq(str(r.get("fly_id", "")), "", "no fly id on failure")
	t.assert_eq(int((state["insects"] as Dictionary).get("caddis", 0)), 1, "insect untouched")
	t.assert_true(not state.has("flies"), "no flies recorded on failure")


func test_tie_and_can_tie_reject_unknown_fly_ids(t) -> void:
	var state := {"insects": {"caddis": 5, "midge": 5}}
	t.assert_true(not FT.can_tie(state, "fly_not_a_recipe"), "unknown fly rejected")
	t.assert_true(not bool(FT.tie(state, "fly_not_a_recipe").get("ok", false)), "unknown fly not tied")
	t.assert_eq(int((state["insects"] as Dictionary).get("caddis", 0)), 5, "nothing consumed")


func test_recipes_reference_real_items_and_insects(t) -> void:
	var flies := _items_by_id("fly")
	var insects := _insect_ids()
	var rows: Array = FT.load_recipes()
	t.assert_true(rows.size() >= 5, "expected several recipes, got %d" % rows.size())
	for row in rows as Array:
		var fly_id := str((row as Dictionary).get("fly", ""))
		t.assert_true(flies.has(fly_id), "recipe fly not an item: " + fly_id)
		var cost: Dictionary = (row as Dictionary).get("cost", {}) as Dictionary
		t.assert_true(not cost.is_empty(), "recipe without a cost: " + fly_id)
		for ins in cost.keys():
			t.assert_true(insects.has(str(ins)), "recipe insect not in insects.json: " + str(ins))
			t.assert_true(int(cost[ins]) > 0, "non-positive cost for " + str(ins))


func test_tie_without_an_insects_dict_is_safe(t) -> void:
	var state := {}
	t.assert_true(not FT.can_tie(state, "fly_kebari_t1"), "no insects collected")
	t.assert_true(not bool(FT.tie(state, "fly_kebari_t1").get("ok", false)), "tie failed")
	t.assert_true(not state.has("flies"), "nothing tied")
