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


func test_every_item_icon_and_insect_sprite_loads(t) -> void:
	var items_data: Variant = _load_json("res://data/items.json")
	var insects_data: Variant = _load_json("res://data/insects.json")
	t.assert_true(items_data is Dictionary and insects_data is Dictionary, "items.json and insects.json must parse")
	if not (items_data is Dictionary) or not (insects_data is Dictionary):
		return

	var seen_flies: Dictionary = {}
	for raw in (items_data as Dictionary).get("items", []):
		var it := raw as Dictionary
		var iid := str(it.get("id", ""))
		var itype := str(it.get("type", ""))
		if itype == "fly":
			seen_flies[iid] = true
		if itype in ["rod", "line", "tippet", "fly", "gear"]:
			var icon_path := str(it.get("icon", ""))
			t.assert_true(icon_path != "", "item %s missing icon path" % iid)
			if icon_path != "":
				t.assert_true(ResourceLoader.exists(icon_path), "missing icon resource %s" % icon_path)
				var tex: Texture2D = load(icon_path) as Texture2D
				t.assert_true(tex != null, "failed to load icon %s" % icon_path)
				if tex != null:
					if itype == "rod" or (itype == "gear" and iid != "gear_nippers"):
						t.assert_eq(tex.get_size(), Vector2(128, 128), "%s size" % iid)
					elif itype == "line" or itype == "tippet" or iid == "gear_nippers":
						t.assert_eq(tex.get_size(), Vector2(96, 96), "%s size" % iid)
					elif itype == "fly":
						t.assert_eq(tex.get_size(), Vector2(96, 64), "%s size" % iid)

	t.assert_true(seen_flies.has("fly_futsuu_kebari"), "missing fly_futsuu_kebari")
	t.assert_true(seen_flies.has("fly_stonefly_nymph"), "missing fly_stonefly_nymph")

	for raw in (insects_data as Dictionary).get("insects", []):
		var ins := raw as Dictionary
		var ins_id := str(ins.get("id", ""))
		var sp_path := str(ins.get("sprite", ""))
		t.assert_true(sp_path != "", "insect %s missing sprite path" % ins_id)
		if sp_path != "":
			t.assert_true(ResourceLoader.exists(sp_path), "missing insect sprite %s" % sp_path)
			var tex: Texture2D = load(sp_path) as Texture2D
			t.assert_true(tex != null, "failed to load insect sprite %s" % sp_path)
			if tex != null:
				t.assert_eq(tex.get_size(), Vector2(160, 112), "insect %s size" % ins_id)


func test_new_flies_buyable_and_match_hatches(t) -> void:
	var g := _autoload("Game")
	var econ := _autoload("Economy")
	var h := _autoload("Hatch")
	t.assert_true(g != null and econ != null and h != null, "Game/Economy/Hatch required")
	if g == null or econ == null or h == null:
		return

	var cat_ids: Dictionary = {}
	for raw in econ.shop_catalog():
		var it := raw as Dictionary
		cat_ids[str(it.get("id", ""))] = true
	t.assert_true(cat_ids.has("fly_futsuu_kebari"), "fly_futsuu_kebari missing from shop_catalog")
	t.assert_true(cat_ids.has("fly_stonefly_nymph"), "fly_stonefly_nymph missing from shop_catalog")

	t.assert_true(h.fly_matches("fly_stonefly_nymph", "stonefly"), "stonefly nymph must match stonefly")
	t.assert_true(h.fly_matches("fly_futsuu_kebari", "caddis"), "futsuu kebari must match caddis")
	t.assert_true(h.fly_matches("fly_futsuu_kebari", "bwo"), "futsuu kebari must match bwo")

	var prev_money: int = g.money
	var prev_owned: Array = g.owned_items.duplicate()
	g.money = 200
	var r1: Dictionary = econ.buy_item("fly_futsuu_kebari")
	var r2: Dictionary = econ.buy_item("fly_stonefly_nymph")
	t.assert_true(bool(r1.get("ok", false)), "buy fly_futsuu_kebari ok")
	t.assert_true(bool(r2.get("ok", false)), "buy fly_stonefly_nymph ok")
	t.assert_true(g.owned_items.has("fly_futsuu_kebari"), "owned_items should have fly_futsuu_kebari")
	t.assert_true(g.owned_items.has("fly_stonefly_nymph"), "owned_items should have fly_stonefly_nymph")

	g.money = prev_money
	g.owned_items = prev_owned


