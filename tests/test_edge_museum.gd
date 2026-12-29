extends RefCounted
## Edge cases over the museum donation skeleton: empty state, unknown species id,
## repeat action (equal/shorter length), and wrong-type values in a saved state dict.
## Player-facing text is placeholder; nothing here may throw.

const Museum := preload("res://game/scripts/features/museum.gd")

const _CFG_PATH := "res://data/museum.json"


static func _cfg() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_CFG_PATH))
	return parsed if parsed is Dictionary else {}


func test_empty_state_first_donation(t) -> void:
	var st: Dictionary = {}
	t.assert_eq(Museum.donated_count(st), 0, "empty state count")
	t.assert_eq(Museum.unlocked_pets(st), [], "empty state pets")
	t.assert_true(Museum.can_donate(st, "fish_a", 10.0) == true, "empty state is donatable")
	var r: Dictionary = Museum.donate(st, "fish_a", 10.0)
	t.assert_true(r.get("ok", false) == true, "first donation accepted")
	t.assert_eq(Museum.donated_count(st), 1, "count after first donation")


func test_unknown_species_id_falls_back_to_unknown_tier(t) -> void:
	var coins: int = int((_cfg().get("tier_coins", {}) as Dictionary).get("1", -1))
	t.assert_eq(Museum.coins_for("no_such_species"), coins, "unknown species tier coins")
	var st: Dictionary = {}
	var r: Dictionary = Museum.donate(st, "no_such_species", 15.0)
	t.assert_true(r.get("ok", false) == true, "unknown species donation accepted")
	t.assert_eq(int(r.get("coins", -1)), coins, "unknown species pays tier 1 coins")
	t.assert_eq(Museum.donated_count(st), 1, "unknown species counted once")


func test_repeat_equal_length_rejected_state_untouched(t) -> void:
	var st: Dictionary = {}
	Museum.donate(st, "fish_a", 20.0)
	var r: Dictionary = Museum.donate(st, "fish_a", 20.0)
	t.assert_true(r.get("ok", false) == false, "equal length rejected")
	t.assert_eq(int(r.get("coins", -1)), 0, "rejected donation pays no coins")
	t.assert_eq(Museum.best_cm(st, "fish_a"), 20.0, "best_cm untouched on reject")
	t.assert_eq(Museum.donated_count(st), 1, "count untouched on reject")


func test_repeat_shorter_rejected_state_untouched(t) -> void:
	var st: Dictionary = {}
	Museum.donate(st, "fish_a", 20.0)
	var r: Dictionary = Museum.donate(st, "fish_a", 10.0)
	t.assert_true(r.get("ok", false) == false, "shorter length rejected")
	t.assert_eq(int(r.get("coins", -1)), 0, "shorter donation pays no coins")
	t.assert_eq(Museum.best_cm(st, "fish_a"), 20.0, "best_cm untouched on shorter reject")


func test_missing_best_cm_entry_treated_as_zero(t) -> void:
	var st: Dictionary = {"by_species": {"fish_a": {}}}
	t.assert_eq(Museum.best_cm(st, "fish_a"), 0.0, "missing best_cm reads as zero")
	t.assert_true(Museum.can_donate(st, "fish_a", 10.0) == true, "missing best_cm is donatable")
	var r: Dictionary = Museum.donate(st, "fish_a", 10.0)
	t.assert_true(r.get("ok", false) == true, "donation with missing best_cm accepted")


func test_integer_best_cm_in_saved_state(t) -> void:
	var st: Dictionary = {"by_species": {"fish_a": {"best_cm": 20}}}
	t.assert_eq(Museum.best_cm(st, "fish_a"), 20.0, "int best_cm casts to float")
	t.assert_true(Museum.can_donate(st, "fish_a", 19.0) == false, "int equal length rejected")
	t.assert_true(Museum.can_donate(st, "fish_a", 21.0) == true, "int longer length accepted")
