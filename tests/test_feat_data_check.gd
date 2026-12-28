extends RefCounted
## data_check: every business sells tag, recipe species, tying fly/insect,
## pet and museum unlock id resolves; problems() is empty on real data and
## on a fresh state, and broken references in every check path are flagged.

const DataCheck := preload("res://game/scripts/features/data_check.gd")

func test_problems_empty_on_clean_state(t) -> void:
	var problems := DataCheck.problems({"money": 500})
	t.assert_eq(problems.size(), 0, "data problems: " + ", ".join(problems))

func test_problems_empty_on_real_progress(t) -> void:
	var state := {
		"pets": ["corgi", "tanuki"],
		"recipes_known": ["shioyaki"],
		"owned_outfits": ["hat_straw_t1"],
		"flies": {"fly_kebari_t1": 2},
		"insects": {"bwo": 3},
		"by_species": {"fish_iwana_t1": {"best_cm": 21.0}},
	}
	var problems := DataCheck.problems(state)
	t.assert_eq(problems.size(), 0, "data problems: " + ", ".join(problems))

func test_problems_flags_unknown_state_ids(t) -> void:
	var problems := DataCheck.problems({
		"pets": ["not_a_pet"],
		"recipes_known": ["not_a_recipe"],
		"flies": {"fly_not_real": 1},
		"insects": {"not_an_insect": 1},
	})
	t.assert_true(problems.size() >= 4, "expected every bogus state id flagged, got: " + ", ".join(problems))
	var joined := ", ".join(problems)
	t.assert_true(joined.contains("not_a_pet"), "pet not flagged: " + joined)
	t.assert_true(joined.contains("fly_not_real"), "fly not flagged: " + joined)

func test_broken_business_sell_tag_flagged(t) -> void:
	var out: Array[String] = []
	DataCheck._check_businesses(out, [{"id": "biz_x", "sells": ["rod", "rocket"]}], {"rod": true}, {})
	t.assert_eq(out.size(), 1, "expected only the bad tag flagged: " + ", ".join(out))
	t.assert_true(out[0].contains("rocket"), "tag not named: " + out[0])

func test_broken_recipe_species_flagged(t) -> void:
	var out: Array[String] = []
	DataCheck._check_recipes(out, [{"id": "dish_x", "species": ["fish_real_t1", "fish_ghost_t9"]}], {"fish_real_t1": true})
	t.assert_eq(out.size(), 1, "expected only the ghost species flagged: " + ", ".join(out))
	t.assert_true(out[0].contains("fish_ghost_t9"), "species not named: " + out[0])

func test_broken_tying_fly_and_insect_flagged(t) -> void:
	var out: Array[String] = []
	DataCheck._check_tying(out, [{"fly": "fly_ghost_t1", "cost": {"bwo": 1, "moth": 2}}], {"fly_kebari_t1": true}, {"bwo": true})
	t.assert_eq(out.size(), 2, "expected fly + insect flagged: " + ", ".join(out))
	var joined := ", ".join(out)
	t.assert_true(joined.contains("fly_ghost_t1"), "fly not named: " + joined)
	t.assert_true(joined.contains("moth"), "insect not named: " + joined)

func test_broken_pet_and_museum_ids_flagged(t) -> void:
	var pet_out: Array[String] = []
	DataCheck._check_pets(pet_out, [{"id": "ghost_pet", "unlock": "mall"}], [])
	t.assert_eq(pet_out.size(), 1, "expected unknown unlock flagged: " + ", ".join(pet_out))
	t.assert_true(pet_out[0].contains("mall"), "unlock not named: " + pet_out[0])
	var museum_out: Array[String] = []
	DataCheck._check_museum(museum_out, {"milestones": [{"species_count": 3, "pet": "ghost_pet"}], "tier_coins": {"1": 12}, "unknown_tier": "9"}, {"tanuki": true})
	t.assert_eq(museum_out.size(), 2, "expected pet + tier flagged: " + ", ".join(museum_out))
