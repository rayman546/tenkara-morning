extends RefCounted
## Balance report (docs/design/2026-12-29-balance.md): the headless money model.
## Checks the real price / bite / size rules are what drive the numbers, that the
## grid covers every water x season x rod tier, that rod tier gating moves coins,
## and that every priced item gets a days-to-afford figure.

const Balance := preload("res://tools/balance.gd")

const _WATERS := 5     # data/areas outdoor waters (bite_sim's list)
const _SEASONS := 4    # data/seasons.json
const _TIERS := 5      # data/items.json rod tiers


func test_grid_covers_waters_seasons_tiers(t) -> void:
	var rep: Dictionary = Balance.report()
	var rows := rep.get("rows", []) as Array
	t.assert_eq(rows.size(), _WATERS * _SEASONS * _TIERS, "row count (waters x seasons x tiers)")
	var seen := {}
	for raw in rows:
		var r := raw as Dictionary
		var key := "%s/%s/%d" % [str(r.get("area", "")), str(r.get("season", "")), int(r.get("rod_tier", 0))]
		seen[key] = true
		t.assert_true(float(r.get("coins_per_day", -1.0)) >= 0.0, "negative coins_per_day in %s" % key)
		t.assert_true(str(r.get("rod_id", "")) != "", "row %s has no rod_id" % key)
	t.assert_true(seen.size() == rows.size(), "duplicate grid keys")
	# Not vacuous: at least one water/season actually pays coins.
	var pays := 0
	for raw in rows:
		if float((raw as Dictionary).get("coins_per_day", 0.0)) > 0.0:
			pays += 1
	t.assert_true(pays > 0, "no row pays any coins")


func test_is_deterministic(t) -> void:
	var a: Dictionary = Balance.report()
	var b: Dictionary = Balance.report()
	t.assert_eq(int((a.get("rows", []) as Array).size()), int((b.get("rows", []) as Array).size()), "row count differs")
	for i in (a.get("rows", []) as Array).size():
		var ra := (a.get("rows", []) as Array)[i] as Dictionary
		var rb := (b.get("rows", []) as Array)[i] as Dictionary
		t.assert_near(float(ra.get("coins_per_day", 0.0)), float(rb.get("coins_per_day", 0.0)), 1e-6,
				"coins_per_day not reproducible")


func test_rod_tier_gates_coins(t) -> void:
	var rows := Balance.report().get("rows", []) as Array
	var by_key: Dictionary = {}
	for raw in rows:
		var r := raw as Dictionary
		by_key["%s/%s" % [str(r.get("area", "")), str(r.get("season", ""))]] = r
	# A tier-5 rod lands everything a tier-1 rod can, so it can never pay less.
	for key in by_key.keys():
		var lo := _row_for(rows, key, 1)
		var hi := _row_for(rows, key, 5)
		t.assert_true(float(hi.get("coins_per_day", 0.0)) >= float(lo.get("coins_per_day", 0.0)),
				"tier 5 pays less than tier 1 at %s" % key)


func test_price_rule_is_the_real_one(t) -> void:
	# Trophy species price one tier up the tuning ladder (Economy.tier_price rule).
	t.assert_true(Balance.ladder().size() >= 5, "price ladder too short")
	var trophy := _price("fish_char_trophy_t3", 40.0)
	var mid := _price("fish_yamame_t2", 30.0)
	t.assert_true(trophy > 0, "trophy price is zero")
	t.assert_true(trophy >= mid, "trophy priced below its own tier")
	# Size rule: a longer fish of the same species pays more (clampf(len/max, 0.2, 1.5)).
	t.assert_true(_price("fish_yamame_t2", 36.0) >= _price("fish_yamame_t2", 16.0),
			"size factor does not reward length")
	t.assert_true(_price("fish_char_trophy_t3", 48.0) > _price("fish_char_trophy_t3", 34.0),
			"trophy size factor flat")


func test_items_all_priced(t) -> void:
	var rep: Dictionary = Balance.report()
	var items := rep.get("items", []) as Array
	t.assert_true(items.size() >= 30, "too few priced items (%d)" % items.size())
	var ids := {}
	for raw in items:
		var it := raw as Dictionary
		var kind := str(it.get("kind", ""))
		t.assert_true(kind in ["gear", "recipe", "pet", "outfit", "rod", "line", "tippet", "fly"],
				"unknown kind %s" % kind)
		ids[str(it.get("id", ""))] = true
		t.assert_true(int(it.get("price", -1)) > 0, "item %s priced at <= 0" % str(it.get("id", "")))
		t.assert_true(float(it.get("days_best", 0.0)) > 0.0, "item %s has days_best <= 0" % str(it.get("id", "")))
		# Cheapest row (most coins) must be the quickest to afford.
		t.assert_true(float(it.get("days_best", 1e9)) <= float(it.get("days_ref", 0.0)) + 1e-6,
				"days_best > days_ref for %s" % str(it.get("id", "")))
		t.assert_true(float(it.get("days_ref", 0.0)) <= float(it.get("days_worst", -1.0)) + 1e-6,
				"days_ref > days_worst for %s" % str(it.get("id", "")))
	# The report must not be vacuously "everything is instant": at least one item
	# has to take more than two days at the poorest paying water.
	var slow := 0
	for raw in items:
		if float((raw as Dictionary).get("days_worst", 0.0)) > 2.0:
			slow += 1
	t.assert_true(slow > 0, "no item takes more than 2 days at the poorest water")
	# Every priced gear / recipe / pet / outfit / rod AND every priced line, tippet and
	# fly is listed. The rods define the grid, so omitting them would hide the plateau;
	# the cheap consumables are the quickest-to-afford numbers the report quotes.
	t.assert_true(ids.has("gear_creel_kaya"), "kaya creel missing")
	t.assert_true(ids.has("shioyaki"), "shioyaki recipe missing")
	t.assert_true(ids.has("akita"), "akita pet missing")
	t.assert_true(ids.has("hat_fisherman_t3"), "fisherman hat missing")
	t.assert_true(ids.has("rod_keiryu_t4"), "keiryu rod missing")
	t.assert_true(ids.has("rod_honryu_t5"), "honryu rod missing")
	t.assert_true(ids.has("line_level_36"), "cheapest priced line missing")
	t.assert_true(ids.has("line_tapered_t5"), "priciest priced line missing")
	t.assert_true(ids.has("tippet_3x_t2"), "priced 3X tippet missing")
	t.assert_true(ids.has("tippet_2x_t3"), "priced 2X tippet missing")
	t.assert_true(ids.has("fly_bwo_t1"), "priced BWO fly missing")
	t.assert_true(ids.has("fly_damselfly_t2"), "priced damselfly fly missing")


