extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _has_internal_id(txt: String) -> String:
	var rx_snake := RegEx.new()
	rx_snake.compile("\\b[a-z]+_[a-z0-9_]+\\b")
	var m1 := rx_snake.search(txt)
	if m1 != null:
		return m1.get_string()
	var rx_tier := RegEx.new()
	rx_tier.compile("_t\\d+")
	var m2 := rx_tier.search(txt)
	if m2 != null:
		return m2.get_string()
	var rx_bwo := RegEx.new()
	rx_bwo.compile("\\bbwo\\b")
	var m3 := rx_bwo.search(txt)
	if m3 != null:
		return m3.get_string()
	return ""


func test_hud_hatch_matches_factsheet(t) -> void:
	var clk := _autoload("Clock")
	var fs := _autoload("FactSheet")
	var hud_scene: PackedScene = load("res://game/ui/fishing_hud.tscn")
	t.assert_true(clk != null and fs != null and hud_scene != null, "Clock/FactSheet/FishingHUD missing")
	if clk == null or fs == null or hud_scene == null:
		return
	var hud := hud_scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)

	for pair in [["spring", 7.0], ["spring", 16.0], ["autumn", 7.0], ["autumn", 16.0]]:
		clk.season_id = str(pair[0])
		clk.hour = float(pair[1])
		var sheet: Dictionary = fs.build("old_ranger", "whats_working")
		var expected: String = ", ".join(sheet.get("insect_names", []))
		var hud_hatch: String = hud.call("get_hatch_text")
		t.assert_eq(hud_hatch, expected, "HUD hatch must match FactSheet for %s %.1f" % [str(pair[0]), float(pair[1])])

	hud.queue_free()


func test_no_internal_ids_on_screen(t) -> void:
	var fsh := _autoload("Fishing")
	var npc := _autoload("NpcClient")
	var fs := _autoload("FactSheet")
	var hud_scene: PackedScene = load("res://game/ui/fishing_hud.tscn")
	var ask_scene: PackedScene = load("res://game/ui/ask_panel.tscn")
	t.assert_true(fsh != null and npc != null and fs != null and hud_scene != null and ask_scene != null, "missing nodes for scan")
	if fsh == null or npc == null or fs == null or hud_scene == null or ask_scene == null:
		return

	var prev_offline: bool = npc.offline_mode
	npc.offline_mode = true

	var hud := hud_scene.instantiate()
	var ask := ask_scene.instantiate()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(hud)
	root.add_child(ask)

	fsh.cast("boulder_pocket", 0.75)
	fsh.trigger_rise("fish_yamame_t2", true)
	fsh.strike()
	fsh.complete_net()
	hud.call("refresh")

	for s in hud.call("get_visible_strings"):
		var bad := _has_internal_id(str(s))
		t.assert_eq(bad, "", "HUD string contains internal id '%s': %s" % [bad, str(s)])

	ask.call("open_for", "old_ranger")
	ask.call("submit_question", "What's working?")
	var sheet: Dictionary = fs.build("old_ranger", "whats_working")
	for f in sheet.get("facts", []):
		var bad_f := _has_internal_id(str(f))
		t.assert_eq(bad_f, "", "FactSheet fact contains internal id '%s': %s" % [bad_f, str(f)])

	var reply_txt: String = str(npc.last_reply)
	var bad_r := _has_internal_id(reply_txt)
	t.assert_eq(bad_r, "", "NPC reply contains internal id '%s': %s" % [bad_r, reply_txt])

	fsh.reset()
	npc.offline_mode = prev_offline
	hud.queue_free()
	ask.queue_free()


func test_fly_lands_on_water_not_bank(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var area: Dictionary = g.load_area("stream")
	var w: Dictionary = area["water"]
	var w_z: float = float(w["pos"][2])
	var w_half_z: float = float(w["size"][2]) * 0.5
	var w_min_z: float = w_z - w_half_z
	var w_max_z: float = w_z + w_half_z

	var b: Dictionary = area["bank"]
	var b_z: float = float(b["pos"][2])
	var b_half_z: float = float(b["size"][2]) * 0.5
	var b_min_z: float = b_z - b_half_z

	for raw in area.get("lanes", []):
		var lane := raw as Dictionary
		var lz: float = float(lane["pos"][2])
		t.assert_true(lz > w_min_z and lz < w_max_z, "lane %s z=%s must be inside water (%s..%s)" % [str(lane["id"]), str(lz), str(w_min_z), str(w_max_z)])
		t.assert_true(lz < b_min_z, "lane %s z=%s must be outside bank (min_z=%s)" % [str(lane["id"]), str(lz), str(b_min_z)])
