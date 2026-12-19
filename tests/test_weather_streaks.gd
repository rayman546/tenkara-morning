extends RefCounted
# Weather streak caps (docs/design/2026-12-18-weather-streak-caps.md, "Tests").
# Test-first: the streak rule is not implemented in Weather._plan_day yet, so the cap
# assertions must FAIL cleanly, never SCRIPT ERROR. Rules for this file (same as
# test_weather_core.gd):
#   - No await anywhere (the runner calls tests synchronously).
#   - Weather is fetched with get_node_or_null; every method call is guarded by
#     has_method, every property access by get/set, so a missing piece fails with an
#     assert line instead of tripping the runner's SCRIPT ERROR trap.
#
# Rule under test (applied in Weather._plan_day after the three segments are drawn):
#   data/weather.json gains "streaks": {"max_dry_days": 4, "max_wet_days": 2,
#   "wet_ids": ["rain"]}. A day is DRY if none of its segments is in wet_ids; WET if
#   2+ of its segments are. If the previous max_dry_days days were all dry and this day
#   is dry, set its day segment (index 1) to the first wet_id the season table weights
#   above 0 (leave it if the season has none). Else if the previous max_wet_days days
#   were all wet and this day is wet, every wet segment becomes overcast. The
#   previous-segment chain continues from the (possibly edited) evening segment.
#
# Coverage: 1,000 seeds x each season with rain -> no dry run > 4, no wet run > 2;
# same seed -> identical plan (twice, and after a set_seed round trip); a season whose
# wet_ids weight is 0 never gets a forced wet day; caps read from data (fixture with
# max_dry_days 2 caps at 2).

const SEED_COUNT := 1000
const PLAN_DAYS := 14
const STREAKS_DEFAULT: Dictionary = {"max_dry_days": 4, "max_wet_days": 2, "wet_ids": ["rain"]}


func _weather_data() -> Dictionary:
	var p := "res://data/weather.json"
	if not FileAccess.file_exists(p):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


## The streaks block with the design doc's defaults for any missing key.
func _streaks_config() -> Dictionary:
	var d := _weather_data()
	var streaks: Dictionary = STREAKS_DEFAULT.duplicate(true)
	var from_data: Variant = d.get("streaks", null)
	if typeof(from_data) == TYPE_DICTIONARY:
		for k in ["max_dry_days", "max_wet_days", "wet_ids"]:
			if (from_data as Dictionary).has(k):
				streaks[k] = (from_data as Dictionary)[k]
	return streaks


## Seasons whose table weights a wet id (rain) above 0 — the design doc's "each season
## with rain".
func _seasons_with_wet_weight() -> Array[String]:
	var out: Array[String] = []
	var tables: Dictionary = _weather_data().get("season_weights", {})
	for key in tables.keys():
		var weights: Variant = tables[key]
		if typeof(weights) != TYPE_DICTIONARY:
			continue
		var rain := 0.0
		for wet_id in _streaks_config().get("wet_ids", ["rain"]) as Array:
			rain += float((weights as Dictionary).get(str(wet_id), 0.0))
		if rain > 0.0:
			out.append(str(key))
	return out


## Seasons whose table weights NO wet id above 0 (winter today: no rain in the table).
func _seasons_without_wet_weight() -> Array[String]:
	var out: Array[String] = []
	var tables: Dictionary = _weather_data().get("season_weights", {})
	for key in tables.keys():
		var weights: Variant = tables[key]
		if typeof(weights) != TYPE_DICTIONARY:
			continue
		var rain := 0.0
		for wet_id in _streaks_config().get("wet_ids", ["rain"]) as Array:
			rain += float((weights as Dictionary).get(str(wet_id), 0.0))
		if rain <= 0.0:
			out.append(str(key))
	return out


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node_or_null(NodePath(node_name))


func _weather() -> Node:
	return _autoload("Weather")


## Clock state touched by these tests; every test backs it up and restores it.
func _backup_clock() -> Dictionary:
	var clk := _autoload("Clock")
	if clk == null:
		return {}
	return {
		"hour": float(clk.get("hour")),
		"day": int(clk.get("day")),
		"season_index": int(clk.get("season_index")),
		"season_id": str(clk.get("season_id")),
	}


func _restore_clock(saved: Dictionary) -> void:
	var clk := _autoload("Clock")
	if clk == null or saved.is_empty():
		return
	clk.set("hour", float(saved.get("hour")))
	clk.set("day", int(saved.get("day")))
	clk.set("season_index", int(saved.get("season_index")))
	clk.set("season_id", str(saved.get("season_id")))


