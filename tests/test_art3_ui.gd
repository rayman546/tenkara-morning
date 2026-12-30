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


func test_tenkara_theme_exists_and_applied_project_wide(t) -> void:
	t.assert_eq(str(ProjectSettings.get_setting("gui/theme/custom", "")), "res://game/ui/tenkara_theme.tres", "project-wide custom theme must be set to tenkara_theme.tres")
	t.assert_true(ResourceLoader.exists("res://game/ui/tenkara_theme.tres"), "tenkara_theme.tres must exist")
	var theme := load("res://game/ui/tenkara_theme.tres") as Theme
	t.assert_true(theme != null, "tenkara_theme.tres must load as Theme")
	if theme == null:
		return

	for variation in ["NotebookPanel", "ShopPanel", "CatchPanel", "DialoguePanel", "LabelPanel", "HudStripPanel"]:
		var sb := theme.get_stylebox("panel", variation) as StyleBoxTexture
		t.assert_true(sb != null, "missing StyleBoxTexture panel for %s" % variation)
		if sb != null:
			t.assert_true(sb.texture != null, "%s StyleBoxTexture has null texture" % variation)

	for st_name in ["normal", "hover", "pressed", "disabled"]:
		var bsb := theme.get_stylebox(st_name, "Button") as StyleBoxTexture
		t.assert_true(bsb != null and bsb.texture != null, "Button/%s StyleBoxTexture missing" % st_name)

	for tab_st in ["tab_selected", "tab_unselected"]:
		var tsb := theme.get_stylebox(tab_st, "TabContainer") as StyleBoxTexture
		t.assert_true(tsb != null and tsb.texture != null, "TabContainer/%s StyleBoxTexture missing" % tab_st)

	for bar_st in ["background", "fill"]:
		var psb := theme.get_stylebox(bar_st, "ProgressBar") as StyleBoxTexture
		t.assert_true(psb != null and psb.texture != null, "ProgressBar/%s StyleBoxTexture missing" % bar_st)


func test_title_screen_skip_flag_and_continue_visibility(t) -> void:
	var title_script := load("res://game/ui/title_screen.gd")
	t.assert_true(title_script != null, "title_screen.gd must load")
	if title_script != null:
		t.assert_true(title_script.call("should_skip_title", "1", PackedStringArray()), "TENKARA_SKIP_TITLE=1 should skip")
		t.assert_true(title_script.call("should_skip_title", "", PackedStringArray(["--skip-title"])), "--skip-title arg should skip")
		t.assert_true(not title_script.call("should_skip_title", "", PackedStringArray()), "default should not skip title")

	var title_scene := load("res://game/scenes/title.tscn") as PackedScene
	t.assert_true(title_scene != null, "title.tscn must load")
	if title_scene == null:
		return
	var title := title_scene.instantiate()
	var st := Engine.get_main_loop() as SceneTree
	st.root.add_child(title)

	var keyart := title.find_child("TitleKeyArt", true, false) as TextureRect
	var logo := title.find_child("TitleLogo", true, false) as TextureRect
	var cont_btn := title.find_child("ContinueButton", true, false) as Button
	var new_btn := title.find_child("NewMorningButton", true, false) as Button
	var quit_btn := title.find_child("QuitButton", true, false) as Button
	t.assert_true(keyart != null and keyart.texture != null, "TitleKeyArt missing or null texture")
	t.assert_true(logo != null and logo.texture != null, "TitleLogo missing or null texture")
	t.assert_true(new_btn != null and quit_btn != null, "New Game / Quit buttons missing")
	var sv := _autoload("Save")
	if cont_btn != null and sv != null:
		var has_sv: bool = sv.call("has_save", 0)
		t.assert_eq(cont_btn.visible, has_sv, "ContinueButton visibility must match Save.has_save(0)")

	# Synchronous free: the frameless runner never processes queue_free, so a
	# deferred delete would leak the TitleScreen (its _unhandled_input eats the
	# next screen's first d-pad press) into later tests.
	st.root.remove_child(title)
	title.free()


