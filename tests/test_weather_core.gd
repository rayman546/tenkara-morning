extends RefCounted
# Weather core contract (docs/design/2026-12-16-weather-core.md, "Model" + "Tests").
# Test-first: the Weather autoload does not exist yet, so every Weather assertion must FAIL
# cleanly, never SCRIPT ERROR. Rules for this file:
#   - No await anywhere (the runner calls tests synchronously).
#   - The Weather node is fetched with get_node_or_null; a missing autoload is an assert,
#     never a call on null.
#   - Every Weather method call is guarded by has_method, every property read/write by
#     Object.get/set, so an incomplete implementation fails with an assert line instead of
#     tripping the runner's SCRIPT ERROR trap.
#
# Pinned API (the implementation must match exactly):
#   Autoload "Weather" at game/scripts/world/weather.gd, data data/weather.json.
#   Weather.set_seed(seed_val: int)          - fixed world seed (Game supplies the save's seed).
#   Weather.current_id() -> String           - weather id for the current Clock day/hour.
#   Weather.forecast(day: int) -> Array[String] - 3 segments: dawn 5-11, day 11-17, evening 17-5.
#   Weather.snow_cover                       - float 0..1 property.
#   Weather.blend                            - float 0..1 property (eases over 20 game minutes).
#   Weather.set_override(id: String)         - debug/tests; "" clears.
#   Weather.to_dict() -> Dictionary / Weather.from_dict(d: Dictionary) - Save round trip.
#   Weather.signal weather_changed(old_id: String, new_id: String).
#   Weather.step_snow(delta_hours: float)    - advance snow cover by delta_hours game hours at
#       the current weather: builds at data weather snow_build_per_hour (0.08) while it snows,
#       melts with half-life snow_melt_half_life_days (0.75 game days) otherwise, clamped 0..1.
#   FactSheet.weather_sentence(forecast: Array) -> String - the NPC weather fact; segment
#       names dawn -> "this morning", day -> "this afternoon", evening -> "tonight",
#       equal neighbours merged ("rain all day").
#
# Season tables (weights, starting values from the design doc):
#   spring clear 4 / overcast 3 / rain 3 / fog 1; summer clear 6 / overcast 2 / rain 2 / fog 0.5;
#   autumn clear 3 / overcast 3 / rain 3 / fog 2; winter clear 3 / overcast 3 / snow 3 / fog 1.
#   Snow only where the season table allows it (winter). Persistence: stay_prob 0.6.

const WEATHER_IDS: Array[String] = ["clear", "overcast", "rain", "fog", "snow"]
const SEASON_WEIGHTS: Dictionary = {
	"spring": {"clear": 4.0, "overcast": 3.0, "rain": 3.0, "fog": 1.0},
	"summer": {"clear": 6.0, "overcast": 2.0, "rain": 2.0, "fog": 0.5},
	"autumn": {"clear": 3.0, "overcast": 3.0, "rain": 3.0, "fog": 2.0},
	"winter": {"clear": 3.0, "overcast": 3.0, "snow": 3.0, "fog": 1.0},
}
const STAY_PROB := 0.6

## Snow-cover step constants: read from data/weather.json when it exists, else the
## design doc's starting values (rule 7: everything tunable lives in data).
func _snow_build_per_hour() -> float:
	var d := _weather_data()
	return float(d.get("snow_build_per_hour", 0.08))


func _snow_melt_half_life_hours() -> float:
	var d := _weather_data()
	return float(d.get("snow_melt_half_life_days", 0.75)) * 24.0


func _weather_data() -> Dictionary:
	var p := "res://data/weather.json"
	if not FileAccess.file_exists(p):
		return {}
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {}
	return parsed as Dictionary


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


## Set Clock.season_id AND season_index to the matching entry of data/seasons.json, so the
## test never depends on which field Weather reads (falling back to index 0 when the seasons
## table has no entry for the id, e.g. summer/winter today; Weather must key tables by id).
func _set_season(clk: Node, season_id: String) -> void:
	var seasons: Array = (DataLoader.load_dict("res://data/seasons.json", ["seasons"])).get("seasons", [])
	var idx := 0
	for i in range(seasons.size()):
		if str((seasons[i] as Dictionary).get("id", "")) == season_id:
			idx = i
			break
	clk.set("season_id", season_id)
	clk.set("season_index", idx)


