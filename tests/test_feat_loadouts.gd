extends RefCounted
## Loadout presets (skeleton): save/get/clear/next over a plain state Dictionary, missing-item report.

const L := preload("res://game/scripts/features/loadouts.gd")

func _preset(rod: String = "rod_bamboo_t1", line: String = "line_level_t1",
		tippet: String = "tippet_4x_t1", fly: String = "fly_kebari_t1") -> Dictionary:
	return {"rod_id": rod, "line_id": line, "tippet_id": tippet, "fly_or_bait_id": fly}

func test_save_get_clear(t) -> void:
	var state: Dictionary = {}
	L.save_preset(state, 0, _preset())
	L.save_preset(state, 2, _preset("rod_cane_t2", "line_level_t2", "tippet_5x_t2", "fly_green_t2"))
	t.assert_eq(L.get_preset(state, 0)["rod_id"], "rod_bamboo_t1", "slot 0 rod")
	t.assert_eq(L.get_preset(state, 2)["fly_or_bait_id"], "fly_green_t2", "slot 2 fly")
	L.clear_preset(state, 0)
	t.assert_true(L.get_preset(state, 0).is_empty(), "slot 0 cleared")
	t.assert_eq(L.get_preset(state, 2)["rod_id"], "rod_cane_t2", "slot 2 survives clear")

func test_slot_bounds_and_junk(t) -> void:
	var state: Dictionary = {}
	L.save_preset(state, -1, _preset())
	L.save_preset(state, 4, _preset())
	L.save_preset(state, 3, _preset())
	t.assert_eq(L.get_preset(state, 3)["rod_id"], "rod_bamboo_t1", "slot 3 saved")
	t.assert_true(L.get_preset(state, -1).is_empty(), "slot -1 empty")
	t.assert_true(L.get_preset(state, 4).is_empty(), "slot 4 empty")
	L.clear_preset(state, 1)          # must not throw on an empty slot
	L.clear_preset(state, -1)
	t.assert_true(not L.table(state).has("-1") and not L.table(state).has("4"), "no out-of-range keys")

func test_next_preset(t) -> void:
	var state: Dictionary = {}
	L.save_preset(state, 0, _preset())
	L.save_preset(state, 2, _preset())
	t.assert_eq(L.next_preset(state, 0), 2, "0 -> 2")
	t.assert_eq(L.next_preset(state, 2), 0, "wrap 2 -> 0")
	t.assert_eq(L.next_preset(state, 1), 2, "empty slot 1 -> 2")
	t.assert_eq(L.next_preset(state, 3), 0, "empty slot 3 -> 0")
	t.assert_eq(L.next_preset({}, 0), 0, "no presets -> current")

func test_missing_items(t) -> void:
	var p := _preset()
	t.assert_true(L.missing_items(p, ["rod_bamboo_t1", "line_level_t1", "tippet_4x_t1", "fly_kebari_t1"]).is_empty(), "all owned")
	var missing: Array = L.missing_items(_preset("rod_cane_t2", "line_level_t1", "tippet_5x_t2", "fly_green_t2"), ["rod_bamboo_t1", "line_level_t1", "tippet_4x_t1"])
	t.assert_eq(missing, ["rod_cane_t2", "tippet_5x_t2", "fly_green_t2"], "missing three")
	t.assert_true(L.missing_items({}, []).is_empty(), "empty preset")

func test_key_does_not_collide_with_save_array(t) -> void:
	var state: Dictionary = {"loadouts": [{"rod_id": "rod_bamboo_t1"}]}
	L.save_preset(state, 0, _preset("rod_cane_t2"))
	t.assert_true(state["loadouts"] is Array and (state["loadouts"] as Array).size() == 1, "save's loadouts array untouched")
	t.assert_eq(L.get_preset(state, 0)["rod_id"], "rod_cane_t2", "preset saved under its own key")

func test_clear_is_a_no_op_on_invalid_slots(t) -> void:
	var fresh: Dictionary = {}
	L.clear_preset(fresh, -1)
	L.clear_preset(fresh, 9)
	t.assert_true(fresh.is_empty(), "clear leaves a fresh state untouched")

func test_next_preset_out_of_range_current(t) -> void:
	var state: Dictionary = {}
	L.save_preset(state, 0, _preset())
	t.assert_eq(L.next_preset(state, -1), 0, "negative current wraps")
	t.assert_eq(L.next_preset(state, 5), 0, "current past the end wraps")
	t.assert_eq(L.next_preset({}, -1), -1, "nothing saved keeps current")

func test_loadout_round_trip_and_input_copy(t) -> void:
	var state: Dictionary = {}
	var input := _preset("rod_cane_t2", "line_level_t2", "tippet_5x_t2", "fly_green_t2")
	L.save_preset(state, 1, input)
	input["rod_id"] = "rod_mutated"
	var lo := Loadout.from_dict(L.get_preset(state, 1))
	t.assert_eq(lo.rod_id, "rod_cane_t2", "saved copy ignores caller mutation")
	t.assert_eq(lo.to_dict()["fly_or_bait_id"], "fly_green_t2", "Loadout round trip")

func test_state_is_json_safe(t) -> void:
	var state: Dictionary = {}
	L.save_preset(state, 0, {"rod_id": "rod_bamboo_t1", "extra": "x"})
	t.assert_true(JSON.stringify(state) != "", "state serializes")
	var restored: Dictionary = JSON.parse_string(JSON.stringify(state)) as Dictionary
	t.assert_eq(L.get_preset(restored, 0)["rod_id"], "rod_bamboo_t1", "round trip")
