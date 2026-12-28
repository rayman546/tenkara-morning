extends RefCounted
# The old "stream" area was retired (data/areas/stream.json deleted) in favour
# of "stream2"; its species still live under the "stream" ecology in
# species.json / hatches.json. These tests keep the old stream assertions
# against the stream2 area and the surviving "stream" ecology data.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func test_stream2_has_6_species_4_insects_and_lanes(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var area: Dictionary = g.load_area("stream2")
	t.assert_true(not area.is_empty(), "stream2 area must load")
	t.assert_eq((area.get("species_caps", {}) as Dictionary).size(), 6, "stream2 should have 6 species")
	t.assert_eq((area.get("lanes", []) as Array).size(), 8, "stream2 should have 8 lanes")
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
	t.assert_true(g.is_trophy_active("stream2", "autumn", 6.5), "trophy active at autumn dawn")
	t.assert_true(not g.is_trophy_active("stream2", "spring", 6.5), "trophy inactive in spring")
	t.assert_true(not g.is_trophy_active("stream2", "autumn", 14.0), "trophy inactive at autumn afternoon")


func test_autoplay_stream2_finishes(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var verdict: Dictionary = g.autoplay("stream2", 1)
	t.assert_true(bool(verdict.get("finished", false)), "autoplay stream2 must finish")
	t.assert_true(bool(verdict.get("trophy_landed", false)), "autoplay stream2 must land trophy")
	t.assert_eq((verdict.get("stuck", ["err"]) as Array).size(), 0, "autoplay stream2 must have no stuck states")


func test_spring_and_autumn_palettes_differ(t) -> void:
	var d := DataLoader.load_dict("res://data/seasons.json", ["seasons"])
	var seasons: Array = d.get("seasons", [])
	t.assert_true(seasons.size() >= 2, "need >= 2 seasons")
	if seasons.size() < 2:
		return
	var sp: Dictionary = {}
	var au: Dictionary = {}
	for raw in seasons:
		var rec := raw as Dictionary
		match str(rec.get("id", "")):
			"spring":
				sp = rec
			"autumn":
				au = rec
	t.assert_true(not sp.is_empty() and not au.is_empty(), "seasons must carry spring and autumn")
	if sp.is_empty() or au.is_empty():
		return
	t.assert_true(sp.has("foliage_color") and au.has("foliage_color"), "seasons must have foliage_color")
	t.assert_true(sp.get("sky_color") != au.get("sky_color"), "spring and autumn sky_color must differ")
	t.assert_true(sp.get("foliage_color") != au.get("foliage_color"), "spring and autumn foliage_color must differ")