extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func test_stream_has_3_species_4_insects_6_lanes(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var area: Dictionary = g.load_area("stream")
	t.assert_eq((area.get("species_caps", {}) as Dictionary).size(), 6, "stream should have 6 species")
	t.assert_eq((area.get("lanes", []) as Array).size(), 6, "stream should have 6 lanes")
	var ins: Dictionary = DataLoader.load_dict("res://data/insects.json", ["insects"])
	t.assert_true((ins.get("insects", []) as Array).size() >= 4, "insects.json should have >= 4 insects")
	var hd: Dictionary = DataLoader.load_dict("res://data/hatches.json", ["hatches"])
	var stream_insects: Array[String] = []
	for raw in hd.get("hatches", []):
		var h := raw as Dictionary
		if str(h.get("area_id", "")) == "stream":
			for iid in h.get("insects", []):
				if not stream_insects.has(str(iid)):
					stream_insects.append(str(iid))
	t.assert_eq(stream_insects.size(), 4, "stream should have 4 active insects across hatches")


func test_trophy_only_in_autumn_dawn(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	t.assert_true(g.is_trophy_active("stream", "autumn", 6.5), "trophy active at autumn dawn")
	t.assert_true(not g.is_trophy_active("stream", "spring", 6.5), "trophy inactive in spring")
	t.assert_true(not g.is_trophy_active("stream", "autumn", 14.0), "trophy inactive at autumn afternoon")


func test_autoplay_stream_finishes(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var verdict: Dictionary = g.autoplay("stream", 1)
	t.assert_true(bool(verdict.get("finished", false)), "autoplay stream must finish")
	t.assert_true(bool(verdict.get("trophy_landed", false)), "autoplay stream must land trophy")
	t.assert_eq((verdict.get("stuck", ["err"]) as Array).size(), 0, "autoplay stream must have no stuck states")


func test_spring_and_autumn_palettes_differ(t) -> void:
	var d := DataLoader.load_dict("res://data/seasons.json", ["seasons"])
	var seasons: Array = d.get("seasons", [])
	t.assert_true(seasons.size() >= 2, "need >= 2 seasons")
	if seasons.size() < 2:
		return
	var sp: Dictionary = seasons[0]
	var au: Dictionary = seasons[1]
	t.assert_true(sp.has("foliage_color") and au.has("foliage_color"), "seasons must have foliage_color")
	t.assert_true(sp.get("sky_color") != au.get("sky_color"), "spring and autumn sky_color must differ")
	t.assert_true(sp.get("foliage_color") != au.get("foliage_color"), "spring and autumn foliage_color must differ")
