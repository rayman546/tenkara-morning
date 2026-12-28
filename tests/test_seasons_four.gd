extends RefCounted
# seasons-four: summer and winter exist as data only. seasons.json carries four
# seasons in the order spring, summer, autumn, winter; every non-trophy species
# bite block covers all four seasons; every water has at least one biting
# species and one hatch in every season. The spring/autumn numbers are
# snapshotted below and must stay unchanged.


const SEASON_IDS := ["spring", "summer", "autumn", "winter"]
const LOOK_KEYS := ["sky_color", "ambient_color", "sun_color", "fog_color", "fog_density", "bank_color", "foliage_color"]
const WATER_AREAS := ["stream", "pond", "cascade_steps", "reed_marsh", "terraced_pool"]
# Water ecology -> the area file whose species_stock/caps feeds it.
const WATER_AREA_FILES := {
	"stream": "stream2",
	"pond": "circumference_pond",
	"cascade_steps": "cascade_steps",
	"reed_marsh": "reed_marsh",
	"terraced_pool": "terraced_pool",
}

# Shipped spring/autumn palette records (pre-summer/winter snapshot).
const SPRING_PALETTE := {
	"id": "spring",
	"name": "Spring",
	"sky_color": [0.52, 0.6, 0.7],
	"ambient_color": [0.15, 0.22, 0.44],
	"sun_color": [1.0, 0.72, 0.42],
	"fog_color": [0.42, 0.5, 0.6],
	"fog_density": 0.0018,
	"bank_color": [0.3, 0.52, 0.22],
	"foliage_color": [0.16, 0.38, 0.22],
}
const AUTUMN_PALETTE := {
	"id": "autumn",
	"name": "Autumn",
	"sky_color": [0.72, 0.56, 0.46],
	"ambient_color": [0.24, 0.26, 0.46],
	"sun_color": [1.0, 0.7, 0.4],
	"fog_color": [0.6, 0.48, 0.4],
	"fog_density": 0.0022,
	"bank_color": [0.48, 0.42, 0.24],
	"foliage_color": [0.68, 0.34, 0.14],
}

