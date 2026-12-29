extends RefCounted
# Weather weights: species.json bite.weather carries modest placeholder
# multipliers per species (rain / overcast / snow / fog / clear as the weather
# data names them), every value inside [0.6, 1.5] and never 0 — with one
# pre-existing exception: fish_namazu_t3 rain = 1.6 (pinned by
# test_fish_roster_32; asserted explicitly). Every water still has at least
# one biter in every season and every weather.
#
# Weather ids come from data/weather.json (the union of its season weight
# tables), never hard-coded. Species are reached dynamically (FileAccess /
# JSON.parse_string) so a missing record is a FAIL line, never a SCRIPT ERROR.
# No await, no autoload state is touched.

const SPECIES_PATH := "res://data/species.json"
const WEATHER_PATH := "res://data/weather.json"
const AREAS_DIR := "res://data/areas"
const MIN_WEIGHT := 0.6
const MAX_WEIGHT := 1.5
# The one pre-existing weight outside [0.6, 1.5], asserted explicitly below.
const EXEMPT := {"fish_namazu_t3": {"rain": 1.6}}

# Species this job fills with a full five-weather placeholder table. Species
# whose bite.weather is pinned by an older doc test are left alone.
const TOUCHED := [
	"fish_iwana_t1", "fish_ayu_t1", "fish_kajika_t1", "fish_minnow_t1",
	"fish_crucian_t1", "fish_yamame_t2", "fish_amago_t2", "fish_bluegill_t2",
	"fish_carp_t3", "fish_sakuramasu_t4",
]


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


func _species_list() -> Array:
	var list: Variant = (_read_json(SPECIES_PATH) as Dictionary).get("species", [])
	return list as Array if list is Array else []


func _species_by_id() -> Dictionary:
	var out: Dictionary = {}
	for raw in _species_list():
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sp := raw as Dictionary
		out[str(sp.get("id", ""))] = sp
	return out


# Every weather id the weather data names: union of the season weight tables
# (plus the streak wet ids, so a wet id never looks fake).
func _weather_ids() -> Array[String]:
	var data := _read_json(WEATHER_PATH)
	var ids: Array[String] = []
	var table: Variant = data.get("season_weights", {})
	if table is Dictionary:
		for season in (table as Dictionary).keys():
			var w: Variant = (table as Dictionary).get(season, null)
			if w is Dictionary:
				for k in (w as Dictionary).keys():
					var id := str(k)
					if not ids.has(id):
						ids.append(id)
	var wet: Variant = (data.get("streaks", {}) as Dictionary).get("wet_ids", [])
	if wet is Array:
		for k in (wet as Array):
			var id := str(k)
			if not ids.has(id):
				ids.append(id)
	return ids


func _bite(sp: Dictionary) -> Dictionary:
	var bite: Variant = sp.get("bite", null)
	return bite as Dictionary if bite is Dictionary else {}


func _weather_map(sp: Dictionary) -> Dictionary:
	var w: Variant = _bite(sp).get("weather", null)
	return w as Dictionary if w is Dictionary else {}


# Season table says the species bites in that season when any of the three band
# weights is positive (Fishing._season_weight interpolates between them).
func _bites_in_season(sp: Dictionary, season_id: String) -> bool:
	var season: Variant = _bite(sp).get("season", null)
	if not (season is Dictionary):
		return false
	var arr: Variant = (season as Dictionary).get(season_id, null)
	if not (arr is Array):
		return false
	for v in (arr as Array):
		if float(v) > 0.0:
			return true
	return false


# Weather multiplier for one id: the listed value, or 1.0 when unlisted.
func _weather_multiplier(sp: Dictionary, weather_id: String) -> float:
	var w: Dictionary = _weather_map(sp)
	if not w.has(weather_id):
		return 1.0
	return float(w.get(weather_id, 0.0))


# --- DATA --------------------------------------------------------------------

# Every bite.weather key is a real weather id named by data/weather.json.
func test_weather_keys_are_real_weather_ids(t) -> void:
	var ids := _weather_ids()
	t.assert_true(not ids.is_empty(), "data/weather.json must name at least one weather id")
	var by_id := _species_by_id()
	t.assert_true(not by_id.is_empty(), "species.json must list species")
	for sp_id in by_id.keys():
		var sp: Dictionary = by_id[sp_id]
		for wk in _weather_map(sp).keys():
			t.assert_true(ids.has(str(wk)),
					"%s bite.weather key '%s' is not a weather id (%s)" % [sp_id, str(wk), ", ".join(ids)])


