extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _species_names_by_id() -> Dictionary:
	var d: Dictionary = DataLoader.load_json("res://data/species.json") as Dictionary
	var out: Dictionary = {}
	for raw in d.get("species", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sp := raw as Dictionary
		out[str(sp.get("id", ""))] = str(sp.get("name", ""))
	return out


func _joined_facts(sheet: Dictionary) -> String:
	var parts: Array[String] = []
	for f in sheet.get("facts", []):
		parts.append(str(f))
	return "\n".join(parts)


func test_ranger_sheet_names_every_stream_lane(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var area := DataLoader.load_area("stream2")
	var lanes: Array = area.get("lanes", [])
	t.assert_true(not lanes.is_empty(), "stream2.json should have lanes")
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var joined := _joined_facts(sheet)
	for raw in lanes:
		var name := str((raw as Dictionary).get("name", ""))
		t.assert_true(joined.find(name) >= 0, "ranger facts must name lane '%s'" % name)


func test_ranger_sheet_names_stream_trophy_fish(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var area := DataLoader.load_area("stream2")
	var trophy: Dictionary = area.get("trophy", {})
	var names := _species_names_by_id()
	var trophy_name: String = str(names.get(str(trophy.get("species_id", "")), ""))
	var season := str(trophy.get("season_id", ""))
	t.assert_true(trophy_name != "" and season != "", "stream2 trophy must resolve to a species name and season")
	# Pin the season explicitly so this test never relies on a previous test's
	# Clock state; the trophy fact must be listed regardless of season.
	var clk := _autoload("Clock")
	t.assert_true(clk != null, "Clock autoload missing")
	var prev_season := "spring"
	if clk != null:
		prev_season = str(clk.season_id)
		clk.season_id = "spring"
	var sheet: Dictionary = fs.build("old_ranger", "free")
	if clk != null:
		clk.season_id = prev_season
	var joined := _joined_facts(sheet)
	t.assert_true(joined.find(trophy_name) >= 0, "ranger facts must name the stream2 trophy fish '%s'" % trophy_name)
	t.assert_true(joined.find(season) >= 0, "ranger facts must name the trophy season '%s'" % season)
	t.assert_true(joined.find("5:00") >= 0 and joined.find("8:00") >= 0, "ranger facts must name the trophy hour window 5:00-8:00")


func test_ranger_sheet_names_hatch_hours_in_autumn(t) -> void:
	var fs := _autoload("FactSheet")
	var clk := _autoload("Clock")
	var h := _autoload("Hatch")
	t.assert_true(fs != null and clk != null and h != null, "FactSheet/Clock/Hatch autoload missing")
	if fs == null or clk == null or h == null:
		return
	var prev_season := str(clk.season_id)
	clk.season_id = "autumn"
	var active_hours: Array[int] = []
	for hour_i in range(0, 24):
		var active: Array = h.active("stream", "autumn", float(hour_i))
		if not active.is_empty():
			active_hours.append(hour_i)
	if active_hours.is_empty():
		clk.season_id = prev_season
	t.assert_true(not active_hours.is_empty(), "stream should have an autumn hatch window")
	t.assert_true(active_hours.size() >= 2, "stream should have several autumn hatch hours, not just one")
	if active_hours.is_empty():
		return
	var sheet: Dictionary = fs.build("old_ranger", "free")
	if clk != null:
		clk.season_id = prev_season
	var joined := _joined_facts(sheet)
	for hour_i in active_hours:
		var expected := "%d:00" % hour_i
		t.assert_true(joined.find(expected) >= 0, "ranger facts must list every autumn hatch hour as text like '%s'" % expected)


func test_ranger_sheet_names_mirror_pond_species(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var pond := DataLoader.load_area("pond")
	var caps: Dictionary = pond.get("species_caps", {})
	var names := _species_names_by_id()
	t.assert_true(not caps.is_empty(), "pond.json should have species_caps")
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var joined := _joined_facts(sheet)
	for id in caps.keys():
		var name: String = str(names.get(str(id), ""))
		t.assert_true(name != "" and joined.find(name) >= 0, "ranger facts must name Mirror Pond species '%s'" % name)


func test_shopkeeper_sheet_lists_rods_weakest_to_strongest(t) -> void:
	var fs := _autoload("FactSheet")
	var reg := _autoload("Registry")
	t.assert_true(fs != null and reg != null, "FactSheet/Registry autoload missing")
	if fs == null or reg == null:
		return
	var rods: Array = reg.items_of_type("rod")
	t.assert_true(rods.size() >= 2, "Registry should have at least 2 rods")
	var ordered := rods.duplicate(true)
	ordered.sort_custom(func(a: Variant, b: Variant) -> bool:
		return int((a as Dictionary).get("tier", 0)) < int((b as Dictionary).get("tier", 0))
	)
	# items.json is already tier-sorted, so a factsheet that just echoes the
	# registry order would pass. Force the registry to hand out rods from
	# strongest to weakest and require the facts to re-sort them.
	var saved_items: Array = reg._items_list.duplicate()
	reg._items_list.reverse()
	var sheet: Dictionary = fs.build("shopkeeper", "free")
	reg._items_list = saved_items
	var joined := _joined_facts(sheet)
	var last_pos := -1
	for raw in ordered:
		var rod := raw as Dictionary
		var name := str(rod.get("name", ""))
		var pos := joined.find(name)
		t.assert_true(pos >= 0, "shopkeeper facts must name rod '%s'" % name)
		if pos >= 0:
			t.assert_true(pos > last_pos, "rod order in facts must follow tier: '%s' must come after a weaker rod" % name)
			last_pos = pos