# Shipped spring/autumn bite arrays (pre-summer/winter snapshot): id -> values.
const SPRING_AUTUMN_BITE := {
	"fish_iwana_t1": {"spring": [0.7, 0.8, 1.0], "autumn": [1.0, 0.9, 0.7]},
	"fish_ayu_t1": {"spring": [0.0, 0.2, 0.7], "autumn": [0.8, 0.4, 0.1]},
	"fish_kajika_t1": {"spring": [0.8, 0.9, 1.0], "autumn": [1.0, 0.9, 0.8]},
	"fish_minnow_t1": {"spring": [0.7, 0.9, 1.0], "autumn": [1.0, 0.8, 0.6]},
	"fish_crucian_t1": {"spring": [0.6, 0.8, 1.0], "autumn": [1.0, 0.8, 0.5]},
	"fish_yamame_t2": {"spring": [0.8, 1.0, 0.9], "autumn": [0.9, 1.0, 0.8]},
	"fish_amago_t2": {"spring": [0.7, 0.9, 0.8], "autumn": [0.9, 1.0, 0.9]},
	"fish_bluegill_t2": {"spring": [0.3, 0.6, 1.0], "autumn": [0.9, 0.7, 0.4]},
	"fish_carp_t3": {"spring": [0.5, 0.7, 0.9], "autumn": [0.9, 0.8, 0.6]},
	"fish_sakuramasu_t4": {"spring": [1.0, 0.8, 0.4], "autumn": [0.6, 0.9, 1.0]},
	"fish_oikawa_t1": {"spring": [0.6, 0.8, 0.9], "autumn": [0.9, 0.9, 0.8]},
	"fish_tamoroko_t1": {"spring": [0.5, 0.8, 1.0], "autumn": [1.0, 0.8, 0.5]},
	"fish_aburahaya_t1": {"spring": [0.6, 0.8, 1.0], "autumn": [1.0, 0.8, 0.6]},
	"fish_yoshinobori_t1": {"spring": [0.5, 0.8, 1.0], "autumn": [1.0, 0.8, 0.6]},
	"fish_dojo_t1": {"spring": [0.6, 0.8, 0.9], "autumn": [0.9, 0.9, 0.7]},
	"fish_ugui_t2": {"spring": [0.6, 0.8, 0.9], "autumn": [1.0, 0.9, 0.7]},
	"fish_rainbow_trout_t3": {"spring": [0.8, 0.9, 0.9], "autumn": [0.9, 0.9, 0.8]},
	"fish_brown_trout_t3": {"spring": [0.7, 0.8, 0.8], "autumn": [1.0, 1.0, 0.9]},
	"fish_namazu_t3": {"spring": [0.2, 0.3, 0.4], "autumn": [0.5, 0.7, 0.9]},
	"fish_ito_t4": {"spring": [0.3, 0.2, 0.1], "autumn": [0.6, 0.9, 1.0]},
	"fish_wakasagi_t1": {"spring": [0.8, 0.8, 0.6], "autumn": [0.9, 0.9, 0.7]},
	"fish_medaka_t1": {"spring": [0.6, 0.8, 1.0], "autumn": [0.9, 0.8, 0.5]},
	"fish_bitterling_t1": {"spring": [0.5, 0.7, 0.8], "autumn": [0.8, 0.8, 0.6]},
	"fish_pumpkinseed_t2": {"spring": [0.5, 0.8, 0.9], "autumn": [0.9, 0.8, 0.6]},
	"fish_tench_t3": {"spring": [0.6, 0.8, 0.9], "autumn": [0.9, 0.9, 0.7]},
	"fish_largemouth_bass_t3": {"spring": [0.6, 0.8, 0.9], "autumn": [0.9, 0.9, 0.8]},
	"fish_unagi_t3": {"spring": [0.2, 0.2, 0.3], "autumn": [0.5, 0.8, 1.0]},
	"fish_grass_carp_t4": {"spring": [0.4, 0.5, 0.6], "autumn": [0.6, 0.7, 0.6]},
	"fish_snakehead_t4": {"spring": [0.3, 0.5, 0.7], "autumn": [0.7, 0.8, 0.7]},
	"fish_sea_bass_t4": {"spring": [0.3, 0.3, 0.2], "autumn": [0.5, 0.7, 0.9]},
	"fish_shiner_t1": {"spring": [0.6, 0.9, 1.0], "autumn": [1.0, 0.9, 0.6]},
	"fish_gengorobuna_t2": {"spring": [0.6, 0.9, 1.0], "autumn": [0.9, 0.8, 0.5]},
	"fish_himemasu_t2": {"spring": [0.9, 1.0, 0.8], "autumn": [1.0, 0.9, 0.7]},
	"fish_brook_trout_t2": {"spring": [0.8, 1.0, 0.9], "autumn": [1.0, 1.0, 0.9]},
}


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func test_seasons_json_has_four_seasons_in_order(t) -> void:
	var d := DataLoader.load_dict("res://data/seasons.json", ["seasons"])
	var arr: Array = d.get("seasons", [])
	t.assert_eq(arr.size(), 4, "seasons.json must carry exactly 4 seasons")
	for i in SEASON_IDS.size():
		if i >= arr.size():
			continue
		var rec := arr[i] as Dictionary
		t.assert_eq(str(rec.get("id", "")), SEASON_IDS[i], "season %d must be %s" % [i, SEASON_IDS[i]])
		for k in LOOK_KEYS:
			t.assert_true(rec.has(k), "season %s must carry the %s look field" % [SEASON_IDS[i], k])
	t.assert_eq(arr[0] as Dictionary, SPRING_PALETTE, "spring palette record must be unchanged")
	t.assert_eq(arr[2] as Dictionary, AUTUMN_PALETTE, "autumn palette record must be unchanged")


func test_species_bite_covers_four_seasons(t) -> void:
	var d := DataLoader.load_dict("res://data/species.json", ["species"])
	var list: Array = d.get("species", [])
	var seen := {}
	var winter_present := {}
	for raw in list:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sp := raw as Dictionary
		var sp_id := str(sp.get("id", ""))
		seen[sp_id] = true
		var bite: Dictionary = sp.get("bite", {})
		if bite.is_empty():
			continue
		var season_map: Dictionary = bite.get("season", {})
		t.assert_true(not season_map.is_empty(), "%s bite.season must exist" % sp_id)
		for s in SEASON_IDS:
			var a: Variant = season_map.get(s, null)
			t.assert_true(a is Array and (a as Array).size() == 3,
					"%s bite.season.%s must be a 3-array" % [sp_id, s])
			if not (a is Array):
				continue
			var any_positive := false
			var all_zero := true
			for v in a:
				t.assert_true(typeof(v) == TYPE_FLOAT or typeof(v) == TYPE_INT,
						"%s bite.season.%s values must be numbers" % [sp_id, s])
				if float(v) > 0.0:
					any_positive = true
					all_zero = false
			# Winter may be all-zero (out-of-season warm-water fish); the other
			# seasons must always have a bite.
			if s != "winter":
				t.assert_true(not all_zero, "%s bite.season.%s must not be all zero" % [sp_id, s])
			if any_positive and s == "winter":
				winter_present[sp_id] = true
		# The "seasons" metadata must match the seasons with positive weights.
		var positive: PackedStringArray = PackedStringArray()
		for s2 in SEASON_IDS:
			var a2: Variant = season_map.get(s2, null)
			if a2 is Array:
				for v2 in a2:
					if float(v2) > 0.0:
						positive.append(s2)
						break
		t.assert_eq(",".join(sp.get("seasons", [])), ",".join(positive),
				"%s seasons metadata must match its positive season weights" % sp_id)
		if SPRING_AUTUMN_BITE.has(sp_id):
			var snap: Dictionary = SPRING_AUTUMN_BITE[sp_id]
			t.assert_eq(season_map.get("spring", null), snap["spring"], "%s spring bite unchanged" % sp_id)
			t.assert_eq(season_map.get("autumn", null), snap["autumn"], "%s autumn bite unchanged" % sp_id)
	for sp_id in SPRING_AUTUMN_BITE:
		t.assert_true(seen.has(sp_id), "species.json must still carry %s" % sp_id)
	# At least one species with a positive winter bite must exist overall.
	t.assert_true(not winter_present.is_empty(), "some species must bite in winter")


