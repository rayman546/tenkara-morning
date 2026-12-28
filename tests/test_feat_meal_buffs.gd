extends RefCounted
# Meal buffs: one meal at a time, modifiers registered under source "meal",
# expire clears both, restore re-applies after a load.

const MB := preload("res://game/scripts/features/meal_buffs.gd")


func _mods() -> Node:
	return load("res://game/scripts/modifiers.gd").new()


func _buff() -> Dictionary:
	return {"name": "Grilled perch", "mods": [{"stat": "bite_window", "op": "mul", "value": 1.5}, {"stat": "sell_price", "op": "add", "value": 3.0}]}


func test_apply_registers_modifiers(t) -> void:
	var state := {}
	var mods := _mods()
	var res := MB.apply_meal(state, _buff(), mods)
	t.assert_true(res.get("ok", false) == true, "apply result not ok")
	t.assert_eq(MB.active(state), {"name": "Grilled perch", "mods": [{"stat": "bite_window", "op": "mul", "value": 1.5}, {"stat": "sell_price", "op": "add", "value": 3.0}]}, "state record")
	t.assert_eq(mods.get_stat("bite_window", 1.0), 1.5, "mul stat")
	t.assert_eq(mods.get_stat("sell_price", 10.0), 13.0, "add stat")
	t.assert_true(MB.is_active(state), "not active")


func test_one_meal_at_a_time(t) -> void:
	var state := {}
	var mods := _mods()
	MB.apply_meal(state, _buff(), mods)
	MB.apply_meal(state, {"name": "Smoked trout", "mods": [{"stat": "carry_capacity", "op": "add", "value": 2.0}]}, mods)
	t.assert_eq(MB.active(state).get("name", ""), "Smoked trout", "second meal replaced the first")
	t.assert_eq(MB.mods_of(state).size(), 1, "only one record remains")
	t.assert_eq(mods.get_stat("bite_window", 1.0), 1.0, "old buff gone")
	t.assert_eq(mods.get_stat("carry_capacity", 5.0), 7.0, "new buff live")


func test_expire_clears_state_and_modifiers(t) -> void:
	var state := {}
	var mods := _mods()
	MB.apply_meal(state, _buff(), mods)
	MB.expire(state, mods)
	t.assert_true(not MB.is_active(state), "still active")
	t.assert_eq(mods.get_stat("bite_window", 1.0), 1.0, "modifiers left")
	# expiring an empty meal is a no-op, not an error
	MB.expire(state, mods)
	t.assert_true(not MB.is_active(state), "no-op expire failed")


func test_restore_reapplies_after_load(t) -> void:
	var state := {}
	var mods := _mods()
	MB.apply_meal(state, _buff(), mods)
	# Save/load: JSON round trip into a fresh node.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(state)) as Dictionary
	var reloaded := _mods()
	MB.restore(saved, reloaded)
	t.assert_eq(reloaded.get_stat("bite_window", 1.0), 1.5, "restored mul")
	t.assert_eq(reloaded.get_stat("sell_price", 10.0), 13.0, "restored add")
	# restoring twice does not double the buff
	MB.restore(saved, reloaded)
	t.assert_eq(reloaded.get_stat("bite_window", 1.0), 1.5, "double restore")
	# a save with no meal restores nothing
	var empty := _mods()
	MB.restore({}, empty)
	t.assert_eq(empty.get_stat("bite_window", 1.0), 1.0, "empty restore")
