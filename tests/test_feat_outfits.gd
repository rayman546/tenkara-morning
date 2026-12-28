extends RefCounted
## Outfits (skeleton): buy/equip/equipped over a plain state Dictionary (JSON-safe),
## same form as tests/test_sfx.gd.

const O := preload("res://game/scripts/features/outfits.gd")

func test_buy_unknown_fails(t) -> void:
	var state: Dictionary = {"money": 1000}
	t.assert_true(not O.buy(state, "no_such_piece"), "unknown piece fails")
	t.assert_eq(int(state["money"]), 1000, "money untouched")
	t.assert_true((state.get("owned_outfits", []) as Array).is_empty(), "no id recorded")

func test_buy_unaffordable_fails(t) -> void:
	var state: Dictionary = {"money": 100}
	t.assert_true(not O.buy(state, "hat_straw_t1"), "too expensive fails")
	t.assert_eq(int(state["money"]), 100, "money untouched")

func test_buy_deducts_and_records(t) -> void:
	var state: Dictionary = {"money": 1000}
	t.assert_true(O.buy(state, "hat_straw_t1"), "first buy succeeds")
	t.assert_eq(int(state["money"]), 1000 - 120, "price deducted")
	t.assert_eq(state["owned_outfits"], ["hat_straw_t1"], "id recorded once")
	t.assert_true(not O.buy(state, "hat_straw_t1"), "re-buy of same id fails")
	t.assert_eq(int(state["money"]), 1000 - 120, "money unchanged on re-buy")
	t.assert_eq(state["owned_outfits"], ["hat_straw_t1"], "still one record")

func test_equip_sets_slot(t) -> void:
	var state: Dictionary = {"money": 2000}
	t.assert_true(O.buy(state, "hat_copper_t2"), "buy hat")
	t.assert_true(O.equip(state, "hat_copper_t2"), "equip owned piece succeeds")
	t.assert_eq(O.equipped(state).get("hat", ""), "hat_copper_t2", "hat slot set")
	t.assert_eq(O.equipped(state).get("vest", ""), "", "no vest slot")
	t.assert_true(not O.equip(state, "no_such_piece"), "equip unknown piece fails")
	t.assert_true((state["owned_outfits"] as Array).has("hat_copper_t2"), "ownership preserved")

func test_equipped_empty(t) -> void:
	var state: Dictionary = {}
	t.assert_true(O.equipped(state).is_empty(), "nothing equipped")

func test_equipped_returns_a_copy(t) -> void:
	var state: Dictionary = {"money": 2000}
	t.assert_true(O.buy(state, "hat_copper_t2"), "buy hat")
	O.equip(state, "hat_copper_t2")
	var worn: Dictionary = O.equipped(state)
	worn["hat"] = "tampered"
	t.assert_eq(O.equipped(state).get("hat", ""), "hat_copper_t2", "state not mutated through the returned dict")

func test_state_is_json_safe(t) -> void:
	var state: Dictionary = {"money": 5000}
	t.assert_true(O.buy(state, "shirt_silk_t2"), "buy shirt")
	t.assert_true(O.buy(state, "pants_river_t2"), "buy pants")
	t.assert_true(O.equip(state, "pants_river_t2"), "equip owned pants")
	t.assert_true(not O.equip(state, "hat_fisherman_t3"), "equip unowned piece fails")
	var blob: String = JSON.stringify(state)
	t.assert_true(blob != "", "state serializes")
	var restored: Dictionary = JSON.parse_string(blob) as Dictionary
	t.assert_eq(int(restored["money"]), 5000 - 620 - 510, "money round trip")
	t.assert_eq((restored["outfits"] as Dictionary).get("pants", ""), "pants_river_t2", "outfits round trip")
