extends RefCounted
# Living world: stock / drift / bite-share ecology (test-first: red until the
# Living world build lands). Numbers from DESIGN.md "Living world" (Topher
# 2026-12-15) and the approved bite tables in
# docs/design/2026-12-15-fish-roster-32.md. New APIs are reached dynamically
# (has_method + assert) so a missing method FAILS the test instead of raising a
# script error. No await anywhere.

const AREAS_DIR := "res://data/areas"
const TROPHY_IDS := ["fish_char_trophy_t3", "fish_koi_trophy_t4", "fish_biwa_catfish_trophy_t4", "fish_kunimasu_trophy_t4", "fish_gogi_trophy_t3"]
# Approved starting stock (roster doc, tol 0.001). Trophies keep the
# trophy-window rule and stay out of species_stock.
const STREAM_STOCK := {
	"fish_iwana_t1": 0.65,
	"fish_ayu_t1": 0.55,
	"fish_kajika_t1": 0.60,
	"fish_yamame_t2": 0.50,
	"fish_amago_t2": 0.45,
	"fish_sakuramasu_t4": 0.30,
	"fish_oikawa_t1": 0.55,
	"fish_tamoroko_t1": 0.60,
	"fish_aburahaya_t1": 0.65,
	"fish_yoshinobori_t1": 0.55,
	"fish_dojo_t1": 0.50,
	"fish_ugui_t2": 0.45,
	"fish_rainbow_trout_t3": 0.30,
	"fish_brown_trout_t3": 0.25,
	"fish_namazu_t3": 0.20,
	"fish_ito_t4": 0.12,
}
const POND_STOCK := {
	"fish_minnow_t1": 0.70,
	"fish_crucian_t1": 0.60,
	"fish_bluegill_t2": 0.55,
	"fish_carp_t3": 0.35,
	"fish_wakasagi_t1": 0.50,
	"fish_medaka_t1": 0.60,
	"fish_bitterling_t1": 0.45,
	"fish_pumpkinseed_t2": 0.40,
	"fish_tench_t3": 0.25,
	"fish_largemouth_bass_t3": 0.30,
	"fish_unagi_t3": 0.18,
	"fish_grass_carp_t4": 0.10,
	"fish_snakehead_t4": 0.10,
	"fish_sea_bass_t4": 0.10,
	"fish_shiner_t1": 0.5,
}
const TUNE_KEYS := {
	"ecology_release_k": 0.08,
	"ecology_keep_k": 0.055,
	"ecology_idle_stock_mul": 0.25,
	"ecology_drift_half_life_days": 2.0,
}


var _save0_backup := ""


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _read_area_json(area_id: String) -> Dictionary:
	var p := AREAS_DIR.path_join(area_id + ".json")
	if not FileAccess.file_exists(p):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return parsed as Dictionary if parsed is Dictionary else {}


func _species_list() -> Array:
	var d := DataLoader.load_dict("res://data/species.json", ["species"])
	return d.get("species", [])


func _is_trophy(sp_id: String) -> bool:
	return sp_id in TROPHY_IDS


func _backup_save0() -> void:
	_save0_backup = ""
	var p := "user://save_0.json"
	if FileAccess.file_exists(p):
		_save0_backup = FileAccess.get_file_as_string(p)


func _restore_save0() -> void:
	var p := "user://save_0.json"
	if FileAccess.file_exists(p):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	if _save0_backup != "":
		var f := FileAccess.open(p, FileAccess.WRITE)
		if f != null:
			f.store_string(_save0_backup)
			f.close()


# Call Ecology.stock() when it exists; otherwise record the failure once.
func _require_stock_api(eco: Node, t) -> bool:
	if eco != null and eco.has_method("stock"):
		return true
	t.assert_true(eco != null, "Ecology autoload missing")
	if eco != null:
		t.assert_true(eco.has_method("stock"), "Ecology.stock(area_id, species_id) must exist")
	return false


func _require_bite_weight_api(fsh: Node, t) -> bool:
	if fsh != null and fsh.has_method("bite_weight"):
		return true
	t.assert_true(fsh != null, "Fishing autoload missing")
	if fsh != null:
		t.assert_true(fsh.has_method("bite_weight"),
				"Fishing.bite_weight(area, species, season, day_in_season, hour, weather) must exist")
	return false