func _set_season(clk: Node, season_id: String) -> void:
	var seasons: Array = (DataLoader.load_dict("res://data/seasons.json", ["seasons"])).get("seasons", [])
	var idx := 0
	for i in range(seasons.size()):
		if str((seasons[i] as Dictionary).get("id", "")) == season_id:
			idx = i
			break
	clk.set("season_id", season_id)
	clk.set("season_index", idx)


## Longest dry / wet run over the day plans day_start..day_start+day_count-1. A day is
## wet when 2+ of its 3 segments are in wet_ids, dry when none is (a day with exactly 1
## wet segment is neither — it can only break a run).
func _longest_runs(w: Node, day_start: int, day_count: int, wet_ids: Array) -> Dictionary:
	var dry := 0
	var wet := 0
	var cur_dry := 0
	var cur_wet := 0
	for i in range(day_count):
		var day := day_start + i
		if not w.has_method("forecast"):
			return {"dry": 0, "wet": 0}
		var plan: Array = w.call("forecast", day) as Array
		var hits := 0
		for seg in plan:
			if (wet_ids as Array).has(str(seg)):
				hits += 1
		if hits >= 2:
			cur_wet += 1
			cur_dry = 0
		elif hits == 0:
			cur_dry += 1
			cur_wet = 0
		else:
			cur_dry = 0
			cur_wet = 0
		dry = maxi(dry, cur_dry)
		wet = maxi(wet, cur_wet)
	return {"dry": dry, "wet": wet}


# 1. 1,000 seeds x each season with rain: no dry run > max_dry_days, no wet run > max_wet_days.
func test_streak_caps_hold_over_1000_seeds(t) -> void:
	var w := _weather()
	if w == null or not w.has_method("forecast") or not w.has_method("set_seed"):
		t.assert_true(false, "Weather autoload / forecast / set_seed missing")
		return
	var saved := _backup_clock()
	var clk := _autoload("Clock")
	if clk == null:
		t.assert_true(false, "Clock autoload missing (streak tests key plans by Clock.season_id)")
		_restore_clock(saved)
		return
	var streaks := _streaks_config()
	var wet_ids: Array = streaks.get("wet_ids", ["rain"])
	var max_dry := int(streaks.get("max_dry_days", 4))
	var max_wet := int(streaks.get("max_wet_days", 2))
	var seasons := _seasons_with_wet_weight()
	if seasons.is_empty():
		t.assert_true(false, "data/weather.json must define at least one season weighting a wet id (rain)")
		_restore_clock(saved)
		return
	for season_id in seasons:
		_set_season(clk, str(season_id))
		var worst_dry := 0
		var worst_wet := 0
		for s in SEED_COUNT:
			w.call("set_seed", 100003 * s + 7)
			var runs := _longest_runs(w, 1, PLAN_DAYS, wet_ids)
			worst_dry = maxi(worst_dry, int(runs["dry"]))
			worst_wet = maxi(worst_wet, int(runs["wet"]))
		t.assert_true(worst_dry <= max_dry,
				"%s: longest dry run over %d seeds must be <= max_dry_days %d, got %d" % [season_id, SEED_COUNT, max_dry, worst_dry])
		t.assert_true(worst_wet <= max_wet,
				"%s: longest wet run over %d seeds must be <= max_wet_days %d, got %d" % [season_id, SEED_COUNT, max_wet, worst_wet])
	_clear_override(w)
	_restore_clock(saved)


# 2. Same seed -> identical plan: forecast twice under one seed, then after a set_seed
# round trip (other seed and back), and after a save/restore dict round trip.
func test_same_seed_replays_identical_plan(t) -> void:
	var w := _weather()
	if w == null or not w.has_method("forecast") or not w.has_method("set_seed"):
		t.assert_true(false, "Weather autoload / forecast / set_seed missing")
		return
	var saved := _backup_clock()
	var clk := _autoload("Clock")
	if clk != null:
		_set_season(clk, "spring")
	var seed_val := 20261218
	w.call("set_seed", seed_val)
	var plan_a: Array[String] = _plan_days(w, 1, PLAN_DAYS)
	w.call("set_seed", seed_val)
	var plan_b: Array[String] = _plan_days(w, 1, PLAN_DAYS)
	t.assert_eq(plan_a, plan_b, "forecast plan must replay identically for the same seed (twice)")
	w.call("set_seed", 999)
	w.call("set_seed", seed_val)
	var plan_c: Array[String] = _plan_days(w, 1, PLAN_DAYS)
	t.assert_eq(plan_a, plan_c, "forecast plan must replay identically after a set_seed round trip")
	if w.has_method("to_dict") and w.has_method("from_dict"):
		var d: Dictionary = w.call("to_dict") as Dictionary
		w.call("from_dict", d)
		var plan_e: Array[String] = _plan_days(w, 1, PLAN_DAYS)
		t.assert_eq(plan_a, plan_e, "forecast plan must replay identically after a to_dict/from_dict round trip")
	else:
		t.assert_true(false, "Weather.to_dict/from_dict missing")
	_clear_override(w)
	_restore_clock(saved)