## Clear any debug override so no test leaks weather state into another.
func _clear_override(w: Node) -> void:
	if w != null and w.has_method("set_override"):
		w.call("set_override", "")


## Concatenated forecast segments for days day_start..day_start+day_count-1.
func _segments(w: Node, day_start: int, day_count: int) -> Array[String]:
	var out: Array[String] = []
	for i in range(day_count):
		var day := day_start + i
		if not w.has_method("forecast"):
			return out
		for seg_raw in w.call("forecast", day) as Array:
			out.append(str(seg_raw))
	return out


# 1. The Weather autoload exists and exposes the pinned API surface.
func test_weather_autoload_and_api_surface(t) -> void:
	var w := _weather()
	t.assert_true(w != null, "Weather autoload missing (game/scripts/world/weather.gd must be registered in project.godot)")
	if w == null:
		return
	for m in ["current_id", "forecast", "set_seed", "set_override", "to_dict", "from_dict", "step_snow"]:
		t.assert_true(w.has_method(m), "Weather.%s() must exist" % m)
	t.assert_true(w.has_signal("weather_changed"), "Weather must emit weather_changed(old_id, new_id)")
	t.assert_true(w.get("blend") != null, "Weather.blend (0..1) property must exist")
	t.assert_true(w.get("snow_cover") != null, "Weather.snow_cover (0..1) property must exist")
	_clear_override(w)


# 2. Deterministic forecast for a fixed seed: same seed -> same 3 segments, different day
# is a fresh draw; every id is a known weather id.
func test_deterministic_forecast_fixed_seed(t) -> void:
	var w := _weather()
	if w == null or not w.has_method("forecast") or not w.has_method("set_seed"):
		t.assert_true(false, "Weather autoload / forecast / set_seed missing")
		return
	w.call("set_seed", 1234)
	var f1: Array = w.call("forecast", 5) as Array
	w.call("set_seed", 1234)
	var f2: Array = w.call("forecast", 5) as Array
	t.assert_eq(f1, f2, "forecast(5) must replay identically for the same seed (save determinism)")
	t.assert_eq(f1.size(), 3, "forecast(day) returns 3 segments (dawn, day, evening)")
	for seg in f1:
		t.assert_true(str(seg) in WEATHER_IDS, "forecast segment must be a known weather id, got: %s" % str(seg))
	# Call order must not matter: with ONE seed set, forecast day 6 then day 5 again, and the
	# day-5 plan is still identical to f1 (the per-day draw is seeded by day index, not call order).
	w.call("set_seed", 1234)
	var f6: Array = w.call("forecast", 6) as Array
	t.assert_eq(f6.size(), 3, "forecast(6) also returns 3 segments")
	var f1_after_day6: Array = w.call("forecast", 5) as Array
	t.assert_eq(f1_after_day6, f1, "per-day plan must not depend on call order: forecast(5) after forecast(6) still matches")
	_clear_override(w)


# 3. current_id() follows the Clock: hour 8 -> dawn segment, 14 -> day, 20 -> evening.
func test_current_id_follows_clock_segment(t) -> void:
	var w := _weather()
	var saved := _backup_clock()
	if w == null or saved.is_empty() or not w.has_method("forecast") or not w.has_method("current_id"):
		t.assert_true(false, "Weather autoload / Clock missing")
		if not saved.is_empty():
			_restore_clock(saved)
		return
	var day := int(saved.get("day"))
	var fc: Array = w.call("forecast", day) as Array
	if fc.size() != 3:
		t.assert_eq(fc.size(), 3, "forecast(day) returns 3 segments")
		_restore_clock(saved)
		return
	var clk := _autoload("Clock")
	for pair in [[8.0, 0], [14.0, 1], [20.0, 2]]:
		clk.set("hour", float(pair[0]))
		t.assert_eq(str(w.call("current_id")), str(fc[int(pair[1])]),
				"current_id() at hour %s must be forecast segment %d" % [str(pair[0]), int(pair[1])])
	_clear_override(w)
	_restore_clock(saved)


