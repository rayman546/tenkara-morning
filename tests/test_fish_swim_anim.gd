extends Node
# Failing-test job j1-tests: swim loops on the catch card and in the notebook.
# Contract under test (not yet implemented — every call is guarded so the suite FAILs red, never
# SCRIPT ERRORs):
#   * Game.get_species_swim(species_id) -> {"frames": Array[Texture2D] (each 176x104), "fps": float}
#     for species with game/assets/fish/swim/<id>_swim.json, {} otherwise. Cached: same Array instance
#     on the second call.
#   * game/ui/swim_icon.gd: class_name SwimIcon (Control subclass). set_species(id) shows the swim
#     loop when one exists, else the still from Game.get_species_texture. _process(1.0/fps) advances
#     one frame and wraps at the end. Swim minimum/custom size = still size x 176/160 x 104/80
#     (i.e. 176x104) so the strip margins do not shrink the fish.
#   * Real callers: fishing_hud catch panel and notebook species entries instantiate SwimIcon.


const SWIM_DIR := "res://game/assets/fish/swim/"
const SWIM_ICON_PATH := "res://game/ui/swim_icon.gd"


func _autoload(name: String) -> Node:
	var st := Engine.get_main_loop() as SceneTree
	if st == null or st.root == null:
		return null
	return st.root.get_node_or_null(name)


func _load_json(path: String) -> Variant:
	if not ResourceLoader.exists(path):
		return null
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())


func _expected_swim_count() -> int:
	var m: Variant = _load_json("res://art/incoming/swim_gemini_2026-12-16/MAP.json")
	if not (m is Dictionary):
		return 0
	var dict: Dictionary = m as Dictionary
	var skip_set: Array[String] = []
	var skip: Variant = dict.get("skip", [])
	if skip is Array:
		for s in skip as Array:
			if s is String:
				skip_set.append(s)
	var n := 0
	var gem: Variant = dict.get("gemini", {})
	if gem is Dictionary:
		for f in (gem as Dictionary).keys():
			if not skip_set.has(f):
				n += 1
	var kit: Variant = dict.get("sprite_kit", {})
	if kit is Dictionary:
		for f in (kit as Dictionary).keys():
			if not skip_set.has(f):
				n += 1
	return n

