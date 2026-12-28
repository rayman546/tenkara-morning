extends RefCounted
# Zone ecology (docs/design/2026-12-25-zone-ecology.md): cascade_steps,
# reed_marsh and terraced_pool each carry their own ecology id, species_stock,
# species_caps and hatches instead of borrowing the pond's. Test-first: red
# until the zone data lands. Helper and save-restore patterns follow
# tests/test_living_world_stock.gd. Covers the existing species plus the five
# zone-new species and the trophies with installed art (Gogi included).

const AREAS_DIR := "res://data/areas"
const ZONES := ["cascade_steps", "reed_marsh", "terraced_pool"]
const SEASON_ORDER := ["spring", "summer", "autumn", "winter"]
# Starting stock per the spec table (existing species only).
const ZONE_STOCK := {
	"cascade_steps": {
		"fish_kajika_t1": 0.60,
		"fish_iwana_t1": 0.55,
		"fish_yamame_t2": 0.50,
		"fish_amago_t2": 0.45,
		"fish_brown_trout_t3": 0.25,
		"fish_sakuramasu_t4": 0.20,
		"fish_ito_t4": 0.08,
	},
	"reed_marsh": {
		"fish_medaka_t1": 0.60,
		"fish_crucian_t1": 0.60,
		"fish_dojo_t1": 0.50,
		"fish_largemouth_bass_t3": 0.30,
		"fish_tench_t3": 0.25,
		"fish_namazu_t3": 0.25,
		"fish_unagi_t3": 0.18,
		"fish_snakehead_t4": 0.15,
		"fish_gengorobuna_t2": 0.40,
	},
	"terraced_pool": {
		"fish_wakasagi_t1": 0.60,
		"fish_iwana_t1": 0.50,
		"fish_ugui_t2": 0.45,
		"fish_rainbow_trout_t3": 0.25,
		"fish_himemasu_t2": 0.40,
		"fish_brook_trout_t2": 0.35,
	},
}
# The five zone-new species and trophies with installed art (spec tables
# "New species" and "Trophies"). Gogi is a trophy: it sits in TROPHY_SPECIES.
const NEW_SPECIES := {
	"fish_gengorobuna_t2": {
		"name": "Gengorobuna", "tier": 2, "min_cm": 20.0, "max_cm": 45.0,
		"area_id": "reed_marsh", "stock": 0.40,
		"spring": [0.6, 0.9, 1.0], "autumn": [0.9, 0.8, 0.5],
		"time": [1.0, 0.9, 0.6, 0.9, 0.3],
		"weather": {"overcast": 1.2},
		"flies": ["nymph", "kebari"],
	},
	"fish_himemasu_t2": {
		"name": "Himemasu (Kokanee)", "tier": 2, "min_cm": 20.0, "max_cm": 35.0,
		"area_id": "terraced_pool", "stock": 0.40,
		"spring": [0.9, 1.0, 0.8], "autumn": [1.0, 0.9, 0.7],
		"time": [1.0, 0.8, 0.4, 0.9, 0.3],
		"weather": {"overcast": 1.2},
		"flies": ["kebari", "subsurface"],
	},
	"fish_brook_trout_t2": {
		"name": "Brook Trout", "tier": 2, "min_cm": 18.0, "max_cm": 35.0,
		"area_id": "terraced_pool", "stock": 0.35,
		"spring": [0.8, 1.0, 0.9], "autumn": [1.0, 1.0, 0.9],
		"time": [0.9, 1.0, 0.6, 1.0, 0.3],
		"weather": {"overcast": 1.1, "rain": 1.1},
		"flies": ["dry", "kebari", "nymph"],
	},
}
const TROPHY_SPECIES := {
	"fish_biwa_catfish_trophy_t4": {
		"name": "Lake Biwa Giant Catfish", "tier": 4, "min_cm": 70.0, "max_cm": 118.0,
		"area_id": "reed_marsh", "seasons": ["spring", "autumn"],
		"start_hour": 20.0, "end_hour": 24.0,
		"flies": ["nymph", "subsurface"],
	},
	"fish_kunimasu_trophy_t4": {
		"name": "Kunimasu", "tier": 4, "min_cm": 24.0, "max_cm": 36.0,
		"area_id": "terraced_pool", "seasons": ["spring"],
		"start_hour": 5.0, "end_hour": 8.0,
		"flies": ["kebari", "nymph"],
	},
	"fish_gogi_trophy_t3": {
		"name": "Gogi", "tier": 3, "min_cm": 16.0, "max_cm": 28.0,
		"area_id": "cascade_steps", "seasons": ["spring"],
		"start_hour": 17.0, "end_hour": 20.0,
		"flies": ["kebari", "dry"],
	},
}
# species_caps per zone: only the trophy, at 5.0.
const ZONE_CAPS := {
	"cascade_steps": {"fish_gogi_trophy_t3": 5.0},
	"reed_marsh": {"fish_biwa_catfish_trophy_t4": 5.0},
	"terraced_pool": {"fish_kunimasu_trophy_t4": 5.0},
}
# Hatch windows per the spec: spring morning/afternoon, autumn morning/
# afternoon, and the exact insect lists (existing insects only).
const HATCH_WINDOWS := {
	"spring": {"morning": [6.0, 12.0], "afternoon": [14.0, 20.0]},
	"autumn": {"morning": [5.5, 11.5], "afternoon": [13.0, 19.0]},
}
const ZONE_HATCHES := {
	"cascade_steps": {
		"spring_morning": ["bwo", "stonefly"],
		"spring_afternoon": ["caddis", "stonefly"],
		"autumn_morning": ["bwo", "stonefly"],
		"autumn_afternoon": ["caddis", "midge"],
	},
	"reed_marsh": {
		"spring_morning": ["damselfly", "midge"],
		"spring_afternoon": ["damselfly", "caddis"],
		"autumn_morning": ["midge", "mayfly"],
		"autumn_afternoon": ["caddis", "midge"],
	},
	"terraced_pool": {
		"spring_morning": ["midge", "mayfly"],
		"spring_afternoon": ["caddis", "mayfly"],
		"autumn_morning": ["midge", "bwo"],
		"autumn_afternoon": ["caddis", "midge"],
	},
}


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _read_area_json(area_id: String) -> Dictionary:
	var p := AREAS_DIR.path_join(area_id + ".json")
	if not FileAccess.file_exists(p):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return parsed as Dictionary if parsed is Dictionary else {}