# 4. Persistence statistically near the full-table expectation over 400 segments: a segment
# keeps the previous weather with stay_prob, else draws from the FULL season table (previous
# weather may come again), so the expected stay rate is stay_prob + (1 - stay_prob) * sum(w_i^2)
# over the season's normalised weights (+/- 0.08).
func test_persistence_near_stay_prob(t) -> void:
	var w := _weather()
	if w == null or not w.has_method("forecast") or not w.has_method("set_seed"):
		t.assert_true(false, "Weather autoload / forecast / set_seed missing")
		return
	var clk := _autoload("Clock")
	var season_id := "spring"
	if clk != null:
		season_id = str(clk.get("season_id"))
	var weights: Dictionary = SEASON_WEIGHTS.get(season_id, SEASON_WEIGHTS["spring"])
	var total := 0.0
	for k in weights.keys():
		total += float(weights[k])
	var sum_sq := 0.0
	for k in weights.keys():
		var p := float(weights[k]) / total
		sum_sq += p * p
	var expected := STAY_PROB + (1.0 - STAY_PROB) * sum_sq
	w.call("set_seed", 20261216)
	var segs := _segments(w, 1, 134)  # 402 segments
	var transitions := segs.size() - 1
	if transitions < 400:
		t.assert_true(false, "need >= 400 segments for the persistence check, got %d" % transitions)
		_clear_override(w)
		return
	var stayed := 0
	for i in range(1, segs.size()):
		if segs[i] == segs[i - 1]:
			stayed += 1
	var ratio := float(stayed) / float(transitions)
	t.assert_near(ratio, expected, 0.08,
			"share of segments keeping the previous weather should sit near stay_prob + (1-stay_prob)*sum(w^2) = %.3f for %s, got %.3f" % [expected, season_id, ratio])
	_clear_override(w)


# 5. Season table frequencies within tolerance over 2000 draws; snow only in winter.
func test_season_table_frequencies(t) -> void:
	var w := _weather()
	var saved := _backup_clock()
	if w == null or saved.is_empty() or not w.has_method("forecast") or not w.has_method("set_seed"):
		t.assert_true(false, "Weather autoload / Clock / forecast missing")
		if not saved.is_empty():
			_restore_clock(saved)
		return
	var clk := _autoload("Clock")
	for season_id in ["spring", "summer", "autumn", "winter"]:
		_set_season(clk, str(season_id))
		w.call("set_seed", 7)
		var segs := _segments(w, 1, 667)
		var counts: Dictionary = {}
		for seg in segs:
			counts[seg] = int(counts.get(seg, 0)) + 1
		var weights: Dictionary = SEASON_WEIGHTS[season_id]
		var total := 0.0
		for k in weights.keys():
			total += float(weights[k])
		for weather_id in WEATHER_IDS:
			var expected := float(weights.get(weather_id, 0.0)) / total
			var observed := float(counts.get(weather_id, 0)) / float(segs.size())
			t.assert_true(absf(observed - expected) <= 0.06,
					"%s %s frequency %.3f should sit within 0.06 of table weight %.3f" % [season_id, weather_id, observed, expected])
	_restore_clock(saved)
	_clear_override(w)


# 6. No snow outside the season that allows it; snow does fall in winter.
func test_no_snow_outside_winter(t) -> void:
	var w := _weather()
	var saved := _backup_clock()
	if w == null or saved.is_empty() or not w.has_method("forecast") or not w.has_method("set_seed"):
		t.assert_true(false, "Weather autoload / Clock / forecast missing")
		if not saved.is_empty():
			_restore_clock(saved)
		return
	var clk := _autoload("Clock")
	for season_id in ["spring", "summer", "autumn"]:
		_set_season(clk, str(season_id))
		w.call("set_seed", 31)
		var segs := _segments(w, 1, 60)
		t.assert_true(not segs.has("snow"), "no snow segments allowed in %s" % season_id)
	_set_season(clk, "winter")
	w.call("set_seed", 31)
	var winter_segs := _segments(w, 1, 60)
	t.assert_true(winter_segs.has("snow"), "winter must produce snow segments (winter table allows snow)")
	_restore_clock(saved)
	_clear_override(w)


