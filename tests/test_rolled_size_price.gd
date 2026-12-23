extends RefCounted
# Rolled-size price tests (test-first: red until Economy.size_factor lands).
# Fish caught on waters with fish shadows carry `rolled: true` in their catch
# dict and are priced `today's size factor x (this length / average rolled
# length)`, so the average over the r^2.5 size roll equals today's factor at
# 0.55 and average sale income is unchanged (docs/design/
# 2026-12-22-two-view-camera-fish-shadows.md, "Size and money").
# New APIs are reached dynamically (has_method + assert) so a missing method
# FAILS the test instead of raising a script error. No await anywhere.

const ROLL_SAMPLES := 2000
const ROLL_EXP := 2.5
const MIDPOINT := 0.55
const MEAN_DIVISOR := 3.5
const MEAN_TOLERANCE := 0.02


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _species_records() -> Array:
	var d := DataLoader.load_dict("res://data/species.json", ["species"])
	var out: Array = []
	for raw in d.get("species", []):
		if raw is Dictionary:
			out.append(raw as Dictionary)
	return out


func _rolled_len(min_cm: float, max_cm: float, r: float) -> float:
	return min_cm + (max_cm - min_cm) * pow(r, ROLL_EXP)


func _today_factor(min_cm: float, max_cm: float) -> float:
	# Today's size factor: complete_net passes 0.55 (docs "Size and money").
	return clampf((min_cm + MIDPOINT * (max_cm - min_cm)) / max_cm, 0.2, 1.5)


# The new pricing API must exist on the Economy autoload.
func test_economy_exposes_size_factor(t) -> void:
	var eco := _autoload("Economy")
	t.assert_true(eco != null, "Economy autoload missing")
	if eco == null:
		return
	t.assert_true(eco.has_method("size_factor"),
			"Economy.size_factor(fish: Dictionary) -> float must exist")


# Fish WITHOUT `rolled` are priced exactly as before: the plain clamped
# length ratio, including the 0.2 / 1.5 clamp ends.
func test_unrolled_size_factor_matches_today_formula(t) -> void:
	var eco := _autoload("Economy")
	if eco == null or not eco.has_method("size_factor"):
		t.assert_true(false, "Economy.size_factor(fish) must exist")
		return
	var species := _species_records()
	t.assert_true(not species.is_empty(), "data/species.json must list species")
	if species.is_empty():
		return
	for sp in species:
		var sp_id := str(sp.get("id", ""))
		var max_cm := maxf(1.0, float(sp.get("max_cm", 30.0)))
		for ratio in [0.0, 0.05, 0.1, 0.2, 0.3, 0.55, 0.8, 1.0, 1.2, 1.5, 2.0] as Array[float]:
			var len_cm := max_cm * ratio
			var got := float(eco.call("size_factor", {"species_id": sp_id, "length_cm": len_cm}))
			var want := clampf(len_cm / max_cm, 0.2, 1.5)
			t.assert_near(got, want, 0.000001,
					"unrolled %s at %.1f cm: size_factor must equal clampf(len/max, 0.2, 1.5)" % [sp_id, len_cm])


# The average size_factor over the r^2.5 midpoint rolls must equal today's
# factor at 0.55 within 2 percent, for every species (average income unchanged).
func test_rolled_size_factor_mean_keeps_average_income(t) -> void:
	var eco := _autoload("Economy")
	if eco == null or not eco.has_method("size_factor"):
		t.assert_true(false, "Economy.size_factor(fish) must exist")
		return
	var species := _species_records()
	t.assert_true(not species.is_empty(), "data/species.json must list species")
	if species.is_empty():
		return
	for sp in species:
		var sp_id := str(sp.get("id", ""))
		var min_cm := float(sp.get("min_cm", 0.0))
		var max_cm := maxf(min_cm + 1.0, float(sp.get("max_cm", 30.0)))
		var today := _today_factor(min_cm, max_cm)
		var sum := 0.0
		for i in range(ROLL_SAMPLES):
			var r := (float(i) + 0.5) / float(ROLL_SAMPLES)
			var len_cm := _rolled_len(min_cm, max_cm, r)
			sum += float(eco.call("size_factor", {
					"species_id": sp_id, "rolled": true, "length_cm": len_cm}))
		var mean := sum / float(ROLL_SAMPLES)
		t.assert_near(mean, today, MEAN_TOLERANCE * today,
				"rolled %s: mean size_factor over %d midpoint r^%.1f rolls must be within %.0f%% of today's factor at %.2f (got %.4f, want ~%.4f)" % [
					sp_id, ROLL_SAMPLES, ROLL_EXP, MEAN_TOLERANCE * 100.0, MIDPOINT, mean, today])