func test_camera_pullback_tunables_applied(t) -> void:
	var tuning: Variant = _load_json("res://data/tuning.json")
	t.assert_true(tuning is Dictionary, "tuning.json must parse")
	if not (tuning is Dictionary):
		return
	var td := tuning as Dictionary
	t.assert_true(td.has("cam_base_offset_y") and float(td["cam_base_offset_y"]) > 5.0, "cam_base_offset_y tunable > 5.0")
	t.assert_true(td.has("cam_base_offset_z") and float(td["cam_base_offset_z"]) > 8.0, "cam_base_offset_z tunable > 8.0")
	t.assert_true(td.has("cam_fov") and float(td["cam_fov"]) >= 28.0, "cam_fov tunable present")

	var stream_scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(stream_scene != null, "stream2.tscn must load")
	if stream_scene == null:
		return
	# stream2.json carries its own "camera" block; its offsets win over tuning.
	var want_y := float(td["cam_base_offset_y"])
	var want_z := float(td["cam_base_offset_z"])
	var s2: Variant = _load_json("res://data/areas/stream2.json")
	if s2 is Dictionary and (s2 as Dictionary).get("camera", null) is Dictionary:
		var camo: Dictionary = (s2 as Dictionary)["camera"]
		if camo.has("offset_y"):
			want_y = float(camo["offset_y"])
		if camo.has("offset_z"):
			want_z = float(camo["offset_z"])
	var area := stream_scene.instantiate()
	var st := Engine.get_main_loop() as SceneTree
	st.root.add_child(area)
	var cam := area.get_node_or_null("Camera3D") as Camera3D
	t.assert_true(cam != null, "Camera3D missing in stream2")
	if cam != null:
		t.assert_near(cam.fov, float(td["cam_fov"]), 0.01, "Camera3D fov must match cam_fov")
		var off: Vector3 = area.get("_cam_offset")
		t.assert_near(off.y, want_y, 0.01, "_cam_offset.y matches tuning/stream2 camera override")
		t.assert_near(off.z, want_z, 0.01, "_cam_offset.z matches tuning/stream2 camera override")
	area.queue_free()


func test_character_scale_64_vs_128_same_world_height_and_feet(t) -> void:
	var c64 := CharacterSprite.new()
	var st := Engine.get_main_loop() as SceneTree
	st.root.add_child(c64)
	c64.setup("angler")

	# Build a temporary 128x128 stand-in by upscaling idle_front_0.png 2x NEAREST into user://
	var tmp_dir := "user://tmp_art3_char128"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(tmp_dir))
	var src_tex := load("res://game/assets/characters/angler/idle_front_0.png") as Texture2D
	t.assert_true(src_tex != null, "angler idle_front_0.png must load")
	if src_tex == null:
		c64.queue_free()
		return
	var img: Image = src_tex.get_image().duplicate()
	img.resize(128, 128, Image.INTERPOLATE_NEAREST)
	img.save_png(tmp_dir + "/idle_front_0.png")

	var m128 := {
		"name": "angler_128_test",
		"cell": [128, 128],
		"anchor": [64, 124],
		"ppu": 64,
		"views": ["front"],
		"anims": {
			"idle": {"frames": 1, "fps": 4, "loop": true}
		}
	}
	var mf := FileAccess.open(tmp_dir + "/manifest.json", FileAccess.WRITE)
	mf.store_string(JSON.stringify(m128))
	mf.close()

	var c128 := CharacterSprite.new()
	st.root.add_child(c128)
	t.assert_true(c128.has_method("setup_from_dir"), "CharacterSprite needs setup_from_dir()")
	if c128.has_method("setup_from_dir"):
		c128.call("setup_from_dir", tmp_dir)
		t.assert_near(c64.call("get_world_height_m"), c128.call("get_world_height_m"), 0.001, "64px and 128px characters must have identical world height")
		t.assert_near(c64.call("get_feet_world_y"), c128.call("get_feet_world_y"), 0.001, "64px and 128px characters must have identical foot Y")
		t.assert_near(c128.call("get_feet_world_y"), 0.0, 0.001, "feet must sit on node origin y=0")

	# Clean up temp files
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_dir + "/idle_front_0.png"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_dir + "/manifest.json"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp_dir))
	c64.queue_free()
	c128.queue_free()
