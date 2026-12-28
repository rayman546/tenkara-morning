extends RefCounted
# Species 33: Pond Shiner (fish_shiner_t1). Failing test for the 33rd species
# record in data/species.json, pond stock 0.50, bite through play, the pond
# NPC fact sheet and the still + Gemini swim art. Source of truth:
# docs/design/2026-12-16-pond-shiner-33.md.
# Everything is reached dynamically (FileAccess / has_method + call) so a
# missing species, method or field is a FAIL line, never a SCRIPT ERROR.
# No await anywhere. Clock/Game/Ecology state is saved and restored the way
# tests/test_fish_roster_32.gd does; helper patterns copied from it.

const AREAS_DIR := "res://data/areas"
const SPECIES_PATH := "res://data/species.json"
const SPRITE_PATH := "res://game/assets/fish/fish_shiner_t1.png"
const TIME_KEYS := ["dawn", "morning", "midday", "evening", "night"]

# Every value from the doc table ("Species 33: Pond Shiner").
const SP_ID := "fish_shiner_t1"
const EXP_NAME := "Pond Shiner"
const EXP_TIER := 1
const EXP_MIN_CM := 8.0
const EXP_MAX_CM := 20.0
const EXP_AREA := "pond"
const EXP_STOCK := 0.50
const EXP_SPRING := [0.6, 0.9, 1.0]
const EXP_AUTUMN := [1.0, 0.9, 0.6]
const EXP_TIME := [0.6, 0.7, 0.5, 1.0, 0.2]
const EXP_WEATHER := {"overcast": 1.1}
const EXP_FLIES := ["dry", "kebari"]
const EXP_SEASONS := ["spring", "summer", "autumn"]
const EXP_ACTIVE_HOURS := [0.0, 24.0]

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


func _stock_ids(area_file: String) -> Dictionary:
	var st: Variant = _read_area_json(area_file).get("species_stock", {})
	return st as Dictionary if st is Dictionary else {}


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


# --- DATA --------------------------------------------------------------------

# data/species.json carries the fish_shiner_t1 record with every field from
# the doc table (tol 0.001 for floats, exact lists for arrays).
func test_data_species_record_matches_doc_table(t) -> void:
	var by_id := _species_by_id()
	t.assert_true(by_id.has(SP_ID), "species.json missing fish_shiner_t1 (Pond Shiner)")
	if not by_id.has(SP_ID):
		return
	var sp: Dictionary = by_id[SP_ID]
	t.assert_eq(str(sp.get("name", "")), EXP_NAME, "fish_shiner_t1 name")
	t.assert_eq(int(sp.get("tier", -1)), EXP_TIER, "fish_shiner_t1 tier")
	t.assert_near(float(sp.get("min_cm", -1.0)), EXP_MIN_CM, 0.001, "fish_shiner_t1 min_cm")
	t.assert_near(float(sp.get("max_cm", -1.0)), EXP_MAX_CM, 0.001, "fish_shiner_t1 max_cm")
	t.assert_eq(str(sp.get("area_id", "")), EXP_AREA, "fish_shiner_t1 area_id")
	t.assert_eq(bool(sp.get("trophy", true)), false, "fish_shiner_t1 trophy must be false")
	var flies: Variant = sp.get("preferred_flies", null)
	t.assert_true(flies is Array, "fish_shiner_t1 preferred_flies must be an array")
	if flies is Array:
		t.assert_eq(flies as Array, EXP_FLIES, "fish_shiner_t1 preferred_flies exact list")
	var seasons: Variant = sp.get("seasons", null)
	t.assert_true(seasons is Array, "fish_shiner_t1 seasons must be an array")
	if seasons is Array:
		t.assert_eq(seasons as Array, EXP_SEASONS, "fish_shiner_t1 seasons exact list")
	var hours: Variant = sp.get("active_hours", null)
	t.assert_true(hours is Array and (hours as Array).size() == 2,
			"fish_shiner_t1 active_hours must be a 2-array")
	if hours is Array and (hours as Array).size() == 2:
		t.assert_near(float((hours as Array)[0]), EXP_ACTIVE_HOURS[0], 0.001, "fish_shiner_t1 active_hours[0]")
		t.assert_near(float((hours as Array)[1]), EXP_ACTIVE_HOURS[1], 0.001, "fish_shiner_t1 active_hours[1]")
	t.assert_eq(str(sp.get("sprite", "")), SPRITE_PATH, "fish_shiner_t1 sprite path")


