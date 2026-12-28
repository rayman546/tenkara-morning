extends RefCounted
# Fish roster 32: the 20 new species (10 stream + 10 pond) must live in
# data/species.json, be stocked in their area's species_stock, bite through
# play, and show up on NPC fact sheets. Source of truth:
# docs/design/2026-12-15-fish-roster-32.md (Stream + Pond tables and the
# "Preferred flies + legacy fields" section; corrected names Oikawa = Pale
# Chub, Tamoroko = Gudgeon, Aburahaya = Fat Minnow).
# Everything is reached dynamically (FileAccess / has_method + call) so a
# missing species, method or field is a FAIL line, never a SCRIPT ERROR.
# No await anywhere. Clock/Game/Ecology state is saved and restored the way
# tests/test_living_world_stock.gd does.

const AREAS_DIR := "res://data/areas"
const SPECIES_PATH := "res://data/species.json"
const TROPHY_IDS := ["fish_char_trophy_t3", "fish_koi_trophy_t4"]
const TIME_KEYS := ["dawn", "morning", "midday", "evening", "night"]
const SEASON_ORDER := ["spring", "summer", "autumn", "winter"]
# Existing stock values that must not change (roster doc, "Existing 12" table).
const STREAM_STOCK_KEEP := {
	"fish_iwana_t1": 0.65,
	"fish_ayu_t1": 0.55,
	"fish_kajika_t1": 0.60,
	"fish_yamame_t2": 0.50,
	"fish_amago_t2": 0.45,
	"fish_sakuramasu_t4": 0.30,
}
const POND_STOCK_KEEP := {
	"fish_minnow_t1": 0.70,
	"fish_crucian_t1": 0.60,
	"fish_bluegill_t2": 0.55,
	"fish_carp_t3": 0.35,
}
# species_caps pinned exactly (keys AND values): 6 stream / 5 pond.
const STREAM_CAPS := {
	"fish_iwana_t1": 16, "fish_ayu_t1": 10, "fish_kajika_t1": 8,
	"fish_amago_t2": 12, "fish_yamame_t2": 12, "fish_char_trophy_t3": 6,
}
const POND_CAPS := {
	"fish_minnow_t1": 16, "fish_crucian_t1": 14, "fish_bluegill_t2": 12,
	"fish_carp_t3": 14, "fish_koi_trophy_t4": 5,
}