func _hatch_entries() -> Array:
	var hd := DataLoader.load_dict("res://data/hatches.json", ["hatches"])
	return hd.get("hatches", [])


func _require_eco(t) -> Node:
	var eco := _autoload("Ecology")
	t.assert_true(eco != null, "Ecology autoload missing")
	if eco != null:
		t.assert_true(eco.has_method("stock"), "Ecology.stock(area_id, species_id) must exist")
	return eco


# --- DATA --------------------------------------------------------------------

# Each zone declares its own id as its ecology id (no more shared "pond").
func test_zone_ecology_id_is_zone_id(t) -> void:
	for zone in ZONES:
		var d := _read_area_json(zone)
		t.assert_true(not d.is_empty(), "%s.json must exist" % zone)
		t.assert_eq(str(d.get("ecology_id", "")), zone, "%s.json ecology_id must be its own zone id" % zone)
		t.assert_eq(DataLoader.ecology_id(zone), zone, "DataLoader.ecology_id(%s) must map to itself" % zone)


# species_stock equals the spec table exactly; species_caps carries only the
# zone's trophy at 5.0.
func test_zone_species_stock_matches_spec(t) -> void:
	for zone in ZONES:
		var d := _read_area_json(zone)
		if d.is_empty():
			t.assert_true(false, "%s.json must exist" % zone)
			continue
		var caps: Variant = d.get("species_caps", null)
		t.assert_true(caps is Dictionary, "%s needs a species_caps object" % zone)
		if caps is Dictionary:
			var want_caps: Dictionary = ZONE_CAPS[zone]
			t.assert_eq((caps as Dictionary).keys().size(), want_caps.keys().size(),
					"%s species_caps key count (trophy only)" % zone)
			for ck in want_caps.keys():
				t.assert_true((caps as Dictionary).has(ck), "%s species_caps missing %s" % [zone, ck])
				if (caps as Dictionary).has(ck):
					t.assert_near(float((caps as Dictionary)[ck]), float(want_caps[ck]), 0.001,
						"%s species_caps[%s] trophy cap" % [zone, ck])
		var st: Variant = d.get("species_stock", null)
		t.assert_true(st is Dictionary, "%s needs a species_stock object" % zone)
		if not (st is Dictionary):
			continue
		var st_dict := st as Dictionary
		t.assert_eq(st_dict.size(), ZONE_STOCK[zone].size(),
				"%s species_stock size (spec table, trophies excluded)" % zone)
		for sp_id in ZONE_STOCK[zone].keys():
			t.assert_true(st_dict.has(sp_id), "%s species_stock missing %s" % [zone, sp_id])
			if st_dict.has(sp_id):
				t.assert_near(float(st_dict[sp_id]), float(ZONE_STOCK[zone][sp_id]), 0.001,
						"%s species_stock[%s]" % [zone, sp_id])


