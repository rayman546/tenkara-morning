extends RefCounted

# Tier-landing contract (DESIGN.md "Every failure has a visible reason"):
# a skilled player CAN land a fish one tier above gear; two tiers above stays
# effectively impossible; every failure carries a visible reason; fights last
# 5-15 s (small, tiers 1-2) and 15-30 s (big, tiers 3-5). Simulates many
# fights per (gear tier, fish tier) pair with a skilled input policy (oppose
# the run, ease off on surges) and a careless one (hard-hold, never eases),
# and checks the numbers against data/tuning.json.

const DT: float = 0.05
const N_SIMS: int = 40
const SKILL_MIN_LAND: float = 0.9  # skilled lands >= 90% at or below +1 tier
const IMPOSSIBLE_MAX_LAND: float = 0.05  # +2 tiers: <= 5% land (effectively impossible)
const CARELESS_MAX_LAND: float = 0.05  # careless never lands above gear
const SMALL_LO: float = 4.5  # small-fight duration bounds (target 5-15 s, slack)
const SMALL_HI: float = 15.5
const BIG_LO: float = 14.0  # big-fight duration bounds (target 15-30 s, slack)
const BIG_HI: float = 31.0


func _tuning() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/tuning.json"))
	return parsed if parsed is Dictionary else {}


# Skilled policy: oppose the run at full strength; when the fish surges, ease
# the rod to ~30% opposition so tension stays under the snap line (DESIGN:
# "+1 tier ease lands / hard hold snaps").
func _skilled_rod(f: FishingFight) -> float:
	if f.is_surging:
		return -float(f.run_dir) * 0.3
	return -float(f.run_dir)


# Careless policy: hard-hold full opposition at all times, never eases.
func _careless_rod(f: FishingFight) -> float:
	return -float(f.run_dir)


func _simulate(fish_tier: int, gear_tier: int, skilled: bool, seed: int, tun: Dictionary) -> Dictionary:
	var f := FishingFight.new()
	f.start("probe_tier", fish_tier, gear_tier, tun, 0.8, seed)
	var guard: int = 0
	while f.outcome == "" and guard < 2400:
		f.step(DT, _skilled_rod(f) if skilled else _careless_rod(f))
		guard += 1
	return {"outcome": f.outcome, "reason": f.fail_reason, "elapsed": f.elapsed}


# Outcome counts + mean landed duration for one (fish, gear, policy) cell.
func _cell(fish_tier: int, gear_tier: int, skilled: bool, tun: Dictionary) -> Dictionary:
	var landed := 0
	var durations: Array[float] = []
	var bad_reasons: Array[String] = []
	for i in N_SIMS:
		var r := _simulate(fish_tier, gear_tier, skilled, 1000 + i * 7 + gear_tier * 100, tun)
		var outcome := str(r["outcome"])
		if outcome == "landed":
			landed += 1
			durations.append(float(r["elapsed"]))
		elif outcome == "" or outcome == "timeout":
			bad_reasons.append("no outcome after %d steps" % 2400)
		elif str(r["reason"]) == "":
			bad_reasons.append("%s with empty fail_reason" % outcome)
	var mean_t := 0.0
	for d in durations:
		mean_t += d
	if not durations.is_empty():
		mean_t /= durations.size()
	return {"landed": landed, "mean_t": mean_t, "bad_reasons": bad_reasons}


func test_skilled_lands_at_or_one_tier_above_gear(t) -> void:
	var tun := _tuning()
	if tun.is_empty():
		t.assert_true(false, "data/tuning.json must parse")
		return
	for gear in range(1, 6):
		for fish in range(gear, mini(gear + 2, 6)):
			var diff := fish - gear
			var c := _cell(fish, gear, true, tun)
			var rate := float(c["landed"]) / N_SIMS
			if diff <= 1:
				t.assert_true(rate >= SKILL_MIN_LAND,
						"skilled must land fish at gear tier %d vs fish tier %d (rate %.2f)" % [gear, fish, rate])
			for br in c["bad_reasons"]:
				t.assert_true(false, br)


