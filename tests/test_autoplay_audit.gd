extends RefCounted


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


# The campaign bot drives Game.active_loadout (bamboo start + mid-run gear
# upgrades); snapshot rod/line/tippet/fly before it runs and restore on every
# exit path so later tests in the suite see the loadout they expect.
func _save_loadout_ids(g: Node) -> Dictionary:
	return (g.active_loadout as Loadout).to_dict()


func _restore_loadout_ids(g: Node, saved: Dictionary) -> void:
	var lo: Loadout = g.active_loadout
	lo.rod_id = str(saved.get("rod_id", lo.rod_id))
	lo.line_id = str(saved.get("line_id", lo.line_id))
	lo.tippet_id = str(saved.get("tippet_id", lo.tippet_id))
	lo.fly_or_bait_id = str(saved.get("fly_or_bait_id", lo.fly_or_bait_id))


func test_autoplay_3_seeds(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var saved := _save_loadout_ids(g)
	for s in [1, 42, 999]:
		var verdict: Dictionary = g.autoplay("campaign", s)
		t.assert_true(bool(verdict.get("finished", false)), "seed %d must finish" % s)
		t.assert_true(bool(verdict.get("upgraded", false)), "seed %d must upgrade gear" % s)
		t.assert_true(bool(verdict.get("trophy_landed", false)), "seed %d must land trophy" % s)
		t.assert_true(bool(verdict.get("end_screen_reached", false)), "seed %d must reach end screen" % s)
		t.assert_true(verdict.has("cheats_used") and not bool(verdict.get("cheats_used", true)), "seed %d must have cheats_used == false" % s)
		t.assert_eq((verdict.get("stuck", ["err"]) as Array).size(), 0, "seed %d must have no stuck states" % s)
	_restore_loadout_ids(g, saved)
	g.load_area("stream2")
	g.end_screen_reached = false
	g.free_play = false


func test_autoplay_keep_everything_policy(t) -> void:
	var g := _autoload("Game")
	var eco := _autoload("Ecology")
	t.assert_true(g != null and eco != null, "Game/Ecology autoload missing")
	if g == null or eco == null:
		return
	var saved := _save_loadout_ids(g)
	var verdict: Dictionary = g.autoplay("campaign", 7, "keep")
	_restore_loadout_ids(g, saved)
	t.assert_true(bool(verdict.get("finished", false)), "keep-all policy must finish")
	t.assert_true(bool(verdict.get("upgraded", false)), "keep-all must upgrade gear")
	t.assert_true(bool(verdict.get("trophy_landed", false)), "keep-all must land trophy")
	t.assert_eq((verdict.get("stuck", ["err"]) as Array).size(), 0, "keep-all must have no stuck states")
	if eco.has_method("stock"):
		var stock: float = float(eco.call("stock", "stream", "fish_iwana_t1"))
		t.assert_true(stock > 0.0, "keep-all must never drive stock to zero or below: %s" % str(stock))
	else:
		t.assert_true(false, "Ecology.stock(area_id, species_id) must exist")
	_restore_loadout_ids(g, saved)
	g.load_area("stream2")
	g.end_screen_reached = false
	g.free_play = false


func test_autoplay_release_everything_policy(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var saved := _save_loadout_ids(g)
	var verdict: Dictionary = g.autoplay("campaign", 7, "release")
	_restore_loadout_ids(g, saved)
	t.assert_true(bool(verdict.get("finished", false)), "release-all policy must finish")
	t.assert_true(bool(verdict.get("upgraded", false)), "release-all must upgrade gear")
	t.assert_true(bool(verdict.get("trophy_landed", false)), "release-all must land trophy")
	t.assert_eq(int(verdict.get("kept_count", -1)), 0, "release-all must keep 0 fish")
	t.assert_eq((verdict.get("stuck", ["err"]) as Array).size(), 0, "release-all must have no stuck states")
	_restore_loadout_ids(g, saved)
	g.load_area("stream2")
	g.end_screen_reached = false
	g.free_play = false


func test_title_screen_loads(t) -> void:
	var sc: PackedScene = load("res://game/scenes/title.tscn")
	t.assert_true(sc != null, "title.tscn should load")
	if sc == null:
		return
	var inst := sc.instantiate()
	t.assert_true(inst != null, "title.tscn should instantiate")
	t.assert_true(inst.find_child("NewMorningButton", true, false) != null, "title has NewMorningButton")
	t.assert_true(inst.find_child("QuitButton", true, false) != null, "title has QuitButton")
	inst.free()
