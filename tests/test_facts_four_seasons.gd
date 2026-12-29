extends RefCounted
# Contract for facts-four-seasons: every NPC in data/npc and every season
# (spring/summer/autumn/winter) must carry a fact sheet that answers its
# suggested questions from real data — no empty fact, no "unknown"/"couldn't
# say" fallback — and the fish/hatch/fly names on the sheet must match the
# season's data (hatches.json, species.json, insects.json, the Hatch/Registry
# autoloads). Winter and summer sheets must read as correctly as spring and
# autumn. The regenerated truth suite must cover every NPC x every season.

const SEASONS: Array[String] = ["spring", "summer", "autumn", "winter"]
const FISHING_AREAS: Array[String] = ["stream2", "circumference_pond"]
const NPC_DIR := "res://data/npc"
const SUITE_PATH := "res://tests/npc/truth_suite.json"
const UNKNOWN_PHRASES: Array[String] = ["unknown", "i don't know", "couldn't say", "not sure"]

## Question -> answers. First route whose needle the question contains wins;
## the joined (lowercased) sheet facts must contain at least one of `answers`,
## i.e. the sheet carries a real, non-empty fact that answers the question.
## A question matching no route is persona-level: the sheet only needs facts.
const ANSWER_ROUTES: Array[Dictionary] = [
	{"needles": ["best time"], "answers": ["hatch rises at", " hatch:"]},
	{"needles": ["working", "hatching", "hatch", "flies should"],
		"answers": ["active insects right now", "best flies right now", " right now:", " hatch:"]},
	{"needles": ["hot water", "big fish", "lane"], "answers": ["best lanes", "hot spots", "fish in"]},
	{"needles": ["trophy"], "answers": ["trophy fish in"]},
	{"needles": ["worth", "valuable"], "answers": ["most valuable fish"]},
	{"needles": ["tier"], "answers": ["base prices by size tier", "coins"]},
	{"needles": ["sell"], "answers": ["shop directions", "market"]},
	{"needles": ["how much", "cost", "rod"],
		"answers": ["rods on my shelves", "sells:", "on my shelves", "on my racks", "on my board", "coins"]},
	{"needles": ["biggest"], "answers": ["journal", "no fish logged", "longest donated", "biggest catch recorded"]},
	{"needles": ["donate", "donated"], "answers": ["ledger", "donated", "museum"]},
	{"needles": ["locked"], "answers": ["museum-unlocked", "pets on my shelves"]},
	{"needles": ["pet", "animal", "take home"], "answers": ["pets on my shelves", "museum-unlocked"]},
	{"needles": ["eat", "underfed", "recipe", "meal"], "answers": ["underfed", "recipes on my board", "recipe"]},
	{"needles": ["hat", "vest", "outfit", "suit"], "answers": ["on my racks", "hats", "vests", "shirts", "pants"]},
]


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _npc_ids() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(NPC_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			out.append(fname.get_basename())
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func _joined(sheet: Dictionary) -> String:
	var parts: Array[String] = []
	for f in sheet.get("facts", []):
		parts.append(str(f))
	return "\n".join(parts)


func _route_answers(q: String) -> Array[String]:
	var low := q.to_lower()
	for route in ANSWER_ROUTES:
		var r := route as Dictionary
		for needle in r.get("needles", []):
			if low.contains(str(needle)):
				var out: Array[String] = []
				for a in r.get("answers", []):
					out.append(str(a))
				return out
	return []


func _hour_label(h: float) -> String:
	var hi := int(floor(h))
	var mi := int(round((h - float(hi)) * 60.0))
	return "%d:%02d" % [hi, mi]


func _area_id_by_name(water_name: String) -> String:
	for fa_id in FISHING_AREAS:
		var d := DataLoader.load_area(fa_id)
		if str(d.get("name", "")) == water_name:
			return fa_id
	return ""


func _build_pinned(fs: Node, clk: Node, npc_id: String, season: String) -> Dictionary:
	var prev_season := str(clk.season_id)
	var prev_hour := float(clk.hour)
	clk.season_id = season
	clk.hour = 6.5
	var sheet: Dictionary = fs.build(npc_id, "free")
	clk.season_id = prev_season
	clk.hour = prev_hour
	return sheet


func _species_names_for(area_data: Dictionary) -> Array[String]:
	var names: Array[String] = []
	var sp_data := DataLoader.load_json("res://data/species.json") as Dictionary
	var by_id: Dictionary = {}
	if sp_data != null:
		for raw in sp_data.get("species", []):
			var sp := raw as Dictionary
			by_id[str(sp.get("id", ""))] = str(sp.get("name", ""))
	var stock: Dictionary = area_data.get("species_stock", {})
	for key in stock.keys():
		var sid := str(key)
		var nm := str(by_id.get(sid, ""))
		if nm != "" and not names.has(nm):
			names.append(nm)
	var caps: Dictionary = area_data.get("species_caps", {})
	var trophy_id := str((area_data.get("trophy", {}) as Dictionary).get("species_id", ""))
	if trophy_id != "" and caps.has(trophy_id):
		var tnm := str(by_id.get(trophy_id, ""))
		if tnm != "" and not names.has(tnm):
			names.append(tnm)
	return names


# --- Contract 1: every NPC x season sheet answers its suggested questions ----

func test_every_npc_season_sheet_answers_suggested_questions(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	t.assert_true(fs != null and clk != null, "FactSheet/Clock autoload missing")
	if fs == null or clk == null:
		return
	var ids := _npc_ids()
	t.assert_true(ids.size() >= 10, "data/npc must hold the town's NPC records (got %d)" % ids.size())
	for npc_id in ids:
		for season in SEASONS:
			var sheet := _build_pinned(fs, clk, npc_id, season)
			t.assert_eq(str(sheet.get("season_id", "")), season,
				"%s sheet must carry the pinned season '%s'" % [npc_id, season])
			var facts: Array = sheet.get("facts", [])
			t.assert_true(not facts.is_empty(), "%s/%s sheet must carry facts" % [npc_id, season])
			var low := _joined(sheet).to_lower()
			for raw in facts:
				var fact := str(raw)
				t.assert_true(fact.strip_edges() != "", "%s/%s sheet must not carry an empty fact" % [npc_id, season])
				for phrase in UNKNOWN_PHRASES:
					t.assert_true(not fact.to_lower().contains(phrase),
						"%s/%s fact must not be an unknown answer, got <%s>" % [npc_id, season, fact])
			for raw_q in sheet.get("suggested_questions", []):
				var q := str(raw_q)
				var answers := _route_answers(q)
				if answers.is_empty():
					continue  # persona-level question: the sheet only needs facts
				var answered := false
				for a in answers:
					if low.contains(a):
						answered = true
						break
				t.assert_true(answered,
					"%s/%s must answer the suggested question '%s' from its facts" % [npc_id, season, q])


# --- Contract 2: fish/hatch/fly names on the sheet match the season's data ---
# Every NPC in data/npc x every season is checked; sheets that legitimately
# carry no such facts (keeper shop sheets have no area/hatch facts) are skipped
# per fact class, never whole NPCs.

func test_right_now_facts_match_season_hatches(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	var hatch := _autoload("Hatch")
	var registry := _autoload("Registry")
	t.assert_true(fs != null and clk != null and hatch != null and registry != null,
		"FactSheet/Clock/Hatch/Registry autoload missing")
	if fs == null or clk == null or hatch == null or registry == null:
		return
	for npc_id in _npc_ids():
		for season in SEASONS:
			var sheet := _build_pinned(fs, clk, npc_id, season)
			var is_town_sheet := not (sheet.get("areas", []) as Array).is_empty()
			var checked := 0
			for raw in sheet.get("facts", []):
				var fact := str(raw)
				if not fact.begins_with("In ") or fact.find(" right now: ") < 0:
					continue
				checked += 1
				var cut := fact.find(" right now: ")
				var water_name := fact.substr(3, cut - 3)
				var area_id := _area_id_by_name(water_name)
				t.assert_true(area_id != "", "'%s' right-now fact must name a fishing area" % water_name)
				if area_id == "":
					continue
				var body := fact.substr(cut + 12).trim_suffix(".")
				var active_ids: Array = hatch.active(area_id, season, 6.5)
				if body.begins_with("no active hatch"):
					t.assert_true(active_ids.is_empty(),
						"%s/%s: 'no active hatch' fact for %s but the data has %s" % [npc_id, season, water_name, str(active_ids)])
					continue
				t.assert_true(not active_ids.is_empty(),
					"%s/%s: %s right-now fact names hatches but the data has none" % [npc_id, season, water_name])
				# Insect names must be exactly the season's active display names.
				var insect_part := body
				var fly_part := ""
				var fly_cut := body.find("; matching flies: ")
				if fly_cut >= 0:
					insect_part = body.substr(0, fly_cut)
					fly_part = body.substr(fly_cut + 18).trim_suffix(".")
				var listed: Array[String] = []
				for chunk in insect_part.split(", "):
					listed.append(chunk.trim_suffix(" hatching").strip_edges())
				var expected_names: Array[String] = []
				for ins_id in active_ids:
					expected_names.append(str(hatch.insect_name(str(ins_id))))
				t.assert_eq(listed, expected_names,
					"%s/%s: %s right-now insect names must match the season's hatch data" % [npc_id, season, water_name])
				# Matching flies must be registry flies that match an active insect.
				if fly_part != "":
					var fly_names: Array[String] = []
					for chunk in fly_part.split(", "):
						fly_names.append(chunk.strip_edges())
					for fly_name in fly_names:
						var matched := false
						for fly_raw in registry.items_of_type("fly"):
							var fly := fly_raw as Dictionary
							if str(fly.get("name", "")) != fly_name:
								continue
							for ins_id in active_ids:
								if bool(hatch.fly_matches(str(fly.get("id", "")), str(ins_id))):
									matched = true
									break
							if matched:
								break
						t.assert_true(matched,
							"%s/%s: fly '%s' on the %s right-now fact must match an active insect" % [npc_id, season, fly_name, water_name])
			# Town sheets always carry a fishing water and must carry right-now
			# facts; keeper sheets legitimately carry none.
			if is_town_sheet:
				t.assert_true(checked >= 1,
					"%s/%s: a town sheet must carry right-now hatch facts (got %d)" % [npc_id, season, checked])


func test_hatch_window_facts_match_hatches_data(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	var hatch := _autoload("Hatch")
	t.assert_true(fs != null and clk != null and hatch != null, "FactSheet/Clock/Hatch autoload missing")
	if fs == null or clk == null or hatch == null:
		return
	var hdata := DataLoader.load_dict("res://data/hatches.json", ["hatches"])
	for npc_id in _npc_ids():
		for season in SEASONS:
			var sheet := _build_pinned(fs, clk, npc_id, season)
			var is_town_sheet := not (sheet.get("areas", []) as Array).is_empty()
			var checked := 0
			for raw in sheet.get("facts", []):
				var fact := str(raw)
				var cut := fact.find(" hatch: ")
				if cut < 0 or fact.find(", from ") < 0:
					continue
				checked += 1
				var head := fact.substr(0, cut)
				var tokens := head.split(" ")
				t.assert_true(tokens.size() >= 2, "hatch fact must end with '<area> <season>': <%s>" % fact)
				if tokens.size() < 2:
					continue
				var fact_season := tokens[tokens.size() - 1]
				var area_name := " ".join(tokens.slice(0, tokens.size() - 1))
				var area_id := _area_id_by_name(area_name)
				t.assert_true(area_id != "", "hatch fact must name a fishing area: <%s>" % fact)
				if area_id == "":
					continue
				t.assert_true(SEASONS.has(fact_season), "hatch fact season must be one of the four: <%s>" % fact)
				var rest := fact.substr(cut + 8)
				var from_cut := rest.find(", from ")
				t.assert_true(from_cut >= 0, "hatch fact must carry a window: <%s>" % fact)
				if from_cut < 0:
					continue
				var insects: Array[String] = []
				for chunk in rest.substr(0, from_cut).split(", "):
					insects.append(chunk.strip_edges())
				var window := rest.substr(from_cut + 7).trim_suffix(".")
				var to_cut := window.find(" to ")
				t.assert_true(to_cut > 0, "hatch fact window must read 'from X to Y': <%s>" % fact)
				if to_cut <= 0:
					continue
				var start_s := window.substr(0, to_cut)
				var end_s := window.substr(to_cut + 4)
				var eco := DataLoader.ecology_id(area_id)
				var found := false
				for h_raw in hdata.get("hatches", []):
					var h := h_raw as Dictionary
					if DataLoader.ecology_id(str(h.get("area_id", ""))) != eco:
						continue
					if str(h.get("season_id", "")) != fact_season:
						continue
					if _hour_label(float(h.get("start_hour", 0.0))) != start_s:
						continue
					if _hour_label(float(h.get("end_hour", 24.0))) != end_s:
						continue
					var data_names: Array[String] = []
					for ins in h.get("insects", []):
						data_names.append(str(hatch.insect_name(str(ins))))
					if data_names == insects:
						found = true
						break
				t.assert_true(found,
					"hatch fact must match a data/hatches.json record for %s %s: <%s>" % [area_name, fact_season, fact])
			if is_town_sheet:
				t.assert_true(checked >= 1,
					"%s/%s: a town sheet must carry hatch-window facts (got %d)" % [npc_id, season, checked])


func test_hatch_rise_hours_match_season_activity(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	var hatch := _autoload("Hatch")
	t.assert_true(fs != null and clk != null and hatch != null, "FactSheet/Clock/Hatch autoload missing")
	if fs == null or clk == null or hatch == null:
		return
	for npc_id in _npc_ids():
		var npc_data := DataLoader.load_dict("res://data/npc/%s.json" % npc_id, ["area_id"])
		var npc_area := str(npc_data.get("area_id", ""))
		for season in SEASONS:
			var sheet := _build_pinned(fs, clk, npc_id, season)
			var checked := 0
			for raw in sheet.get("facts", []):
				var fact := str(raw)
				if not fact.begins_with("In ") or fact.find(" hatch rises at ") < 0:
					continue
				checked += 1
				var cut := fact.find(" hatch rises at ")
				var head := fact.substr(3, cut - 3)
				var the_cut := head.rfind(" the ")
				t.assert_true(the_cut > 0 and head.substr(the_cut + 5) == season,
					"rise-hours fact must carry the pinned season: <%s>" % fact)
				if the_cut <= 0:
					continue
				var water_name := head.substr(0, the_cut)
				var area_id := _area_id_by_name(water_name)
				t.assert_true(area_id != "", "rise-hours fact must name a fishing area: <%s>" % fact)
				if area_id == "":
					continue
				var hours_txt := fact.substr(cut + 16).trim_suffix(".")
				var listed: Array[int] = []
				for chunk in hours_txt.split(", "):
					var clean := chunk.replace(":00", "")
					t.assert_true(clean.is_valid_int(), "rise hours must be whole hours: <%s>" % fact)
					if clean.is_valid_int():
						listed.append(int(clean))
				var expected: Array[int] = []
				for hour_i in range(0, 24):
					var active_now: Array = hatch.active(area_id, season, float(hour_i))
					if not active_now.is_empty():
						expected.append(hour_i)
				t.assert_eq(listed, expected,
					"%s: rise hours for %s must be exactly the hours with an active %s hatch" % [season, water_name, season])
			# Only NPCs standing on a fishing water carry rise-hours facts;
			# town/keeper areas legitimately carry none.
			if FISHING_AREAS.has(npc_area):
				t.assert_true(checked >= 1,
					"%s/%s: an NPC on a fishing water must carry a rise-hours fact (got %d)" % [npc_id, season, checked])


func test_fish_facts_match_area_species(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	t.assert_true(fs != null and clk != null, "FactSheet/Clock autoload missing")
	if fs == null or clk == null:
		return
	for npc_id in _npc_ids():
		for season in SEASONS:
			var sheet := _build_pinned(fs, clk, npc_id, season)
			var is_town_sheet := not (sheet.get("areas", []) as Array).is_empty()
			var checked := 0
			for raw in sheet.get("facts", []):
				var fact := str(raw)
				if not fact.begins_with("Fish in ") or fact.find(": ") < 0 or fact.contains("holding steady"):
					continue
				checked += 1
				var cut := fact.find(": ")
				var water_name := fact.substr(8, cut - 8)
				var area_id := _area_id_by_name(water_name)
				t.assert_true(area_id != "", "'Fish in' fact must name a fishing area: <%s>" % fact)
				if area_id == "":
					continue
				var listed: Array[String] = []
				var body := fact.substr(cut + 2).trim_suffix(".")
				for chunk in body.split("; "):
					var tier_cut := chunk.find(" (Tier ")
					t.assert_true(tier_cut > 0, "species fact entries must carry a tier: <%s>" % chunk)
					if tier_cut > 0:
						listed.append(chunk.substr(0, tier_cut))
				var expected := _species_names_for(DataLoader.load_area(area_id))
				t.assert_eq(listed, expected,
					"'Fish in %s' fact must list exactly the area's species" % water_name)
			if is_town_sheet:
				t.assert_true(checked >= 1,
					"%s/%s: a town sheet must carry fish-in-water facts (got %d)" % [npc_id, season, checked])


# --- Contract 3: the regenerated truth suite covers every NPC x season -------
# The suite shape stays [name, persona, facts, q, must, forbidden] (the
# gauntlet unpacks exactly six), so per-season coverage is proven from the
# facts themselves: an NPC whose sheet carries the season-stamped
# "the <season> hatch rises at" fact must have exactly one case block per
# season, and every NPC must carry one case block per question per season.

func test_truth_suite_covers_every_npc_and_season(t) -> void:
	var f := FileAccess.open(SUITE_PATH, FileAccess.READ)
	t.assert_true(f != null, "%s must exist (regenerated truth suite)" % SUITE_PATH)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Array, "%s must parse to an array" % SUITE_PATH)
	if not (parsed is Array):
		return
	var entries := parsed as Array
	var ids := _npc_ids()
	var per_npc: Dictionary = {}
	for raw in entries:
		if not (raw is Array) or (raw as Array).size() <= 3:
			t.assert_true(false, "truth suite entries must be [name, persona, facts, q, ...] arrays")
			continue
		var case := raw as Array
		var name := str(case[0])
		if not per_npc.has(name):
			per_npc[name] = []
		(per_npc[name] as Array).append(case)
		var facts: Variant = case[2]
		t.assert_true(facts is Array and not (facts as Array).is_empty(),
			"truth suite case must carry non-empty facts")
		if not (facts is Array):
			continue
		for fact_raw in facts as Array:
			var fact := str(fact_raw)
			t.assert_true(fact.strip_edges() != "", "truth suite facts must not be empty")
			for phrase in UNKNOWN_PHRASES:
				t.assert_true(not fact.to_lower().contains(phrase),
					"truth suite facts must not carry an unknown answer: <%s>" % fact)
	for npc_id in ids:
		var d := DataLoader.load_dict("res://data/npc/%s.json" % npc_id, ["name"])
		var n := str(d.get("name", ""))
		t.assert_true(n != "" and per_npc.has(n),
			"truth suite must carry an entry for NPC '%s' (%s)" % [npc_id, n])
	# One case block per question per season for every NPC: an NPC missing a
	# whole season has fewer cases than the rest and cannot hide in the total.
	var slots := ids.size() * SEASONS.size()
	t.assert_true(entries.size() % slots == 0 and entries.size() >= slots * 12,
		"truth suite must cover every NPC x every season (%d cases, %d slots)" % [entries.size(), slots])
	var questions_per_season := entries.size() / slots
	for npc_id in ids:
		var d := DataLoader.load_dict("res://data/npc/%s.json" % npc_id, ["name"])
		var n := str(d.get("name", ""))
		var cases: Array = per_npc.get(n, [])
		t.assert_eq(cases.size(), questions_per_season * SEASONS.size(),
			"NPC '%s' must carry one case per question per season (got %d, want %d)" % [
				n, cases.size(), questions_per_season * SEASONS.size()])
		# Season-stamped sheets (an NPC on a fishing water) prove all four
		# seasons are present, not just counted.
		var season_stamped := false
		for case_raw in cases:
			for fact_raw in (case_raw as Array)[2] as Array:
				if str(fact_raw).contains(" hatch rises at "):
					season_stamped = true
					break
			if season_stamped:
				break
		if not season_stamped:
			continue  # keeper/town sheets legitimately carry no season-stamped fact
		for season in SEASONS:
			var stamp := "the %s hatch rises at " % season
			var count := 0
			for case_raw in cases:
				for fact_raw in (case_raw as Array)[2] as Array:
					if str(fact_raw).contains(stamp):
						count += 1
						break
			t.assert_eq(count, questions_per_season,
				"NPC '%s' must carry a full %s case block (got %d of %d)" % [n, season, count, questions_per_season])