func test_two_tiers_above_is_effectively_impossible(t) -> void:
	var tun := _tuning()
	if tun.is_empty():
		t.assert_true(false, "data/tuning.json must parse")
		return
	for gear in range(1, 4):
		var fish := gear + 2
		for skilled in [true, false]:
			var c := _cell(fish, gear, skilled, tun)
			var rate := float(c["landed"]) / N_SIMS
			t.assert_true(rate <= IMPOSSIBLE_MAX_LAND,
					"+2 tiers (gear %d vs fish %d, skilled=%s) must stay effectively impossible (rate %.2f)"
					% [gear, fish, str(skilled), rate])
			for br in c["bad_reasons"]:
				t.assert_true(false, br)


func test_careless_never_lands_above_gear(t) -> void:
	var tun := _tuning()
	if tun.is_empty():
		t.assert_true(false, "data/tuning.json must parse")
		return
	for gear in range(1, 6):
		for fish in range(gear + 1, mini(gear + 3, 6)):
			var c := _cell(fish, gear, false, tun)
			var rate := float(c["landed"]) / N_SIMS
			t.assert_true(rate <= CARELESS_MAX_LAND,
					"careless hard-hold must not land fish tier %d on gear %d (rate %.2f)" % [fish, gear, rate])
			for br in c["bad_reasons"]:
				t.assert_true(false, br)


func test_every_failure_has_a_visible_reason(t) -> void:
	var tun := _tuning()
	if tun.is_empty():
		t.assert_true(false, "data/tuning.json must parse")
		return
	var valid := ["landed", "snapped", "line_out", "slipped"]
	for gear in range(1, 6):
		for fish in range(1, 6):
			for skilled in [true, false]:
				var c := _cell(fish, gear, skilled, tun)
				for br in c["bad_reasons"]:
					t.assert_true(false, br)
				# Also verify the outcome vocabulary directly on one sim per cell.
				var r := _simulate(fish, gear, skilled, 7, tun)
				t.assert_true(valid.has(str(r["outcome"])),
						"outcome '%s' not in %s" % [str(r["outcome"]), str(valid)])
				if str(r["outcome"]) != "landed":
					t.assert_true(str(r["reason"]) != "", "failure without a visible reason")


func test_fight_durations_match_targets(t) -> void:
	var tun := _tuning()
	if tun.is_empty():
		t.assert_true(false, "data/tuning.json must parse")
		return
	var durs: Variant = tun.get("fight_duration_by_tier_s", null)
	t.assert_true(durs is Array and (durs as Array).size() == 5,
			"fight_duration_by_tier_s must be a 5-entry array")
	if durs is Array and (durs as Array).size() == 5:
		for tier in range(1, 3):  # small fish: target 5-15 s
			var d: float = float((durs as Array)[tier - 1])
			t.assert_true(d >= 5.0 and d <= 15.0, "small tier %d target %s outside 5-15 s" % [tier, str(d)])
		for tier in range(3, 6):  # big fish: target 15-30 s
			var d: float = float((durs as Array)[tier - 1])
			t.assert_true(d >= 15.0 and d <= 30.0, "big tier %d target %s outside 15-30 s" % [tier, str(d)])
	# Simulated skilled landings at or below gear must honour the same bands.
	for gear in range(1, 6):
		var c := _cell(gear, gear, true, tun)
		var d: float = c["mean_t"]
		if gear <= 2:
			t.assert_true(d >= SMALL_LO and d <= SMALL_HI,
					"skilled tier %d fight averaged %.1f s, outside small band" % [gear, d])
		else:
			t.assert_true(d >= BIG_LO and d <= BIG_HI,
					"skilled tier %d fight averaged %.1f s, outside big band" % [gear, d])