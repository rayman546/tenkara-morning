extends RefCounted
# Failing tests for the expanded NPC fact sheets (v2 contract): areas/species/
# lanes/trophies/hatches/shop/journal/personal facts. Red now, green after the
# implementation job. See the job brief for the contract.

const FISHING_AREAS: Array[String] = ["stream2", "circumference_pond"]


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _joined(sheet: Dictionary) -> String:
	var parts: Array[String] = []
	for f in sheet.get("facts", []):
		parts.append(str(f))
	return "\n".join(parts)


func _species_names_by_id() -> Dictionary:
	var d: Dictionary = DataLoader.load_json("res://data/species.json") as Dictionary
	var out: Dictionary = {}
	for raw in d.get("species", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sp := raw as Dictionary
		out[str(sp.get("id", ""))] = str(sp.get("name", ""))
	return out


func _find_area_entry(sheet: Dictionary, area_id: String) -> Dictionary:
	for raw in sheet.get("areas", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var e := raw as Dictionary
		if str(e.get("id", "")) == area_id:
			return e
	return {}


func _contains_any(text: String, needles: Array[String]) -> bool:
	var low := text.to_lower()
	for n in needles:
		if low.find(n.to_lower()) >= 0:
			return true
	return false


# True when the number appears as a standalone token (no digit before/after).
func _contains_number(text: String, n: int) -> bool:
	var s := str(n)
	var start := 0
	while start < text.length():
		var pos := text.find(s, start)
		if pos < 0:
			return false
		var before_ok := pos == 0 or not text[pos - 1].is_valid_int()
		var after := pos + s.length()
		var after_ok := after >= text.length() or not text[after].is_valid_int()
		if before_ok and after_ok:
			return true
		start = pos + 1
	return false


# The honest rendering of an hour float: "H:00" only when the minutes are 0,
# otherwise "H:30" for .5 etc. A half hour must never match "H:00".
func _hour_labels(h: float) -> Array[String]:
	var hi := int(floor(h))
	var mi := int(round((h - float(hi)) * 60.0))
	if mi == 0:
		return ["%d:00" % hi]
	return ["%d:%02d" % [hi, mi]]


func _contains_hour(text: String, h: float) -> bool:
	return _contains_any(text, _hour_labels(h))


func _raw_hatches() -> Array:
	var hd: Dictionary = DataLoader.load_json("res://data/hatches.json") as Dictionary
	return hd.get("hatches", [])


func _insect_names_by_id() -> Dictionary:
	var d: Dictionary = DataLoader.load_json("res://data/insects.json") as Dictionary
	var out: Dictionary = {}
	for raw in d.get("insects", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var ins := raw as Dictionary
		out[str(ins.get("id", ""))] = str(ins.get("name", ""))
	return out


# --- Contract 1: sheet["areas"] ---

func test_areas_cover_three_fishing_areas(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var names := _species_names_by_id()
	# Every NPC's free sheet must cover all three fishing areas.
	for npc_id in ["old_ranger", "shopkeeper", "fishmonger"]:
		var npc_sheet: Dictionary = fs.build(npc_id, "free")
		var npc_areas: Array = npc_sheet.get("areas", [])
		t.assert_true(npc_areas is Array and not npc_areas.is_empty(),
			"%s sheet must expose a non-empty areas array" % npc_id)
		for area_id in FISHING_AREAS:
			t.assert_true(not _find_area_entry(npc_sheet, area_id).is_empty(),
				"%s areas must include an entry with id '%s'" % [npc_id, area_id])
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var areas: Array = sheet.get("areas", [])
	t.assert_true(areas is Array and not areas.is_empty(), "sheet must expose a non-empty areas array")
	for area_id in FISHING_AREAS:
		var area_data := DataLoader.load_area(area_id)
		var entry := _find_area_entry(sheet, area_id)
		t.assert_true(not entry.is_empty(), "areas must include an entry with id '%s'" % area_id)
		if entry.is_empty():
			continue
		t.assert_eq(str(entry.get("name", "")), str(area_data.get("name", "")),
			"area '%s' entry name must be the area display name" % area_id)
		# species: display names of the water's truth = keys of species_stock
		# plus its trophy species inside species_caps (fish_roster_32).
		var expected_species: Array[String] = []
		var stock: Dictionary = area_data.get("species_stock", {})
		for sid in stock.keys():
			var nm: String = str(names.get(str(sid), ""))
			t.assert_true(nm != "", "stock species id '%s' must resolve to a display name" % sid)
			expected_species.append(nm)
		var caps: Dictionary = area_data.get("species_caps", {})
		var trophy_id := str((area_data.get("trophy", {}) as Dictionary).get("species_id", ""))
		if trophy_id != "" and caps.has(trophy_id):
			var trophy_nm: String = str(names.get(trophy_id, ""))
			t.assert_true(trophy_nm != "", "trophy species id '%s' must resolve to a display name" % trophy_id)
			expected_species.append(trophy_nm)
		var got_species: Array = entry.get("species", [])
		t.assert_true(got_species is Array, "area '%s' entry species must be an Array" % area_id)
		for nm in expected_species:
			t.assert_true((got_species as Array).has(nm),
				"area '%s' species must include '%s'" % [area_id, nm])
		t.assert_eq((got_species as Array).size(), expected_species.size(),
			"area '%s' species count must match species_stock + trophy" % area_id)
		# lanes: every lane display name from the area
		var lane_names: Array[String] = []
		for raw in area_data.get("lanes", []):
			lane_names.append(str((raw as Dictionary).get("name", "")))
		var got_lanes: Array = entry.get("lanes", [])
		t.assert_true(got_lanes is Array, "area '%s' entry lanes must be an Array" % area_id)
		t.assert_eq((got_lanes as Array).size(), lane_names.size(),
			"area '%s' lanes count must match the area's lane count" % area_id)
		for nm in lane_names:
			t.assert_true((got_lanes as Array).has(nm),
				"area '%s' lanes must include '%s'" % [area_id, nm])


func test_hot_lanes_sorted_by_quality_desc(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var sheet: Dictionary = fs.build("old_ranger", "free")
	# stream2 must start with these three, in this order.
	var stream_entry := _find_area_entry(sheet, "stream2")
	var stream_hot: Array = stream_entry.get("hot_lanes", [])
	var expected_stream: Array[String] = ["Deep Pool", "Cliff Undercut", "Cliff Seam"]
	t.assert_true(stream_hot.size() >= expected_stream.size(),
		"stream2 hot_lanes must have at least 3 entries")
	for i in expected_stream.size():
		if i < stream_hot.size():
			t.assert_eq(str(stream_hot[i]), expected_stream[i],
				"stream2 hot_lanes[%d] must be '%s' (quality desc, stable ties)" % [i, expected_stream[i]])
	# circumference_pond must start with Willow Deep (quality 1.0, the best).
	var circ_entry := _find_area_entry(sheet, "circumference_pond")
	var circ_hot: Array = circ_entry.get("hot_lanes", [])
	t.assert_true(not circ_hot.is_empty(), "circumference_pond hot_lanes must not be empty")
	if not circ_hot.is_empty():
		t.assert_eq(str(circ_hot[0]), "Willow Deep",
			"circumference_pond hot_lanes[0] must be 'Willow Deep'")
	# Every area: hot lanes are a subset of the area's lane names, at most 3.
	for area_id in FISHING_AREAS:
		var area_data := DataLoader.load_area(area_id)
		var entry := _find_area_entry(sheet, area_id)
		var hot: Array = entry.get("hot_lanes", [])
		t.assert_true(hot.size() <= 3, "area '%s' hot_lanes must hold at most 3 lanes" % area_id)
		for h in hot:
			var found := false
			for raw in area_data.get("lanes", []):
				if str((raw as Dictionary).get("name", "")) == str(h):
					found = true
			t.assert_true(found, "area '%s' hot lane '%s' must be a lane of that area" % [area_id, str(h)])


func test_trophy_entries_support_both_data_shapes(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var jrnl := _autoload("Journal")
	if jrnl != null:
		jrnl.clear()
	var sheet: Dictionary = fs.build("old_ranger", "free")
	# season_id string shape (stream2): Old Cedar Char, autumn, 5.0..8.0.
	var stream_entry := _find_area_entry(sheet, "stream2")
	var st: Dictionary = stream_entry.get("trophy", {})
	t.assert_true(not st.is_empty(), "stream2 area entry must expose a trophy dictionary")
	t.assert_eq(str(st.get("name", "")), "Old Cedar Char", "stream2 trophy name must be Old Cedar Char")
	t.assert_eq(st.get("seasons", []), ["autumn"], "stream2 trophy seasons must be ['autumn']")
	t.assert_near(float(st.get("start_hour", -1.0)), 5.0, 0.001, "stream2 trophy start_hour")
	t.assert_near(float(st.get("end_hour", -1.0)), 8.0, 0.001, "stream2 trophy end_hour")
	t.assert_true(st.get("caught", null) is bool,
		"stream2 trophy must carry a caught boolean")
	t.assert_eq(st.get("caught", null), false,
		"stream2 trophy caught must default to false with an empty journal")
	# seasons array shape (both ponds): Golden Pond Koi, spring+autumn, 5.0..20.0.
	for area_id in ["circumference_pond"]:
		var entry := _find_area_entry(sheet, area_id)
		var tr: Dictionary = entry.get("trophy", {})
		t.assert_true(not tr.is_empty(), "%s area entry must expose a trophy dictionary" % area_id)
		if tr.is_empty():
			continue
		t.assert_eq(str(tr.get("name", "")), "Golden Pond Koi",
			"%s trophy name must be Golden Pond Koi" % area_id)
		var seasons: Array = tr.get("seasons", [])
		t.assert_true(seasons.has("spring") and seasons.has("autumn"),
			"%s trophy seasons must include spring and autumn" % area_id)
		t.assert_near(float(tr.get("start_hour", -1.0)), 5.0, 0.001, "%s trophy start_hour" % area_id)
		t.assert_near(float(tr.get("end_hour", -1.0)), 20.0, 0.001, "%s trophy end_hour" % area_id)


func test_facts_name_areas_species_lanes_and_trophies(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	t.assert_true(fs != null and clk != null, "FactSheet/Clock autoload missing")
	if fs == null or clk == null:
		return
	var prev_season := str(clk.season_id)
	clk.season_id = "spring"
	var sheet: Dictionary = fs.build("old_ranger", "free")
	clk.season_id = prev_season
	var joined := _joined(sheet)
	var names := _species_names_by_id()
	for area_id in FISHING_AREAS:
		var area_data := DataLoader.load_area(area_id)
		t.assert_true(joined.find(str(area_data.get("name", ""))) >= 0,
			"facts must name area '%s'" % area_data.get("name", ""))
		var caps: Dictionary = area_data.get("species_caps", {})
		for sid in caps.keys():
			var nm: String = str(names.get(str(sid), ""))
			t.assert_true(joined.find(nm) >= 0, "facts must name species '%s'" % nm)
		for raw in area_data.get("lanes", []):
			var ln := str((raw as Dictionary).get("name", ""))
			t.assert_true(joined.find(ln) >= 0, "facts must name lane '%s'" % ln)
	# Trophy names, seasons and window times from both trophy shapes.
	t.assert_true(joined.find("Old Cedar Char") >= 0, "facts must name the stream trophy fish")
	t.assert_true(joined.find("Golden Pond Koi") >= 0, "facts must name the pond trophy fish")
	t.assert_true(joined.find("autumn") >= 0, "facts must name the autumn trophy season")
	t.assert_true(joined.find("spring") >= 0, "facts must name the spring trophy season")
	t.assert_true(joined.find("5:00") >= 0, "facts must name trophy hour 5:00")
	t.assert_true(joined.find("8:00") >= 0, "facts must name trophy hour 8:00")
	t.assert_true(joined.find("20:00") >= 0, "facts must name trophy hour 20:00")


# --- Contract 2: sheet["hatches"] ---

func test_hatches_resolved_to_display_names(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	t.assert_true(fs != null and clk != null, "FactSheet/Clock autoload missing")
	if fs == null or clk == null:
		return
	var prev_season := str(clk.season_id)
	clk.season_id = "spring"
	var sheet: Dictionary = fs.build("old_ranger", "free")
	clk.season_id = prev_season
	var raw_hatches := _raw_hatches()
	var hatches: Array = sheet.get("hatches", [])
	t.assert_true(hatches is Array, "sheet must expose a hatches array")
	t.assert_eq(hatches.size(), raw_hatches.size(),
		"hatches array must cover every data/hatches.json entry")
	var insects := _insect_names_by_id()
	for area_id in FISHING_AREAS:
		var area_data := DataLoader.load_area(area_id)
		var area_name := str(area_data.get("name", ""))
		var eco := DataLoader.ecology_id(area_id)
		var matched_for_area := 0
		for raw_h in raw_hatches:
			var rh := raw_h as Dictionary
			var raw_area := str(rh.get("area_id", ""))
			# A hatch entry belongs to this area when it is keyed by area id,
			# display name, or ecology id.
			if raw_area != area_id and raw_area != area_name and raw_area != eco:
				continue
			matched_for_area += 1
			var season := str(rh.get("season_id", ""))
			var s_hr := float(rh.get("start_hour", 0.0))
			var e_hr := float(rh.get("end_hour", 24.0))
			var expected_names: Array[String] = []
			for iid in rh.get("insects", []):
				expected_names.append(str(insects.get(str(iid), "")))
			# Find the sheet entry for this raw entry. Area keys are accepted by
			# id, display name or ecology id; for pond-ecology areas the other
			# pond's display name is also accepted, since both ponds share the
			# same hatch windows.
			var accepted_keys: Array[String] = [area_id, area_name, eco]
			for other_id in FISHING_AREAS:
				if other_id != area_id and DataLoader.ecology_id(other_id) == eco:
					accepted_keys.append(str(DataLoader.load_area(other_id).get("name", "")))
			var found := false
			for raw_e in hatches:
				var e := raw_e as Dictionary
				var key := str(e.get("area_id", e.get("area", "")))
				if not accepted_keys.has(key):
					continue
				if str(e.get("season", "")) != season:
					continue
				if not is_equal_approx(float(e.get("start_hour", -1.0)), s_hr):
					continue
				if not is_equal_approx(float(e.get("end_hour", -1.0)), e_hr):
					continue
				var got: Array = e.get("insects", [])
				var all_named := true
				for nm in expected_names:
					if not (got as Array).has(nm):
						all_named = false
				if all_named and got.size() == expected_names.size():
					found = true
					break
			t.assert_true(found,
				"hatches must have an entry for %s %s %s-%s with insects %s" % [
					area_name, season, str(s_hr), str(e_hr), str(expected_names)])
			# Facts must mention the window on ONE fact line that contains, together:
			# this area's display name (so the other pond's name or a global joined
			# substring cannot satisfy an area), the season, every insect display name
			# of the entry and the exact start/end hour labels ("5:30", never a
			# rounded "5:00"). The pond-ecology windows are checked for BOTH pond
			# display areas (Circumference Pond and Mirror Pond) via this loop.
			var start_lbl := _hour_labels(s_hr)[0]
			var end_lbl := _hour_labels(e_hr)[0]
			var window_line := false
			for f in sheet.get("facts", []):
				var line := str(f)
				if line.find(area_name) < 0 or line.find(season) < 0:
					continue
				if line.find(start_lbl) < 0 or line.find(end_lbl) < 0:
					continue
				var names_ok := true
				for nm in expected_names:
					if line.find(nm) < 0:
						names_ok = false
						break
				if names_ok:
					window_line = true
					break
			t.assert_true(window_line,
				"a fact line must name %s, %s, insects %s and the window %s-%s" % [
					area_name, season, str(expected_names), start_lbl, end_lbl])
		t.assert_true(matched_for_area >= 2,
			"area '%s' must resolve at least a spring and an autumn hatch window" % area_id)


# --- Contract 3: shop facts ---

func _priced_tackle() -> Array:
	var d: Dictionary = DataLoader.load_json("res://data/items.json") as Dictionary
	var out: Array = []
	for raw in d.get("items", []):
		var it := raw as Dictionary
		var ty := str(it.get("type", ""))
		if ["rod", "line", "tippet", "fly"].has(ty) and int(it.get("price", 0)) > 0:
			out.append(it)
	return out


# Dot's real stock: the business record's priced tackle minus anything above
# the record's tier cap (rod/line/fly capped at tier 1; tippet carries no cap),
# so the specialist shops keep the upgrade ladders.
func _dot_stock_rows() -> Array:
	var biz: Dictionary = DataLoader.load_json("res://data/businesses/shopkeeper.json") as Dictionary
	var caps: Dictionary = biz.get("tier_caps", {}) as Dictionary
	var out: Array = []
	for raw in _priced_tackle():
		var it := raw as Dictionary
		var ty := str(it.get("type", ""))
		if caps.has(ty) and int(it.get("tier", 0)) > int(caps[ty]):
			continue
		out.append(it)
	return out


func test_shopkeeper_facts_name_every_priced_item(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var sheet: Dictionary = fs.build("shopkeeper", "free")
	var joined := _joined(sheet)
	# Every priced item of Dot's real stock (her tier-1 + all-tippet shelves) appears
	# with its price; the upgrade ladders belong to the specialist shops.
	var facts: Array = sheet.get("facts", [])
	for raw in _dot_stock_rows():
		var it := raw as Dictionary
		var nm := str(it.get("name", ""))
		var price := int(it.get("price", 0))
		t.assert_true(joined.find(nm) >= 0, "shopkeeper facts must name item '%s'" % nm)
		var priced := false
		for f in facts:
			var fs_txt := str(f)
			if fs_txt.find(nm) >= 0 and _contains_number(fs_txt, price):
				priced = true
				break
		t.assert_true(priced, "shopkeeper facts must pair '%s' with its price %d" % [nm, price])
	# Existing expectations must survive.
	for needle in ["Circumference Pond", "3.9m Keiryu Master Rod", "2X Heavy Tippet",
			"3.6m Carbon Tenkara", "3X Fluorocarbon Tippet", "Old Cedar Char",
			"Mirror Carp", "Golden Pond Koi"]:
		t.assert_true(joined.find(needle) >= 0, "shopkeeper facts must keep mentioning '%s'" % needle)
	t.assert_true(joined.find("Rods on my shelves, weakest to strongest:") >= 0,
		"shopkeeper facts must keep the weakest-to-strongest rod ladder")
	# shop_items: {type,name,price,tier} for priced tackle items only.
	var shop_items: Array = sheet.get("shop_items", [])
	t.assert_true(shop_items is Array, "shopkeeper sheet must expose shop_items")
	var expected := _dot_stock_rows()
	t.assert_eq(shop_items.size(), expected.size(),
		"shop_items must hold exactly Dot's tier-1 + all-tippet stock")
	for raw in expected:
		var it := raw as Dictionary
		var found := false
		for raw_e in shop_items:
			var e := raw_e as Dictionary
			if str(e.get("name", "")) == str(it.get("name", "")):
				found = true
				t.assert_eq(str(e.get("type", "")), str(it.get("type", "")),
					"shop_items type for '%s'" % it.get("name", ""))
				t.assert_eq(int(e.get("price", -1)), int(it.get("price", 0)),
					"shop_items price for '%s'" % it.get("name", ""))
				t.assert_eq(int(e.get("tier", -1)), int(it.get("tier", 0)),
					"shop_items tier for '%s'" % it.get("name", ""))
		t.assert_true(found, "shop_items must include '%s'" % it.get("name", ""))


func test_non_tackle_npc_has_no_shop_items(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	for npc_id in ["old_ranger", "fishmonger"]:
		var sheet: Dictionary = fs.build(npc_id, "free")
		var si: Variant = sheet.get("shop_items", null)
		t.assert_true(si is Array and (si as Array).is_empty(),
			"%s sheet shop_items must be an empty Array" % npc_id)
	# tier_prices is only for fish_market NPCs.
	for npc_id in ["shopkeeper", "old_ranger"]:
		var sheet2: Dictionary = fs.build(npc_id, "free")
		var tp: Variant = sheet2.get("tier_prices", null)
		t.assert_true(tp is Array and (tp as Array).is_empty(),
			"%s sheet tier_prices must be an empty Array" % npc_id)


func test_fishmonger_facts_name_tier_prices_and_best_fish(t) -> void:
	var fs := _autoload("FactSheet")
	var game := _autoload("Game")
	t.assert_true(fs != null and game != null, "FactSheet/Game autoload missing")
	if fs == null or game == null:
		return
	var sheet: Dictionary = fs.build("fishmonger", "free")
	var joined := _joined(sheet)
	var tuning_prices: Array = (game as Node).get("tuning").get("economy_tier_base_prices", [])
	t.assert_true(not tuning_prices.is_empty(), "tuning must define economy_tier_base_prices")
	for p in tuning_prices:
		t.assert_true(_contains_number(joined, int(p)),
			"fishmonger facts must name tier base price %d" % int(p))
	# The most-valuable-fish fact must name both in the SAME fact string.
	var best_fact := false
	for f in sheet.get("facts", []):
		var fs_txt := str(f)
		if fs_txt.find("Golden Pond Koi") >= 0 and _contains_number(fs_txt, 320):
			best_fact = true
			break
	t.assert_true(best_fact,
		"fishmonger must have one fact naming Golden Pond Koi and 320")
	# tier_prices: Array[int] for fish_market.
	var tp: Array = sheet.get("tier_prices", [])
	t.assert_eq(tp.size(), tuning_prices.size(), "fishmonger tier_prices must match tuning")
	for i in mini(tuning_prices.size(), tp.size()):
		t.assert_eq(int(tp[i]), int(tuning_prices[i]), "fishmonger tier_prices[%d]" % i)


func test_fishmonger_tier_prices_expose_contract_values(t) -> void:
	# Pin the concrete numbers the contract names (10 .. 320).
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var sheet: Dictionary = fs.build("fishmonger", "free")
	var tp: Array = sheet.get("tier_prices", [])
	t.assert_eq(tp, [10, 25, 60, 140, 320], "tier_prices must be the tier base prices 10..320")


# --- Contract 4: Journal totals ---

func test_journal_total_biggest_latest_and_clear(t) -> void:
	var j := _autoload("Journal")
	t.assert_true(j != null, "Journal autoload missing")
	if j == null:
		return
	for m in ["total", "biggest_any", "latest"]:
		t.assert_true(j.has_method(m), "Journal must expose %s()" % m)
		if not j.has_method(m):
			return
	j.clear()
	j.record({"species_id": "fish_yamame_t2", "name": "Yamame Trout", "tier": 2, "length_cm": 31.5}, "stream")
	j.record({"species_id": "fish_carp_t3", "name": "Mirror Carp", "tier": 3, "length_cm": 45.0}, "pond")
	t.assert_eq(j.total(), 2, "Journal.total must count every recorded fish")
	var any_big: Dictionary = j.biggest_any()
	t.assert_near(float(any_big.get("length_cm", 0.0)), 45.0, 0.001, "Journal.biggest_any length")
	t.assert_eq(str(any_big.get("name", "")), "Mirror Carp", "Journal.biggest_any name")
	var latest: Dictionary = j.latest()
	t.assert_eq(str(latest.get("name", "")), "Mirror Carp", "Journal.latest must be the newest fish")
	t.assert_near(float(latest.get("length_cm", 0.0)), 45.0, 0.001, "Journal.latest length")
	j.clear()
	t.assert_eq(j.total(), 0, "Journal.clear must reset total")
	t.assert_true(j.biggest_any().is_empty(), "Journal.clear must reset biggest_any")
	t.assert_true(j.latest().is_empty(), "Journal.clear must reset latest")


func test_shopkeeper_sheet_exposes_journal_totals(t) -> void:
	var fs := _autoload("FactSheet")
	var j := _autoload("Journal")
	t.assert_true(fs != null and j != null, "FactSheet/Journal autoload missing")
	if fs == null or j == null:
		return
	j.clear()
	j.record({"species_id": "fish_yamame_t2", "name": "Yamame Trout", "tier": 2, "length_cm": 31.5}, "stream")
	j.record({"species_id": "fish_carp_t3", "name": "Mirror Carp", "tier": 3, "length_cm": 45.0}, "pond")
	var sheet: Dictionary = fs.build("shopkeeper", "free")
	var any_big: Dictionary = sheet.get("biggest_any", {})
	t.assert_near(float(any_big.get("length_cm", -1.0)), 45.0, 0.001, "shopkeeper sheet biggest_any length")
	var latest_raw: Variant = sheet.get("latest_catch", {})
	var latest_name := ""
	if latest_raw is Dictionary:
		latest_name = str((latest_raw as Dictionary).get("name", ""))
	elif latest_raw is String:
		latest_name = str(latest_raw)
	t.assert_eq(latest_name, "Mirror Carp", "shopkeeper sheet latest_catch must name Mirror Carp")
	t.assert_eq(int(sheet.get("total_caught", -1)), 2, "shopkeeper sheet total_caught must be 2")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Mirror Carp") >= 0, "shopkeeper facts must name the latest catch")
	t.assert_true(joined.find("45") >= 0, "shopkeeper facts must name the biggest length 45")
	t.assert_true(_contains_any(joined, ["total", "2 fish", "logged", "recorded", "two"]),
		"shopkeeper facts must state the recorded total")
	t.assert_true(_contains_number(joined, 2),
		"shopkeeper facts must contain the recorded total as the number 2")
	j.clear()


func test_old_ranger_trophy_caught_reflects_journal(t) -> void:
	var fs := _autoload("FactSheet")
	var j := _autoload("Journal")
	t.assert_true(fs != null and j != null, "FactSheet/Journal autoload missing")
	if fs == null or j == null:
		return
	j.clear()
	j.record({"species_id": "fish_yamame_t2", "name": "Yamame Trout", "tier": 2, "length_cm": 31.5}, "stream")
	var sheet: Dictionary = fs.build("old_ranger", "free")
	# Existing behavior: area biggest still returns the stream fish.
	var big: Dictionary = sheet.get("biggest", {})
	t.assert_near(float(big.get("length_cm", 0.0)), 31.5, 0.001, "old_ranger sheet biggest length")
	t.assert_true(_joined(sheet).find("31.5") >= 0, "old_ranger facts must include 31.5")
	# The stream trophy is not caught yet.
	var before: Dictionary = _find_area_entry(sheet, "stream2").get("trophy", {})
	t.assert_true(not bool(before.get("caught", true)), "stream2 trophy.caught must start false")
	# Record the trophy fish, rebuild: caught is true and facts say so.
	j.record({"species_id": "fish_char_trophy_t3", "name": "Old Cedar Char", "tier": 3, "length_cm": 42.0}, "stream")
	var sheet2: Dictionary = fs.build("old_ranger", "free")
	var after: Dictionary = _find_area_entry(sheet2, "stream2").get("trophy", {})
	t.assert_true(bool(after.get("caught", false)), "stream2 trophy.caught must be true after catching it")
	var joined := _joined(sheet2)
	t.assert_true(joined.find("Old Cedar Char") >= 0, "facts must still name the trophy fish")
	t.assert_true(_contains_any(joined, ["caught", "landed", "hooked", "already"]),
		"facts must say the trophy fish has been caught")
	# After clear it is false again.
	j.clear()
	var sheet3: Dictionary = fs.build("old_ranger", "free")
	var third: Dictionary = _find_area_entry(sheet3, "stream2").get("trophy", {})
	t.assert_true(not bool(third.get("caught", true)), "stream2 trophy.caught must be false after clear")


# --- Contract 5: richer NPC data ---

func test_npc_data_greetings_questions_personal_facts(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	for npc_id in ["fishmonger", "old_ranger", "shopkeeper"]:
		var raw: Dictionary = DataLoader.load_json("res://data/npc/%s.json" % npc_id) as Dictionary
		var loaded: Dictionary = fs.load_npc(npc_id)
		for src_name in ["raw", "load_npc"]:
			var src: Dictionary = raw if src_name == "raw" else loaded
			# greetings: >= 2 non-empty short strings
			var greetings: Array = src.get("greetings", [])
			t.assert_true(greetings.size() >= 2, "%s (%s) must have >= 2 greetings" % [npc_id, src_name])
			for g in greetings:
				var gs := str(g)
				t.assert_true(gs.length() > 0 and gs.length() <= 240,
					"%s greetings must be short non-empty strings, got '%s'" % [npc_id, gs])
			# suggested_questions: exactly 4 distinct non-empty strings
			var qs: Array = src.get("suggested_questions", [])
			t.assert_eq(qs.size(), 4, "%s (%s) must have exactly 4 suggested questions" % [npc_id, src_name])
			var seen: Array[String] = []
			for q in qs:
				var qstr := str(q)
				t.assert_true(qstr.length() > 0, "%s suggested questions must be non-empty" % npc_id)
				t.assert_true(not seen.has(qstr),
					"%s suggested questions must be distinct ('%s')" % [npc_id, qstr])
				seen.append(qstr)
			# personal_facts: >= 2 non-empty strings
			var pf: Array = src.get("personal_facts", [])
			t.assert_true(pf.size() >= 2, "%s (%s) must have >= 2 personal facts" % [npc_id, src_name])
			for p in pf:
				t.assert_true(str(p).length() > 0, "%s personal facts must be non-empty" % npc_id)
			# persona: non-empty, >= 80 chars
			t.assert_true(str(src.get("persona", "")).length() >= 80,
				"%s (%s) persona must be at least 80 chars" % [npc_id, src_name])
		# The sheet exposes the data and every personal fact verbatim in facts.
		var sheet: Dictionary = fs.build(npc_id, "free")
		t.assert_eq(sheet.get("greetings", []), raw.get("greetings", []),
			"%s sheet greetings must equal the data" % npc_id)
		t.assert_eq(sheet.get("suggested_questions", []), raw.get("suggested_questions", []),
			"%s sheet suggested_questions must equal the data" % npc_id)
		var sheet_pf: Array = sheet.get("personal_facts", [])
		t.assert_true(sheet_pf.size() >= 2, "%s sheet must expose personal_facts" % npc_id)
		var joined := _joined(sheet)
		for p in raw.get("personal_facts", []):
			t.assert_true(joined.find(str(p)) >= 0,
				"%s facts must contain the personal fact verbatim: '%s'" % [npc_id, str(p)])


# --- Contract 6: no internal ids in facts ---

func test_no_internal_ids_in_facts(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var banned: Array[String] = ["fish_", "rod_", "tippet_", "fly_", "line_", "insect_",
		"deep_pool", "cliff_seam"]
	for area_id in FISHING_AREAS:
		for raw in DataLoader.load_area(area_id).get("lanes", []):
			var lid := str((raw as Dictionary).get("id", ""))
			if lid.contains("_"):
				banned.append(lid)
	for npc_id in ["fishmonger", "old_ranger", "shopkeeper"]:
		var sheet: Dictionary = fs.build(npc_id, "free")
		var joined := _joined(sheet)
		for token in banned:
			t.assert_true(joined.find(token) == -1,
				"%s facts must not leak internal id token '%s'" % [npc_id, token])


# --- Contract 7: every NPC (incl. the tackle shopkeeper) gets the area/
# hatch/trophy/species/most-valuable/active-by-water facts ---

func test_all_npcs_get_fishing_area_facts(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	t.assert_true(fs != null and clk != null, "FactSheet/Clock autoload missing")
	if fs == null or clk == null:
		return
	# Fixed conditions: spring, 6:30 in the morning.
	var prev_season := str(clk.season_id)
	var prev_hour := float(clk.hour)
	clk.season_id = "spring"
	clk.hour = 6.5
	var banned: Array[String] = ["fish_", "rod_", "tippet_", "fly_", "line_", "insect_",
		"deep_pool", "cliff_seam"]
	for area_id in FISHING_AREAS:
		for raw in DataLoader.load_area(area_id).get("lanes", []):
			var lid := str((raw as Dictionary).get("id", ""))
			if lid.contains("_"):
				banned.append(lid)
	for npc_id in ["old_ranger", "shopkeeper", "fishmonger"]:
		var sheet: Dictionary = fs.build(npc_id, "free")
		var joined := _joined(sheet)
		# Fishing-area facts for all three waters.
		for needle in ["Fish in Cedar Brook (upper)", "Fish in Circumference Pond",
				"Fish in Circumference Pond", "Best lanes in Cedar Brook (upper)",
				"Best lanes in Circumference Pond", "Casting lanes in"]:
			t.assert_true(joined.find(needle) >= 0,
				"%s facts must contain the fishing-area fact '%s'" % [npc_id, needle])
		# Trophy fact for Circumference Pond naming its own trophy fish.
		var trophy_line := false
		for f in sheet.get("facts", []):
			var line := str(f)
			if line.find("Trophy fish in Circumference Pond") >= 0 and line.find("Golden Pond Koi") >= 0:
				trophy_line = true
				break
		t.assert_true(trophy_line,
				"%s facts must have a 'Trophy fish in Circumference Pond' fact naming Golden Pond Koi" % npc_id)
		t.assert_true(joined.find("Golden Pond Koi") >= 0,
				"%s facts must name the pond trophy fish Golden Pond Koi" % npc_id)
		# Hatch window facts for both seasons on all three display areas, with
		# honest half-hour labels (never a rounded "5:00" for a 5:30 window).
		for needle in ["Cedar Brook (upper) spring hatch", "Cedar Brook (upper) autumn hatch",
				"Circumference Pond spring hatch", "Circumference Pond autumn hatch"]:
			t.assert_true(joined.find(needle) >= 0,
				"%s facts must contain the hatch fact '%s'" % [npc_id, needle])
		t.assert_true(joined.find("5:30") >= 0,
				"%s facts must format the 5:30 hatch window start as '5:30'" % npc_id)
		t.assert_true(joined.find("10:30") >= 0,
				"%s facts must format the 10:30 hatch window end as '10:30'" % npc_id)
		# Most-valuable-fish fact naming Golden Pond Koi and 320 on one line,
		# plus the structured most_valuable_fish dictionary.
		var best_fact := false
		for f in sheet.get("facts", []):
			var fs_txt := str(f)
			if fs_txt.to_lower().find("most valuable fish") >= 0 \
					and fs_txt.find("Golden Pond Koi") >= 0 and _contains_number(fs_txt, 320):
				best_fact = true
				break
		t.assert_true(best_fact,
				"%s facts must have a most-valuable-fish fact naming Golden Pond Koi and 320" % npc_id)
		var mvf: Variant = sheet.get("most_valuable_fish", null)
		t.assert_true(mvf is Dictionary and not (mvf as Dictionary).is_empty(),
			"%s sheet must expose a non-empty most_valuable_fish dictionary" % npc_id)
		if mvf is Dictionary:
			var mvf_dict := mvf as Dictionary
			t.assert_eq(str(mvf_dict.get("name", "")), "Golden Pond Koi",
				"%s most_valuable_fish name must be Golden Pond Koi" % npc_id)
			t.assert_eq(int(mvf_dict.get("price", -1)), 320,
				"%s most_valuable_fish price must be 320" % npc_id)
		# Active-right-now facts at spring 6:30 for the two open fishing waters.
		# These must appear for shopkeeper and fishmonger too, who stand in town
		# and have no water of their own.
		var active_checks: Array = [
			["Cedar Brook (upper)", ["Blue-Winged Olive", "Stream Midge"],
				["Sakasa Kebari", "Blue-Winged Olive Dry"]],
			["Circumference Pond", ["Blue Damselfly", "Pond Mayfly"], []],
		]
		for check in active_checks:
			var area_nm := str(check[0])
			var insect_needles: Array = check[1]
			var fly_needles: Array = check[2]
			var found := false
			for f in sheet.get("facts", []):
				var line := str(f)
				if line.find(area_nm) < 0:
					continue
				var line_ok := true
				for nm in insect_needles:
					if line.find(str(nm)) < 0:
						line_ok = false
				for fl in fly_needles:
					if line.find(str(fl)) < 0:
						line_ok = false
				if line_ok:
					found = true
					break
			t.assert_true(found,
				"%s facts must have an active-right-now fact for %s naming %s%s" % [
					npc_id, area_nm, str(insect_needles),
					(" and matching flies " + str(fly_needles)) if not fly_needles.is_empty() else ""])
		# For the town NPCs the bare "Active insects right now: none" line must
		# not be the only active fact: something must name live insects.
		if npc_id == "shopkeeper" or npc_id == "fishmonger":
			var names_live := false
			for f in sheet.get("facts", []):
				var line := str(f)
				if line.find("Active insects right now: none") >= 0:
					continue
				if line.find("Blue-Winged Olive") >= 0 or line.find("Blue Damselfly") >= 0:
					names_live = true
					break
			t.assert_true(names_live,
				"%s facts must name live insects, not only 'Active insects right now: none'" % npc_id)
		# Facts still must not leak internal ids (same token set as above).
		for token in banned:
			t.assert_true(joined.find(token) == -1,
				"%s facts must not leak internal id token '%s'" % [npc_id, token])
	clk.season_id = prev_season
	clk.hour = prev_hour
