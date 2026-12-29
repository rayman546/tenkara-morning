extends RefCounted
## Edge cases for loadouts.gd: empty state, unknown ids, repeat saves/clears, wrong-typed saved state.

const L := preload("res://game/scripts/features/loadouts.gd")

func _preset(rod: String = "rod_bamboo_t1", line: String = "line_level_t1",
		tippet: String = "tippet_4x_t1", fly: String = "fly_kebari_t1") -> Dictionary:
	return {"rod_id": rod, "line_id": line, "tippet_id": tippet, "fly_or_bait_id": fly}

## Empty state: every reader is safe and reports nothing.
func test_empty_state_is_safe(t) -> void:
	var state: Dictionary = {}
	t.assert_true(L.get_preset(state, 0).is_empty(), "no preset in an empty state")
	t.assert_true(L.table(state).is_empty(), "table starts empty")
	t.assert_eq(L.next_preset(state, 2), 2, "nothing saved keeps current")
	t.assert_true(L.missing_items({}, []).is_empty(), "no ids to report")
	var fresh: Dictionary = {}
	L.clear_preset(fresh, 1)
	t.assert_true(fresh.is_empty(), "clear on an empty state changes nothing")

## Unknown ids: every id the caller does not own is reported; blank ids are skipped.
func test_unknown_item_ids(t) -> void:
	var owned: Array[String] = ["rod_bamboo_t1", "line_level_t1", "tippet_4x_t1", "fly_kebari_t1"]
	t.assert_eq(L.missing_items(_preset("rod_cane_t3", "line_level_t1", "tippet_7x_t4", ""), owned),
			["rod_cane_t3", "tippet_7x_t4"], "blank id skipped")
	t.assert_true(L.missing_items(_preset(), owned).is_empty(), "owned ids absent")
	t.assert_true(L.missing_items({"rod_id": "rod_ghost"}, ["rod_ghost"]).is_empty(), "owned unknown id")

## Repeat actions: re-saving a slot overwrites it, re-clearing is a no-op.
func test_repeat_save_and_clear(t) -> void:
	var state: Dictionary = {}
	L.save_preset(state, 1, _preset("rod_cane_t2"))
	L.save_preset(state, 1, _preset("rod_bamboo_t3"))
	t.assert_eq(L.table(state).size(), 1, "re-saving a slot does not grow the table")
	t.assert_eq(L.get_preset(state, 1)["rod_id"], "rod_bamboo_t3", "second save wins")
	L.clear_preset(state, 1)
	L.clear_preset(state, 1)
	t.assert_true(L.get_preset(state, 1).is_empty(), "second clear is a no-op")
	L.save_preset(state, 1, _preset("rod_cane_t2"))
	t.assert_eq(L.get_preset(state, 1)["rod_id"], "rod_cane_t2", "slot reusable after clear")

## Wrong type where the table lives: a non-dict table is repaired, not crashed.
func test_wrong_type_in_saved_state_table(t) -> void:
	var state: Dictionary = {"loadout_presets": "junk"}
	t.assert_true(L.table(state).is_empty(), "string table replaced")
	t.assert_true(L.get_preset(state, 0).is_empty(), "read of a junk table is empty")
	t.assert_eq(L.next_preset(state, 1), 1, "junk table yields current")
	L.save_preset(state, 0, _preset())
	t.assert_eq(L.get_preset(state, 0)["rod_id"], "rod_bamboo_t1", "state usable after repair")
	t.assert_true(JSON.stringify(state) != "", "repaired state still serializes")

## Wrong type where a preset lives: junk slot values are ignored and erasable.
func test_wrong_type_in_saved_preset(t) -> void:
	var state: Dictionary = {}
	L.save_preset(state, 0, _preset())
	state["loadout_presets"]["1"] = 42
	state["loadout_presets"]["2"] = null
	t.assert_true(L.get_preset(state, 1).is_empty(), "int slot reads as empty")
	t.assert_true(L.get_preset(state, 2).is_empty(), "null slot reads as empty")
	t.assert_eq(L.next_preset(state, 0), 0, "junk slots are skipped")
	L.clear_preset(state, 1)
	t.assert_true(not (L.table(state) as Dictionary).has("1"), "junk slot cleared")
	t.assert_true(L.get_preset(state, 0)["rod_id"] == "rod_bamboo_t1", "good slot survives junk")

## Non-string saved values are coerced to strings so the state stays JSON-safe.
func test_non_string_ids_are_stringified(t) -> void:
	var state: Dictionary = {}
	L.save_preset(state, 0, {"rod_id": 3, "line_id": 2.5, "extra": {"nested": true}})
	var saved: Dictionary = L.get_preset(state, 0)
	t.assert_eq(saved["rod_id"], "3", "int id saved as a string")
	t.assert_eq(saved["line_id"], "2.5", "float id saved as a string")
	t.assert_true(not saved.has("extra"), "unknown keys dropped")
	var round: Dictionary = JSON.parse_string(JSON.stringify(state)) as Dictionary
	t.assert_eq(L.get_preset(round, 0)["rod_id"], "3", "coerced state round-trips")
	t.assert_true(L.missing_items(saved, ["3", "2.5"]).is_empty(), "coerced ids compare as strings")