func _swim_json_ids() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(SWIM_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with("_swim.json"):
			out.append(fname.trim_suffix("_swim.json"))
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


func _swim_of(g: Node, sid: String) -> Dictionary:
	if g.has_method("get_species_swim"):
		var v: Variant = g.call("get_species_swim", sid)
		if v is Dictionary:
			return v as Dictionary
	return {}


func _find_swim_icon(root: Node) -> Control:
	if root == null:
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n := stack.pop_back() as Node
		for c in n.get_children():
			var cn := c as Node
			if cn == null:
				continue
			var sc := cn.get_script() as Script
			if sc != null and sc.resource_path == SWIM_ICON_PATH:
				return cn as Control
			stack.append(cn)
	return null


func test_api_swim_data_for_every_swim_species(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload required")
	if g == null:
		return
	var ids := _swim_json_ids()
	var expected_count := _expected_swim_count()
	t.assert_true(expected_count > 0, "MAP.json must define swim species")
	if expected_count > 0:
		t.assert_eq(ids.size(), expected_count,
				"swim json count must match the MAP.json entries")
	for sid in ids:
		t.assert_true(g.has_method("get_species_swim"), "Game.get_species_swim(species_id) is missing")
		var spec: Variant = _load_json(SWIM_DIR + sid + "_swim.json")
		t.assert_true(spec is Dictionary, "%s: swim json must parse" % sid)
		if not (spec is Dictionary):
			continue
		var exp_frames: int = int((spec as Dictionary).get("frames", 0))
		var exp_w: int = int((spec as Dictionary).get("frame_w", 0))
		var exp_h: int = int((spec as Dictionary).get("frame_h", 0))
		var swim := _swim_of(g, sid)
		var frames_raw: Variant = swim.get("frames", null)
		t.assert_true(frames_raw is Array, "%s: swim data needs an Array of frames, got %s" % [sid, swim.keys()])
		if not (frames_raw is Array):
			continue
		var frames: Array = frames_raw
		t.assert_eq(frames.size(), exp_frames, "%s: swim frame count must match its json" % sid)
		t.assert_near(float(swim.get("fps", 0.0)), float((spec as Dictionary).get("fps", 0.0)), 0.001,
				"%s: swim fps must match its json" % sid)
		for i in frames.size():
			var f: Variant = frames[i]
			t.assert_true(f is Texture2D, "%s: swim frame %d is not a Texture2D" % [sid, i])
			if f is Texture2D:
				t.assert_eq((f as Texture2D).get_width(), exp_w, "%s: swim frame %d width" % [sid, i])
				t.assert_eq((f as Texture2D).get_height(), exp_h, "%s: swim frame %d height" % [sid, i])


func test_api_minnow_spot_check(t) -> void:
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload required")
		return
	var j: Variant = _load_json(SWIM_DIR + "fish_minnow_t1_swim.json")
	t.assert_true(j is Dictionary, "fish_minnow_t1_swim.json must parse")
	if not (j is Dictionary):
		return
	t.assert_eq(int((j as Dictionary).get("frames", 0)), 24, "minnow swim json frames")
	t.assert_eq(float((j as Dictionary).get("fps", 0.0)), 20.0, "minnow swim json fps")
	t.assert_true(g.has_method("get_species_swim"), "Game.get_species_swim(species_id) is missing")
	var swim := _swim_of(g, "fish_minnow_t1")
	var frames: Array = swim.get("frames", [])
	t.assert_eq(frames.size(), 24, "minnow swim frames from API")
	t.assert_eq(float(swim.get("fps", 0.0)), 20.0, "minnow swim fps from API")


func test_api_iwana_matches_its_json(t) -> void:
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload required")
		return
	var j: Variant = _load_json(SWIM_DIR + "fish_iwana_t1_swim.json")
	t.assert_true(j is Dictionary, "fish_iwana_t1_swim.json must parse")
	if not (j is Dictionary):
		return
	t.assert_true(g.has_method("get_species_swim"), "Game.get_species_swim(species_id) is missing")
	var swim := _swim_of(g, "fish_iwana_t1")
	t.assert_eq((swim.get("frames", []) as Array).size(), int((j as Dictionary).get("frames", 0)),
			"iwana API frame count must match its json")
	t.assert_eq(float(swim.get("fps", 0.0)), float((j as Dictionary).get("fps", 0.0)),
			"iwana API fps must match its json")


func test_api_species_without_swim_returns_empty(t) -> void:
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload required")
		return
	t.assert_true(g.has_method("get_species_swim"), "Game.get_species_swim(species_id) is missing")
	t.assert_true(not _swim_json_ids().has("fish_ito_t4"), "fish_ito_t4 must have no swim json")
	t.assert_true(_swim_of(g, "fish_ito_t4").is_empty(), "fish_ito_t4 has no swim data, expect {}")


func test_api_swim_result_is_cached(t) -> void:
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload required")
		return
	if not g.has_method("get_species_swim"):
		t.assert_true(false, "Game.get_species_swim(species_id) is missing (caching untestable)")
		return
	var a := _swim_of(g, "fish_minnow_t1")
	var b := _swim_of(g, "fish_minnow_t1")
	var fa: Array = a.get("frames", [])
	var fb: Array = b.get("frames", [])
	t.assert_eq(fa.size(), 24, "minnow frames on first call")
	t.assert_true(not fa.is_empty() and not fb.is_empty(), "minnow frames non-empty for cache check")
	if fa.is_empty() or fb.is_empty():
		return
	t.assert_true(is_same(fa, fb), "second call must return the same cached frames Array instance")


func test_icon_swim_icon_exists(t) -> void:
	t.assert_true(ResourceLoader.exists(SWIM_ICON_PATH), "game/ui/swim_icon.gd (class_name SwimIcon) is missing")
	if not ResourceLoader.exists(SWIM_ICON_PATH):
		return
	var scr := load(SWIM_ICON_PATH) as Script
	t.assert_true(scr != null and scr.can_instantiate(), "swim_icon.gd must be an instantiable script")
	if scr == null or not scr.can_instantiate():
		return
	var raw: Object = scr.new()
	t.assert_true(raw != null and raw is Control, "SwimIcon must be a Control subclass")
	if raw != null and raw is Control:
		(raw as Control).free()


func test_icon_swim_species_loops_at_full_scale(t) -> void:
	var scr := load(SWIM_ICON_PATH) as Script
	if scr == null or not scr.can_instantiate():
		t.assert_true(false, "game/ui/swim_icon.gd (SwimIcon) is missing")
		return
	var g := _autoload("Game")
	var raw: Object = scr.new()
	t.assert_true(raw != null and raw is Control, "SwimIcon must be a Control subclass")
	if raw == null or not (raw is Control) or g == null:
		if raw != null:
			(raw as Control).free()
		return
	var icon := raw as Control
	t.assert_true(icon.has_method("set_species"), "SwimIcon must expose set_species(id)")
	if not icon.has_method("set_species"):
		icon.free()
		return
	icon.call("set_species", "fish_minnow_t1")
	var still: Texture2D = g.get_species_texture("fish_minnow_t1")
	t.assert_true(still != null, "minnow still texture must load")
	var tex0: Texture2D = icon.texture if icon is TextureRect else null
	t.assert_true(tex0 != null, "SwimIcon(minnow) must show a swim frame")
	# Same art scale as the still: still size x 176/160 x 104/80, so the strip margins do not shrink the fish.
	var expected_size: Vector2 = still.get_size() * Vector2(176.0 / 160.0, 104.0 / 80.0)
	t.assert_eq(icon.custom_minimum_size, expected_size,
			"SwimIcon swim min size must equal still size x 176/160 x 104/80")
	icon.call("_process", 1.0 / 20.0)
	var tex1: Texture2D = icon.texture if icon is TextureRect else null
	t.assert_true(tex1 != tex0, "SwimIcon._process(1/fps) must advance to the next frame")
	for _i in 23:
		icon.call("_process", 1.0 / 20.0)
	var tex_wrap: Texture2D = icon.texture if icon is TextureRect else null
	t.assert_true(tex_wrap == tex0, "SwimIcon must wrap back to the first frame after 24 steps")
	icon.free()


func test_icon_still_species_shows_still(t) -> void:
	var scr := load(SWIM_ICON_PATH) as Script
	if scr == null or not scr.can_instantiate():
		t.assert_true(false, "game/ui/swim_icon.gd (SwimIcon) is missing")
		return
	var g := _autoload("Game")
	var raw: Object = scr.new()
	t.assert_true(raw != null and raw is Control, "SwimIcon must be a Control subclass")
	if raw == null or not (raw is Control) or g == null:
		if raw != null:
			(raw as Control).free()
		return
	var icon := raw as Control
	t.assert_true(icon.has_method("set_species"), "SwimIcon must expose set_species(id)")
	if not icon.has_method("set_species"):
		icon.free()
		return
	icon.call("set_species", "fish_ito_t4")
	var still: Texture2D = g.get_species_texture("fish_ito_t4")
	var shown: Texture2D = icon.texture if icon is TextureRect else null
	t.assert_true(still != null, "fish_ito_t4 still texture must load")
	t.assert_true(_shows_still(shown, still), "SwimIcon(fish_ito_t4) must fall back to the still")
	icon.call("_process", 0.05)
	var shown_after: Texture2D = icon.texture if icon is TextureRect else null
	t.assert_true(shown_after == shown and _shows_still(shown_after, still), "still fallback must not animate")
	icon.free()


func test_hud_catch_panel_animates_minnow(t) -> void:
	var f := _autoload("Fishing")
	var hud_scene := load("res://game/ui/fishing_hud.tscn") as PackedScene
	t.assert_true(hud_scene != null, "fishing_hud.tscn must load")
	if f == null or hud_scene == null:
		return
	var hud := hud_scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)

	var prev_state: String = f.state
	var prev_catch: Dictionary = f.current_catch.duplicate()
	f.state = "CAUGHT"
	f.current_catch = {
		"species_id": "fish_minnow_t1",
		"name": "Ugui",
		"tier": 1,
		"length_cm": 9.5,
	}
	hud._process(0.016)
	var icon := _find_swim_icon(hud)
	t.assert_true(icon != null, "catch panel must contain a SwimIcon for a swim species")
	if icon != null:
		var tex0: Texture2D = (icon as TextureRect).texture if icon is TextureRect else null
		t.assert_true(tex0 != null, "SwimIcon in catch panel must show a swim frame for fish_minnow_t1")
		icon.call("_process", 1.0 / 20.0)
		var tex1: Texture2D = (icon as TextureRect).texture if icon is TextureRect else null
		t.assert_true(tex1 != tex0, "catch-panel SwimIcon must animate on _process(1/fps)")

	# A species without swim data still shows its still through SwimIcon.
	f.current_catch = {"species_id": "fish_ito_t4", "name": "Ito", "tier": 4, "length_cm": 30.0}
	hud._process(0.016)
	var icon_ito := _find_swim_icon(hud)
	t.assert_true(icon_ito != null, "catch panel must still contain a SwimIcon for fish_ito_t4")
	var g := _autoload("Game")
	if icon_ito != null and g != null:
		var ito_tex: Texture2D = icon_ito.texture if icon_ito is TextureRect else null
		t.assert_true(_shows_still(ito_tex, g.get_species_texture("fish_ito_t4")),
				"catch-panel SwimIcon must fall back to the still for fish_ito_t4")

	f.state = prev_state
	f.current_catch = prev_catch
	hud.queue_free()


func test_notebook_species_entries_use_swim_icon(t) -> void:
	var j := _autoload("Journal")
	var nb_scene := load("res://game/ui/notebook_panel.tscn") as PackedScene
	t.assert_true(j != null and nb_scene != null, "Journal autoload + notebook_panel.tscn required")
	if j == null or nb_scene == null:
		return
	j.clear()
	j.record({"species_id": "fish_minnow_t1", "name": "Ugui", "tier": 1, "length_cm": 9.5}, "stream")
	var nb := nb_scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(nb)
	nb.refresh()
	var grid := nb.find_child("CatalogGrid", true, false)
	t.assert_true(grid != null, "CatalogGrid node missing in NotebookPanel")
	if grid != null:
		var card := grid.find_child("fish_minnow_t1", true, false)
		t.assert_true(card != null, "CatalogGrid missing fish_minnow_t1 card")
		if card != null:
			var icon := _find_swim_icon(card)
			t.assert_true(icon != null, "notebook species entry must use a SwimIcon")
			if icon != null:
				var tex0: Texture2D = (icon as TextureRect).texture if icon is TextureRect else null
				t.assert_true(tex0 != null, "SwimIcon for fish_minnow_t1 must show a swim frame")
				icon.call("_process", 1.0 / 20.0)
				var tex1: Texture2D = (icon as TextureRect).texture if icon is TextureRect else null
				t.assert_true(tex1 != tex0, "notebook SwimIcon must animate on _process(1/fps)")
		var ito_card := grid.find_child("fish_ito_t4", true, false)
		t.assert_true(ito_card != null, "CatalogGrid missing fish_ito_t4 card")
		var g := _autoload("Game")
		if ito_card != null and g != null:
			var ito_icon := _find_swim_icon(ito_card)
			t.assert_true(ito_icon != null, "fish_ito_t4 entry must carry a SwimIcon too")
			if ito_icon != null:
				var ito_tex: Texture2D = ito_icon.texture if ito_icon is TextureRect else null
				t.assert_true(_shows_still(ito_tex, g.get_species_texture("fish_ito_t4")),
						"fish_ito_t4 SwimIcon must show the still (no swim data)")
	j.clear()
	nb.queue_free()


# A still fallback may be the still itself or the still padded to the swim frame
# geometry (SwimIcon.padded_still: an AtlasTexture over the whole still with
# symmetric 8/12 px margins per 160x80) — both show exactly the still's pixels.
func _shows_still(tex: Texture2D, still: Texture2D) -> bool:
	if tex == null or still == null:
		return false
	if tex == still:
		return true
	var at := tex as AtlasTexture
	if at == null or at.atlas != still or at.region != Rect2(Vector2.ZERO, still.get_size()):
		return false
	var pad: Vector2 = still.get_size() * (Vector2(176.0 / 160.0, 104.0 / 80.0) - Vector2.ONE) * 0.5
	pad = pad.round()
	return at.margin == Rect2(pad, pad * 2.0)
