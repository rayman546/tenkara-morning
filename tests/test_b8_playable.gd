extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


# The bot drives Game.active_loadout (bamboo start + mid-run gear upgrades);
# snapshot rod/line/tippet/fly before it runs and restore on every exit path so
# later tests in the suite see the loadout they expect.
func _save_loadout_ids(g: Node) -> Dictionary:
	return (g.active_loadout as Loadout).to_dict()


func _restore_loadout_ids(g: Node, saved: Dictionary) -> void:
	var lo: Loadout = g.active_loadout
	lo.rod_id = str(saved.get("rod_id", lo.rod_id))
	lo.line_id = str(saved.get("line_id", lo.line_id))
	lo.tippet_id = str(saved.get("tippet_id", lo.tippet_id))
	lo.fly_or_bait_id = str(saved.get("fly_or_bait_id", lo.fly_or_bait_id))


func test_natural_autoplay_3_seeds_differ(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var saved := _save_loadout_ids(g)
	var signatures: Array[String] = []
	for s in [1, 42, 999]:
		var verdict: Dictionary = g.autoplay("natural", s)
		t.assert_eq(str(verdict.get("mode", "")), "natural", "mode must be natural")
		t.assert_true(bool(verdict.get("finished", false)), "natural seed %d must finish" % s)
		t.assert_true(bool(verdict.get("upgraded", false)), "natural seed %d must upgrade" % s)
		t.assert_true(bool(verdict.get("trophy_landed", false)), "natural seed %d must land trophy" % s)
		t.assert_true(bool(verdict.get("end_screen_reached", false)), "natural seed %d must reach end screen" % s)
		t.assert_eq((verdict.get("stuck", ["err"]) as Array).size(), 0, "natural seed %d no stuck states" % s)
		var sig := "%d:%s" % [int(verdict.get("catches", 0)), str(verdict.get("seconds", 0.0))]
		if not signatures.has(sig):
			signatures.append(sig)
	t.assert_true(signatures.size() >= 2, "3 seeds should produce different natural runs, got %s" % str(signatures))
	_restore_loadout_ids(g, saved)
	g.load_area("stream2")
	g.end_screen_reached = false
	g.free_play = false


func test_scripted_autoplay_labeled_scripted(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var saved := _save_loadout_ids(g)
	var verdict: Dictionary = g.autoplay("campaign", 1)
	_restore_loadout_ids(g, saved)
	t.assert_true(bool(verdict.get("finished", false)), "scripted campaign must finish")
	t.assert_eq(str(verdict.get("mode", "")), "scripted", "campaign verdict mode must be scripted")
	_restore_loadout_ids(g, saved)
	g.load_area("stream2")
	g.end_screen_reached = false
	g.free_play = false


func test_notebook_pauses_clock(t) -> void:
	var clk := _autoload("Clock")
	var nb_scene: PackedScene = load("res://game/ui/notebook_panel.tscn")
	t.assert_true(clk != null and nb_scene != null, "Clock or notebook_panel.tscn missing")
	if clk == null or nb_scene == null:
		return
	var nb := nb_scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(nb)
	clk.paused = false
	var hr_before: float = clk.hour
	nb.call("open")
	t.assert_true(clk.paused, "opening notebook must pause Clock")
	clk.advance(120.0)
	t.assert_near(clk.hour, hr_before, 0.0001, "Clock must not advance while notebook is open")
	nb.call("close")
	t.assert_true(not clk.paused, "closing notebook must unpause Clock")
	nb.queue_free()


func test_dot_factsheet_names_pond_gear(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var sheet: Dictionary = fs.build("shopkeeper", "free")
	var joined: String = "\n".join(sheet.get("facts", []))
	t.assert_true(joined.find("Circumference Pond") >= 0, "Dot fact sheet must mention Circumference Pond")
	t.assert_true(joined.find("3.9m Keiryu Master Rod") >= 0, "Dot fact sheet must mention 3.9m Keiryu Master Rod")
	t.assert_true(joined.find("2X Heavy Tippet") >= 0, "Dot fact sheet must mention 2X Heavy Tippet")


func test_pond_has_pond_shape_lily_pads_reeds(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var pond: Dictionary = g.load_area("pond")
	t.assert_eq(str(pond.get("water_shape", "")), "pond", "pond water_shape must be 'pond'")
	t.assert_true((pond.get("lily_pads", []) as Array).size() >= 6, "pond must have >= 6 lily_pads")
	t.assert_true((pond.get("reeds", []) as Array).size() >= 6, "pond must have >= 6 reeds")
	g.load_area("stream2")


func test_all_areas_have_travel_signposts(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var town: Dictionary = g.load_area("town")
	var stream2: Dictionary = g.load_area("stream2")
	var pond: Dictionary = g.load_area("pond")
	var town_targets: Array[String] = []
	for sp in town.get("signposts", []):
		town_targets.append(str((sp as Dictionary).get("target_area", "")))
	t.assert_true(town_targets.has("stream2") and town_targets.has("circumference_pond"), "town must have signposts to stream2 and circumference_pond")

	var stream_targets: Array[String] = []
	for sp in stream2.get("signposts", []):
		stream_targets.append(str((sp as Dictionary).get("target_area", "")))
	t.assert_true(stream_targets.has("town"), "stream2 must have signpost back to town")

	var pond_targets: Array[String] = []
	for sp in pond.get("signposts", []):
		pond_targets.append(str((sp as Dictionary).get("target_area", "")))
	t.assert_true(pond_targets.has("town"), "pond must have signpost back to town")
	g.load_area("stream2")