func test_shop_rows_have_icons_and_preview_is_2x(t) -> void:
	var shop_scene := load("res://game/ui/shop_panel.tscn") as PackedScene
	t.assert_true(shop_scene != null, "shop_panel.tscn must load")
	if shop_scene == null:
		return
	var shop := shop_scene.instantiate()
	var st := Engine.get_main_loop() as SceneTree
	st.root.add_child(shop)
	shop.open()
	shop.move_selection(1)

	var cat_list := shop.find_child("CatalogList", true, false)
	t.assert_true(cat_list != null and cat_list.get_child_count() > 0, "CatalogList must have buttons")
	if cat_list != null and cat_list.get_child_count() > 0:
		var btn := cat_list.get_child(0) as Button
		t.assert_true(btn != null and btn.icon != null, "shop row button must have icon")
		if btn != null:
			t.assert_eq(btn.expand_icon, false, "shop row icon must stay 1x (expand_icon=false)")
			t.assert_eq(btn.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "shop row icon must use NEAREST")

	var prev_icon := shop.find_child("PreviewIcon", true, false) as TextureRect
	t.assert_true(prev_icon != null, "PreviewIcon TextureRect missing")
	if prev_icon != null:
		t.assert_true(prev_icon.texture != null, "PreviewIcon texture is null")
		t.assert_eq(prev_icon.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "PreviewIcon must use NEAREST")
		if prev_icon.texture != null:
			t.assert_eq(prev_icon.custom_minimum_size, prev_icon.texture.get_size() * 2.0, "PreviewIcon must be exact 2x size")

	var shop_box := shop.get_node_or_null("ShopBox") as PanelContainer
	t.assert_true(shop_box != null, "ShopBox missing")
	if shop_box != null:
		var sb := shop_box.get_theme_stylebox("panel")
		var ok_bg := (sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a >= 0.95) or (sb is StyleBoxTexture and (sb as StyleBoxTexture).texture != null)
		t.assert_true(ok_bg, "ShopBox must have opaque StyleBoxFlat or StyleBoxTexture")

	shop.queue_free()