# --- STOCK MATH ---------------------------------------------------------------

# After a reset each zone starts at its own spec stock (not the pond's).
func test_zones_start_at_own_stock(t) -> void:
	var eco := _require_eco(t)
	if eco == null or not eco.has_method("stock"):
		return
	eco.reset()
	for zone in ZONES:
		for sp_id in ZONE_STOCK[zone].keys():
			t.assert_near(float(eco.call("stock", zone, sp_id)), float(ZONE_STOCK[zone][sp_id]), 0.001,
					"starting stock %s/%s" % [zone, sp_id])
	# A species from one zone reads 0 in another zone (no shared stock).
	t.assert_near(float(eco.call("stock", "terraced_pool", "fish_iwana_t1")), 0.50, 0.001,
			"terraced_pool iwana starts at its own 0.50, not cascade_steps' 0.55")
	t.assert_near(float(eco.call("stock", "cascade_steps", "fish_iwana_t1")), 0.55, 0.001,
			"cascade_steps iwana starts at its own 0.55")
	eco.reset()


# keep/release in one zone moves only that zone's stock: circumference_pond,
# stream2 and the other zones stay put.
func test_keep_release_in_one_zone_leaves_others_alone(t) -> void:
	var eco := _require_eco(t)
	if eco == null or not eco.has_method("stock"):
		return
	eco.reset()
	# Release in reed_marsh: only reed_marsh's medaka moves.
	var pond_medaka := float(eco.call("stock", "circumference_pond", "fish_medaka_t1"))
	t.assert_near(pond_medaka, 0.60, 0.001, "setup: circumference_pond medaka starts at 0.60")
	eco.call("release", "reed_marsh", "fish_medaka_t1")
	t.assert_true(float(eco.call("stock", "reed_marsh", "fish_medaka_t1")) > 0.60,
			"release in reed_marsh must raise its medaka stock")
	t.assert_near(float(eco.call("stock", "circumference_pond", "fish_medaka_t1")), pond_medaka, 0.0001,
			"release in reed_marsh must not touch circumference_pond stock")
	t.assert_near(float(eco.call("stock", "cascade_steps", "fish_medaka_t1")), 0.0, 0.0001,
			"release in reed_marsh must not create stock in cascade_steps")
	t.assert_near(float(eco.call("stock", "terraced_pool", "fish_medaka_t1")), 0.0, 0.0001,
			"release in reed_marsh must not create stock in terraced_pool")
	# Keep in cascade_steps: only cascade_steps' iwana moves; stream2 and
	# terraced_pool keep their own iwana stocks.
	var stream2_iwana := float(eco.call("stock", "stream2", "fish_iwana_t1"))
	var pool_iwana := float(eco.call("stock", "terraced_pool", "fish_iwana_t1"))
	t.assert_near(stream2_iwana, 0.65, 0.001, "setup: stream2 iwana starts at 0.65")
	t.assert_near(pool_iwana, 0.50, 0.001, "setup: terraced_pool iwana starts at 0.50")
	eco.call("keep", "cascade_steps", "fish_iwana_t1")
	t.assert_true(float(eco.call("stock", "cascade_steps", "fish_iwana_t1")) < 0.55,
			"keep in cascade_steps must lower its iwana stock")
	t.assert_near(float(eco.call("stock", "stream2", "fish_iwana_t1")), stream2_iwana, 0.0001,
			"keep in cascade_steps must not touch stream2 stock")
	t.assert_near(float(eco.call("stock", "terraced_pool", "fish_iwana_t1")), pool_iwana, 0.0001,
			"keep in cascade_steps must not touch terraced_pool stock")
	# Release in terraced_pool: only terraced_pool's wakasagi moves.
	var pond_wak := float(eco.call("stock", "circumference_pond", "fish_wakasagi_t1"))
	eco.call("release", "terraced_pool", "fish_wakasagi_t1")
	t.assert_true(float(eco.call("stock", "terraced_pool", "fish_wakasagi_t1")) > 0.60,
			"release in terraced_pool must raise its wakasagi stock")
	t.assert_near(float(eco.call("stock", "circumference_pond", "fish_wakasagi_t1")), pond_wak, 0.0001,
			"release in terraced_pool must not touch circumference_pond wakasagi")
	eco.reset()