func _set_present(eco: Node, t, area_id: String) -> bool:
	if eco.has_method("set_present_area"):
		eco.call("set_present_area", area_id)
		return true
	t.assert_true(false, "Ecology.set_present_area(area_id) must exist")
	return false


func _drift_days(eco: Node, t, area_id: String, days: float) -> bool:
	if eco.has_method("apply_drift"):
		eco.call("apply_drift", area_id, days)
		return true
	if eco.has_method("drift_for_away_days"):
		eco.call("drift_for_away_days", area_id, days)
		return true
	t.assert_true(false, "Ecology.apply_drift(area_id, elapsed_game_days) must exist")
	return false


func _check_stock_dict(t, area_file: String, expected: Dictionary) -> void:
	var d := _read_area_json(area_file)
	var st: Variant = d.get("species_stock", null)
	t.assert_true(st is Dictionary, "%s needs a species_stock object" % area_file)
	if not (st is Dictionary):
		return
	var st_dict := st as Dictionary
	for sp_id in expected.keys():
		t.assert_true(st_dict.has(sp_id), "%s species_stock missing %s" % [area_file, sp_id])
		if st_dict.has(sp_id):
			var v: float = float(st_dict[sp_id])
			t.assert_near(v, float(expected[sp_id]), 0.001, "%s species_stock[%s]" % [area_file, sp_id])
			t.assert_true(v > 0.0 and v <= 1.0, "%s species_stock[%s] must be in (0,1]: %s" % [area_file, sp_id, str(v)])
	t.assert_eq(st_dict.size(), expected.size(), "%s species_stock size (trophies excluded)" % area_file)
	for trophy in TROPHY_IDS:
		t.assert_true(not st_dict.has(trophy), "%s species_stock must not carry trophy %s" % [area_file, trophy])


# --- DATA --------------------------------------------------------------------

# Every non-trophy species carries a valid bite block.
func test_species_bite_tables_valid(t) -> void:
	var list := _species_list()
	t.assert_true(not list.is_empty(), "species.json must list species")
	for raw in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sp := raw as Dictionary
		var sp_id := str(sp.get("id", ""))
		if _is_trophy(sp_id):
			continue
		var bite: Variant = sp.get("bite", null)
		t.assert_true(bite is Dictionary, "%s needs a bite block" % sp_id)
		if not (bite is Dictionary):
			continue
		var bite_dict := bite as Dictionary
		var seasons: Variant = bite_dict.get("season", null)
		t.assert_true(seasons is Dictionary, "%s bite.season must be a dict" % sp_id)
		if seasons is Dictionary:
			for season_key in ["spring", "autumn"]:
				var arr: Variant = (seasons as Dictionary).get(season_key, null)
				var ok := arr is Array and (arr as Array).size() == 3
				var any_positive := false
				if ok:
					for v in arr:
						t.assert_true(typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT,
								"%s bite.season.%s values must be numbers" % [sp_id, season_key])
						if float(v) < 0.0:
							t.assert_true(false, "%s bite.season.%s has a negative weight" % [sp_id, season_key])
						if float(v) > 0.0:
							any_positive = true
				t.assert_true(ok, "%s bite.season.%s must be an array of 3 numbers" % [sp_id, season_key])
				t.assert_true(any_positive, "%s bite.season.%s must not be all zero" % [sp_id, season_key])
		var times: Variant = bite_dict.get("time", null)
		t.assert_true(times is Dictionary, "%s bite.time must be a dict" % sp_id)
		if times is Dictionary:
			for key in ["dawn", "morning", "midday", "evening", "night"]:
				t.assert_true((times as Dictionary).has(key), "%s bite.time missing %s" % [sp_id, key])
				if (times as Dictionary).has(key):
					var v := float((times as Dictionary)[key])
					t.assert_true(v >= 0.0, "%s bite.time.%s must be >= 0" % [sp_id, key])
		if bite_dict.has("weather"):
			var w: Variant = bite_dict.get("weather", null)
			t.assert_true(w is Dictionary, "%s bite.weather must be a dict" % sp_id)
			if w is Dictionary:
				for wk in (w as Dictionary).keys():
					t.assert_true(float((w as Dictionary)[wk]) > 0.0,
							"%s bite.weather.%s must be a positive multiplier" % [sp_id, str(wk)])


