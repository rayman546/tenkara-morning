extends RefCounted
## Pets feature: data/pets.json rows parse, buy() spends money and marks owned,
## museum pets are owned only when listed in unlocked, set_active() marks/clears one
## pet, rename() overrides a name, and the state survives a JSON save/load roundtrip.

const Pets := preload("res://game/scripts/features/pets.gd")


func _owned_ids(state: Dictionary) -> Array[String]:
	var v: Variant = state.get("pets", [])
	if typeof(v) != TYPE_ARRAY:
		return []
	var out: Array[String] = []
	for item in (v as Array):
		out.append(str(item))
	return out


func test_pets_json_valid(t) -> void:
	t.assert_true(ResourceLoader.exists("res://data/pets.json"), "missing data/pets.json")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/pets.json"))
	t.assert_true(parsed != null, "data/pets.json does not parse")
	if parsed == null: return
	var rows: Variant = (parsed as Dictionary).get("pets", null)
	t.assert_true(typeof(rows) == TYPE_ARRAY, "no pets array in data/pets.json")
	if typeof(rows) != TYPE_ARRAY: return
	for row in rows:
		var r := row as Dictionary
		t.assert_true(r != null, "row is not a Dictionary")
		if r == null: continue
		t.assert_true(str(r.get("id", "")).length() > 0, "row without id: " + str(r))
		t.assert_true(str(r.get("name", "")).length() > 0, "row without name: " + str(r))
		t.assert_true(str(r.get("kind", "")).length() > 0, "row without kind: " + str(r))
		t.assert_true(r.get("price", null) != null or str(r.get("unlock", "")) != "", "row with neither price nor unlock: " + str(r))


func test_buy_ok(t) -> void:
	var state := {"pets": []}
	var res := Pets.buy(state, "corgi", 200, [])
	t.assert_eq(bool(res["ok"]), true, "corgi buy failed")
	t.assert_eq(float(res["money"]), 80.0, "corgi leftover money")
	t.assert_eq(_owned_ids(state), ["corgi"], "corgi owned after buy")


func test_buy_too_expensive(t) -> void:
	var state := {"pets": []}
	var res := Pets.buy(state, "hokkaido", 100, [])
	t.assert_eq(bool(res["ok"]), false, "hokkaido buy should fail")
	t.assert_eq(float(res["money"]), 100.0, "money unchanged on failed buy")
	t.assert_eq(_owned_ids(state), [], "hokkaido must not be owned")


func test_buy_museum(t) -> void:
	var state := {"pets": []}
	var res := Pets.buy(state, "tanuki", 999, [])
	t.assert_eq(bool(res["ok"]), false, "museum pet buy should fail")
	t.assert_eq(_owned_ids(state), [], "museum pet must not be owned")


func test_buy_unlocked_museum(t) -> void:
	var state := {"pets": []}
	var res := Pets.buy(state, "tanuki", 999, ["tanuki"])
	t.assert_eq(bool(res["ok"]), true, "unlocked museum pet buy failed")
	t.assert_eq(float(res["money"]), 999.0, "museum pet spends no money")
	t.assert_eq(_owned_ids(state), ["tanuki"], "unlocked museum pet owned")


func test_buy_already_owned(t) -> void:
	var state := {"pets": ["corgi"]}
	var res := Pets.buy(state, "corgi", 999, [])
	t.assert_eq(bool(res["ok"]), false, "second corgi buy should fail")
	t.assert_eq(_owned_ids(state), ["corgi"], "owned corgi stays owned")


func test_set_active(t) -> void:
	var state := {"pets": ["corgi"], "active_pet": ""}
	var got := Pets.set_active(state, "corgi")
	t.assert_eq(str(got), "corgi", "set_active returns the id")
	t.assert_eq(str(state["active_pet"]), "corgi", "active_pet set")


func test_set_active_rejects_unknown(t) -> void:
	var state := {"pets": ["corgi"], "active_pet": ""}
	var got := Pets.set_active(state, "not_a_pet")
	t.assert_eq(str(got), "", "unknown pet returns empty")
	t.assert_eq(str(state["active_pet"]), "", "active_pet untouched")


func test_set_active_clears_on_empty(t) -> void:
	var state := {"pets": ["corgi"], "active_pet": "corgi"}
	var got := Pets.set_active(state, "")
	t.assert_eq(str(got), "", "empty id returns empty")
	t.assert_eq(str(state["active_pet"]), "", "active_pet cleared")


func test_rename(t) -> void:
	var state := {"pets": ["corgi"], "pet_names": {}}
	var got := Pets.rename(state, "corgi", "Biscuit")
	t.assert_eq(str(got), "Biscuit", "rename returns the name")
	var names: Dictionary = state["pet_names"]
	t.assert_eq(str(names.get("corgi", "")), "Biscuit", "pet_names override set")


func test_rename_rejects_unknown(t) -> void:
	var state := {"pets": ["corgi"], "pet_names": {}}
	var got := Pets.rename(state, "not_a_pet", "Biscuit")
	t.assert_eq(str(got), "", "unknown pet returns empty")
	var names: Dictionary = state["pet_names"]
	t.assert_eq(bool(names.has("not_a_pet")), false, "no override for unknown pet")


func test_json_roundtrip_with_museum_unlocks(t) -> void:
	var state := {"pets": ["tanuki"], "active_pet": "tanuki", "pet_names": {"tanuki": "Biscuit"}}
	var round: Variant = JSON.parse_string(JSON.stringify(state))
	t.assert_true(round != null, "state did not survive JSON roundtrip")
	if round == null: return
	var r := round as Dictionary
	t.assert_eq(_owned_ids(r), ["tanuki"], "owned pets survive the roundtrip")
	t.assert_eq(str(r.get("active_pet", "")), "tanuki", "active_pet survives the roundtrip")
	var names: Dictionary = r.get("pet_names", {}) as Dictionary
	t.assert_eq(str(names.get("tanuki", "")), "Biscuit", "pet_names survive the roundtrip")