func test_every_water_has_a_biter_in_every_season(t) -> void:
	var d := DataLoader.load_dict("res://data/species.json", ["species"])
	var by_id := {}
	for raw in d.get("species", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sp := raw as Dictionary
		by_id[str(sp.get("id", ""))] = sp
	for water in WATER_AREAS:
		var area := DataLoader.load_dict("res://data/areas/%s.json" % str(WATER_AREA_FILES[water]))
		var stock: Dictionary = area.get("species_stock", {})
		if stock.is_empty():
			stock = area.get("species_caps", {})
		t.assert_true(not stock.is_empty(), "%s must stock species" % water)
		for s in SEASON_IDS:
			var any_biter := false
			for k in stock:
				var sp: Dictionary = by_id.get(str(k), {})
				if bool(sp.get("trophy", false)):
					continue
				var a: Variant = (sp.get("bite", {}) as Dictionary).get("season", {}).get(s, null)
				if not (a is Array):
					continue
				for v in a:
					if float(v) > 0.0:
						any_biter = true
				if any_biter:
					break
			t.assert_true(any_biter, "%s must have a biting species in %s" % [water, s])


func test_every_water_has_a_hatch_in_every_season(t) -> void:
	var hd := DataLoader.load_dict("res://data/hatches.json", ["hatches"])
	var insect_ids := {}
	for raw in DataLoader.load_dict("res://data/insects.json", ["insects"]).get("insects", []):
		if typeof(raw) == TYPE_DICTIONARY:
			insect_ids[str((raw as Dictionary).get("id", ""))] = true
	for water in WATER_AREAS:
		for s in SEASON_IDS:
			var count := 0
			for raw in hd.get("hatches", []):
				if typeof(raw) != TYPE_DICTIONARY:
					continue
				var h := raw as Dictionary
				if str(h.get("area_id", "")) != water or str(h.get("season_id", "")) != s:
					continue
				count += 1
				t.assert_true(float(h.get("start_hour", 0.0)) < float(h.get("end_hour", 0.0)),
						"%s %s hatch window must be ordered" % [water, s])
				for ins in h.get("insects", []):
					t.assert_true(insect_ids.has(str(ins)),
							"%s %s hatch insect '%s' must exist in insects.json" % [water, s, str(ins)])
			t.assert_true(count >= 1, "%s needs at least one hatch in %s" % [water, s])


func test_clock_rolls_through_four_seasons(t) -> void:
	var clk := _autoload("Clock")
	t.assert_true(clk != null, "Clock autoload missing")
	if clk == null:
		return
	# Snapshot via to_dict/from_dict so every field (including anything the
	# season_changed listeners touched) comes back, not just the four vars.
	var old_state: Dictionary = clk.to_dict()
	# Start from a known spring so the roll expectations are deterministic.
	clk.season_index = 0
	clk.season_id = "spring"
	var tuning := DataLoader.load_tuning()
	var day_len := float(tuning.get("day_length_seconds", 1008.0))
	var dt := day_len * (0.2 / 24.0)
	var expects := ["summer", "autumn", "winter", "spring"]
	for i in expects.size():
		clk.day = 14
		clk.hour = 23.9
		clk.advance(dt)
		t.assert_eq(clk.day, 15, "roll %d advances the day" % i)
		t.assert_eq(clk.season_id, expects[i], "roll %d must land on %s" % [i, expects[i]])
	clk.from_dict(old_state)


func test_weather_has_four_season_tables(t) -> void:
	var w := DataLoader.load_dict("res://data/weather.json", ["season_weights"])
	var sw: Dictionary = w.get("season_weights", {})
	for s in SEASON_IDS:
		t.assert_true(sw.has(s), "weather season_weights needs %s" % s)
		if not sw.has(s):
			continue
		var tw: Dictionary = sw[s]
		t.assert_true(float(tw.get("clear", 0.0)) > 0.0, "%s weather table needs clear" % s)
		t.assert_true(float(tw.get("overcast", 0.0)) > 0.0, "%s weather table needs overcast" % s)
		t.assert_true(float(tw.get("rain", 0.0)) > 0.0 or float(tw.get("snow", 0.0)) > 0.0,
				"%s weather table needs a wet id" % s)