# stream2.json species_stock matches the roster doc exactly.
func test_stream2_species_stock_matches_roster(t) -> void:
	_check_stock_dict(t, "stream2", STREAM_STOCK)


# circumference_pond.json species_stock matches the roster doc exactly.
func test_pond_species_stock_matches_roster(t) -> void:
	_check_stock_dict(t, "circumference_pond", POND_STOCK)


# Starting stock defaults (Ecology.stock) equal the roster values, for the
# area id and its aliases.
func test_stock_starts_at_roster_values(t) -> void:
	var eco := _autoload("Ecology")
	if not _require_stock_api(eco, t):
		return
	eco.reset()
	for sp_id in STREAM_STOCK.keys():
		t.assert_near(float(eco.call("stock", "stream2", sp_id)), float(STREAM_STOCK[sp_id]), 0.001,
				"starting stock stream2/%s" % sp_id)
		t.assert_near(float(eco.call("stock", "stream", sp_id)), float(STREAM_STOCK[sp_id]), 0.001,
				"alias stream shares stream2 stock for %s" % sp_id)
	for sp_id in POND_STOCK.keys():
		t.assert_near(float(eco.call("stock", "circumference_pond", sp_id)), float(POND_STOCK[sp_id]), 0.001,
				"starting stock pond/%s" % sp_id)
	t.assert_near(float(eco.call("stock", "pond", "fish_minnow_t1")), POND_STOCK["fish_minnow_t1"], 0.001,
			"alias pond shares circumference_pond stock")
	for trophy in TROPHY_IDS:
		var st: Variant = _read_area_json("stream2").get("species_stock", _read_area_json("circumference_pond").get("species_stock", {}))
		t.assert_true(not (st as Dictionary).has(trophy), "trophy %s stays out of species_stock" % trophy)
	eco.reset()


