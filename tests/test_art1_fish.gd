extends Node


func _autoload(name: String) -> Node:
	var st := Engine.get_main_loop() as SceneTree
	if st == null or st.root == null:
		return null
	return st.root.get_node_or_null(name)


func _load_json(path: String) -> Variant:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func test_every_species_has_loadable_160x80_sprite(t) -> void:
	var data: Variant = _load_json("res://data/species.json")
	t.assert_true(data is Dictionary, "species.json should parse as Dictionary")
	if not (data is Dictionary):
		return
	var species_list: Array = (data as Dictionary).get("species", [])
	t.assert_true(species_list.size() >= 12, "expected at least 12 species, got %d" % species_list.size())

	var expected_new := [
		"fish_amago_t2",
		"fish_ayu_t1",
		"fish_kajika_t1",
		"fish_crucian_t1",
		"fish_bluegill_t2",
	]
	var seen_ids: Dictionary = {}
	for raw in species_list:
		var s := raw as Dictionary
		var sid := str(s.get("id", ""))
		seen_ids[sid] = true
		var sprite_path := str(s.get("sprite", ""))
		t.assert_true(sprite_path != "", "species %s missing sprite path" % sid)
		if sprite_path == "":
			continue
		t.assert_true(ResourceLoader.exists(sprite_path), "sprite resource missing: %s" % sprite_path)
		var tex: Texture2D = load(sprite_path) as Texture2D
		t.assert_true(tex != null, "failed to load sprite Texture2D: %s" % sprite_path)
		if tex != null:
			t.assert_eq(tex.get_width(), 160, "%s width" % sid)
			t.assert_eq(tex.get_height(), 80, "%s height" % sid)

	for nid in expected_new:
		t.assert_true(seen_ids.has(nid), "missing new species %s in species.json" % nid)


func test_new_species_in_areas_and_items(t) -> void:
	var stream_data: Variant = _load_json("res://data/areas/stream2.json")
	var pond_data: Variant = _load_json("res://data/areas/pond.json")
	var items_data: Variant = _load_json("res://data/items.json")
	t.assert_true(stream_data is Dictionary and pond_data is Dictionary and items_data is Dictionary, "data files must parse")

	var stream_caps: Dictionary = (stream_data as Dictionary).get("species_caps", {})
	for sid in ["fish_amago_t2", "fish_ayu_t1", "fish_kajika_t1"]:
		t.assert_true(stream_caps.has(sid), "stream2.json missing %s in species_caps" % sid)
	t.assert_eq(stream_caps.size(), 6, "stream should have 6 species")

	var pond_caps: Dictionary = (pond_data as Dictionary).get("species_caps", {})
	for sid in ["fish_crucian_t1", "fish_bluegill_t2"]:
		t.assert_true(pond_caps.has(sid), "pond.json missing %s in species_caps" % sid)
	t.assert_eq(pond_caps.size(), 5, "pond should have 5 species")

	var items_by_id: Dictionary = {}
	for raw in (items_data as Dictionary).get("items", []):
		var it := raw as Dictionary
		items_by_id[str(it.get("id", ""))] = it
	for sid in ["fish_amago_t2", "fish_ayu_t1", "fish_kajika_t1", "fish_crucian_t1", "fish_bluegill_t2"]:
		t.assert_true(items_by_id.has(sid), "items.json missing %s" % sid)
		if items_by_id.has(sid):
			var it: Dictionary = items_by_id[sid]
			t.assert_eq(str(it.get("type", "")), "fish", "%s item type" % sid)
			t.assert_true(int(it.get("base_price", 0)) > 0, "%s base_price > 0" % sid)


