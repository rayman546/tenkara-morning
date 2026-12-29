extends RefCounted
# Meal buff edge cases: empty state, unrelated sources/keys, repeat actions,
# and wrong-typed values in a saved state. All neutral or safe, never a crash.

const MB := preload("res://game/scripts/features/meal_buffs.gd")


func _mods() -> Node:
	return load("res://game/scripts/modifiers.gd").new()


func _buff() -> Dictionary:
	return {"name": "Grilled perch", "mods": [{"stat": "bite_window", "op": "mul", "value": 1.5}]}


# Every helper answers neutrally on an empty state; nothing throws.
func test_empty_state_is_neutral(t) -> void:
	var state := {}
	var mods := _mods()
	t.assert_eq(MB.active(state), {}, "active on empty state")
	t.assert_true(not MB.is_active(state), "is_active on empty state")
	t.assert_eq(MB.mods_of(state), [], "mods_of on empty state")
	MB.expire(state, mods)
	t.assert_true(not MB.is_active(state), "expire left something")
	MB.restore(state, mods)
	t.assert_eq(mods.get_stat("bite_window", 1.0), 1.0, "restore added a modifier from nothing")


# Meal ops touch only their own source and state key; other sources survive.
func test_other_sources_and_keys_are_left_alone(t) -> void:
	var state := {"meal": {}, "gear": {"owned": ["rod"]}}
	var mods := _mods()
	mods.add("gear", "carry_capacity", "add", 1.0)
	MB.apply_meal(state, _buff(), mods)
	MB.expire(state, mods)
	t.assert_eq(state.get("gear"), {"owned": ["rod"]}, "unrelated state key disturbed")
	t.assert_eq(mods.get_stat("carry_capacity", 5.0), 6.0, "other source's modifier removed")
	t.assert_eq(mods.get_stat("bite_window", 1.0), 1.0, "meal modifier removed")


# Re-applying and double-restoring never stack; double expire is a no-op.
func test_repeat_actions_do_not_double(t) -> void:
	var state := {}
	var mods := _mods()
	MB.apply_meal(state, _buff(), mods)
	MB.apply_meal(state, _buff(), mods)
	t.assert_eq(MB.mods_of(state).size(), 1, "record duplicated by re-apply")
	t.assert_eq(mods.get_stat("bite_window", 1.0), 1.5, "buff stacked by re-apply")
	var reloaded := _mods()
	MB.restore(state, reloaded)
	MB.restore(state, reloaded)
	t.assert_eq(reloaded.get_stat("bite_window", 1.0), 1.5, "double restore stacked the buff")
	MB.expire(state, mods)
	MB.expire(state, mods)
	t.assert_true(not MB.is_active(state), "double expire left a meal")
	t.assert_eq(mods.get_stat("bite_window", 1.0), 1.0, "modifier survived double expire")


# Wrong-typed saved values are treated as absent.
func test_wrong_type_in_saved_state_is_safe(t) -> void:
	var state: Dictionary = {"meal": "grilled perch"}
	var mods := _mods()
	t.assert_eq(MB.active(state), {}, "string meal read as active")
	t.assert_true(not MB.is_active(state), "string meal counted as active")
	t.assert_eq(MB.mods_of(state), [], "string meal produced modifiers")
	MB.restore(state, mods)
	t.assert_eq(mods.get_stat("bite_window", 1.0), 1.0, "string meal restored a modifier")

	state = {"meal": {"name": "Grilled perch", "mods": "not-an-array"}}
	t.assert_eq(MB.mods_of(state), [], "non-array mods produced modifiers")
	MB.restore(state, mods)
	t.assert_eq(mods.get_stat("bite_window", 1.0), 1.0, "non-array mods restored a modifier")

	# A record missing "mods" entirely is active but modifier-free.
	state = {"meal": {"name": "Grilled perch"}}
	t.assert_true(MB.is_active(state), "mods-less meal not active")
	t.assert_eq(MB.mods_of(state), [], "mods-less meal produced modifiers")
	MB.restore(state, mods)
	MB.restore(state, mods)
	t.assert_eq(mods.get_stat("bite_window", 1.0), 1.0, "mods-less meal restored a modifier")