# The factor is monotonic in length for rolled fish, and the 0.2/1.5 clamps do
# NOT apply beyond the 0.05 floor (big fish clearly pay more, small fish less).
func test_rolled_size_factor_increases_with_length(t) -> void:
	var eco := _autoload("Economy")
	if eco == null or not eco.has_method("size_factor"):
		t.assert_true(false, "Economy.size_factor(fish) must exist")
		return
	var species := _species_records()
	t.assert_true(not species.is_empty(), "data/species.json must list species")
	if species.is_empty():
		return
	for sp in species:
		var sp_id := str(sp.get("id", ""))
		var min_cm := float(sp.get("min_cm", 0.0))
		var max_cm := maxf(min_cm + 1.0, float(sp.get("max_cm", 30.0)))
		var lo := float(eco.call("size_factor", {
				"species_id": sp_id, "rolled": true, "length_cm": min_cm}))
		var mid := float(eco.call("size_factor", {
				"species_id": sp_id, "rolled": true,
				"length_cm": min_cm + (max_cm - min_cm) * 0.5}))
		var hi := float(eco.call("size_factor", {
				"species_id": sp_id, "rolled": true, "length_cm": max_cm}))
		var tiny := float(eco.call("size_factor", {
				"species_id": sp_id, "rolled": true, "length_cm": max_cm * 0.001}))
		t.assert_true(lo > 0.0 and mid > lo and hi > mid,
				"rolled %s: size_factor must increase with length (lo=%s mid=%s hi=%s)" % [sp_id, str(lo), str(mid), str(hi)])
		t.assert_true(tiny >= 0.05,
				"rolled %s: size_factor must never drop below the 0.05 floor (got %s)" % [sp_id, str(tiny)])


# sell_price must actually route through size_factor for rolled fish: a rolled
# fish at the mean rolled length prices like today's 0.55 fish, and the rolled
# price ratio matches the length ratio (smaller fish pay proportionally less).
func test_sell_price_uses_size_factor_for_rolled_fish(t) -> void:
	var eco := _autoload("Economy")
	if eco == null or not eco.has_method("size_factor"):
		t.assert_true(false, "Economy.size_factor(fish) must exist")
		return
	var species := _species_records()
	t.assert_true(not species.is_empty(), "data/species.json must list species")
	if species.is_empty():
		return
	var sp: Dictionary = species[0]
	var sp_id := str(sp.get("id", ""))
	var min_cm := float(sp.get("min_cm", 0.0))
	var max_cm := maxf(min_cm + 1.0, float(sp.get("max_cm", 30.0)))
	var mean_len := min_cm + (max_cm - min_cm) / MEAN_DIVISOR
	var bp := float(eco.call("base_price", sp_id))
	t.assert_true(bp > 0.0, "setup: %s must have a base price, got %s" % [sp_id, str(bp)])
	if bp <= 0.0:
		return
	var mean_fish := {"species_id": sp_id, "rolled": true, "length_cm": mean_len}
	var half_fish := {"species_id": sp_id, "rolled": true,
			"length_cm": min_cm + (max_cm - min_cm) * 0.25}
	var mean_price := int(eco.call("sell_price", mean_fish))
	var half_price := int(eco.call("sell_price", half_fish))
	t.assert_eq(mean_price, maxi(1, int(roundf(bp * _today_factor(min_cm, max_cm)))),
			"rolled fish at the mean rolled length must price like today's 0.55-length fish")
	t.assert_true(half_price < mean_price,
			"rolled fish below the mean length must pay less (%d < %d)" % [half_price, mean_price])
	# Proportional: factor scales with length, so price ratio ~ length ratio
	# (modulo the integer rounding of small prices).
	var expected_ratio := (min_cm + (max_cm - min_cm) * 0.25) / mean_len
	t.assert_near(float(half_price) / float(mean_price), expected_ratio, 0.15,
			"rolled price must scale with length: %s vs %s" % [str(float(half_price) / float(mean_price)), str(expected_ratio)])