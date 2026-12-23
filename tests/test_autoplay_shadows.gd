extends RefCounted
# Autoplay/keybot aim at fish shadows (docs/design/2026-12-22-two-view-camera-fish-shadows.md):
# with Fishing.shadows active the natural autoplay and the keybot aim at the nearest visible
# shadow within reach; waters without shadows keep today's lane targeting unchanged.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


# The bot drives Game.active_loadout; snapshot and restore on every exit path so
# later tests in the suite see the loadout they expect (same pattern as the audit).
func _save_loadout_ids(g: Node) -> Dictionary:
	return (g.active_loadout as Loadout).to_dict()


func _restore_loadout_ids(g: Node, saved: Dictionary) -> void:
	var lo: Loadout = g.active_loadout
	lo.rod_id = str(saved.get("rod_id", lo.rod_id))
	lo.line_id = str(saved.get("line_id", lo.line_id))
	lo.tippet_id = str(saved.get("tippet_id", lo.tippet_id))
	lo.fly_or_bait_id = str(saved.get("fly_or_bait_id", lo.fly_or_bait_id))


func test_natural_autoplay_stays_green(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var saved := _save_loadout_ids(g)
	var verdict: Dictionary = g.autoplay("natural", 1)
	t.assert_eq(str(verdict.get("mode", "")), "natural", "mode must be natural")
	t.assert_true(bool(verdict.get("finished", false)), "natural autoplay must still finish (stuck=%s)" % str(verdict.get("stuck", [])))
	t.assert_true(bool(verdict.get("upgraded", false)), "natural autoplay must still upgrade")
	t.assert_true(bool(verdict.get("trophy_landed", false)), "natural autoplay must still land the trophy")
	t.assert_eq((verdict.get("stuck", ["err"]) as Array).size(), 0, "natural autoplay must have no stuck states")
	_restore_loadout_ids(g, saved)
	g.load_area("stream2")
	g.end_screen_reached = false
	g.free_play = false


func test_reed_marsh_aim_targets_a_shadow(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Game/Fishing autoload missing")
	if g == null or fsh == null:
		return
	g.load_area("reed_marsh")
	fsh.reset()
	fsh.ensure_shadows(g.current_area_data)
	var sm := fsh.get("shadows") as FishShadows
	t.assert_true(sm != null, "reed_marsh must activate fish shadows")
	if sm == null:
		return
	var shadows: Array = sm.shadows()
	t.assert_true(not shadows.is_empty(), "reed_marsh shadows must never be empty")
	if shadows.is_empty():
		return
	# Far-off stand: no shadow in reach, so the lane target must pass through
	# untouched (the no-shadow fallback is the same code path).
	var far_stand := Vector3(12.0, 0.0, 13.0)
	var far_ok := true
	for s_raw in shadows:
		var s: Dictionary = s_raw
		if bool(s.get("visible", false)):
			var p: Vector3 = s["pos"] as Vector3
			if Vector2(far_stand.x - p.x, far_stand.z - p.z).length() <= fsh.get_reach():
				far_ok = false
	if far_ok:
		var lane_far := Vector3(1.0, -0.04, -3.0)
		t.assert_eq(Autoplay._natural_aim_target(fsh, far_stand, lane_far), lane_far, "with no shadow in reach the lane target must pass through")
	# Standing on each visible shadow: the chosen aim target must be within
	# 0.6 m of a visible shadow (the take radius from the design doc).
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var checked := 0
	for i in range(30):
		var s: Dictionary = shadows[rng.randi_range(0, shadows.size() - 1)]
		if not bool(s.get("visible", false)):
			continue
		var stand: Vector3 = s["pos"] as Vector3
		var target: Vector3 = Autoplay._natural_aim_target(fsh, stand, Vector3(0.0, -0.04, -2.5))
		var d_min := 1e9
		for o_raw in shadows:
			var o: Dictionary = o_raw
			if bool(o.get("visible", false)):
				var op: Vector3 = o["pos"] as Vector3
				d_min = minf(d_min, Vector2(target.x - op.x, target.z - op.z).length())
		t.assert_true(d_min <= 0.6, "aim target must be within 0.6 m of a visible shadow (d=%.3f)" % d_min)
		checked += 1
	t.assert_true(checked > 0, "test must actually exercise shadows")


func test_keybot_aims_at_shadow(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Game/Fishing autoload missing")
	if g == null or fsh == null:
		return
	g.load_area("reed_marsh")
	fsh.reset()
	fsh.ensure_shadows(g.current_area_data)
	var sm := fsh.get("shadows") as FishShadows
	t.assert_true(sm != null and not sm.shadows().is_empty(), "reed_marsh must have shadows for the keybot check")
	if sm == null or sm.shadows().is_empty():
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var kb: Node = (load("res://game/scripts/keybot.gd") as Script).new()
	root.add_child(kb)
	var angler := Node3D.new()
	root.add_child(angler)
	var target_shadow: Dictionary = {}
	for s_raw in sm.shadows():
		var s: Dictionary = s_raw
		if bool(s.get("visible", false)):
			target_shadow = s
			break
	angler.global_position = Vector3((target_shadow["pos"] as Vector3).x, 0.0, (target_shadow["pos"] as Vector3).z)
	var target: Vector3 = kb.call("_pick_aim_target", fsh, angler)
	var d_min := 1e9
	for o_raw in sm.shadows():
		var o: Dictionary = o_raw
		if bool(o.get("visible", false)):
			var op: Vector3 = o["pos"] as Vector3
			d_min = minf(d_min, Vector2(target.x - op.x, target.z - op.z).length())
	t.assert_true(d_min <= 0.6, "keybot aim target must be within 0.6 m of a visible shadow (d=%.3f)" % d_min)
	root.remove_child(angler)
	angler.free()
	root.remove_child(kb)
	kb.free()


func test_waters_without_shadows_keep_lane_aim(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Game/Fishing autoload missing")
	if g == null or fsh == null:
		return
	g.load_area("pond")
	fsh.reset()
	fsh.ensure_shadows(g.current_area_data)
	t.assert_true(fsh.get("shadows") == null, "pond has no fish shadows; the model must stay null")
	var lane_target := Vector3(1.5, -0.04, -3.0)
	t.assert_eq(Autoplay._natural_aim_target(fsh, Vector3(0.0, 0.0, -2.0), lane_target), lane_target, "without shadows the aim target must stay the lane target")
	g.load_area("stream2")
	g.end_screen_reached = false
	g.free_play = false


# Natural single-area run (shadow play): natural:<area> spawns in the area and
# fishes its shadows honestly. Verdict must carry every shadow-play field.
func test_natural_area_reed_marsh_verdict(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var saved := _save_loadout_ids(g)
	var verdict: Dictionary = g.autoplay("natural:reed_marsh", 1)
	for key in ["mode", "casts", "catches", "kept_count", "from_shadow", "hidden", "snaps", "dead_drifts", "mean_cast_to_bite_s", "shadow_mismatches", "lengths", "income", "stuck"]:
		t.assert_true(verdict.has(key), "verdict must carry %s" % key)
	t.assert_eq(str(verdict.get("mode", "")), "natural_area", "mode must be natural_area")
	t.assert_eq((verdict.get("stuck", ["err"]) as Array).size(), 0, "natural area run must not get stuck (%s)" % str(verdict.get("stuck", [])))
	t.assert_true(int(verdict.get("casts", 0)) > 0, "the run must cast")
	t.assert_true(int(verdict.get("catches", 0)) >= 5, "the run must land fish (catches=%s)" % str(verdict.get("catches", 0)))
	t.assert_true(int(verdict.get("from_shadow", 0)) >= 1, "at least one catch must come from a visible shadow")
	# Dead drifts (fly landed outside a lane, no bite timer) are counted and the
	# bot recasts from them; the run must still land fish.
	t.assert_true(int(verdict.get("dead_drifts", -1)) >= 0, "dead drifts must be counted")
	t.assert_true(int(verdict.get("catches", 0)) >= 5, "the bot must recover from dead drifts and keep landing fish")
	t.assert_eq(int(verdict.get("shadow_mismatches", -1)), 0, "a risen shadow fish must match its shadow's species and length")
	var lengths: Dictionary = verdict.get("lengths", {})
	t.assert_true(lengths.size() >= 1, "lengths per species must be reported")
	for sp in lengths.keys():
		var b: Dictionary = lengths[sp]
		t.assert_true(b.has("min") and b.has("mean") and b.has("max"), "length bucket needs min/mean/max")
	t.assert_true(int(verdict.get("income", 0)) > 0, "keeping fish must earn something")
	_restore_loadout_ids(g, saved)
	g.load_area("stream2")
	g.end_screen_reached = false
	g.free_play = false


# Waters without fish shadows (stream2 today) fall back to lane aiming: the run
# still fishes, reports from_shadow == 0 and never gets stuck.
func test_natural_area_without_shadows_falls_back(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var saved := _save_loadout_ids(g)
	var verdict: Dictionary = g.autoplay("natural:stream2", 1)
	t.assert_eq(str(verdict.get("mode", "")), "natural_area", "mode must be natural_area")
	t.assert_eq(int(verdict.get("from_shadow", -1)), 0, "no shadows means no shadow catches")
	t.assert_true(int(verdict.get("catches", 0)) >= 1, "the run must still land fish")
	t.assert_eq((verdict.get("stuck", ["err"]) as Array).size(), 0, "stream2 natural-area run must not get stuck (%s)" % str(verdict.get("stuck", [])))
	_restore_loadout_ids(g, saved)
	g.load_area("stream2")
	g.end_screen_reached = false
	g.free_play = false