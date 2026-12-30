extends RefCounted
## Edge cases for outfits.gd: empty state, unknown ids, repeat buy/equip, wrong-typed saved state.
## Pieces come from data/outfits.json (hat_straw_t1 costs 120, vest_linen_t1 costs 210).

const O := preload("res://game/scripts/features/outfits.gd")

const HAT := "hat_straw_t1"
const VEST := "vest_linen_t1"

## Empty state: nothing owned, nothing worn, buys and equips behave sanely.
func test_empty_state(t) -> void:
	var state: Dictionary = {"money": 500}
	t.assert_true(O.equipped(state).is_empty(), "nothing equipped initially")
	t.assert_true(O.buy(state, HAT), "buy succeeds on fresh state")
	t.assert_eq(state["money"], 500 - 120, "hat deducted")
	t.assert_true(O.equip(state, HAT), "equip owned piece")
	t.assert_eq(O.equipped(state), {"hat": HAT}, "hat worn")

## Unknown ids: buys and equips refuse, money untouched, piece_of reports empty.
func test_unknown_id(t) -> void:
	var state: Dictionary = {"money": 1000}
	t.assert_true(O.piece_of("hat_ghost_t9").is_empty(), "unknown piece record empty")
	t.assert_true(not O.buy(state, "hat_ghost_t9"), "buy unknown piece fails")
	t.assert_eq(state["money"], 1000, "no charge for unknown")
	t.assert_true(state.get("owned_outfits", []).is_empty(), "nothing recorded")
	t.assert_true(not O.equip(state, "hat_ghost_t9"), "equip unknown piece fails")
	t.assert_true(O.equipped(state).is_empty(), "nothing worn")

## Repeat actions: second buy of an owned piece is refused, re-equip is idempotent,
## exact-money purchase succeeds, unaffordable purchase refuses.
func test_repeat_actions(t) -> void:
	var state: Dictionary = {"money": 120}
	t.assert_true(O.buy(state, HAT), "exact-money buy succeeds")
	t.assert_eq(state["money"], 0, "money spent exactly")
	t.assert_true(not O.buy(state, HAT), "already owned: refused")
	t.assert_eq(state["money"], 0, "no double charge")
	t.assert_true(O.equip(state, HAT), "equip once")
	t.assert_true(O.equip(state, HAT), "re-equip is idempotent")
	t.assert_eq(O.equipped(state), {"hat": HAT}, "slot stable")
	t.assert_true(not O.buy(state, VEST), "unaffordable piece refused")
	t.assert_true(state.get("owned_outfits", []).has(HAT), "ownership intact after refusal")

## Wrong type where owned_outfits lives: junk is ignored, not crashed; buy still works.
func test_wrong_type_owned_list(t) -> void:
	var state: Dictionary = {"money": 1000, "owned_outfits": "junk"}
	t.assert_true(not O.equip(state, HAT), "equip on junk owned list fails safely")
	t.assert_true(O.buy(state, HAT), "buy repairs the list")
	t.assert_true(state["owned_outfits"] is Array, "owned list is an array after buy")
	t.assert_true(state["owned_outfits"].has(HAT), "id recorded")
	t.assert_true(JSON.stringify(state) != "", "state still serializes")

## Wrong type where outfits lives: junk dict reads as empty; equip overwrites cleanly.
func test_wrong_type_outfits_dict(t) -> void:
	var state: Dictionary = {"money": 1000, "outfits": 42}
	t.assert_true(O.equipped(state).is_empty(), "int outfits reads as empty")
	t.assert_true(O.buy(state, HAT), "buy works despite junk outfits")
	t.assert_true(O.equip(state, HAT), "equip replaces junk")
	t.assert_eq(O.equipped(state), {"hat": HAT}, "worn map rebuilt")

## equipped returns a copy: mutating it cannot corrupt the saved state.
func test_equipped_returns_copy(t) -> void:
	var state: Dictionary = {"money": 1000}
	O.buy(state, HAT)
	O.equip(state, HAT)
	var worn := O.equipped(state)
	worn["hat"] = "tampered"
	t.assert_eq(O.equipped(state)["hat"], HAT, "internal state untouched by mutation")
	t.assert_true(not O.equip(state, VEST), "unowned vest cannot be equipped")
	t.assert_eq(O.equipped(state), {"hat": HAT}, "still only the hat worn")