# The stock constants live in Game.tuning under the documented keys.
func test_tuning_carries_stock_constants(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var tuning: Dictionary = g.tuning
	for key in TUNE_KEYS.keys():
		t.assert_true(tuning.has(key), "Game.tuning needs %s" % key)
		if tuning.has(key):
			t.assert_near(float(tuning[key]), float(TUNE_KEYS[key]), 0.0001, "tuning %s default" % key)


# --- STOCK MATH ---------------------------------------------------------------

func test_release_and_keep_formulas(t) -> void:
	var eco := _autoload("Ecology")
	if not _require_stock_api(eco, t):
		return
	eco.reset()
	var s0 := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	eco.call("release", "stream2", "fish_iwana_t1")
	var s1 := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_near(s1, s0 + 0.08 * (1.0 - s0) * (1.0 - s0), 0.002,
			"release: s += 0.08*(1-s)^2 (from %s)" % str(s0))
	eco.call("keep", "stream2", "fish_iwana_t1")
	var s2 := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_near(s2, s1 - 0.055 * s1, 0.002, "keep: s -= 0.055*s (from %s)" % str(s1))
	# Idle keeps count at a quarter strength (idle_stock_mul).
	eco.reset()
	var u0 := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	eco.call("keep", "stream2", "fish_iwana_t1", 0.25)
	t.assert_near(float(eco.call("stock", "stream2", "fish_iwana_t1")), u0 - 0.055 * 0.25 * u0, 0.002,
			"idle keep at mul 0.25")
	# Keeps clamp at a tiny positive floor, never zero.
	eco.reset()
	for i in range(200):
		eco.call("keep", "stream2", "fish_iwana_t1")
	var floored := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_true(floored > 0.0, "stock must stay positive after 200 keeps, got %s" % str(floored))
	t.assert_true(floored < 0.1, "stock floor must be tiny, got %s" % str(floored))
	# Releases are diminishing: many releases creep up, never past 1.
	eco.reset()
	for i in range(50):
		eco.call("release", "stream2", "fish_iwana_t1")
	var hi := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	# 50 releases from 0.65 with s += 0.08*(1-s)^2 reach ~0.856: bound stays
	# reachable while still proving the creep is monotonic upward.
	t.assert_true(hi > 0.8, "repeated releases should creep toward 1, got %s" % str(hi))
	t.assert_true(hi <= 1.0, "stock must never exceed 1, got %s" % str(hi))
	eco.reset()


# --- DRIFT --------------------------------------------------------------------

# Away from a water, stock drifts back toward its starting level with a
# half-life of 2 game days (both directions); frozen while the player is in.
func test_drift_moves_stock_toward_start_both_ways(t) -> void:
	var eco := _autoload("Ecology")
	if not _require_stock_api(eco, t):
		return
	if not _set_present(eco, t, "town"):
		return
	var start := float(STREAM_STOCK["fish_iwana_t1"])
	eco.reset()
	# Below start: keep well under, 2 days -> halfway, 4 days -> quarter.
	for i in range(60):
		eco.call("keep", "stream2", "fish_iwana_t1")
	var s_low := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_true(s_low < start * 0.5, "setup: iwana should be far below start, got %s" % str(s_low))
	_drift_days(eco, t, "stream2", 2.0)
	var s2 := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_near(s2, start + (s_low - start) * 0.5, 0.002, "2 days away: half the gap closed")
	_drift_days(eco, t, "stream2", 2.0)
	var s4 := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_near(s4, start + (s_low - start) * 0.25, 0.004, "4 days away: quarter of the gap left")
	# Above start: releases drift back DOWN toward the starting level.
	eco.reset()
	for i in range(8):
		eco.call("release", "stream2", "fish_iwana_t1")
	var s_high := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_true(s_high > start, "setup: iwana should be above start, got %s" % str(s_high))
	_drift_days(eco, t, "stream2", 2.0)
	t.assert_near(float(eco.call("stock", "stream2", "fish_iwana_t1")), start + (s_high - start) * 0.5, 0.002,
			"stock above start drifts back down")
	eco.reset()


func test_drift_frozen_while_present(t) -> void:
	var eco := _autoload("Ecology")
	if not _require_stock_api(eco, t):
		return
	eco.reset()
	if not _set_present(eco, t, "stream2"):
		return
	eco.call("keep", "stream2", "fish_iwana_t1")
	var before := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	_drift_days(eco, t, "stream2", 3.0)
	var after := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_near(after, before, 0.0001, "drift must not move stock while the player is in the area")
	eco.reset()


# Drift is driven by game days (Clock.day): days passing while the player is
# present change nothing; time away is applied over the game-day span.
func test_drift_tracks_clock_day(t) -> void:
	var eco := _autoload("Ecology")
	var clk := _autoload("Clock")
	if not _require_stock_api(eco, t) or clk == null:
		return
	var start := float(STREAM_STOCK["fish_iwana_t1"])
	eco.reset()
	var day_before: int = clk.day
	if not _set_present(eco, t, "stream2"):
		return
	for i in range(60):
		eco.call("keep", "stream2", "fish_iwana_t1")
	var s_low := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_true(s_low < start * 0.5, "setup: iwana should be far below start, got %s" % str(s_low))
	# Days pass while present: stock is frozen.
	clk.day = day_before + 3
	var frozen := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_near(frozen, s_low, 0.0001, "game days passing while present must not drift stock")
	# Leave; 2 more game days pass away; re-entering shows the drift applied.
	_set_present(eco, t, "town")
	clk.day += 2
	_set_present(eco, t, "stream2")
	t.assert_near(float(eco.call("stock", "stream2", "fish_iwana_t1")), start + (s_low - start) * 0.5, 0.002,
		"2 game days away should close half the gap on re-enter (Clock.day-driven drift)")
	clk.day = day_before
	eco.reset()


# "stream" and "stream2" are the same ecology: same stock, same drift.
func test_stock_and_drift_alias_stream_stream2(t) -> void:
	var eco := _autoload("Ecology")
	if not _require_stock_api(eco, t):
		return
	if not _set_present(eco, t, "town"):
		return
	eco.reset()
	for i in range(10):
		eco.call("keep", "stream2", "fish_iwana_t1")
	t.assert_near(float(eco.call("stock", "stream", "fish_iwana_t1")),
			float(eco.call("stock", "stream2", "fish_iwana_t1")), 0.000001, "stream/stream2 share stock")
	_drift_days(eco, t, "stream", 2.0)
	var via_stream := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	eco.reset()
	# After reset the stock is back at its starting value, so repeat the same
	# keeps before drifting: otherwise the drift is a no-op and both aliases
	# compare equal for the wrong reason.
	for i in range(10):
		eco.call("keep", "stream2", "fish_iwana_t1")
	_drift_days(eco, t, "stream2", 2.0)
	var via_stream2 := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_near(via_stream, via_stream2, 0.000001, "drift through the stream alias matches stream2")
	eco.reset()


# The retired logistic regrowth is gone: new_season() must not move stocks.
func test_new_season_does_not_change_stocks(t) -> void:
	var eco := _autoload("Ecology")
	if not _require_stock_api(eco, t):
		return
	eco.reset()
	var before := {}
	for sp_id in STREAM_STOCK.keys():
		before[sp_id] = float(eco.call("stock", "stream2", sp_id))
	if eco.has_method("new_season"):
		eco.call("new_season", "stream2")
	for sp_id in STREAM_STOCK.keys():
		t.assert_near(float(eco.call("stock", "stream2", sp_id)), float(before[sp_id]), 0.0001,
				"new_season must not change %s stock" % sp_id)
	eco.reset()


# --- BITE WEIGHTS -------------------------------------------------------------

func test_bite_weight_spot_checks(t) -> void:
	var eco := _autoload("Ecology")
	var fsh := _autoload("Fishing")
	if not _require_bite_weight_api(fsh, t):
		return
	if not _require_stock_api(eco, t):
		return
	eco.reset()
	# iwana spring day 1 hour 8: stock .65 x early .7 x morning 1.0 = .455.
	t.assert_near(float(fsh.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1, 8.0)), 0.455, 0.02,
			"iwana spring day1 h8")
	# iwana spring day 14 hour 18: late 1.0 x evening 1.0 -> full stock.
	t.assert_near(float(fsh.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 14, 18.0)), 0.65, 0.02,
			"iwana spring day14 h18")
	# hour 6.5 interpolates dawn .8 -> morning 1.0 to .9.
	var w65 := float(fsh.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1, 6.5))
	t.assert_near(w65, 0.65 * 0.7 * 0.9, 0.02, "iwana h6.5 time interpolation")
	# ayu spring early = 0 -> absent.
	t.assert_near(float(fsh.call("bite_weight", "stream2", "fish_ayu_t1", "spring", 3, 12.0)), 0.0, 0.0001,
			"ayu absent in early spring")
	# Season interpolation is smooth: day 5 sits strictly between early and late.
	var w5 := float(fsh.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 5, 8.0)) / 0.65
	t.assert_true(w5 > 0.7 and w5 < 1.0, "iwana spring day5 season weight must interpolate between .7 and 1.0, got %s" % str(w5))
	# Night -> dawn crosses midnight: hour 23.5 stays between night .5 and dawn .8.
	var wn := float(fsh.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1, 23.5)) / (0.65 * 0.7)
	t.assert_true(wn > 0.5 and wn < 0.8, "midnight-crossing time interpolation, got %s" % str(wn))


