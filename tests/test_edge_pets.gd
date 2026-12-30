extends RefCounted
## Edge-case tests for the pet skeleton helpers (game/scripts/features/pets.gd):
## empty state, unknown pet id, repeat actions, wrong-typed saved state. No game code
## changes; player-facing text is placeholder.

const Pets := preload("res://game/scripts/features/pets.gd")


func _owned_ids(state: Dictionary) -> Array[String]:
	var v: Variant = state.get("pets", [])
	if typeof(v) != TYPE_ARRAY:
		return []
	var out: Array[String] = []
	for item in (v as Array):
		out.append(str(item))
	return out


## Empty state: no 'pets' key. A priced pet buy creates the owned list and spends
## money; a museum pet buy on the same empty state refuses and spends nothing.
func test_buy_empty_state(t) -> void:
	var state := {}
	var res := Pets.buy(state, "corgi", 200, [])
	t.assert_eq(bool(res["ok"]), true, "corgi buy on empty state failed")
	t.assert_eq(float(res["money"]), 80.0, "corgi leftover money")
	t.assert_eq(_owned_ids(state), ["corgi"], "corgi owned after buy")
	var museum := Pets.buy(state, "tanuki", 999, [])
	t.assert_eq(bool(museum["ok"]), false, "museum pet buy on owned state should fail")
	t.assert_eq(float(museum["money"]), 999.0, "money unchanged on failed museum buy")


## Unknown id: buy() returns ok:false, money untouched, nothing owned, message names the id.
func test_buy_unknown_id(t) -> void:
	var state := {"pets": []}
	var res := Pets.buy(state, "no_such_pet", 100, [])
	t.assert_eq(bool(res["ok"]), false, "unknown pet buy must fail")
	t.assert_eq(float(res["money"]), 100.0, "money unchanged on unknown pet")
	t.assert_eq(_owned_ids(state), [], "nothing owned after unknown pet")
	t.assert_true(str(res["message"]).find("no_such_pet") >= 0,
			"message names the unknown id: " + str(res["message"]))


## Repeat action: buying the same pet twice. The second buy fails and changes nothing.
func test_repeat_action_buy(t) -> void:
	var state := {"pets": []}
	var first := Pets.buy(state, "corgi", 200, [])
	var second := Pets.buy(state, "corgi", 80.0, [])
	t.assert_eq(bool(first["ok"]), true, "first corgi buy failed")
	t.assert_eq(bool(second["ok"]), false, "second corgi buy must fail")
	t.assert_eq(float(second["money"]), 80.0, "money unchanged on repeat buy")
	t.assert_eq(_owned_ids(state), ["corgi"], "corgi owned exactly once")


## Repeat action: set_active() with an unknown id leaves active_pet untouched; clearing
## with "" resets it.
func test_repeat_action_set_active(t) -> void:
	var state := {"pets": ["corgi"], "active_pet": "corgi"}
	t.assert_eq(Pets.set_active(state, "no_such_pet"), "", "unknown active id returns empty")
	t.assert_eq(str(state["active_pet"]), "corgi", "active_pet untouched on unknown id")
	t.assert_eq(Pets.set_active(state, ""), "", "clear returns empty")
	t.assert_eq(str(state["active_pet"]), "", "active_pet cleared")


## Repeat action: rename() an unowned pet returns "" and writes no override.
func test_rename_unowned(t) -> void:
	var state := {"pets": []}
	t.assert_eq(Pets.rename(state, "no_such_pet", "Ghost"), "", "rename of unknown pet returns empty")
	t.assert_true(state.get("pet_names", null) == null, "no name override written")


## Wrong type in saved state: state['pets'] holds a Dictionary (not an Array), and
## state['pet_names'] holds a String (not a Dictionary). Both are recovered gracefully.
func test_wrong_type_state(t) -> void:
	var state := {"pets": {"corgi": true}, "pet_names": "garbage"}
	var res := Pets.buy(state, "calico", 100, [])
	t.assert_eq(bool(res["ok"]), true, "buy with wrong-typed pets list failed")
	t.assert_eq(_owned_ids(state), ["calico"], "owned list recovered from wrong type")
	var got := Pets.rename(state, "calico", "Sir Calico")
	t.assert_eq(got, "Sir Calico", "rename returned the new name")
	var names: Variant = state.get("pet_names", null)
	t.assert_true(names is Dictionary, "pet_names recovered to a Dictionary")
	if names is Dictionary:
		t.assert_eq(str((names as Dictionary).get("calico", "")), "Sir Calico", "override stored")