# The 20 new species. name/tier/cm/area_id/stock/spring/autumn/time/weather/
# flies transcribed from the roster doc tables. seasons = the seasons with
# any positive bite weight (winter only for cold-water fish), active_hours =
# [0, 24], trophy =
# false, sprite = res://game/assets/fish/<id>.png.
const NEW_SPECIES := {
	"fish_oikawa_t1": {
		"name": "Oikawa (Pale Chub)", "tier": 1, "min_cm": 8.0, "max_cm": 16.0,
		"area_id": "stream", "stock": 0.55,
		"spring": [0.6, 0.8, 0.9], "autumn": [0.9, 0.9, 0.8],
		"time": [0.9, 0.5, 0.4, 1.0, 0.9],
		"weather": {"overcast": 1.1, "rain": 1.2},
		"flies": ["kebari", "dry"],
	},
	"fish_tamoroko_t1": {
		"name": "Tamoroko (Gudgeon)", "tier": 1, "min_cm": 8.0, "max_cm": 16.0,
		"area_id": "stream", "stock": 0.60,
		"spring": [0.5, 0.8, 1.0], "autumn": [1.0, 0.8, 0.5],
		"time": [0.6, 0.9, 1.0, 0.9, 0.2],
		"weather": {"clear": 1.1},
		"flies": ["kebari", "nymph"],
	},
	"fish_aburahaya_t1": {
		"name": "Aburahaya (Fat Minnow)", "tier": 1, "min_cm": 5.0, "max_cm": 11.0,
		"area_id": "stream", "stock": 0.65,
		"spring": [0.6, 0.8, 1.0], "autumn": [1.0, 0.8, 0.6],
		"time": [0.8, 1.0, 0.9, 0.9, 0.3],
		"weather": {"clear": 1.1, "rain": 0.9},
		"flies": ["kebari", "dry"],
	},
	"fish_yoshinobori_t1": {
		"name": "Yoshinobori (Freshwater Goby)", "tier": 1, "min_cm": 5.0, "max_cm": 10.0,
		"area_id": "stream", "stock": 0.55,
		"spring": [0.5, 0.8, 1.0], "autumn": [1.0, 0.8, 0.6],
		"time": [0.7, 0.6, 0.7, 0.9, 0.9],
		"weather": {"overcast": 1.1},
		"flies": ["nymph", "subsurface"],
	},
	"fish_dojo_t1": {
		"name": "Dojo (Weather Loach)", "tier": 1, "min_cm": 10.0, "max_cm": 20.0,
		"area_id": "stream", "stock": 0.50,
		"spring": [0.6, 0.8, 0.9], "autumn": [0.9, 0.9, 0.7],
		"time": [0.8, 0.7, 0.8, 1.0, 0.8],
		"weather": {"overcast": 1.2, "rain": 1.5},
		"flies": ["nymph", "subsurface"],
	},
	"fish_ugui_t2": {
		"name": "Ugui (Japanese Dace)", "tier": 2, "min_cm": 15.0, "max_cm": 32.0,
		"area_id": "stream", "stock": 0.45,
		"spring": [0.6, 0.8, 0.9], "autumn": [1.0, 0.9, 0.7],
		"time": [0.8, 0.9, 0.6, 1.0, 0.3],
		"weather": {"overcast": 1.1, "rain": 1.2},
		"flies": ["kebari", "dry", "nymph"],
	},
	"fish_rainbow_trout_t3": {
		"name": "Rainbow Trout", "tier": 3, "min_cm": 22.0, "max_cm": 45.0,
		"area_id": "stream", "stock": 0.30,
		"spring": [0.8, 0.9, 0.9], "autumn": [0.9, 0.9, 0.8],
		"time": [0.9, 0.8, 0.5, 1.0, 0.5],
		"weather": {"overcast": 1.1, "rain": 1.1},
		"flies": ["kebari", "dry", "nymph"],
	},
	"fish_brown_trout_t3": {
		"name": "Brown Trout", "tier": 3, "min_cm": 22.0, "max_cm": 48.0,
		"area_id": "stream", "stock": 0.25,
		"spring": [0.7, 0.8, 0.8], "autumn": [1.0, 1.0, 0.9],
		"time": [0.8, 0.6, 0.4, 1.0, 0.8],
		"weather": {"overcast": 1.2, "rain": 1.2},
		"flies": ["kebari", "caddis", "nymph"],
	},
	"fish_namazu_t3": {
		"name": "Namazu (Japanese Catfish)", "tier": 3, "min_cm": 30.0, "max_cm": 60.0,
		"area_id": "stream", "stock": 0.20,
		"spring": [0.2, 0.3, 0.4], "autumn": [0.5, 0.7, 0.9],
		"time": [0.3, 0.2, 0.2, 0.8, 1.0],
		"weather": {"overcast": 1.2, "rain": 1.6},
		"flies": ["nymph", "subsurface"],
	},
	"fish_ito_t4": {
		"name": "Ito (Japanese Huchen)", "tier": 4, "min_cm": 45.0, "max_cm": 85.0,
		"area_id": "stream", "stock": 0.12,
		"spring": [0.3, 0.2, 0.1], "autumn": [0.6, 0.9, 1.0],
		"time": [0.9, 0.7, 0.4, 1.0, 0.7],
		"weather": {"overcast": 1.1, "rain": 1.0},
		"flies": ["kebari", "subsurface"],
	},
	"fish_wakasagi_t1": {
		"name": "Wakasagi (Japanese Smelt)", "tier": 1, "min_cm": 8.0, "max_cm": 14.0,
		"area_id": "pond", "stock": 0.50,
		"spring": [0.8, 0.8, 0.6], "autumn": [0.9, 0.9, 0.7],
		"time": [0.9, 0.9, 0.6, 1.0, 0.4],
		"weather": {"overcast": 1.1},
		"flies": ["kebari", "subsurface"],
	},
	"fish_medaka_t1": {
		"name": "Medaka (Japanese Rice Fish)", "tier": 1, "min_cm": 3.0, "max_cm": 5.0,
		"area_id": "pond", "stock": 0.60,
		"spring": [0.6, 0.8, 1.0], "autumn": [0.9, 0.8, 0.5],
		"time": [0.8, 1.0, 1.0, 0.8, 0.2],
		"weather": {"clear": 1.2},
		"flies": ["dry", "kebari"],
	},
	"fish_bitterling_t1": {
		"name": "Bitterling (Tanago)", "tier": 1, "min_cm": 4.0, "max_cm": 8.0,
		"area_id": "pond", "stock": 0.45,
		"spring": [0.5, 0.7, 0.8], "autumn": [0.8, 0.8, 0.6],
		"time": [0.7, 0.9, 0.8, 0.8, 0.2],
		"weather": {"clear": 1.1},
		"flies": ["kebari", "nymph"],
	},
	"fish_pumpkinseed_t2": {
		"name": "Pumpkinseed", "tier": 2, "min_cm": 10.0, "max_cm": 18.0,
		"area_id": "pond", "stock": 0.40,
		"spring": [0.5, 0.8, 0.9], "autumn": [0.9, 0.8, 0.6],
		"time": [0.6, 0.8, 1.0, 1.0, 0.2],
		"weather": {"clear": 1.2},
		"flies": ["dry", "nymph", "kebari"],
	},
	"fish_tench_t3": {
		"name": "Tench", "tier": 3, "min_cm": 30.0, "max_cm": 55.0,
		"area_id": "pond", "stock": 0.25,
		"spring": [0.6, 0.8, 0.9], "autumn": [0.9, 0.9, 0.7],
		"time": [1.0, 0.7, 0.5, 1.0, 0.6],
		"weather": {"overcast": 1.2, "rain": 1.2},
		"flies": ["nymph", "subsurface"],
	},
	"fish_largemouth_bass_t3": {
		"name": "Largemouth Bass", "tier": 3, "min_cm": 25.0, "max_cm": 55.0,
		"area_id": "pond", "stock": 0.30,
		"spring": [0.6, 0.8, 0.9], "autumn": [0.9, 0.9, 0.8],
		"time": [1.0, 0.8, 0.5, 1.0, 0.4],
		"weather": {"overcast": 1.2},
		"flies": ["kebari", "subsurface"],
	},
	"fish_unagi_t3": {
		"name": "Japanese Eel (Unagi)", "tier": 3, "min_cm": 40.0, "max_cm": 80.0,
		"area_id": "pond", "stock": 0.18,
		"spring": [0.2, 0.2, 0.3], "autumn": [0.5, 0.8, 1.0],
		"time": [0.3, 0.2, 0.2, 0.8, 1.0],
		"weather": {"overcast": 1.2, "rain": 1.5},
		"flies": ["nymph", "subsurface"],
	},
	"fish_grass_carp_t4": {
		"name": "Grass Carp", "tier": 4, "min_cm": 50.0, "max_cm": 95.0,
		"area_id": "pond", "stock": 0.10,
		"spring": [0.4, 0.5, 0.6], "autumn": [0.6, 0.7, 0.6],
		"time": [0.6, 0.8, 0.8, 1.0, 0.4],
		"weather": {"clear": 1.1},
		"flies": ["nymph", "dry"],
	},
	"fish_snakehead_t4": {
		"name": "Snakehead (Raigyo)", "tier": 4, "min_cm": 40.0, "max_cm": 75.0,
		"area_id": "pond", "stock": 0.10,
		"spring": [0.3, 0.5, 0.7], "autumn": [0.7, 0.8, 0.7],
		"time": [0.6, 0.7, 0.9, 1.0, 0.6],
		"weather": {"overcast": 1.2, "rain": 1.1},
		"flies": ["kebari", "subsurface"],
	},
	"fish_sea_bass_t4": {
		"name": "Suzuki (Japanese Sea Bass)", "tier": 4, "min_cm": 40.0, "max_cm": 80.0,
		"area_id": "pond", "stock": 0.10,
		"spring": [0.3, 0.3, 0.2], "autumn": [0.5, 0.7, 0.9],
		"time": [0.7, 0.6, 0.4, 1.0, 0.8],
		"weather": {"overcast": 1.1, "rain": 1.0},
		"flies": ["kebari", "subsurface"],
	},
}
const NEW_STREAM_IDS := [
	"fish_oikawa_t1", "fish_tamoroko_t1", "fish_aburahaya_t1", "fish_yoshinobori_t1",
	"fish_dojo_t1", "fish_ugui_t2", "fish_rainbow_trout_t3", "fish_brown_trout_t3",
	"fish_namazu_t3", "fish_ito_t4",
]
const NEW_POND_IDS := [
	"fish_wakasagi_t1", "fish_medaka_t1", "fish_bitterling_t1", "fish_pumpkinseed_t2",
	"fish_tench_t3", "fish_largemouth_bass_t3", "fish_unagi_t3", "fish_grass_carp_t4",
	"fish_snakehead_t4", "fish_sea_bass_t4",
]