func test_catch_panel_shows_2x_nearest_fish_sprite(t) -> void:
	var f := _autoload("Fishing")
	var g := _autoload("Game")
	t.assert_true(f != null and g != null, "Fishing/Game autoloads required")
	if f == null or g == null:
		return

	var hud_scene := load("res://game/ui/fishing_hud.tscn") as PackedScene
	t.assert_true(hud_scene != null, "fishing_hud.tscn must load")
	if hud_scene == null:
		return
	var hud := hud_scene.instantiate()
	var st := Engine.get_main_loop() as SceneTree
	st.root.add_child(hud)

	var prev_state: String = f.state
	var prev_catch: Dictionary = f.current_catch.duplicate()
	f.state = "CAUGHT"
	f.current_catch = {
		"species_id": "fish_amago_t2",
		"name": "Amago",
		"tier": 2,
		"length_cm": 24.5,
	}
	hud._process(0.016)

	var sprite_node := hud.get_node_or_null("CatchPanel/VBox/FishSprite") as TextureRect
	t.assert_true(sprite_node != null, "CatchPanel/VBox/FishSprite TextureRect missing")
	if sprite_node != null:
		t.assert_true(sprite_node.texture != null, "CatchPanel FishSprite texture is null")
		# SwimIcon reserves the swim frame footprint for every fish, swim and still
		# alike: the 160x80 still box scaled by 176/160 x 104/80 at the 2x catch
		# panel art scale (352x208).
		t.assert_eq(sprite_node.custom_minimum_size, Vector2(352, 208), "CatchPanel FishSprite should reserve the 2x swim footprint (352x208)")
		t.assert_eq(sprite_node.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "CatchPanel FishSprite must use TEXTURE_FILTER_NEAREST")
		# The still draws centered inside the footprint at 2x (a 320x160 drawn
		# rect): SwimIcon pads the 160x80 still to the 176x104 swim frame geometry
		# (symmetric margins) and aspect-fits it into the 352x208 box, exactly like
		# a swim frame. No node scale (Containers reset it on every sort).
		var tex_size: Vector2 = sprite_node.texture.get_size()
		t.assert_eq(tex_size, Vector2(176, 104), "the still is padded to the 176x104 swim frame geometry")
		t.assert_eq(sprite_node.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED, "the padded still aspect-fits the footprint like a swim frame")
		t.assert_eq(sprite_node.scale, Vector2.ONE, "no node scale: containers reset it")
		var fit: float = minf(sprite_node.custom_minimum_size.x / tex_size.x, sprite_node.custom_minimum_size.y / tex_size.y)
		t.assert_eq(Vector2(160, 80) * fit, Vector2(320, 160), "the still must draw at 2x (a 320x160 rect) inside the reserved footprint")
		var at := sprite_node.texture as AtlasTexture
		t.assert_true(at != null and at.region == Rect2(0, 0, 160, 80) and at.margin == Rect2(8, 12, 16, 24),
				"the 2x still must stay centered in the reserved footprint (symmetric 8/12 px padding)")

	f.state = prev_state
	f.current_catch = prev_catch
	hud.queue_free()


func test_catalog_shows_caught_and_uncaught_silhouettes(t) -> void:
	var j := _autoload("Journal")
	t.assert_true(j != null, "Journal autoload required")
	if j == null:
		return
	j.clear()
	j.record({"species_id": "fish_amago_t2", "name": "Amago", "tier": 2, "length_cm": 25.0}, "stream")

	var nb_scene := load("res://game/ui/notebook_panel.tscn") as PackedScene
	t.assert_true(nb_scene != null, "notebook_panel.tscn must load")
	if nb_scene == null:
		return
	var nb := nb_scene.instantiate()
	var st := Engine.get_main_loop() as SceneTree
	st.root.add_child(nb)
	nb.refresh()

	var grid := nb.find_child("CatalogGrid", true, false)
	t.assert_true(grid != null, "CatalogGrid node missing in NotebookPanel")
	if grid != null:
		t.assert_true(grid.get_child_count() >= 12, "CatalogGrid should show all 12 species, got %d" % grid.get_child_count())
		var found_caught := false
		var found_silhouette := false
		for card in grid.get_children():
			var icon := card.find_child("Icon", true, false) as TextureRect
			var lbl := card.find_child("NameLabel", true, false) as Label
			if icon == null or lbl == null:
				continue
			if str(card.name) == "fish_amago_t2":
				found_caught = true
				t.assert_true(icon.modulate.r > 0.8, "caught fish icon should be full color")
				t.assert_true(lbl.text.find("Amago") >= 0, "caught fish label should show species name")
			elif str(card.name) == "fish_bluegill_t2":
				found_silhouette = true
				t.assert_true(icon.modulate.r < 0.25 and icon.modulate.g < 0.25 and icon.modulate.b < 0.25, "uncaught fish should be dark silhouette")
				t.assert_true(lbl.text.find("???") >= 0, "uncaught fish label should show ???")
		t.assert_true(found_caught, "CatalogGrid missing caught card fish_amago_t2")
		t.assert_true(found_silhouette, "CatalogGrid missing uncaught card fish_bluegill_t2")

	j.clear()
	nb.queue_free()