# The bite block: season spring/autumn arrays, the five time keys and the
# overcast weather multiplier match the doc table (tol 0.001, weather only
# carries the listed deviation).
func test_data_bite_tables_exact(t) -> void:
	var by_id := _species_by_id()
	t.assert_true(by_id.has(SP_ID), "species.json missing fish_shiner_t1")
	if not by_id.has(SP_ID):
		return
	var bite: Variant = (by_id[SP_ID] as Dictionary).get("bite", null)
	t.assert_true(bite is Dictionary, "fish_shiner_t1 needs a bite block")
	if not (bite is Dictionary):
		return
	var bite_dict := bite as Dictionary
	var seasons: Variant = bite_dict.get("season", null)
	t.assert_true(seasons is Dictionary, "fish_shiner_t1 bite.season must be a dict")
	if seasons is Dictionary:
		for season_key in ["spring", "autumn"]:
			var arr: Variant = (seasons as Dictionary).get(season_key, null)
			var ok := arr is Array and (arr as Array).size() == 3
			t.assert_true(ok, "fish_shiner_t1 bite.season.%s must be an array of 3 numbers" % season_key)
			if ok:
				var exp_arr: Array = EXP_SPRING if season_key == "spring" else EXP_AUTUMN
				for i in 3:
					t.assert_near(float((arr as Array)[i]), float(exp_arr[i]), 0.001,
							"fish_shiner_t1 bite.season.%s[%d]" % [season_key, i])
	var times: Variant = bite_dict.get("time", null)
	t.assert_true(times is Dictionary, "fish_shiner_t1 bite.time must be a dict")
	if times is Dictionary:
		for i in TIME_KEYS.size():
			var key: String = TIME_KEYS[i]
			t.assert_true((times as Dictionary).has(key), "fish_shiner_t1 bite.time missing %s" % key)
			if (times as Dictionary).has(key):
				t.assert_near(float((times as Dictionary)[key]), float(EXP_TIME[i]), 0.001,
						"fish_shiner_t1 bite.time.%s" % key)
	var weather: Variant = bite_dict.get("weather", null)
	t.assert_true(weather is Dictionary, "fish_shiner_t1 bite.weather must be a dict")
	if weather is Dictionary:
		t.assert_eq((weather as Dictionary).keys().size(), EXP_WEATHER.keys().size(),
				"fish_shiner_t1 bite.weather key count (only the listed deviations)")
		for wk in EXP_WEATHER.keys():
			t.assert_true((weather as Dictionary).has(wk), "fish_shiner_t1 bite.weather missing %s" % wk)
			if (weather as Dictionary).has(wk):
				t.assert_near(float((weather as Dictionary)[wk]), float(EXP_WEATHER[wk]), 0.001,
						"fish_shiner_t1 bite.weather.%s" % wk)


# circumference_pond gains fish_shiner_t1 at stock 0.50; stream2 does not gain
# it; species_caps in both waters stay untouched (no fish_shiner_t1 entry).
func test_data_area_stock_and_caps(t) -> void:
	var pond := _stock_ids("circumference_pond")
	t.assert_true(pond.has(SP_ID), "circumference_pond species_stock missing fish_shiner_t1")
	if pond.has(SP_ID):
		t.assert_near(float(pond[SP_ID]), EXP_STOCK, 0.001, "circumference_pond species_stock[fish_shiner_t1]")
	var stream := _stock_ids("stream2")
	t.assert_true(not stream.has(SP_ID), "stream2 species_stock must not carry fish_shiner_t1")
	for area_file in ["stream2", "circumference_pond"]:
		var caps: Variant = _read_area_json(area_file).get("species_caps", null)
		t.assert_true(caps is Dictionary, "%s species_caps must be a dict" % area_file)
		if caps is Dictionary:
			t.assert_true(not (caps as Dictionary).has(SP_ID),
					"%s species_caps must stay untouched (no fish_shiner_t1 entry)" % area_file)


# --- PLAY --------------------------------------------------------------------

# Fishing.bite_weight > 0 for some (season, day, hour) in circumference_pond
# and 0 everywhere in stream2, across the whole spring/autumn x day 1..14 x
# hour 0..23 sweep.
func test_play_bite_weight_positive_in_pond_only(t) -> void:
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
	var best_pond := 0.0
	var worst_stream := 0.0
	for season in ["spring", "autumn"]:
		for day in range(1, 15):
			for hour in range(0, 24):
				var w_pond := float(fsh.call("bite_weight", "circumference_pond", SP_ID, season, float(day), float(hour)))
				var w_stream := float(fsh.call("bite_weight", "stream2", SP_ID, season, float(day), float(hour)))
				best_pond = maxf(best_pond, w_pond)
				worst_stream = maxf(worst_stream, w_stream)
	t.assert_true(best_pond > 0.0, "fish_shiner_t1 must bite (> 0) somewhere in circumference_pond")
	t.assert_near(worst_stream, 0.0, 0.0001, "fish_shiner_t1 must not bite in stream2")
	_restore_clock_game(eco, clk, g)


# The same seeded sweep test_fish_roster_32 uses (both seasons, days 3/8/12,
# hours 5/8/12/18/22, 200 picks per combination): the pond picks
# fish_shiner_t1 at least once and stream2 never does.
func _pick_sweep(fsh: Node, clk: Node, area_file: String) -> bool:
	var seen_shiner := false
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
					if str(fsh.call("_pick_natural_species", area_file)) == SP_ID:
						seen_shiner = true
	return seen_shiner