var _clk_prev_season := "spring"
var _clk_prev_day := 1
var _clk_prev_hour := 6.5
var _game_prev_area_id := ""
var _game_prev_area_data: Dictionary = {}
var _eco_prev: Dictionary = {}


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


func _read_area_json(area_id: String) -> Dictionary:
	return _read_json(AREAS_DIR.path_join(area_id + ".json"))


func _species_by_id() -> Dictionary:
	var out: Dictionary = {}
	for raw in (_read_json(SPECIES_PATH) as Dictionary).get("species", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sp := raw as Dictionary
		out[str(sp.get("id", ""))] = sp
	return out


func _snapshot_clock_game(eco: Node, clk: Node, g: Node) -> void:
	if clk != null:
		_clk_prev_season = str(clk.season_id)
		_clk_prev_day = int(clk.day)
		_clk_prev_hour = float(clk.hour)
	if g != null:
		_game_prev_area_id = str(g.get("current_area_id"))
		var data: Variant = g.get("current_area_data")
		_game_prev_area_data = (data as Dictionary).duplicate(true) if data is Dictionary else {}
	if eco != null and eco.has_method("to_dict"):
		var blob: Variant = eco.call("to_dict")
		_eco_prev = blob as Dictionary if blob is Dictionary else {}
	else:
		_eco_prev = {}


func _restore_clock_game(eco: Node, clk: Node, g: Node) -> void:
	if clk != null:
		clk.season_id = _clk_prev_season
		clk.day = _clk_prev_day
		clk.hour = _clk_prev_hour
	if g != null:
		# Restore the fields directly; load_area would also mutate SceneLook/Ecology.
		g.set("current_area_id", _game_prev_area_id)
		g.set("current_area_data", _game_prev_area_data)
	if eco != null:
		if not _eco_prev.is_empty() and eco.has_method("from_dict"):
			eco.call("from_dict", _eco_prev)
		elif eco.has_method("reset"):
			eco.call("reset")


# Seasons with any positive bite weight, in seasons.json order.
func _positive_seasons(sp: Dictionary) -> Array:
	var out: Array = []
	var season_map: Dictionary = (sp.get("bite", {}) as Dictionary).get("season", {})
	for s in SEASON_ORDER:
		var a: Variant = season_map.get(s, null)
		if a is Array:
			for v in a:
				if float(v) > 0.0:
					out.append(s)
					break
	return out


func _expected_area_id(sp_id: String) -> String:
	return "stream2" if str(NEW_SPECIES[sp_id]["area_id"]) == "stream" else "circumference_pond"


func _other_area_id(sp_id: String) -> String:
	return "circumference_pond" if str(NEW_SPECIES[sp_id]["area_id"]) == "stream" else "stream2"


func _stock_ids(area_file: String) -> Dictionary:
	var st: Variant = _read_area_json(area_file).get("species_stock", {})
	return st as Dictionary if st is Dictionary else {}


# --- DATA --------------------------------------------------------------------

# Every new species record carries the exact roster fields, legacy fields and
# a loadable 160x80 sprite.
func test_data_species_records_exact(t) -> void:
	# Exactly 39 species, every id unique: the 12 existing + the 20 new ones + Pond Shiner (doc 2026-12-16) + the five zone-new species + the Gogi trophy (doc 2026-12-25).
	var all_list: Array = (_read_json(SPECIES_PATH) as Dictionary).get("species", [])
	t.assert_true(all_list.size() == 39, "species.json must contain exactly 39 species, got %d" % all_list.size())
	var seen_ids := {}
	for raw in all_list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sid := str((raw as Dictionary).get("id", ""))
		t.assert_true(not seen_ids.has(sid), "species.json has duplicate id %s" % sid)
		seen_ids[sid] = true
	var by_id := _species_by_id()
	for sp_id in NEW_SPECIES.keys():
		t.assert_true(seen_ids.has(sp_id), "species.json missing new species %s" % sp_id)
		var exp: Dictionary = NEW_SPECIES[sp_id]
		t.assert_true(by_id.has(sp_id), "species.json missing new species %s" % sp_id)
		if not by_id.has(sp_id):
			continue
		var sp: Dictionary = by_id[sp_id]
		t.assert_eq(str(sp.get("name", "")), str(exp["name"]), "%s name" % sp_id)
		t.assert_eq(int(sp.get("tier", -1)), int(exp["tier"]), "%s tier" % sp_id)
		t.assert_near(float(sp.get("min_cm", -1.0)), float(exp["min_cm"]), 0.001, "%s min_cm" % sp_id)
		t.assert_near(float(sp.get("max_cm", -1.0)), float(exp["max_cm"]), 0.001, "%s max_cm" % sp_id)
		t.assert_eq(str(sp.get("area_id", "")), str(exp["area_id"]), "%s area_id" % sp_id)
		t.assert_eq(bool(sp.get("trophy", true)), false, "%s trophy must be false" % sp_id)
		var flies: Variant = sp.get("preferred_flies", null)
		t.assert_true(flies is Array, "%s preferred_flies must be an array" % sp_id)
		if flies is Array:
			t.assert_eq((flies as Array), exp["flies"], "%s preferred_flies exact list" % sp_id)
		var seasons: Variant = sp.get("seasons", null)
		t.assert_true(seasons is Array, "%s seasons must be an array" % sp_id)
		if seasons is Array:
			t.assert_eq((seasons as Array), _positive_seasons(sp),
					"%s seasons = seasons with any bite value > 0" % sp_id)
		var hours: Variant = sp.get("active_hours", null)
		t.assert_true(hours is Array and (hours as Array).size() == 2,
				"%s active_hours must be a 2-array" % sp_id)
		if hours is Array and (hours as Array).size() == 2:
			t.assert_near(float((hours as Array)[0]), 0.0, 0.001, "%s active_hours[0]" % sp_id)
			t.assert_near(float((hours as Array)[1]), 24.0, 0.001, "%s active_hours[1]" % sp_id)
		var want_sprite := "res://game/assets/fish/%s.png" % sp_id
		t.assert_eq(str(sp.get("sprite", "")), want_sprite, "%s sprite path" % sp_id)
		t.assert_true(ResourceLoader.exists(want_sprite), "%s sprite resource missing: %s" % [sp_id, want_sprite])
		var tex: Texture2D = load(want_sprite) as Texture2D if ResourceLoader.exists(want_sprite) else null
		t.assert_true(tex != null, "%s sprite failed to load as Texture2D" % sp_id)
		if tex != null:
			t.assert_eq(tex.get_width(), 160, "%s sprite width" % sp_id)
			t.assert_eq(tex.get_height(), 80, "%s sprite height" % sp_id)


# Each new species' bite block: spring/autumn arrays, five time keys and the
# listed weather multipliers match the roster table (tol 0.001).
func test_data_bite_tables_exact(t) -> void:
	var by_id := _species_by_id()
	for sp_id in NEW_SPECIES.keys():
		var exp: Dictionary = NEW_SPECIES[sp_id]
		t.assert_true(by_id.has(sp_id), "species.json missing new species %s" % sp_id)
		if not by_id.has(sp_id):
			continue
		var bite: Variant = (by_id[sp_id] as Dictionary).get("bite", null)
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
				t.assert_true(ok, "%s bite.season.%s must be an array of 3 numbers" % [sp_id, season_key])
				if ok:
					for i in 3:
						t.assert_near(float((arr as Array)[i]), float(exp[season_key][i]), 0.001,
								"%s bite.season.%s[%d]" % [sp_id, season_key, i])
		var times: Variant = bite_dict.get("time", null)
		t.assert_true(times is Dictionary, "%s bite.time must be a dict" % sp_id)
		if times is Dictionary:
			for i in TIME_KEYS.size():
				var key: String = TIME_KEYS[i]
				t.assert_true((times as Dictionary).has(key), "%s bite.time missing %s" % [sp_id, key])
				if (times as Dictionary).has(key):
					t.assert_near(float((times as Dictionary)[key]), float(exp["time"][i]), 0.001,
							"%s bite.time.%s" % [sp_id, key])
		var weather: Variant = bite_dict.get("weather", null)
		t.assert_true(weather is Dictionary, "%s bite.weather must be a dict" % sp_id)
		if weather is Dictionary:
			var exp_weather: Dictionary = exp["weather"]
			t.assert_eq((weather as Dictionary).keys().size(), exp_weather.keys().size(),
					"%s bite.weather key count (only the listed deviations)" % sp_id)
			for wk in exp_weather.keys():
				t.assert_true((weather as Dictionary).has(wk),
						"%s bite.weather missing %s" % [sp_id, wk])
				if (weather as Dictionary).has(wk):
					t.assert_near(float((weather as Dictionary)[wk]), float(exp_weather[wk]), 0.001,
							"%s bite.weather.%s" % [sp_id, wk])


# stream2 gains the 10 stream ids + circumference_pond the 10 pond ids at the
# table's stock (tol 0.001); the 6+4 existing stock values are unchanged;
# trophies stay out of species_stock; species_caps stays untouched.
func test_data_area_species_stock(t) -> void:
	for area_file in ["stream2", "circumference_pond"]:
		var st: Variant = _read_area_json(area_file).get("species_stock", null)
		t.assert_true(st is Dictionary, "%s needs a species_stock object" % area_file)
		if not (st is Dictionary):
			continue
		var st_dict := st as Dictionary
		var expected: Dictionary = STREAM_STOCK_KEEP if area_file == "stream2" else POND_STOCK_KEEP
		var new_ids: Array = NEW_STREAM_IDS if area_file == "stream2" else NEW_POND_IDS
		for sp_id in new_ids:
			t.assert_true(st_dict.has(sp_id), "%s species_stock missing new species %s" % [area_file, sp_id])
			if st_dict.has(sp_id):
				t.assert_near(float(st_dict[sp_id]), float(NEW_SPECIES[sp_id]["stock"]), 0.001,
						"%s species_stock[%s] roster stock" % [area_file, sp_id])
		for sp_id in expected.keys():
			t.assert_true(st_dict.has(sp_id), "%s species_stock lost existing %s" % [area_file, sp_id])
			if st_dict.has(sp_id):
				t.assert_near(float(st_dict[sp_id]), float(expected[sp_id]), 0.001,
						"%s species_stock[%s] existing value unchanged" % [area_file, sp_id])
		# The pond allows exactly one extra id, fish_shiner_t1 (Pond Shiner, doc 2026-12-16); stream unchanged.
		var extra_pond := 1 if area_file == "circumference_pond" else 0
		t.assert_eq(st_dict.size(), expected.size() + new_ids.size() + extra_pond,
				"%s species_stock size (existing %d + new %d + %d extra, trophies excluded)" % [area_file, expected.size(), new_ids.size(), extra_pond])
		for trophy in TROPHY_IDS:
			t.assert_true(not st_dict.has(trophy), "%s species_stock must not carry trophy %s" % [area_file, trophy])
		var caps: Variant = _read_area_json(area_file).get("species_caps", null)
		t.assert_true(caps is Dictionary, "%s species_caps must be a dict" % area_file)
		if caps is Dictionary:
			var want_caps: Dictionary = STREAM_CAPS if area_file == "stream2" else POND_CAPS
			var caps_dict := caps as Dictionary
			var got_keys: Array = caps_dict.keys()
			var want_keys: Array = want_caps.keys()
			got_keys.sort()
			want_keys.sort()
			t.assert_eq(got_keys, want_keys,
					"%s species_caps exact key set (no added/removed entries)" % area_file)
			for ck in want_caps.keys():
				t.assert_true(caps_dict.has(ck), "%s species_caps missing %s" % [area_file, ck])
				if caps_dict.has(ck):
					t.assert_eq(int(caps_dict[ck]), int(want_caps[ck]),
							"%s species_caps[%s] pinned value" % [area_file, ck])


# --- PLAY --------------------------------------------------------------------

# bite_weight (real Fishing API) is > 0 for at least one (season, day, hour)
# combination in the species' own area and 0 in the other area, across the
# whole spring/autumn x day 1..14 x hour 0..23 sweep.
func test_play_bite_weight_positive_in_own_area_only(t) -> void:
	var eco := _autoload("Ecology")
	var fsh := _autoload("Fishing")
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	t.assert_true(eco != null and fsh != null and g != null and clk != null,
			"Ecology/Fishing/Game/Clock autoloads missing")
	if eco == null or fsh == null or g == null or clk == null:
		return
	t.assert_true(fsh.has_method("bite_weight"),
			"Fishing.bite_weight(area, species, season, day_in_season, hour, weather) must exist")
	if not fsh.has_method("bite_weight"):
		return
	_snapshot_clock_game(eco, clk, g)
	eco.call("reset")
	for sp_id in NEW_SPECIES.keys():
		var own := _expected_area_id(sp_id)
		var other := _other_area_id(sp_id)
		var best_own := 0.0
		var worst_other := 0.0
		for season in ["spring", "autumn"]:
			for day in range(1, 15):
				for hour in range(0, 24):
					var w_own := float(fsh.call("bite_weight", own, sp_id, season, float(day), float(hour)))
					var w_other := float(fsh.call("bite_weight", other, sp_id, season, float(day), float(hour)))
					best_own = maxf(best_own, w_own)
					worst_other = maxf(worst_other, w_other)
		t.assert_true(best_own > 0.0,
				"%s must bite (> 0) somewhere in its own area %s" % [sp_id, own])
		t.assert_near(worst_other, 0.0, 0.0001, "%s must not bite in the other area %s" % [sp_id, other])
	_restore_clock_game(eco, clk, g)


# Over a seeded sweep (both seasons, days 3/8/12, hours 5/8/12/18/22, 200
# _pick_natural_species calls per combination), every new species of the area
# is picked at least once and no species from the other water is ever picked.
func _sweep_area(t, fsh: Node, g: Node, clk: Node, area_file: String, new_ids: Array, other_stock: Dictionary) -> void:
	var other_file := "circumference_pond" if area_file == "stream2" else "stream2"
	var other_trophy := str((_read_area_json(other_file).get("trophy", {}) as Dictionary).get("species_id", ""))
	var picks := 0
	var seen := {}
	var roll := 0
	for season in ["spring", "autumn"]:
		for day in [3, 8, 12]:
			for hour in [5.0, 8.0, 12.0, 18.0, 22.0]:
				clk.season_id = season
				clk.day = day
				clk.hour = hour
				for i in range(200):
					fsh.call("reset")
					fsh.set_seed(roll)
					roll += 1
					var sp_id := str(fsh.call("_pick_natural_species", area_file))
					picks += 1
					seen[sp_id] = true
					t.assert_true(other_stock.has(sp_id) == false,
							"%s sweep picked %s from the other water" % [area_file, sp_id])
					# The other water's trophy is not in species_stock either, so it
					# needs its own exclusion check.
					t.assert_true(sp_id != other_trophy,
							"%s sweep picked the other water's trophy %s" % [area_file, sp_id])
	t.assert_true(picks > 0, "pick sweep must have run")
	for sp_id in new_ids:
		t.assert_true(seen.has(sp_id), "%s sweep in %s never picked new species %s" % [area_file, area_file, sp_id])


func test_play_pick_sweep_stream_picks_only_stream_species(t) -> void:
	var eco := _autoload("Ecology")
	var fsh := _autoload("Fishing")
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	t.assert_true(eco != null and fsh != null and g != null and clk != null,
			"Ecology/Fishing/Game/Clock autoloads missing")
	if eco == null or fsh == null or g == null or clk == null:
		return
	t.assert_true(g.has_method("load_area") and fsh.has_method("_pick_natural_species"),
			"Game.load_area / Fishing._pick_natural_species must exist")
	if not (g.has_method("load_area") and fsh.has_method("_pick_natural_species")):
		return
	_snapshot_clock_game(eco, clk, g)
	g.call("load_area", "stream2")
	eco.call("reset")
	_sweep_area(t, fsh, g, clk, "stream2", NEW_STREAM_IDS, _stock_ids("circumference_pond"))
	_restore_clock_game(eco, clk, g)


func test_play_pick_sweep_pond_picks_only_pond_species(t) -> void:
	var eco := _autoload("Ecology")
	var fsh := _autoload("Fishing")
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	t.assert_true(eco != null and fsh != null and g != null and clk != null,
			"Ecology/Fishing/Game/Clock autoloads missing")
	if eco == null or fsh == null or g == null or clk == null:
		return
	t.assert_true(g.has_method("load_area") and fsh.has_method("_pick_natural_species"),
			"Game.load_area / Fishing._pick_natural_species must exist")
	if not (g.has_method("load_area") and fsh.has_method("_pick_natural_species")):
		return
	_snapshot_clock_game(eco, clk, g)
	g.call("load_area", "circumference_pond")
	eco.call("reset")
	_sweep_area(t, fsh, g, clk, "circumference_pond", NEW_POND_IDS, _stock_ids("stream2"))
	_restore_clock_game(eco, clk, g)


# --- NPC TRUTH ----------------------------------------------------------------

func _joined_facts(sheet: Dictionary) -> String:
	var parts: Array[String] = []
	for f in sheet.get("facts", []):
		parts.append(str(f))
	return "\n".join(parts)


func _fish_line(joined: String, area_name: String) -> String:
	var prefix := "Fish in " + area_name + ":"
	var i := joined.find(prefix)
	if i < 0:
		return ""
	var end := joined.find("\n", i)
	return joined.substr(i, (joined.length() - i) if end < 0 else (end - i))


# Trophy species name resolved from the area JSON's own trophy record (never
# hard-coded), so both prose and structured checks follow the data.
func _trophy_name(area_file: String, by_id: Dictionary) -> String:
	var trophy: Dictionary = _read_area_json(area_file).get("trophy", {})
	return str((by_id.get(str(trophy.get("species_id", "")), {}) as Dictionary).get("name", ""))


# Shared checks for one water: the prose "Fish in <name>:" line AND the
# structured sheet["areas"] entry both list every species_stock name plus the
# area's trophy, and never a species or the trophy of the other water.
func _check_area_sheet(t, sheet: Dictionary, area_file: String, other_file: String, by_id: Dictionary) -> void:
	var area_name := str(_read_area_json(area_file).get("name", area_file))
	var joined := _joined_facts(sheet)
	var line := _fish_line(joined, area_name)
	t.assert_true(line != "", "sheet must carry a 'Fish in %s:' fact" % area_name)
	var stock := _stock_ids(area_file)
	var trophy_name := _trophy_name(area_file, by_id)
	t.assert_true(trophy_name != "", "%s trophy must resolve to a species name" % area_file)
	var other_trophy := _trophy_name(other_file, by_id)
	# Prose line.
	for sp_id in stock.keys():
		var name := str((by_id.get(sp_id, {}) as Dictionary).get("name", ""))
		t.assert_true(name != "" and line.find(name) >= 0,
				"%s sheet must name stock species '%s' (%s)" % [area_file, name, sp_id])
	if trophy_name != "" and line != "":
		t.assert_true(line.find(trophy_name) >= 0,
				"%s sheet must name its trophy '%s' in the fish listing" % [area_file, trophy_name])
	for other_id in _stock_ids(other_file).keys():
		var other_name := str((by_id.get(other_id, {}) as Dictionary).get("name", ""))
		if other_name != "" and line != "":
			t.assert_true(line.find(other_name) < 0,
					"%s sheet must not list %s species '%s'" % [area_file, other_file, other_name])
	if other_trophy != "" and line != "":
		t.assert_true(line.find(other_trophy) < 0,
				"%s sheet must not list the %s trophy '%s'" % [area_file, other_file, other_trophy])
	# Structured areas entry: the same migration (species_stock + trophy) must
	# reach sheet["areas"][i].species, not just the prose fact.
	var entry: Dictionary = {}
	for raw in sheet.get("areas", []):
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("id", "")) == area_file:
			entry = raw as Dictionary
	t.assert_true(not entry.is_empty(), "sheet.areas must carry an entry for %s" % area_file)
	if entry.is_empty():
		return
	var sp_list: Variant = entry.get("species", null)
	t.assert_true(sp_list is Array, "sheet.areas[%s].species must be an array" % area_file)
	if not (sp_list is Array):
		return
	for sp_id in stock.keys():
		var list_name := str((by_id.get(sp_id, {}) as Dictionary).get("name", ""))
		t.assert_true(list_name != "" and (sp_list as Array).has(list_name),
				"sheet.areas[%s].species must include stock species '%s' (%s)" % [area_file, list_name, sp_id])
	if trophy_name != "":
		t.assert_true((sp_list as Array).has(trophy_name),
				"sheet.areas[%s].species must include the trophy '%s'" % [area_file, trophy_name])
	for other_id in _stock_ids(other_file).keys():
		var other_name := str((by_id.get(other_id, {}) as Dictionary).get("name", ""))
		if other_name != "":
			t.assert_true(not (sp_list as Array).has(other_name),
					"sheet.areas[%s].species must not include %s species '%s'" % [area_file, other_file, other_name])
	if other_trophy != "":
		t.assert_true(not (sp_list as Array).has(other_trophy),
				"sheet.areas[%s].species must not include the %s trophy '%s'" % [area_file, other_file, other_trophy])


# The sheet built for stream2 lists EVERY stream2 species_stock species (the
# 10 new stream names + sakuramasu + the other existing stream fish) plus its
# trophy, in both the prose line and the structured areas entry; it never
# lists a species or the trophy from the other water.
func test_npc_stream_sheet_lists_every_stream_stock_species(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var sheet: Dictionary = fs.call("build", "old_ranger", "free")
	_check_area_sheet(t, sheet, "stream2", "circumference_pond", _species_by_id())


# The sheet built for the pond lists EVERY circumference_pond species_stock
# species (the 10 new pond names + the existing pond fish) plus the koi
# trophy, in both the prose line and the structured areas entry; it never
# lists a species or the trophy from the other water.
func test_npc_pond_sheet_lists_every_pond_stock_species(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var sheet: Dictionary = fs.call("build", "old_ranger", "free")
	_check_area_sheet(t, sheet, "circumference_pond", "stream2", _species_by_id())