extends RefCounted
# Recipes: buy once, cook from the creel, buff uses stats the game reads.

const R := preload("res://game/scripts/features/recipes.gd")

## Stats the game really reads through Modifiers.get_stat.
const LIVE_STATS := ["move_speed", "line_length_m", "rod_length_m", "reach_m", "bite_window", "sell_price", "idle_rate_mul", "idle_size_cap", "carry_capacity"]
const DISH_IDS := ["shioyaki", "iwana_kotsuzake", "kanroni", "hobayaki", "ayu_meshi", "kawazakana_tempura", "sansai_tempura", "onigiri", "nametake_miso_soup"]


func _species_rows() -> Array:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/species.json"))
	var out: Array = []
	for s in ((parsed as Dictionary).get("species", []) as Array):
		out.append(s as Dictionary)
	return out


func _species_ids() -> Array:
	var out: Array = []
	for sp in _species_rows():
		out.append(str(sp.get("id", "")))
	return out


func _species_of(area_id: String) -> Array:
	var out: Array = []
	for sp in _species_rows():
		if str(sp.get("area_id", "")) == area_id:
			out.append(str(sp.get("id", "")))
	return out


func _tier_species(tier: int) -> Array:
	var out: Array = []
	for sp in _species_rows():
		if int(sp.get("tier", 0)) == tier:
			out.append(str(sp.get("id", "")))
	return out


func test_recipe_rows_are_real(t) -> void:
	var rows := R.load_recipes()
	t.assert_eq(rows.size(), DISH_IDS.size(), "dish count")
	for id in DISH_IDS:
		var row := R.recipe_of(id)
		t.assert_true(not row.is_empty(), "missing dish " + id)
		t.assert_true(str(row.get("name", "")) != "", id + " has no name")
		t.assert_true(float(row.get("price", 0.0)) > 0.0, id + " has no price")
		var b: Dictionary = row.get("buff", {}) as Dictionary
		t.assert_true(LIVE_STATS.has(str(b.get("stat", ""))), id + " buffs an unread stat " + str(b.get("stat", "")))
		t.assert_true(["add", "mul"].has(str(b.get("op", ""))), id + " has a bad op")
	var known := _species_ids()
	for row in rows:
		for sp in row.get("species", []):
			t.assert_true(known.has(str(sp)), str(row.get("id", "")) + " wants unknown species " + str(sp))


func test_ingredient_rules(t) -> void:
	t.assert_eq(R.recipe_of("shioyaki").get("species", []) as Array, _species_of("stream"), "shioyaki river list")
	t.assert_eq(R.recipe_of("kawazakana_tempura").get("species", []) as Array, _tier_species(1), "kawazakana tier-1 list")
	t.assert_eq(R.recipe_of("hobayaki").get("species", []) as Array, ["fish_amago_t2", "fish_iwana_t1"], "hobayaki species")
	t.assert_eq(R.recipe_of("kanroni").get("species", []) as Array, ["fish_yamame_t2", "fish_amago_t2"], "kanroni species")
	t.assert_eq(R.recipe_of("ayu_meshi").get("species", []) as Array, ["fish_ayu_t1"], "ayu meshi species")
	t.assert_eq(R.recipe_of("iwana_kotsuzake").get("species", []) as Array, ["fish_iwana_t1"], "iwana kotsuzake species")
	for id in ["sansai_tempura", "onigiri", "nametake_miso_soup"]:
		t.assert_eq((R.recipe_of(id).get("species", []) as Array).size(), 0, id + " should need no fish")


func test_buy_costs_money_and_records_once(t) -> void:
	var state := {}
	var res := R.buy_recipe(state, "onigiri", 200.0)
	t.assert_true(res.get("ok", false) == true, "buy failed")
	t.assert_eq(float(res.get("money", 0.0)), 140.0, "money after buy")
	t.assert_true(R.is_known(state, "onigiri"), "dish not recorded")
	t.assert_true(R.buy_recipe(state, "onigiri", 200.0).get("ok", false) == false, "bought twice")


