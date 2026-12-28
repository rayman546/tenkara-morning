extends RefCounted
## Museum donation skeleton: donate/can_donate/donated_count/unlocked_pets over a plain
## state dict (JSON-safe values), coins from data/museum.json tier prices.

const Museum := preload("res://game/scripts/features/museum.gd")

const CFG_PATH := "res://data/museum.json"
const SPECIES_PATH := "res://data/species.json"


static func _cfg() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
	return parsed if parsed is Dictionary else {}


static func _cfg_species() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPECIES_PATH))
	return parsed if parsed is Dictionary else {}


static func _tier_id(tier: int) -> String:
	var rows: Variant = _cfg_species().get("species", [])
	for row in (rows as Array):
		if int((row as Dictionary).get("tier", 0)) == tier:
			return str((row as Dictionary).get("id", ""))
	return ""


func test_first_donation_accepted(t) -> void:
	var st: Dictionary = {}
	var r: Dictionary = Museum.donate(st, "fish_x", 20.0)
	t.assert_true(r.get("ok", false) == true, "first donation rejected")
	t.assert_eq(int(r.get("coins", -1)), int(_cfg().get("tier_coins", {}).get("1", -1)), "unknown species uses tier 1 coins")
	t.assert_eq(Museum.donated_count(st), 1, "donated_count after one species")

func test_only_strictly_longer_accepted(t) -> void:
	var st: Dictionary = {}
	Museum.donate(st, "fish_x", 20.0)
	# equal length is not strictly longer
	t.assert_true(Museum.can_donate(st, "fish_x", 19.9) == false, "shorter can_donate")
	t.assert_true(Museum.donate(st, "fish_x", 20.0).get("ok", false) == false, "equal length accepted")
	t.assert_true(Museum.donate(st, "fish_x", 15.0).get("ok", false) == false, "shorter accepted")
	t.assert_true(Museum.donate(st, "fish_x", 20.5).get("ok", false) == true, "strictly longer rejected")
	t.assert_eq(Museum.donated_count(st), 1, "second species not counted")
	t.assert_eq(Museum.can_donate(st, "fish_x", 20.5), false, "can_donate after donation")
	t.assert_eq(Museum.can_donate(st, "fish_y", 1.0), true, "new species always donatable")

func test_every_species_tier_has_a_price(t) -> void:
	var tiers: Dictionary = {}
	var rows: Variant = (_cfg_species().get("species", []) as Array)
	for row in rows:
		var d := row as Dictionary
		tiers[int(d.get("tier", 0))] = true
	var prices: Dictionary = _cfg().get("tier_coins", {})
	for tier in tiers.keys():
		t.assert_true(int(prices.get(str(tier), 0)) > 0, "tier %d has no non-zero price" % tier)

func test_tier_coins_from_species_json(t) -> void:
	var st: Dictionary = {}
	for tier in [1, 2, 4]:
		var id := _tier_id(tier)
		t.assert_true(id != "", "no tier %d species in data/species.json" % tier)
		var r: Dictionary = Museum.donate(st, id, 25.0)
		t.assert_eq(int(r.get("coins", -1)), int(_cfg().get("tier_coins", {}).get(str(tier), -1)), "tier %d coins" % tier)
		t.assert_true(int(r.get("coins", 0)) > 0, "tier %d pays 0 coins" % tier)
	t.assert_eq(Museum.donated_count(st), 3, "three tier donations")

func test_donated_count_species(t) -> void:
	var st: Dictionary = {}
	Museum.donate(st, "fish_a", 10.0)
	Museum.donate(st, "fish_b", 11.0)
	Museum.donate(st, "fish_c", 12.0)
	t.assert_eq(Museum.donated_count(st), 3, "three species")
	t.assert_eq(Museum.donated_count({}), 0, "empty state")

func test_milestone_pets_in_order(t) -> void:
	var st: Dictionary = {}
	t.assert_eq(Museum.unlocked_pets(st), [], "no pets at zero")
	var expect: Array = []
	var steps := [3, 6, 10, 15, 20]
	var pets: Array = ["tanuki", "cormorant", "snow_monkey", "giant_salamander", "river_otter"]
	var n := 0
	for i in range(1, 21):
		Museum.donate(st, "fish_%d" % i, 10.0)
		n += 1
		if steps.has(n):
			var idx := steps.find(n)
			expect = pets.slice(0, idx + 1)
			t.assert_eq(Museum.unlocked_pets(st), expect, "%d species -> %s" % [n, ", ".join(expect)])
	t.assert_eq(Museum.unlocked_pets({}), [], "empty state pets")

func test_json_safe_roundtrip(t) -> void:
	var st: Dictionary = {}
	Museum.donate(st, "fish_a", 22.5)
	var back: Dictionary = JSON.parse_string(JSON.stringify(st))
	t.assert_true(Museum.donate(back, "fish_a", 30.0).get("ok", false), "donation after roundtrip")
	t.assert_eq(Museum.donated_count(back), 1, "roundtrip count")
