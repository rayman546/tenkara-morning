extends RefCounted
# Rock flipping: weighted crawler pick over data/crawler_spawns.json, inventory
# bump in state['insects'][id], area/season filtering, table ids valid.

const RF := preload("res://game/scripts/features/rock_flipping.gd")


func _rng(seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return rng


func _insect_ids() -> Dictionary:
	var insects: Dictionary = load("res://game/scripts/data_loader.gd").load_json("res://data/insects.json") as Dictionary
	var ids := {}
	for row in (insects as Dictionary).get("insects", []) as Array:
		ids[str((row as Dictionary).get("id", ""))] = true
	return ids


func test_flip_finds_crawler_and_bumps_inventory(t) -> void:
	var state := {}
	# stream2 in summer: only stonefly matches (areas/seasons open).
	var got := RF.flip(state, "stream2", "summer", _rng(1))
	t.assert_eq(got, "stonefly", "weighted pick in stream2/summer")
	var inv: Variant = state.get("insects", {})
	t.assert_true(typeof(inv) == TYPE_DICTIONARY, "insects dict missing")
	t.assert_eq((inv as Dictionary).get("stonefly", 0), 1, "stonefly count")
	# flipping the same spot again bumps the count
	RF.flip(state, "stream2", "summer", _rng(2))
	t.assert_eq((inv as Dictionary).get("stonefly", 0), 2, "second flip count")


func test_flip_returns_empty_when_nothing_matches(t) -> void:
	var state := {}
	t.assert_eq(RF.flip(state, "nowhere_area", "winter", _rng(3)), "", "no crawlers under this rock")
	t.assert_true(not state.has("insects"), "empty flip left no inventory")


func test_flip_weights_respect_area_season_filters(t) -> void:
	var state := {}
	# stream2 in autumn: stonefly (5) + caddis (2) + mayfly (1); never bwo.
	var rng := _rng(7)
	for i in range(60):
		var got := RF.flip(state, "stream2", "autumn", rng)
		t.assert_true(got == "stonefly" or got == "caddis" or got == "mayfly", "unexpected crawler " + got)
	var inv := state["insects"] as Dictionary
	t.assert_eq(int(inv.get("stonefly", 0)) + int(inv.get("caddis", 0)) + int(inv.get("mayfly", 0)), 60, "counts")
	t.assert_true(not inv.has("bwo"), "bwo leaked outside spring")


func test_table_ids_are_valid_insects(t) -> void:
	var ids := _insect_ids()
	t.assert_true(ids.has("stonefly"), "stonefly missing from insects.json")
	var crawlers: Array = []
	var parsed: Dictionary = load("res://game/scripts/data_loader.gd").load_json("res://data/crawler_spawns.json") as Dictionary
	for row in (parsed as Dictionary).get("crawlers", []) as Array:
		crawlers.append(row as Dictionary)
	t.assert_true(crawlers.size() >= 3 and crawlers.size() <= 4, "expected 3-4 crawlers")
	for entry in crawlers:
		t.assert_true(ids.has(str(entry.get("insect", ""))), "unknown insect " + str(entry.get("insect", "")))
	var has_stonefly := false
	for entry in crawlers:
		if str(entry.get("insect", "")) == "stonefly": has_stonefly = true
	t.assert_true(has_stonefly, "stonefly missing from the spawn table")