func test_bite_weight_weather_gated_by_tuning(t) -> void:
	var eco := _autoload("Ecology")
	var fsh := _autoload("Fishing")
	var g := _autoload("Game")
	if not _require_bite_weight_api(fsh, t) or not _require_stock_api(eco, t) or g == null:
		return
	eco.reset()
	var base := 0.65 * 0.7  # iwana spring day1 h8, no weather term
	# weather_enabled absent -> every weather weight is 1.0.
	var had_key: bool = g.tuning.has("weather_enabled")
	var old_val: Variant = g.tuning.get("weather_enabled", null)
	if had_key:
		g.tuning.erase("weather_enabled")
	t.assert_near(float(fsh.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1, 8.0, "overcast")), base, 0.02,
			"weather is 1.0 while weather_enabled is absent")
	g.tuning["weather_enabled"] = true
	t.assert_near(float(fsh.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1, 8.0, "overcast")), base * 1.1, 0.02,
			"overcast x1.1 when weather_enabled")
	t.assert_near(float(fsh.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1, 8.0, "rain")), base * 1.2, 0.02,
			"rain x1.2 when weather_enabled")
	t.assert_near(float(fsh.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1, 8.0, "clear")), base, 0.02,
			"unlisted weather stays 1.0")
	g.tuning["weather_enabled"] = false
	t.assert_near(float(fsh.call("bite_weight", "stream2", "fish_iwana_t1", "spring", 1, 8.0, "rain")), base, 0.02,
			"weather is 1.0 while weather_enabled is false")
	if had_key:
		g.tuning["weather_enabled"] = old_val
	else:
		g.tuning.erase("weather_enabled")
	eco.reset()