# 7. Snow cover builds while snowing (snow_build_per_hour), melts toward 0 with the
# half-life (snow_melt_half_life_days), and never leaves 0..1.
func test_snow_cover_builds_and_melts(t) -> void:
	var w := _weather()
	var saved := _backup_clock()
	if w == null or saved.is_empty() or not w.has_method("set_override") or not w.has_method("step_snow"):
		t.assert_true(false, "Weather autoload / set_override / step_snow missing")
		if not saved.is_empty():
			_restore_clock(saved)
		return
	var clk := _autoload("Clock")
	_set_season(clk, "winter")
	var saved_cover := float(w.get("snow_cover"))
	var build := _snow_build_per_hour()
	var melt_h := _snow_melt_half_life_hours()
	# Build: 0.30 + 5 h * 0.08 = 0.70.
	w.call("set_override", "snow")
	w.set("snow_cover", 0.30)
	w.call("step_snow", 5.0)
	var after_build := float(w.get("snow_cover"))
	t.assert_near(after_build, 0.30 + 5.0 * build, 0.005, "snow cover builds by snow_build_per_hour per hour while snowing")
	# Clamp at 1: no runaway past the ceiling.
	w.set("snow_cover", 0.99)
	w.call("step_snow", 100.0)
	t.assert_true(float(w.get("snow_cover")) <= 1.0, "snow cover must never exceed 1")
	# Melt: half-life hours take it to half.
	w.call("set_override", "clear")
	w.set("snow_cover", 0.70)
	w.call("step_snow", melt_h)
	var after_half := float(w.get("snow_cover"))
	t.assert_near(after_half, 0.35, maxf(0.02, 0.05 * 0.35), "one half-life of melting halves the cover (+/- 5 %)")
	# Full melt: never below 0.
	w.call("step_snow", 1000.0)
	t.assert_near(float(w.get("snow_cover")), 0.0, 0.001, "snow cover melts to 0 and never goes below it")
	w.set("snow_cover", saved_cover)
	_restore_clock(saved)
	_clear_override(w)


# 8. set_override wins over the day plan and "" clears it.
func test_override_wins_and_clears(t) -> void:
	var w := _weather()
	var saved := _backup_clock()
	if w == null or saved.is_empty() or not w.has_method("set_override") or not w.has_method("current_id") \
			or not w.has_method("forecast"):
		t.assert_true(false, "Weather autoload / set_override / current_id / forecast missing")
		if not saved.is_empty():
			_restore_clock(saved)
		return
	var clk := _autoload("Clock")
	var day := int(saved.get("day"))
	var fc: Array = w.call("forecast", day) as Array
	if fc.size() != 3:
		t.assert_eq(fc.size(), 3, "forecast(day) returns 3 segments")
		_restore_clock(saved)
		return
	clk.set("hour", 8.0)
	var dawn_planned := str(fc[0])
	t.assert_eq(str(w.call("current_id")), dawn_planned, "before any override, current_id() is the planned dawn weather")
	# Override with a weather DIFFERENT from the plan, so the assertion cannot be vacuous.
	var other := "rain" if dawn_planned != "rain" else "clear"
	w.call("set_override", other)
	t.assert_eq(str(w.call("current_id")), other, "override wins over the day plan (planned dawn is %s)" % dawn_planned)
	w.call("set_override", other)
	t.assert_eq(str(w.call("current_id")), other, "re-setting the same override keeps it")
	w.call("set_override", "")
	t.assert_eq(str(w.call("current_id")), dawn_planned, "set_override(\"\") clears the override: hour 8 back to the dawn segment")
	_restore_clock(saved)
	_clear_override(w)