# --- HATCHES --------------------------------------------------------------------

# Each zone has its own hatch entries: the spec's morning and afternoon windows
# in spring and autumn, with the spec's insects, and Hatch.active() agrees.
func test_zone_hatch_windows_per_spec(t) -> void:
	var hatch := _autoload("Hatch")
	if hatch == null:
		t.assert_true(false, "Hatch autoload missing")
		return
	var entries := _hatch_entries()
	for zone in ZONES:
		for season in ["spring", "autumn"]:
			for part in ["morning", "afternoon"]:
				var key := "%s_%s" % [season, part]
				var win: Array = HATCH_WINDOWS[season][part]
				var expect: Array = ZONE_HATCHES[zone][key]
				var found := false
				for raw in entries:
					if typeof(raw) != TYPE_DICTIONARY:
						continue
					var h := raw as Dictionary
					if str(h.get("area_id", "")) != zone or str(h.get("season_id", "")) != season:
						continue
					if not is_equal_approx(float(h.get("start_hour", -1.0)), float(win[0])):
						continue
					if not is_equal_approx(float(h.get("end_hour", -1.0)), float(win[1])):
						continue
					var insects: Array = h.get("insects", [])
					var same := insects.size() == expect.size()
					if same:
						for ins in insects:
							if not expect.has(str(ins)):
								same = false
					if same:
						found = true
				t.assert_true(found, "%s %s %s must have hatch window %s-%s with insects %s" %
						[zone, season, part, str(win[0]), str(win[1]), str(expect)])
				if found:
					var mid := (float(win[0]) + float(win[1])) * 0.5
					var act: Array = hatch.call("active", zone, season, mid)
					t.assert_true(not act.is_empty(),
							"Hatch.active(%s, %s, %s) must be non-empty at mid-window" % [zone, season, str(mid)])
					for ins in expect:
						t.assert_true(act.has(ins),
								"Hatch.active(%s, %s, %s) must include %s" % [zone, season, str(mid), str(ins)])


# --- SAVE ------------------------------------------------------------------------

# A saved ecology state that knows only "stream" and "pond" loads without
# error; the three zones then start at their own starting stock.
func test_legacy_ecology_save_with_only_stream_and_pond_loads(t) -> void:
	var eco := _require_eco(t)
	if eco == null or not eco.has_method("stock") or not eco.has_method("from_dict"):
		return
	eco.reset()
	# Mutate first so the starting-stock assertions below prove something.
	eco.call("keep", "circumference_pond", "fish_minnow_t1")
	eco.call("keep", "stream2", "fish_iwana_t1")
	var legacy := {
		"stocks": {
			"stream": {"fish_iwana_t1": 0.40},
			"pond": {"fish_minnow_t1": 0.50},
		},
		"last_day": {},
		"present_area": "town",
	}
	eco.call("from_dict", legacy)
	# Zones the save never knew start at their own starting stock.
	for zone in ZONES:
		for sp_id in ZONE_STOCK[zone].keys():
			t.assert_near(float(eco.call("stock", zone, sp_id)), float(ZONE_STOCK[zone][sp_id]), 0.001,
					"legacy save: %s/%s starts at its own starting stock" % [zone, sp_id])
	# The saved values still overlay.
	t.assert_near(float(eco.call("stock", "stream2", "fish_iwana_t1")), 0.40, 0.001,
			"legacy save keeps the saved stream iwana stock")
	t.assert_near(float(eco.call("stock", "circumference_pond", "fish_minnow_t1")), 0.50, 0.001,
			"legacy save keeps the saved pond minnow stock")
	eco.reset()