# --- PICK + RATE --------------------------------------------------------------

# Every species _pick_natural_species can return has a positive bite weight
# right now, and zero-weight species (ayu in early spring) are never picked.
func test_pick_natural_species_has_positive_weight(t) -> void:
	var eco := _autoload("Ecology")
	var fsh := _autoload("Fishing")
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	if not _require_bite_weight_api(fsh, t) or not _require_stock_api(eco, t) or g == null or clk == null:
		return
	if not g.has_method("load_area") or not fsh.has_method("_pick_natural_species"):
		t.assert_true(false, "Game.load_area / Fishing._pick_natural_species must exist")
		return
	g.load_area("stream2")
	eco.reset()
	var picks := 0
	var non_trophy_picks := 0
	for season in ["spring", "autumn"]:
		for day in [1, 3, 7, 12]:
			for hour in [6.0, 8.0, 12.0, 18.0, 22.0]:
				clk.season_id = season
				clk.day = day
				clk.hour = hour
				for i in range(10):
					fsh.set_seed(picks * 31 + i + 7)
					var sp_id := str(fsh.call("_pick_natural_species", "stream2"))
					picks += 1
					t.assert_true(sp_id != "", "pick returned an empty species id")
					if _is_trophy(sp_id):
						continue
					non_trophy_picks += 1
					var w := float(fsh.call("bite_weight", "stream2", sp_id, season, day, hour))
					t.assert_true(w > 0.0, "picked %s at %s d%s h%s has bite weight %s" % [sp_id, season, str(day), str(hour), str(w)])
					if season == "spring" and day == 3:
						t.assert_true(sp_id != "fish_ayu_t1", "ayu must never be picked at zero weight in early spring")
	t.assert_true(picks > 0, "pick loop must have run")
	t.assert_true(non_trophy_picks > 0, "pick loop must have produced at least one non-trophy pick")
	eco.reset()


# Overall bite wait is independent of stock: stock only scales share.
func test_bite_timer_independent_of_stock(t) -> void:
	var eco := _autoload("Ecology")
	var fsh := _autoload("Fishing")
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	if g == null or clk == null or fsh == null or not _require_stock_api(eco, t):
		return
	if not g.has_method("load_area") or not fsh.has_method("_schedule_natural_bite"):
		t.assert_true(false, "Game.load_area / Fishing._schedule_natural_bite must exist")
		return
	g.load_area("stream2")
	clk.season_id = "spring"
	clk.day = 7
	clk.hour = 10.0
	var area := _read_area_json("stream2")
	var sp_ids: Array = []
	var stock: Variant = area.get("species_stock", area.get("species_caps", {}))
	if stock is Dictionary:
		for k in (stock as Dictionary).keys():
			sp_ids.append(str(k))
	eco.reset()
	for sp_id in sp_ids:
		fsh.reset()
		fsh.set_seed(1234)
		fsh.call("_schedule_natural_bite")
		var timer_low := float(fsh._drift_bite_timer)
		for i in range(80):
			eco.call("keep", "stream2", sp_id)
		fsh.reset()
		fsh.set_seed(1234)
		fsh.call("_schedule_natural_bite")
		var timer_high := float(fsh._drift_bite_timer)
		t.assert_near(timer_high, timer_low, 0.0001,
				"bite wait for %s must not depend on stock: %s vs %s" % [sp_id, str(timer_low), str(timer_high)])
		eco.reset()
	# Also across the whole area at once.
	for sp_id in sp_ids:
		for i in range(80):
			eco.call("release", "stream2", sp_id)
	fsh.reset()
	fsh.set_seed(1234)
	fsh.call("_schedule_natural_bite")
	var timer_full := float(fsh._drift_bite_timer)
	eco.reset()
	fsh.reset()
	fsh.set_seed(1234)
	fsh.call("_schedule_natural_bite")
	var timer_default := float(fsh._drift_bite_timer)
	t.assert_near(timer_full, timer_default, 0.0001,
			"area-wide stock change must not move the overall bite wait: %s vs %s" % [str(timer_full), str(timer_default)])
	eco.reset()