# 9. to_dict()/from_dict() round trip restores the same current weather and snow cover.
func test_save_roundtrip_restores_weather(t) -> void:
	var w := _weather()
	if w == null or not w.has_method("to_dict") or not w.has_method("from_dict"):
		t.assert_true(false, "Weather autoload / to_dict / from_dict missing")
		return
	var cur := str(w.call("current_id"))
	var cover := float(w.get("snow_cover"))
	var d: Dictionary = w.call("to_dict") as Dictionary
	# Disturb the live state: override to snow and pile up cover.
	if w.has_method("set_override") and w.has_method("step_snow"):
		w.call("set_override", "snow")
		w.call("step_snow", 2.0)
	w.from_dict(d)
	t.assert_eq(str(w.call("current_id")), cur, "from_dict(to_dict()) restores the same current weather")
	t.assert_near(float(w.get("snow_cover")), cover, 0.000001, "from_dict(to_dict()) restores the same snow cover")
	_clear_override(w)


# 10. Fishing.bite_weight uses the species' bite.weather weight when tuning weather_enabled
# is true, and ignores weather otherwise. Fixture: the in-memory copy of the real
# fish_iwana_t1 record gets bite.weather {"rain": 3.0}; restored at the end.
func test_bite_weight_uses_weather_weight(t) -> void:
	var fishing := _autoload("Fishing")
	var game := _autoload("Game")
	if fishing == null or game == null or not fishing.has_method("bite_weight"):
		t.assert_true(false, "Fishing/Game autoloads or Fishing.bite_weight missing")
		return
	var species_by_id: Dictionary = fishing.get("_species_by_id")
	if typeof(species_by_id) != TYPE_DICTIONARY or not species_by_id.has("fish_iwana_t1"):
		t.assert_true(false, "Fishing._species_by_id must carry fish_iwana_t1 for the bite fixture")
		return
	var sp: Dictionary = species_by_id["fish_iwana_t1"]
	var orig_bite: Dictionary = (sp.get("bite", {}) as Dictionary).duplicate(true)
	var tuning: Dictionary = game.tuning
	var had_weather_flag: bool = tuning.has("weather_enabled")
	var orig_flag: bool = bool(tuning.get("weather_enabled", false))
	(sp["bite"] as Dictionary)["weather"] = {"rain": 3.0}
	# weather_enabled explicitly false (do not rely on the key being absent):
	# the weather id is ignored.
	tuning["weather_enabled"] = false
	var w_plain: float = float(fishing.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1.0, 8.0, ""))
	var w_disabled: float = float(fishing.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1.0, 8.0, "rain"))
	t.assert_true(w_plain > 0.0, "fixture setup: baseline bite_weight must be positive")
	t.assert_near(w_disabled, w_plain, 0.000001, "bite_weight ignores weather while weather_enabled is false")
	tuning["weather_enabled"] = true
	var w_rain: float = float(fishing.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1.0, 8.0, "rain"))
	var w_fog: float = float(fishing.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1.0, 8.0, "fog"))
	t.assert_near(w_rain, w_plain * 3.0, 0.000001, "bite_weight multiplies by bite.weather.rain (3.0) when weather_enabled")
	t.assert_near(w_fog, w_plain, 0.000001, "bite_weight ignores weather ids the species does not list (weight 1.0)")
	if had_weather_flag:
		tuning["weather_enabled"] = orig_flag
	else:
		tuning.erase("weather_enabled")
	(sp["bite"] as Dictionary).clear()
	for k in orig_bite.keys():
		(sp["bite"] as Dictionary)[k] = orig_bite[k]


# 11. FactSheet weather sentence for a fixed forecast, including the merged "all day" form.
func test_factsheet_weather_sentence(t) -> void:
	var fs := _autoload("FactSheet")
	if fs == null or not fs.has_method("weather_sentence"):
		t.assert_true(false, "FactSheet autoload / weather_sentence(forecast) must exist")
		return
	var s1 := str(fs.call("weather_sentence", ["rain", "overcast", "clear"]))
	t.assert_eq(s1, "Weather today: rain this morning, overcast this afternoon, clear tonight.",
			"three distinct segments: dawn->this morning, day->this afternoon, evening->tonight")
	var s2 := str(fs.call("weather_sentence", ["rain", "rain", "rain"]))
	t.assert_eq(s2, "Weather today: rain all day.", "equal neighbours merge into the 'all day' form")