# --- NEW SPECIES / TROPHIES -----------------------------------------------------

func _species_by_id() -> Dictionary:
	var out: Dictionary = {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/species.json"))
	if parsed is Dictionary:
		for raw in (parsed as Dictionary).get("species", []):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var sp := raw as Dictionary
			out[str(sp.get("id", ""))] = sp
	return out


# Every area JSON under data/areas that carries a species_stock, keyed by id.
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


func _all_area_stocks() -> Dictionary:
	var out: Dictionary = {}
	var dir := DirAccess.open(AREAS_DIR)
	if dir == null:
		return out
	for fname in dir.get_files():
		if not fname.ends_with(".json") or fname.ends_with("_height.json"):
			continue
		var d := _read_area_json(fname.trim_suffix(".json"))
		var st: Variant = d.get("species_stock", null)
		if st is Dictionary:
			out[fname.trim_suffix(".json")] = st
	return out


# The three regular zone-new species carry the spec record: tier, sizes,
# spring/autumn bites, five time keys, weather deviations, flies and a sprite
# that loads as a 160x80 texture.
func test_zone_new_species_records(t) -> void:
	var by_id := _species_by_id()
	for sp_id in NEW_SPECIES.keys():
		var exp: Dictionary = NEW_SPECIES[sp_id]
		t.assert_true(by_id.has(sp_id), "species.json missing %s" % sp_id)
		if not by_id.has(sp_id):
			continue
		var sp: Dictionary = by_id[sp_id]
		t.assert_eq(str(sp.get("name", "")), str(exp["name"]), "%s name" % sp_id)
		t.assert_eq(int(sp.get("tier", -1)), int(exp["tier"]), "%s tier" % sp_id)
		t.assert_near(float(sp.get("min_cm", -1.0)), float(exp["min_cm"]), 0.001, "%s min_cm" % sp_id)
		t.assert_near(float(sp.get("max_cm", -1.0)), float(exp["max_cm"]), 0.001, "%s max_cm" % sp_id)
		t.assert_eq(str(sp.get("area_id", "")), str(exp["area_id"]), "%s area_id" % sp_id)
		t.assert_eq(bool(sp.get("trophy", true)), false, "%s trophy must be false" % sp_id)
		var seasons: Variant = sp.get("seasons", null)
		t.assert_true(seasons is Array and (seasons as Array) == _positive_seasons(sp),
				"%s seasons = seasons with any bite value > 0" % sp_id)
		var hours: Variant = sp.get("active_hours", null)
		t.assert_true(hours is Array and (hours as Array).size() == 2
					and is_equal_approx(float((hours as Array)[0]), 0.0)
					and is_equal_approx(float((hours as Array)[1]), 24.0),
				"%s active_hours = [0.0, 24.0]" % sp_id)
		var flies: Variant = sp.get("preferred_flies", null)
		t.assert_true(flies is Array and (flies as Array) == exp["flies"],
				"%s preferred_flies exact list" % sp_id)
		var bite: Variant = sp.get("bite", null)
		t.assert_true(bite is Dictionary, "%s needs a bite block" % sp_id)
		if not (bite is Dictionary):
			continue
		var bite_dict := bite as Dictionary
		var bs: Variant = bite_dict.get("season", null)
		t.assert_true(bs is Dictionary, "%s bite.season must be a dict" % sp_id)
		if bs is Dictionary:
			for season_key in ["spring", "autumn"]:
				var arr: Variant = (bs as Dictionary).get(season_key, null)
				var ok := arr is Array and (arr as Array).size() == 3
				t.assert_true(ok, "%s bite.season.%s must be an array of 3 numbers" % [sp_id, season_key])
				if ok:
					for i in 3:
						t.assert_near(float((arr as Array)[i]), float(exp[season_key][i]), 0.001,
								"%s bite.season.%s[%d]" % [sp_id, season_key, i])
		var times: Variant = bite_dict.get("time", null)
		t.assert_true(times is Dictionary, "%s bite.time must be a dict" % sp_id)
		if times is Dictionary:
			for i in 5:
				var key: String = ["dawn", "morning", "midday", "evening", "night"][i]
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
				t.assert_true((weather as Dictionary).has(wk), "%s bite.weather missing %s" % [sp_id, wk])
				if (weather as Dictionary).has(wk):
					t.assert_near(float((weather as Dictionary)[wk]), float(exp_weather[wk]), 0.001,
							"%s bite.weather.%s" % [sp_id, wk])
		var want_sprite := "res://game/assets/fish/%s.png" % sp_id
		t.assert_eq(str(sp.get("sprite", "")), want_sprite, "%s sprite path" % sp_id)
		t.assert_true(ResourceLoader.exists(want_sprite), "%s sprite resource missing" % sp_id)
		var tex: Texture2D = load(want_sprite) as Texture2D if ResourceLoader.exists(want_sprite) else null
		t.assert_true(tex != null, "%s sprite failed to load as Texture2D" % sp_id)
		if tex != null:
			t.assert_eq(tex.get_width(), 160, "%s sprite width" % sp_id)
			t.assert_eq(tex.get_height(), 80, "%s sprite height" % sp_id)


# The two trophies carry the spec record: tier, sizes, trophy true, no bite
# block, the spec window as seasons/active_hours, flies and a loadable sprite.
func test_zone_trophy_species_records(t) -> void:
	var by_id := _species_by_id()
	for sp_id in TROPHY_SPECIES.keys():
		var exp: Dictionary = TROPHY_SPECIES[sp_id]
		t.assert_true(by_id.has(sp_id), "species.json missing %s" % sp_id)
		if not by_id.has(sp_id):
			continue
		var sp: Dictionary = by_id[sp_id]
		t.assert_eq(str(sp.get("name", "")), str(exp["name"]), "%s name" % sp_id)
		t.assert_eq(int(sp.get("tier", -1)), int(exp["tier"]), "%s tier" % sp_id)
		t.assert_near(float(sp.get("min_cm", -1.0)), float(exp["min_cm"]), 0.001, "%s min_cm" % sp_id)
		t.assert_near(float(sp.get("max_cm", -1.0)), float(exp["max_cm"]), 0.001, "%s max_cm" % sp_id)
		t.assert_eq(str(sp.get("area_id", "")), str(exp["area_id"]), "%s area_id" % sp_id)
		t.assert_eq(bool(sp.get("trophy", false)), true, "%s trophy must be true" % sp_id)
		t.assert_true(not sp.has("bite"), "%s trophy must have no bite block" % sp_id)
		var seasons: Variant = sp.get("seasons", null)
		t.assert_true(seasons is Array and (seasons as Array) == exp["seasons"],
				"%s seasons = spec window seasons" % sp_id)
		var hours: Variant = sp.get("active_hours", null)
		t.assert_true(hours is Array and (hours as Array).size() == 2
					and is_equal_approx(float((hours as Array)[0]), float(exp["start_hour"]))
					and is_equal_approx(float((hours as Array)[1]), float(exp["end_hour"])),
				"%s active_hours = spec window" % sp_id)
		var flies: Variant = sp.get("preferred_flies", null)
		t.assert_true(flies is Array and (flies as Array) == exp["flies"],
				"%s preferred_flies exact list" % sp_id)
		var want_sprite := "res://game/assets/fish/%s.png" % sp_id
		t.assert_eq(str(sp.get("sprite", "")), want_sprite, "%s sprite path" % sp_id)
		t.assert_true(ResourceLoader.exists(want_sprite), "%s sprite resource missing" % sp_id)
		var tex: Texture2D = load(want_sprite) as Texture2D if ResourceLoader.exists(want_sprite) else null
		t.assert_true(tex != null, "%s sprite failed to load as Texture2D" % sp_id)


# The three regular zone-new fish sit in their zone's species_stock at the
# spec stock and in NO other water's species_stock (all areas scanned).
func test_zone_new_species_stocked_in_own_zone_only(t) -> void:
	var stocks := _all_area_stocks()
	for sp_id in NEW_SPECIES.keys():
		var own := str(NEW_SPECIES[sp_id]["area_id"])
		for area_file in stocks.keys():
			var st: Dictionary = stocks[area_file]
			if area_file == own:
				t.assert_true(st.has(sp_id), "%s species_stock missing %s" % [area_file, sp_id])
				if st.has(sp_id):
					t.assert_near(float(st[sp_id]), float(NEW_SPECIES[sp_id]["stock"]), 0.001,
							"%s species_stock[%s] spec stock" % [area_file, sp_id])
			else:
				t.assert_true(not st.has(sp_id),
					"%s species_stock must not carry %s (belongs to %s)" % [area_file, sp_id, own])


# Each trophy is active inside its own window and not outside it, through
# Game.is_trophy_active; trophies are never in any species_stock.
func test_zone_trophy_active_only_inside_window(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null and g.has_method("is_trophy_active"), "Game.is_trophy_active must exist")
	if g == null or not g.has_method("is_trophy_active"):
		return
	# Lake Biwa catfish, reed_marsh: spring+autumn, 20.0-24.0.
	t.assert_true(g.call("is_trophy_active", "reed_marsh", "spring", 21.0),
			"catfish trophy must be active in spring at 21.0")
	t.assert_true(g.call("is_trophy_active", "reed_marsh", "autumn", 22.0),
			"catfish trophy must be active in autumn at 22.0")
	t.assert_true(not g.call("is_trophy_active", "reed_marsh", "spring", 19.0),
			"catfish trophy must not be active in spring at 19.0")
	t.assert_true(not g.call("is_trophy_active", "reed_marsh", "spring", 10.0),
			"catfish trophy must not be active in spring at 10.0")
	t.assert_true(not g.call("is_trophy_active", "reed_marsh", "summer", 21.0),
			"catfish trophy must not be active outside spring/autumn")
	# Kunimasu, terraced_pool: spring, 5.0-8.0.
	t.assert_true(g.call("is_trophy_active", "terraced_pool", "spring", 5.0),
			"kunimasu trophy must be active at window start 5.0")
	t.assert_true(g.call("is_trophy_active", "terraced_pool", "spring", 8.0),
			"kunimasu trophy must be active at window end 8.0")
	t.assert_true(not g.call("is_trophy_active", "terraced_pool", "spring", 9.0),
			"kunimasu trophy must not be active at 9.0")
	t.assert_true(not g.call("is_trophy_active", "terraced_pool", "autumn", 6.0),
			"kunimasu trophy must not be active in autumn")
	# Gogi, cascade_steps: spring, 17.0-20.0.
	t.assert_true(g.call("is_trophy_active", "cascade_steps", "spring", 17.0),
			"gogi trophy must be active in spring at window start 17.0")
	t.assert_true(g.call("is_trophy_active", "cascade_steps", "spring", 19.0),
			"gogi trophy must be active in spring at 19.0")
	t.assert_true(not g.call("is_trophy_active", "cascade_steps", "spring", 16.0),
			"gogi trophy must not be active in spring at 16.0")
	t.assert_true(not g.call("is_trophy_active", "cascade_steps", "spring", 21.0),
			"gogi trophy must not be active in spring at 21.0")
	t.assert_true(not g.call("is_trophy_active", "cascade_steps", "autumn", 18.0),
			"gogi trophy must not be active in autumn")
	# Trophies never sit in any species_stock.
	var stocks := _all_area_stocks()
	for sp_id in TROPHY_SPECIES.keys():
		for area_file in stocks.keys():
			t.assert_true(not (stocks[area_file] as Dictionary).has(sp_id),
					"%s species_stock must never carry trophy %s" % [area_file, sp_id])