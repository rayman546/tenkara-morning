extends RefCounted
# Meal buff survival through the real save/load path, with NO gear involved:
# applies a meal the way kitchen_panel does (MealBuffss.apply_meal into
# FeatureStore.section("meal")), round-trips through Game.serialize_state ->
# JSON -> Modifiers.clear() -> Game.apply_state, and asserts the Modifiers
# node directly. Proves the load-path meal bug is not carry-gear specific.

const MB := preload("res://game/scripts/features/meal_buffs.gd")
const FS := preload("res://game/scripts/features/feature_store.gd")
const MH := preload("res://game/scripts/features/meal_hooks.gd")


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func test_meal_buff_survives_save_load(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game node present")
	if g == null:
		return
	var mods: Node = _root().get_node("Modifiers")
	t.assert_true(mods != null, "Modifiers node present")
	if mods == null:
		return
	var res := MB.apply_meal(FS.section(MH.SECTION),
			{"name": "Grilled perch",
			 "mods": [{"stat": "bite_window", "op": "mul", "value": 1.5}]}, mods)
	t.assert_true(res.get("ok", false) == true, "meal applied")
	t.assert_near(mods.get_stat("bite_window", 1.0), 1.5, 0.001, "meal live before save")
	var blob: Dictionary = JSON.parse_string(JSON.stringify(g.serialize_state())) as Dictionary
	# Simulate a load: the live Modifiers node starts empty, apply_state must
	# bring the meal back on its own (no panel, no manual restore call).
	mods.clear()
	g.apply_state(blob)
	t.assert_near(mods.get_stat("bite_window", 1.0), 1.5, 0.001, "meal live after load")
	MB.expire(FS.section(MH.SECTION), mods)
	t.assert_near(mods.get_stat("bite_window", 1.0), 1.0, 0.001, "expiry cleared the buff")