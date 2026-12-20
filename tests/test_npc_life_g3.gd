extends RefCounted
# Failing tests for G3 (docs/design/2026-12-19-npc-life-g3.md): NPC
# relationships, week events, seasonal stories, forecast sources, and the
# tomorrow weather sentence in FactSheet. Red now, green after the
# implementation job.

const NPC_IDS: Array[String] = ["fishmonger", "shopkeeper", "old_ranger"]
## Display names of the three townsfolk (relationships must name the others).
const NPC_NAMES: Dictionary = {"fishmonger": "Hana", "shopkeeper": "Dot", "old_ranger": "Old Wren"}


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _joined(sheet: Dictionary) -> String:
	var parts: Array[String] = []
	for f in sheet.get("facts", []):
		parts.append(str(f))
	return "\n".join(parts)


func _npc_data(npc_id: String) -> Dictionary:
	var raw = DataLoader.load_json("res://data/npc/%s.json" % npc_id)
	return raw if raw is Dictionary else {}


func _other_names(npc_id: String) -> Array[String]:
	var out: Array[String] = []
	for other_id in NPC_IDS:
		if str(other_id) != npc_id:
			out.append(str(NPC_NAMES[other_id]))
	return out


# --- Contract 1: NPC data keys (relationships / week_events / stories /
# forecast_source) ---

func test_npc_data_relationships(t) -> void:
	for npc_id in NPC_IDS:
		var src := _npc_data(npc_id)
		var rel: Variant = src.get("relationships", null)
		if not (rel is Array):
			t.assert_true(false, "%s must have a 'relationships' Array" % npc_id)
			continue
		var rel_arr: Array = rel
		t.assert_eq(rel_arr.size(), 2, "%s must have one relationships entry per other townsfolk" % npc_id)
		var joined := ""
		var non_empty := true
		for entry in rel_arr:
			var text := str(entry)
			if text.strip_edges() == "":
				non_empty = false
			joined += text + "\n"
		t.assert_true(non_empty, "%s relationships entries must be non-empty strings" % npc_id)
		for other in _other_names(npc_id):
			t.assert_true(joined.find(other) >= 0,
				"%s relationships must name %s" % [npc_id, other])


func test_npc_data_week_events(t) -> void:
	for npc_id in NPC_IDS:
		var src := _npc_data(npc_id)
		var ev: Variant = src.get("week_events", null)
		if not (ev is Array):
			t.assert_true(false, "%s must have a 'week_events' Array" % npc_id)
			continue
		var arr: Array = ev
		t.assert_eq(arr.size(), 7, "%s must have exactly 7 week_events" % npc_id)
		for entry in arr:
			t.assert_true(str(entry).strip_edges() != "",
				"%s week_events entries must be non-empty strings" % npc_id)


func test_npc_data_stories(t) -> void:
	for npc_id in NPC_IDS:
		var src := _npc_data(npc_id)
		var st: Variant = src.get("stories", null)
		if not (st is Dictionary):
			t.assert_true(false, "%s must have a 'stories' Dictionary" % npc_id)
			continue
		var stories: Dictionary = st
		for season in ["spring", "autumn"]:
			t.assert_true(str(stories.get(season, "")).strip_edges() != "",
				"%s stories must have a non-empty '%s' string" % [npc_id, season])


func test_npc_data_forecast_source(t) -> void:
	for npc_id in NPC_IDS:
		var src := _npc_data(npc_id)
		var fs_txt := str(src.get("forecast_source", ""))
		t.assert_true(fs_txt.strip_edges() != "",
			"%s must have a non-empty 'forecast_source' string" % npc_id)
		var low := fs_txt.to_lower()
		t.assert_true(low.find("today") >= 0,
			"%s forecast_source must mention how it knows today's weather" % npc_id)
		t.assert_true(low.find("tomorrow") >= 0,
			"%s forecast_source must mention how it knows tomorrow's weather" % npc_id)


# --- Contract 2: FactSheet.weather_sentence_for ---