# --- SAVE ---------------------------------------------------------------------

# serialize_state carries an "ecology" blob; a roundtrip restores stocks
# (and the drifted state) after a reset.
func test_ecology_save_roundtrip(t) -> void:
	var eco := _autoload("Ecology")
	var g := _autoload("Game")
	var save_node := _autoload("Save")
	if not _require_stock_api(eco, t) or g == null or save_node == null:
		return
	_backup_save0()
	eco.reset()
	g.load_area("stream2")
	if _set_present(eco, t, "town"):
		for i in range(5):
			eco.call("keep", "stream2", "fish_iwana_t1")
		eco.call("release", "circumference_pond", "fish_carp_t3")
		_drift_days(eco, t, "stream2", 1.0)
	var expected := {}
	for sp_id in STREAM_STOCK.keys():
		expected["stream2." + sp_id] = float(eco.call("stock", "stream2", sp_id))
	expected["pond.fish_carp_t3"] = float(eco.call("stock", "circumference_pond", "fish_carp_t3"))
	var state := g.call("serialize_state") as Dictionary
	t.assert_true(state.has("ecology"), "Game.serialize_state() must carry an ecology blob")
	t.assert_true(save_node.call("write", 0, state), "Save.write(slot 0)")
	var reloaded := save_node.call("read", 0) as Dictionary
	t.assert_true(reloaded.has("ecology"), "slot 0 save carries the ecology blob")
	eco.reset()
	g.call("apply_state", reloaded)
	for key in expected.keys():
		var parts: Array = key.split(".")
		t.assert_near(float(eco.call("stock", parts[0], parts[1])), float(expected[key]), 0.002,
				"stock %s survives serialize/apply roundtrip" % key)
	# Drift state survives too: further drift after reload moves the stock away
	# from the saved values, and re-applying the save restores them again.
	if _set_present(eco, t, "town") and _drift_days(eco, t, "stream2", 2.0):
		var drifted := float(eco.call("stock", "stream2", "fish_iwana_t1"))
		t.assert_true(absf(drifted - float(expected["stream2.fish_iwana_t1"])) > 0.0001,
				"drift after reload should move iwana stock away from the saved value, got %s" % str(drifted))
		g.call("apply_state", reloaded)
		t.assert_near(float(eco.call("stock", "stream2", "fish_iwana_t1")), float(expected["stream2.fish_iwana_t1"]), 0.002,
				"re-applying the save restores the saved stock and drift state")
	_restore_save0()


# A v1 save without an ecology blob migrates without crashing; stocks fall
# back to the starting defaults.
func test_v1_save_without_ecology_migrates(t) -> void:
	var eco := _autoload("Ecology")
	var g := _autoload("Game")
	var save_node := _autoload("Save")
	if not _require_stock_api(eco, t) or g == null or save_node == null:
		return
	_backup_save0()
	eco.reset()
	var legacy := g.call("serialize_state") as Dictionary
	legacy.erase("ecology")
	legacy["version"] = 1
	var migrated := save_node.call("migrate", legacy) as Dictionary
	t.assert_true(migrated != null and not migrated.is_empty(), "Save.migrate on a v1 save must not crash")
	# Mutate the stock first: a v1 save without an ecology blob must restore the
	# starting defaults on apply_state, not keep the mutated value.
	eco.call("keep", "stream2", "fish_iwana_t1")
	var mutated := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	t.assert_true(mutated < float(STREAM_STOCK["fish_iwana_t1"]), "setup: keep should lower iwana stock")
	g.call("apply_state", migrated)
	t.assert_near(float(eco.call("stock", "stream2", "fish_iwana_t1")), STREAM_STOCK["fish_iwana_t1"], 0.001,
			"v1 save without ecology: stocks fall back to starting defaults")
	_restore_save0()