# Every weather multiplier sits inside [0.6, 1.5] and is never 0, except the
# one pre-existing exempt weight, which must equal its pinned value exactly.
func test_weather_weights_are_modest_nonzero(t) -> void:
	var by_id := _species_by_id()
	for sp_id in by_id.keys():
		for wk in _weather_map(by_id[sp_id]).keys():
			var v := _weather_multiplier(by_id[sp_id], str(wk))
			t.assert_true(v > 0.0, "%s bite.weather.%s must never be 0" % [sp_id, str(wk)])
			var exempt: Variant = (EXEMPT as Dictionary).get(sp_id, null)
			if exempt is Dictionary and (exempt as Dictionary).has(str(wk)):
				var pinned := float((exempt as Dictionary).get(str(wk), 0.0))
				t.assert_true(v == pinned,
						"%s bite.weather.%s exempt value must stay pinned at %s, got %s" % [sp_id, str(wk), str(pinned), str(v)])
				continue
			t.assert_true(v >= MIN_WEIGHT and v <= MAX_WEIGHT,
					"%s bite.weather.%s = %s outside [%s, %s]" % [sp_id, str(wk), str(v), str(MIN_WEIGHT), str(MAX_WEIGHT)])


# The species this job fills each carry all five weather ids with in-range
# values (a placeholder table, not a partial one).
func test_touched_species_carry_a_full_weather_table(t) -> void:
	var ids := _weather_ids()
	var by_id := _species_by_id()
	for sp_id in TOUCHED:
		t.assert_true(by_id.has(sp_id), "species.json missing %s" % sp_id)
		if not by_id.has(sp_id):
			continue
		var sp: Dictionary = by_id[sp_id]
		t.assert_true(not _bite(sp).is_empty(), "%s needs a bite block to carry weather weights" % sp_id)
		for weather_id in ids:
			var w: Dictionary = _weather_map(sp)
			t.assert_true(w.has(weather_id), "%s bite.weather missing %s" % [sp_id, weather_id])
			if w.has(weather_id):
				var v := float(w.get(weather_id, 0.0))
				t.assert_true(v >= MIN_WEIGHT and v <= MAX_WEIGHT,
						"%s bite.weather.%s = %s outside [%s, %s]" % [sp_id, weather_id, str(v), str(MIN_WEIGHT), str(MAX_WEIGHT)])


# --- ECLOGY ------------------------------------------------------------------

# Every water with a species_stock keeps at least one biter in every season and
# every weather: some stocked species bites in that season (positive season
# band) and its weather multiplier is positive.
func test_every_water_has_a_biter_in_every_season_and_weather(t) -> void:
	var weather := _read_json(WEATHER_PATH)
	var table: Dictionary = weather.get("season_weights", {}) as Dictionary
	t.assert_true(table is Dictionary and not table.is_empty(), "weather.json season_weights must be a table")
	if not (table is Dictionary):
		return
	var by_id := _species_by_id()
	var dir := DirAccess.open("res://data/areas")
	t.assert_true(dir != null, "could not open res://data/areas")
	if dir == null:
		return
	var waters := 0
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var area: Dictionary = _read_json(AREAS_DIR.path_join(fname))
			var stock: Variant = area.get("species_stock", null)
			if stock is Dictionary and not (stock as Dictionary).is_empty():
				waters += 1
				_check_water(t, by_id, table, fname, stock as Dictionary)
		fname = dir.get_next()
	dir.list_dir_end()
	t.assert_true(waters >= 4, "expected several stocked waters, found %d" % waters)


func _check_water(t, by_id: Dictionary, table: Dictionary, area_id: String, stock: Dictionary) -> void:
	for season in (table as Dictionary).keys():
		var season_id := str(season)
		var weights: Variant = (table as Dictionary).get(season, null)
		if not (weights is Dictionary):
			continue
		for weather_id in (weights as Dictionary).keys():
			var w_id := str(weather_id)
			var biters: Array[String] = []
			for sp_key in stock.keys():
				var sp: Dictionary = by_id.get(str(sp_key), {})
				if sp.is_empty():
					continue
				if not _bites_in_season(sp, season_id):
					continue
				if _weather_multiplier(sp, w_id) <= 0.0:
					continue
				biters.append(str(sp_key))
			t.assert_true(not biters.is_empty(),
					"%s has no biter in %s / %s (every stocked weather weight must stay > 0)" % [area_id, season_id, w_id])