func test_play_pick_sweep_pond_picks_shiner(t) -> void:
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
	t.assert_true(_pick_sweep(fsh, clk, "circumference_pond"),
			"circumference_pond pick sweep never picked fish_shiner_t1")
	_restore_clock_game(eco, clk, g)


func test_play_pick_sweep_stream_never_picks_shiner(t) -> void:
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
	t.assert_true(not _pick_sweep(fsh, clk, "stream2"),
			"stream2 pick sweep must never pick fish_shiner_t1 (pond species)")
	_restore_clock_game(eco, clk, g)


# --- NPC TRUTH ----------------------------------------------------------------

func _joined_facts(sheet: Dictionary) -> String:
	var parts: Array[String] = []
	for f in sheet.get("facts", []):
		parts.append(str(f))
	return "\n".join(parts)


# The FactSheet for the pond (the "Fish in Circumference Pond:" prose line and
# the structured areas entry) names 'Pond Shiner'; the stream2 sheet does not
# list it in either water's own listing.
func test_npc_pond_sheet_lists_shiner_stream_does_not(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null and fs.has_method("build"), "FactSheet.build must exist")
	if fs == null or not fs.has_method("build"):
		return
	var sheet: Dictionary = fs.call("build", "old_ranger", "free")
	var joined := _joined_facts(sheet)
	var pond_line := ""
	var stream_line := ""
	for prefix in ["Fish in Circumference Pond:", "Fish in Cedar Brook (upper):"]:
		var i := joined.find(prefix)
		if i >= 0:
			var end := joined.find("\n", i)
			var line := joined.substr(i, (joined.length() - i) if end < 0 else (end - i))
			if prefix.begins_with("Fish in Circumference"):
				pond_line = line
			else:
				stream_line = line
	t.assert_true(pond_line != "", "sheet must carry a 'Fish in Circumference Pond:' fact")
	if pond_line != "":
		t.assert_true(pond_line.find(EXP_NAME) >= 0,
				"pond sheet fish listing must name '%s'" % EXP_NAME)
	if stream_line != "":
		t.assert_true(stream_line.find(EXP_NAME) < 0,
				"stream2 sheet fish listing must not name '%s'" % EXP_NAME)
	var entry: Dictionary = {}
	for raw in sheet.get("areas", []):
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("id", "")) == "circumference_pond":
			entry = raw as Dictionary
	t.assert_true(not entry.is_empty(), "sheet.areas must carry an entry for circumference_pond")
	if not entry.is_empty():
		var sp_list: Variant = entry.get("species", null)
		t.assert_true(sp_list is Array, "sheet.areas[circumference_pond].species must be an array")
		if sp_list is Array:
			t.assert_true((sp_list as Array).has(EXP_NAME),
					"sheet.areas[circumference_pond].species must include '%s'" % EXP_NAME)


# --- ART -----------------------------------------------------------------------

# The still loads as a 160x80 texture at the doc's path, and
# Game.get_species_swim("fish_shiner_t1") returns swim data with 176x104
# frames and 24 frames (same API contract as tests/test_fish_swim_anim.gd).
func test_art_still_and_swim(t) -> void:
	t.assert_true(ResourceLoader.exists(SPRITE_PATH), "still sprite missing: %s" % SPRITE_PATH)
	if ResourceLoader.exists(SPRITE_PATH):
		var tex: Texture2D = load(SPRITE_PATH) as Texture2D
		t.assert_true(tex != null, "fish_shiner_t1 sprite failed to load as Texture2D")
		if tex != null:
			t.assert_eq(tex.get_width(), 160, "fish_shiner_t1 sprite width")
			t.assert_eq(tex.get_height(), 80, "fish_shiner_t1 sprite height")
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	t.assert_true(g.has_method("get_species_swim"), "Game.get_species_swim(species_id) is missing")
	if not g.has_method("get_species_swim"):
		return
	var swim: Variant = g.call("get_species_swim", SP_ID)
	t.assert_true(swim is Dictionary and not (swim as Dictionary).is_empty(),
			"fish_shiner_t1 must have swim data (176x104 x 24 frames)")
	if not (swim is Dictionary):
		return
	var frames_raw: Variant = (swim as Dictionary).get("frames", null)
	t.assert_true(frames_raw is Array, "fish_shiner_t1 swim data needs an Array of frames")
	if not (frames_raw is Array):
		return
	var frames: Array = frames_raw
	t.assert_eq(frames.size(), 24, "fish_shiner_t1 swim frame count")
	for i in frames.size():
		var f: Variant = frames[i]
		t.assert_true(f is Texture2D, "fish_shiner_t1 swim frame %d is not a Texture2D" % i)
		if f is Texture2D:
			t.assert_eq((f as Texture2D).get_width(), 176, "fish_shiner_t1 swim frame %d width" % i)
			t.assert_eq((f as Texture2D).get_height(), 104, "fish_shiner_t1 swim frame %d height" % i)