## Concatenated per-day plans (3 segments each) for days day_start..day_start+day_count-1.
func _plan_days(w: Node, day_start: int, day_count: int) -> Array[String]:
	var out: Array[String] = []
	for i in range(day_count):
		if not w.has_method("forecast"):
			return out
		for seg in w.call("forecast", day_start + i) as Array:
			out.append(str(seg))
	return out


# 3. A season whose wet_ids weight is 0 (winter: no rain in the table) never gets a
# forced wet day — the rule leaves the day untouched when the season weights no wet id.
func test_zero_weight_wet_id_never_forced(t) -> void:
	var w := _weather()
	if w == null or not w.has_method("forecast") or not w.has_method("set_seed"):
		t.assert_true(false, "Weather autoload / forecast / set_seed missing")
		return
	var saved := _backup_clock()
	var clk := _autoload("Clock")
	if clk == null:
		t.assert_true(false, "Clock autoload missing")
		_restore_clock(saved)
		return
	var wet_ids: Array = _streaks_config().get("wet_ids", ["rain"])
	var seasons := _seasons_without_wet_weight()
	if seasons.is_empty():
		t.assert_true(false, "data/weather.json must define at least one season without a wet-id weight (winter today)")
		_restore_clock(saved)
		return
	for season_id in seasons:
		_set_season(clk, str(season_id))
		var forced := 0
		for s in 200:
			w.call("set_seed", 5179 * s + 3)
			for day in range(1, PLAN_DAYS + 1):
				var plan: Array = w.call("forecast", day) as Array
				for seg in plan:
					if (wet_ids as Array).has(str(seg)):
						forced += 1
		t.assert_true(forced == 0,
				"%s weights no wet id above 0, so no wet segment (in %s) may appear across 200 seeds; found %d" % [season_id, str(wet_ids), forced])
	_clear_override(w)
	_restore_clock(saved)


# 4. Caps are read from data, not hard-coded: a fixture with max_dry_days 2 caps dry runs
# at 2 (max_wet_days 2 likewise). Fixture replaces Weather._data for the duration only.
func test_fixture_max_dry_days_2_caps_at_2(t) -> void:
	var w := _weather()
	if w == null or not w.has_method("forecast") or not w.has_method("set_seed"):
		t.assert_true(false, "Weather autoload / forecast / set_seed missing")
		return
	var saved := _backup_clock()
	var clk := _autoload("Clock")
	if clk == null or w.get("_data") == null:
		t.assert_true(false, "Clock autoload / Weather._data missing (fixture swaps the in-memory data)")
		_restore_clock(saved)
		return
	var orig_data: Dictionary = w.get("_data") as Dictionary
	var fixture := {
		"stay_prob": 0.6,
		"streaks": {"max_dry_days": 2, "max_wet_days": 2, "wet_ids": ["rain"]},
		"season_weights": {"fixture": {"rain": 4.0, "clear": 3.0, "overcast": 2.0}},
	}
	w.set("_data", fixture)
	_set_season(clk, "fixture")
	var worst_dry := 0
	var worst_wet := 0
	for s in 200:
		w.call("set_seed", 7907 * s + 11)
		var runs := _longest_runs(w, 1, PLAN_DAYS, ["rain"])
		worst_dry = maxi(worst_dry, int(runs["dry"]))
		worst_wet = maxi(worst_wet, int(runs["wet"]))
	w.set("_data", orig_data)
	_clear_override(w)
	_restore_clock(saved)
	t.assert_true(worst_dry <= 2, "fixture max_dry_days 2 must cap the dry run at 2, got %d over 200 seeds" % worst_dry)
	t.assert_true(worst_wet <= 2, "fixture max_wet_days 2 must cap the wet run at 2, got %d over 200 seeds" % worst_wet)


func _clear_override(w: Node) -> void:
	if w != null and w.has_method("set_override"):
		w.call("set_override", "")