func test_buy_needs_money(t) -> void:
	var state := {}
	var res := R.buy_recipe(state, "kanroni", 50.0)
	t.assert_true(res.get("ok", false) == false, "cheap money bought an expensive dish")
	t.assert_eq(float(res.get("money", 0.0)), 50.0, "money changed on a failed buy")
	t.assert_true(not R.is_known(state, "kanroni"), "failed buy recorded the dish")
	t.assert_true(R.buy_recipe(state, "no_such_dish", 500.0).get("ok", false) == false, "unknown dish bought")


func test_can_cook_needs_the_recipe(t) -> void:
	var state := {}
	var creel: Array = [{"species_id": "fish_iwana_t1"}]
	t.assert_true(not R.can_cook(state, "iwana_kotsuzake", creel), "cooks without owning the recipe")
	R.buy_recipe(state, "iwana_kotsuzake", 500.0)
	t.assert_true(R.can_cook(state, "iwana_kotsuzake", creel), "owned recipe does not cook")


func test_cook_takes_one_matching_fish(t) -> void:
	var state := {}
	R.buy_recipe(state, "kanroni", 500.0)
	var creel: Array = [{"species_id": "fish_ayu_t1"}, {"species_id": "fish_amago_t2"}, {"species_id": "fish_amago_t2"}]
	t.assert_true(R.can_cook(state, "kanroni", creel), "kanroni should cook")
	var res := R.cook(state, "kanroni", creel)
	t.assert_true(res.get("ok", false) == true, "cook failed")
	t.assert_eq(int(res.get("used_index", -1)), 1, "used the wrong fish")
	var b: Dictionary = res.get("buff", {}) as Dictionary
	t.assert_eq(str(b.get("stat", "")), "sell_price", "kanroni buff stat")
	t.assert_eq(creel.size(), 2, "only one fish should be consumed")
	t.assert_true(R.can_cook(state, "kanroni", creel), "a second amago still cooks")


func test_cook_without_a_matching_fish(t) -> void:
	var state := {}
	R.buy_recipe(state, "ayu_meshi", 500.0)
	var creel: Array = [{"species_id": "fish_iwana_t1"}]
	t.assert_true(not R.can_cook(state, "ayu_meshi", creel), "ayu meshi cooked from iwana")
	var res := R.cook(state, "ayu_meshi", creel)
	t.assert_true(res.get("ok", false) == false, "cook succeeded with no ingredient")
	t.assert_eq(int(res.get("used_index", -1)), -1, "used_index on failure")
	t.assert_eq(creel.size(), 1, "the creel changed on a failed cook")


func test_fish_free_dishes_need_no_creel(t) -> void:
	var state := {}
	for id in ["sansai_tempura", "onigiri", "nametake_miso_soup"]:
		R.buy_recipe(state, id, 900.0)
		t.assert_true(R.can_cook(state, id, []), id + " needs fish it does not want")
		var res := R.cook(state, id, [])
		t.assert_true(res.get("ok", false) == true, id + " cook failed")
		t.assert_true((res.get("buff", {}) as Dictionary).get("stat", "") != "", id + " has no buff")


func test_buff_drives_a_real_stat(t) -> void:
	var state := {}
	R.buy_recipe(state, "iwana_kotsuzake", 500.0)
	var res := R.cook(state, "iwana_kotsuzake", [{"species_id": "fish_iwana_t1"}])
	var mods: Node = load("res://game/scripts/modifiers.gd").new()
	var MB := preload("res://game/scripts/features/meal_buffs.gd")
	var meal := {"name": "Iwana Kotsuzake", "mods": [(res.get("buff", {}) as Dictionary).duplicate(true)]}
	MB.apply_meal(state, meal, mods)
	t.assert_eq(mods.get_stat("carry_capacity", 8.0), 10.0, "creel capacity buff not live")
	# The cook result survives a save/load round trip.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(res)) as Dictionary
	t.assert_true((saved.get("buff", {}) as Dictionary).get("stat", "") == "carry_capacity", "buff lost in round trip")