func test_notebook_gear_and_stream_tabs_show_textures(t) -> void:
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	t.assert_true(g != null and clk != null, "Game/Clock required")
	if g == null or clk == null:
		return

	var prev_area: String = g.current_area_id
	var prev_season: String = clk.season_id
	var prev_hour: float = clk.hour
	clk.season_id = "spring"
	clk.hour = 6.5
	g.load_area("stream2")

	var nb_scene := load("res://game/ui/notebook_panel.tscn") as PackedScene
	t.assert_true(nb_scene != null, "notebook_panel.tscn must load")
	if nb_scene == null:
		return
	var nb := nb_scene.instantiate()
	var st := Engine.get_main_loop() as SceneTree
	st.root.add_child(nb)
	nb.open()

	var gear_icons := nb.find_child("GearIcons", true, false)
	t.assert_true(gear_icons != null, "GearIcons container missing")
	if gear_icons != null:
		var tex_count := 0
		for ch in gear_icons.get_children():
			var tr := ch.find_child("Icon", true, false) as TextureRect
			if tr != null and tr.texture != null:
				t.assert_eq(tr.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "Gear icon must use NEAREST")
				tex_count += 1
		t.assert_true(tex_count >= 4, "expected at least 4 equipped item icons in GearIcons, got %d" % tex_count)

	var hatch_icons := nb.find_child("HatchIcons", true, false)
	t.assert_true(hatch_icons != null, "HatchIcons container missing")
	if hatch_icons != null:
		var h_count := 0
		for ch in hatch_icons.get_children():
			var tr := ch.find_child("Icon", true, false) as TextureRect
			if tr != null and tr.texture != null:
				t.assert_eq(tr.texture.get_size(), Vector2(160, 112), "Hatch insect sprite must be 160x112")
				t.assert_eq(tr.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "Hatch insect must use NEAREST")
				h_count += 1
		t.assert_true(h_count >= 1, "expected >= 1 active insect sprite in Stream tab")

	var grid := nb.find_child("CatalogGrid", true, false) as GridContainer
	t.assert_true(grid != null and grid.columns == 4, "CatalogGrid must have 4 columns")

	var nb_box := nb.get_node_or_null("NotebookBox") as PanelContainer
	if nb_box != null:
		var sb := nb_box.get_theme_stylebox("panel")
		var ok_bg := (sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a >= 0.95) or (sb is StyleBoxTexture and (sb as StyleBoxTexture).texture != null)
		t.assert_true(ok_bg, "NotebookBox must have opaque StyleBoxFlat or StyleBoxTexture")

	nb.close()
	nb.queue_free()
	clk.season_id = prev_season
	clk.hour = prev_hour
	if prev_area != "":
		g.load_area(prev_area)


func test_hatch_check_popup_and_opaque_catch_panel(t) -> void:
	var g := _autoload("Game")
	var clk := _autoload("Clock")
	var h := _autoload("Hatch")
	t.assert_true(g != null and clk != null and h != null, "Game/Clock/Hatch required")
	if g == null or clk == null or h == null:
		return

	var prev_area: String = g.current_area_id
	var prev_season: String = clk.season_id
	var prev_hour: float = clk.hour
	clk.season_id = "spring"
	clk.hour = 6.5
	g.load_area("stream2")

	var hud_scene := load("res://game/ui/fishing_hud.tscn") as PackedScene
	t.assert_true(hud_scene != null, "fishing_hud.tscn must load")
	if hud_scene == null:
		return
	var hud := hud_scene.instantiate()
	var st := Engine.get_main_loop() as SceneTree
	st.root.add_child(hud)

	var catch_panel := hud.get_node_or_null("CatchPanel") as PanelContainer
	t.assert_true(catch_panel != null, "CatchPanel missing")
	if catch_panel != null:
		var sb := catch_panel.get_theme_stylebox("panel")
		var ok_bg := (sb is StyleBoxFlat and (sb as StyleBoxFlat).bg_color.a >= 0.95) or (sb is StyleBoxTexture and (sb as StyleBoxTexture).texture != null)
		t.assert_true(ok_bg, "CatchPanel must have opaque StyleBoxFlat or StyleBoxTexture")

	h.inspect("stream", "flip_rock")
	var popup := hud.get_node_or_null("HatchPopup") as PanelContainer
	t.assert_true(popup != null and popup.visible, "HatchPopup should be visible after Hatch.inspect")
	if popup != null:
		var row := popup.find_child("HatchRow", true, false)
		t.assert_true(row != null and row.get_child_count() >= 1, "HatchPopup should show active insect sprites")
		if row != null and row.get_child_count() >= 1:
			var tr := row.get_child(0).find_child("Icon", true, false) as TextureRect
			t.assert_true(tr != null and tr.texture != null, "HatchPopup insect Icon texture missing")
			if tr != null and tr.texture != null:
				t.assert_eq(tr.texture.get_size(), Vector2(160, 112), "HatchPopup insect size 160x112")
				t.assert_eq(tr.texture_filter, CanvasItem.TEXTURE_FILTER_NEAREST, "HatchPopup insect NEAREST")

	hud.queue_free()
	clk.season_id = prev_season
	clk.hour = prev_hour
	if prev_area != "":
		g.load_area(prev_area)