func test_weather_sentence_for_tomorrow(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	t.assert_true(fs.has_method("weather_sentence_for"),
		"FactSheet must expose weather_sentence_for()")
	if not fs.has_method("weather_sentence_for"):
		return
	var got: String = str(fs.call("weather_sentence_for", ["clear", "rain", "rain"], "tomorrow"))
	t.assert_eq(got, "Weather tomorrow: clear tomorrow morning, rain tomorrow afternoon and tomorrow night.",
		"weather_sentence_for(..., 'tomorrow') must use tomorrow segment names")
	# Existing weather_sentence keeps the today wording.
	t.assert_eq(fs.weather_sentence(["clear", "rain", "rain"]),
		"Weather today: clear this morning, rain this afternoon and tonight.",
		"weather_sentence must keep the today wording")


# --- Contract 3: FactSheet.build includes the life facts ---

func test_build_includes_weather_tomorrow_and_life_facts(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	t.assert_true(fs != null and clk != null, "FactSheet/Clock autoload missing")
	if fs == null or clk == null:
		return
	var prev_day := int(clk.day)
	var prev_season := str(clk.season_id)
	clk.season_id = "spring"
	clk.day = 3
	for npc_id in NPC_IDS:
		var src := _npc_data(npc_id)
		var sheet: Dictionary = fs.build(npc_id, "free")
		var facts: Array = sheet.get("facts", [])
		var joined := _joined(sheet)
		t.assert_true(joined.find("Weather today:") >= 0,
			"%s facts must include today's weather line" % npc_id)
		t.assert_true(joined.find("Weather tomorrow:") >= 0,
			"%s facts must include tomorrow's weather line" % npc_id)
		t.assert_true(facts.has(str(src.get("forecast_source", ""))),
			"%s facts must include the forecast_source verbatim" % npc_id)
		for rel in (src.get("relationships", []) as Array):
			t.assert_true(facts.has(str(rel)),
				"%s facts must include the relationship verbatim: '%s'" % [npc_id, str(rel)])
	clk.day = prev_day
	clk.season_id = prev_season


func test_build_includes_exactly_one_week_event_and_day_changes_it(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	t.assert_true(fs != null and clk != null, "FactSheet/Clock autoload missing")
	if fs == null or clk == null:
		return
	var prev_day := int(clk.day)
	var prev_season := str(clk.season_id)
	clk.season_id = "spring"
	for npc_id in NPC_IDS:
		var events: Array = _npc_data(npc_id).get("week_events", []) as Array
		t.assert_eq(events.size(), 7, "%s must define 7 week_events to test rotation" % npc_id)
		if events.size() != 7:
			continue
		var picked: Array[String] = []
		for day in [2, 5]:
			clk.day = day
			var facts: Array = fs.build(npc_id, "free").get("facts", [])
			var matched: Array[String] = []
			for f in facts:
				if (events as Array).has(str(f)):
					matched.append(str(f))
			t.assert_eq(matched.size(), 1,
				"%s facts must include exactly one week_event (day %d, got %d)" % [npc_id, day, matched.size()])
			if matched.size() == 1:
				picked.append(matched[0])
				t.assert_eq(matched[0], str(events[day % events.size()]),
					"%s week_event on day %d must be week_events[%d]" % [npc_id, day, day % 7])
		t.assert_true(picked.size() == 2 and picked[0] != picked[1],
			"changing Clock.day must change which week_event %s tells" % npc_id)
	clk.day = prev_day
	clk.season_id = prev_season


func test_build_includes_exactly_one_story_and_season_switches_it(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	t.assert_true(fs != null and clk != null, "FactSheet/Clock autoload missing")
	if fs == null or clk == null:
		return
	var prev_day := int(clk.day)
	var prev_season := str(clk.season_id)
	clk.day = 2
	for npc_id in NPC_IDS:
		var stories: Dictionary = _npc_data(npc_id).get("stories", {})
		if not (stories is Dictionary):
			continue
		var spring_story := str(stories.get("spring", ""))
		var autumn_story := str(stories.get("autumn", ""))
		clk.season_id = "spring"
		var facts_spring: Array = fs.build(npc_id, "free").get("facts", [])
		var spring_hits := 0
		var autumn_hits := 0
		for f in facts_spring:
			if str(f) == spring_story:
				spring_hits += 1
			if autumn_story != "" and str(f) == autumn_story:
				autumn_hits += 1
		t.assert_eq(spring_hits, 1,
			"%s facts must include exactly the spring story (spring)" % npc_id)
		t.assert_eq(autumn_hits, 0,
			"%s facts must not include the autumn story in spring" % npc_id)
		clk.season_id = "autumn"
		var facts_autumn: Array = fs.build(npc_id, "free").get("facts", [])
		var spring_hits_a := 0
		var autumn_hits_a := 0
		for f in facts_autumn:
			if str(f) == spring_story:
				spring_hits_a += 1
			if autumn_story != "" and str(f) == autumn_story:
				autumn_hits_a += 1
		t.assert_eq(autumn_hits_a, 1,
			"%s facts must include exactly the autumn story (autumn)" % npc_id)
		t.assert_eq(spring_hits_a, 0,
			"%s facts must not include the spring story in autumn" % npc_id)
	clk.day = prev_day
	clk.season_id = prev_season