func test_rod_plateau_is_reported(t) -> void:
	# t3, t4 and t5 pay the same coins in every water/season: the derived tippet
	# strength cap and the deepest stock tier leave the top rods nothing extra to land.
	var rows := Balance.report().get("rows", []) as Array
	var plateau := 0
	for area_id in Balance.WATERS:
		for season_id in Balance.SEASONS:
			var c3 := _coins(rows, area_id, season_id, 3)
			var c4 := _coins(rows, area_id, season_id, 4)
			var c5 := _coins(rows, area_id, season_id, 5)
			t.assert_true(c3 == c4 and c4 == c5, "t3/t4/t5 differ at %s/%s" % [area_id, season_id])
			if c3 == c4 and c4 == c5:
				plateau += 1
	t.assert_eq(plateau, Balance.WATERS.size() * Balance.SEASONS.size(), "plateau rows")
	# The wasted coins are the priced rods above the derived cap, not a hard-coded sum.
	var want := _wasted_above_cap()
	var found := false
	for raw in Balance.report().get("outliers", []) as Array:
		var v := (raw as Dictionary).get("value", {}) as Dictionary
		if int(v.get("count", 0)) == plateau and int(v.get("wasted_coins", 0)) == want:
			found = true
	t.assert_true(found, "plateau outlier missing from the report (want wasted %d)" % want)


func test_trophy_window_is_weighted(t) -> void:
	# stream2's trophy window is 05:00-08:00 inclusive = 4 of the 16 fished hours,
	# so its share is 4/16 of trophy_bite_share, not the whole 3%.
	var win := Balance._trophy_window("stream2", "autumn")
	t.assert_near(float(win.get("hour_share", 0.0)), 4.0 / 16.0, 1e-6, "stream2 window share")
	t.assert_true(Balance._trophy_window("stream2", "spring").is_empty(),
			"closed season still reports a window")


func test_shadow_water_uses_the_shadow_branch(t) -> void:
	# reed_marsh is the shadowed water: its bites scale by hidden_bite_chance, so the
	# discount must show up near that number, not merely "cheaper than a pond".
	var chance := clampf(float(Balance.tuning().get("hidden_bite_chance", 0.0)), 0.0, 1.0)
	var mb := float(Balance._row("reed_marsh", "spring", 3).get("bites_per_day", 0.0))
	var pb := float(Balance._row("circumference_pond", "spring", 3).get("bites_per_day", 0.0))
	t.assert_near(mb / pb, chance, 1e-6, "shadow bites are not hidden_bite_chance x open bites")
	var rows := Balance.report().get("rows", []) as Array
	var marsh := _coins(rows, "reed_marsh", "spring", 3)
	var pond := _coins(rows, "circumference_pond", "spring", 3)
	t.assert_near(marsh / pond, chance, 0.15, "shadow coins are not near the hidden_bite_chance discount")


func _coins(rows: Array, area_id: String, season_id: String, tier: int) -> float:
	for raw in rows:
		var r := raw as Dictionary
		if str(r.get("area", "")) == area_id and str(r.get("season", "")) == season_id and int(r.get("rod_tier", 0)) == tier:
			return float(r.get("coins_per_day", 0.0))
	return -1.0


func test_outliers_are_five_and_real(t) -> void:
	var rep: Dictionary = Balance.report()
	var out := rep.get("outliers", []) as Array
	t.assert_eq(out.size(), 5, "outlier count")
	for raw in out:
		var o := raw as Dictionary
		t.assert_true(str(o.get("label", "")) != "", "outlier without a label")
		t.assert_true(typeof(o.get("value", null)) != null, "outlier without a value")


func _row_for(rows: Array, key: String, tier: int) -> Dictionary:
	for raw in rows:
		var r := raw as Dictionary
		if "%s/%s" % [str(r.get("area", "")), str(r.get("season", ""))] == key and int(r.get("rod_tier", 0)) == tier:
			return r
	return {"coins_per_day": -1.0}


## Price one hypothetical fish through the tool's real price rule.
func _price(species_id: String, len_cm: float) -> int:
	var fish := {"species_id": species_id, "length_cm": len_cm}
	return Balance.fish_price(fish)


## Priced rods whose max_fish_tier is above the best priced tippet's strength tier.
func _wasted_above_cap() -> int:
	var cap := 0
	for raw in Balance._items() as Array:
		var it := raw as Dictionary
		if str(it.get("kind", "")) == "tippet":
			cap = maxi(cap, int(it.get("strength_tier", 0)))
	var sum := 0
	for raw in Balance._items() as Array:
		var it := raw as Dictionary
		if str(it.get("kind", "")) == "rod" and int(it.get("max_fish_tier", 0)) > cap:
			sum += int(it.get("price", 0))
	return sum