func test_surge_banner_does_not_overlap_fight_panel(t) -> void:
	var hud_scene := load("res://game/ui/fishing_hud.tscn") as PackedScene
	t.assert_true(hud_scene != null, "fishing_hud.tscn must load")
	if hud_scene == null:
		return
	var hud := hud_scene.instantiate()
	var st := Engine.get_main_loop() as SceneTree
	st.root.add_child(hud)
	await st.process_frame

	var rise := hud.get_node_or_null("RiseBanner") as Control
	var fight := hud.get_node_or_null("FightPanel") as Control
	var hint := hud.get_node_or_null("ContextHintPanel") as Control
	t.assert_true(rise != null and fight != null and hint != null, "HUD panels missing")
	if rise != null and fight != null and hint != null:
		var r_rect: Rect2 = rise.get_rect()
		var f_rect: Rect2 = fight.get_rect()
		var h_rect: Rect2 = hint.get_rect()
		t.assert_true(not r_rect.intersects(f_rect), "RiseBanner %s overlaps FightPanel %s" % [str(r_rect), str(f_rect)])
		t.assert_true(not f_rect.intersects(h_rect), "FightPanel %s overlaps ContextHintPanel %s" % [str(f_rect), str(h_rect)])

	hud.queue_free()


func test_every_new_species_catchable_in_its_area(t) -> void:
	var f := _autoload("Fishing")
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	t.assert_true(f != null and g != null and clk != null, "Fishing/Game/Clock autoloads required")
	if f == null or g == null or clk == null:
		return

	var prev_area: String = g.current_area_id
	var prev_season: String = clk.season_id
	var prev_hour: float = clk.hour
	var prev_day: int = clk.day

	# Approved bite tables put ayu out of season in early spring (days 1-5) and
	# in it mid (6-9) / late (10-14): sit in mid-spring for the pick sweep.
	clk.season_id = "spring"
	clk.hour = 10.0
	clk.day = int(round(float(int(clk.get("_days_per_season"))) * 8.0 / 14.0))

	g.load_area("stream2")
	var stream_seen: Dictionary = {}
	for _i in 200:
		var sid: String = f._pick_natural_species("stream")
		stream_seen[sid] = true
	for sid in ["fish_amago_t2", "fish_ayu_t1", "fish_kajika_t1"]:
		t.assert_true(stream_seen.has(sid), "stream _pick_natural_species never picked %s" % sid)

	g.load_area("pond")
	var pond_seen: Dictionary = {}
	for _i in 200:
		var sid: String = f._pick_natural_species("pond")
		pond_seen[sid] = true
	for sid in ["fish_crucian_t1", "fish_bluegill_t2"]:
		t.assert_true(pond_seen.has(sid), "pond _pick_natural_species never picked %s" % sid)

	clk.season_id = prev_season
	clk.hour = prev_hour
	clk.day = prev_day
	if prev_area != "":
		g.load_area(prev_area)
