extends RefCounted
# tools/soak.gd — whole-game soak engine, driven by tests/test_soak.gd.
#
# For every season in data/seasons.json and every reachable area (BFS from
# town through open exits + house/market interiors), one soak pass:
#   1. load the area through the real build path (Game.load_area + instantiating
#      the scene and add_child, so AreaBase._ready builds everything; the
#      scene swap itself is done the way change_scene does it internally —
#      change_scene_to_file is deferred and a synchronous soak cannot pump
#      frames),
#   2. tick the area's real _process() frames, then advance a full day
#      (Clock.advance_hours) so day/season rollovers and the day-change
#      handlers run,
#   3. open and close every data/businesses record (town) and every
#      player-house station through the area's real open/close paths,
#   4. run the fishing loop's bite/strike/fight logic by hand (cast -> rise
#      -> strike -> fight -> net -> resolve) and, where the area has lanes,
#      the full Autoplay economy loop,
#   5. walk EVERY open exit: the edge-guard trigger check (static) plus the
#      real travel to the target scene (pending_spawn + scene swap) and back,
#   6. sleep through the real AreaBase._apply_sleep path (Clock.apply_sleep +
#      autosave), then save and load through Save/Game.apply_state.
#
# Fails (via the test's assert object) on any SCRIPT ERROR, push_error, stuck
# state (traveling flag, fishing state, open modal, day not advancing) or a
# node count that grows without bound across cycles. Nothing here edits game
# state the game would not itself edit; the clock is parked in a safe hour
# band so the 2 AM auto-sleep travel cannot fire mid-tick.

const AREAS_DIR := "res://data/areas"
const BIZ_DIR := "res://data/businesses"
const SEASONS_JSON := "res://data/seasons.json"
const TICKS_PER_AREA := 30

## The one area instance the soak holds at a time. SceneTree.change_scene_to_file
## is deferred (the swap only lands on the next frame) and a synchronous soak
## cannot pump frames, so the swap is done the way change_scene does it
## internally: free the previous area, add_child the new one (AreaBase._ready
## builds everything synchronously on add_child).
var _cur_area: Node = null


func _load_scene(t, scene_path: String) -> Node:
	if _cur_area != null:
		if _cur_area.get_parent() != null:
			_cur_area.get_parent().remove_child(_cur_area)
		_cur_area.free()
		_cur_area = null
	var scene: PackedScene = load(scene_path)
	if scene == null:
		t.assert_true(false, "soak: %s must load" % scene_path)
		return null
	var inst: Node = scene.instantiate()
	if inst == null:
		t.assert_true(false, "soak: %s must instantiate" % scene_path)
		return null
	_tree().root.add_child(inst)
	_cur_area = inst
	return inst


## Captures script errors and push_error (every non-warning engine error)
## while the soak runs, so the test fails on them even though the unit-test
## runner only prints engine errors as notes.
class ErrorWatch extends Logger:
	var script_errors: Array[String] = []
	var engine_errors: Array[String] = []

	func _log_error(_function: String, file: String, line: int, code: String,
			rationale: String, _editor_notify: bool, error_type: int,
			_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == ERROR_TYPE_WARNING:
			return
		var text := "%s (%s:%d)" % [rationale if rationale != "" else code, file, line]
		if error_type == ERROR_TYPE_SCRIPT or error_type == ERROR_TYPE_SHADER:
			script_errors.append(text)
		else:
			engine_errors.append(text)

	func take() -> Array:
		var s := script_errors.duplicate()
		var e := engine_errors.duplicate()
		script_errors.clear()
		engine_errors.clear()
		return [s, e]


func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _node_count(n: Node) -> int:
	var c := 1
	for ch in n.get_children():
		c += _node_count(ch)
	return c


func _json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed as Dictionary if parsed is Dictionary else {}


## Reachable areas: town, then BFS over open exits (target_scene matched back
## to an area id) and every lot interior (player_house, fish_market).
func _reachable_areas(t, g: Node) -> Array[String]:
	var out: Array[String] = []
	var queue: Array[String] = ["town"]
	out.append("town")
	var scene_to_area := {}
	for area_file: String in _area_files(t):
		var id := area_file.get_basename()
		scene_to_area[str(g.call("scene_path_for_area", id))] = id
	while not queue.is_empty():
		var area_id: String = queue.pop_front()
		var data := _json_file("%s/%s.json" % [AREAS_DIR, area_id])
		for raw in data.get("exits", []):
			if not (raw is Dictionary):
				continue
			var exit := raw as Dictionary
			if not bool(exit.get("open", false)):
				continue
			var target := str(exit.get("target_scene", ""))
			var target_id := str(scene_to_area.get(target, ""))
			if target_id != "" and not out.has(target_id):
				out.append(target_id)
				queue.append(target_id)
		for raw in data.get("lots", []):
			if not (raw is Dictionary):
				continue
			var interior := str((raw as Dictionary).get("interior", ""))
			if interior != "" and not out.has(interior):
				out.append(interior)
				queue.append(interior)
	return out


func _area_files(t) -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(AREAS_DIR)
	if dir == null:
		t.assert_true(false, "res://data/areas must open")
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json") and not fname.ends_with("_height.json"):
			out.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	return out


func _business_records(t) -> Array[Dictionary]:
	var dir := DirAccess.open(BIZ_DIR)
	t.assert_true(dir != null, "res://data/businesses must open")
	var out: Array[Dictionary] = []
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var rec := _json_file(BIZ_DIR + "/" + fname)
			if not rec.is_empty() and str(rec.get("id", "")) != "":
				out.append(rec)
		fname = dir.get_next()
	dir.list_dir_end()
	return out


## Open every business (town) / station (player house) through the area's
## real paths, prove a modal is open, close it, prove none is left.
func _open_close_everything(t, g: Node, clk: Node, area_id: String) -> int:
	var cur: Node = _cur_area
	if cur == null:
		t.assert_true(false, "soak: the area scene must be current")
		return 0
	var opened := 0
	if area_id == "town":
		for biz in _business_records(t):
			cur.call("_open_business", biz)
			t.assert_true(bool(cur.call("_any_modal_open")),
					"soak: opening %s must leave a modal open" % str(biz.get("id", "?")))
			var shop_panel: Node = cur.get("_shop_panel") as Node
			if shop_panel != null and bool(shop_panel.call("is_open")):
				shop_panel.call("close")
			else:
				cur.call("_close_biz_panels")
			t.assert_true(not bool(cur.call("_any_modal_open")),
					"soak: closing %s must leave no modal" % str(biz.get("id", "?")))
			opened += 1
	if area_id == "player_house":
		var data := _json_file("%s/player_house.json" % AREAS_DIR)
		for raw in data.get("stations", []):
			if not (raw is Dictionary):
				continue
			var st := raw as Dictionary
			if str(st.get("id", "")) == "" or str(st.get("panel", "")) == "":
				continue
			cur.call("_open_station", st)
			t.assert_true(bool(cur.call("_any_modal_open")),
					"soak: opening station %s must leave a modal open" % str(st.get("id", "?")))
			cur.call("_close_biz_panels")
			t.assert_true(not bool(cur.call("_any_modal_open")),
					"soak: closing station %s must leave no modal" % str(st.get("id", "?")))
			opened += 1
	return opened


## The fishing loop by hand: cast -> rise -> strike -> fight -> net ->
## resolve. Works in every area (Fishing falls back to a synthetic lane when
## the area has none). Returns the number of landed catches.
func _fishing_loop(t, fsh: Node, area: Dictionary) -> int:
	fsh.call("reset")
	var lanes: Array = area.get("lanes", [])
	var lane_id := ""
	if not lanes.is_empty() and (lanes[0] as Dictionary).get("id", null) != null:
		lane_id = str((lanes[0] as Dictionary).get("id", ""))
	fsh.call("cast", lane_id, 0.7)
	fsh.call("advance_time", 0.4)
	fsh.call("trigger_rise", "fish_iwana_t1", true)
	if not bool(fsh.call("strike")):
		t.assert_true(false, "soak: the strike must hook the rise in %s" % str(area.get("id", "?")))
		fsh.call("reset")
		return 0
	var steps := 0
	while str(fsh.call("get_state")) == "FIGHTING" and steps < 400:
		var rod := 0.0 if bool(fsh.call("is_fish_surging")) else -float(fsh.call("get_fish_run_dir"))
		fsh.call("advance_time", 0.1, rod)
		steps += 1
	if str(fsh.call("get_state")) == "NETTING":
		fsh.call("advance_time", 0.7)
	var caught := str(fsh.call("get_state")) == "CAUGHT"
	if not caught:
		# An escape is a legal fight outcome, not a stuck state; log nothing,
		# the caller counts catches across the whole soak.
		fsh.call("reset")
		return 0
	fsh.call("resolve_catch", true)
	t.assert_eq(str(fsh.call("get_state")), "IDLE", "soak: resolve_catch must return fishing to IDLE")
	return 1


func _walk_exits(t, g: Node, fsh: Node, area_id: String, area: Dictionary, counts: Dictionary) -> void:
	var cur: Node = _cur_area
	if cur == null:
		t.assert_true(false, "soak: the area scene must be current before the exit walk")
		return
	var exits: Array = cur.get("_exits")
	var spawn: Variant = area.get("spawn", null)
	for raw in exits:
		if not (raw is Dictionary):
			continue
		var exit := raw as Dictionary
		if not bool(exit.get("open", false)):
			continue
		var exit_id := str(exit.get("id", "?"))
		var target_scene := str(exit.get("target_scene", ""))
		var target_spawn: Variant = exit.get("target_spawn", null)
		if target_scene == "" or not (target_spawn is Array) or (target_spawn as Array).size() != 3:
			t.assert_true(false, "soak: exit %s of %s must carry a target scene and spawn" % [exit_id, area_id])
			continue
		# Edge-guard trigger check: the box contains its own centre and the
		# outward motion satisfies the guard, so the exit really is walkable.
		var cx := (float(exit.get("min_x", 0.0)) + float(exit.get("max_x", 0.0))) * 0.5
		var cz := (float(exit.get("min_z", 0.0)) + float(exit.get("max_z", 0.0))) * 0.5
		var od: Array = exit.get("outward_dir", [0.0, 0.0])
		var trigger := AreaBase.first_edge_trigger_exit(Vector2(cx, cz),
				Vector2(float(od[0]), float(od[1])), exits)
		t.assert_eq(str(trigger.get("id", "")), exit_id,
				"soak: the edge guard must trigger exit %s at its own centre" % exit_id)
		# Real travel: the same side effects the walk-off path sets (pending
		# spawn + fishing reset) followed by the scene swap.
		fsh.call("reset")
		g.set("pending_spawn", Vector3(float((target_spawn as Array)[0]),
				float((target_spawn as Array)[1]), float((target_spawn as Array)[2])))
		_load_scene(t, target_scene)
		var dest: Node = _cur_area
		if dest == null:
			t.assert_true(false, "soak: travel to %s must load a scene" % target_scene)
			continue
		var dest_angler: Node = dest.get_node_or_null("Angler")
		if dest_angler == null:
			t.assert_true(false, "soak: %s must spawn an angler" % target_scene)
			continue
		var dp: Vector3 = dest_angler.global_position
		var tp := Vector3(float((target_spawn as Array)[0]), float((target_spawn as Array)[1]),
				float((target_spawn as Array)[2]))
		t.assert_true(Vector2(dp.x, dp.z).distance_to(Vector2(tp.x, tp.z)) <= 3.0,
				"soak: the angler must arrive at exit %s's target spawn (got %s, want %s)" % [exit_id, str(dp), str(tp)])
		counts["loads"] = int(counts.get("loads", 0)) + 1
		# Walk back: default spawn of the origin area.
		g.set("pending_spawn", null)
		_load_scene(t, str(g.call("scene_path_for_area", area_id)))
		var back: Node = _cur_area
		if back == null or back.get_node_or_null("Angler") == null:
			t.assert_true(false, "soak: walking back from %s must reload %s" % [target_scene, area_id])
			continue
		var bp: Vector3 = (back.get_node("Angler") as Node3D).global_position
		if spawn is Array and (spawn as Array).size() == 3:
			t.assert_true(Vector2(bp.x, bp.z).distance_to(Vector2(float(spawn[0]), float(spawn[2]))) <= 3.0,
					"soak: walking back must respawn at %s's spawn (got %s)" % [area_id, str(bp)])
		counts["loads"] = int(counts.get("loads", 0)) + 1
		counts["exits"] = int(counts.get("exits", 0)) + 1


func _sleep_and_save_load(t, g: Node, clk: Node, save: Node) -> void:
	var cur: Node = _cur_area
	if cur == null:
		t.assert_true(false, "soak: the area scene must be current before sleep")
		return
	# Bed at 23:00 through the real sleep path (AreaBase._apply_sleep reads the
	# clock hour and autosaves): a bed past the latest wake hour rolls the day
	# and wakes on the plain wake hour.
	clk.set("hour", 23.0)
	var day_before := int(clk.get("day"))
	cur.call("_apply_sleep", clk)
	t.assert_eq(int(clk.get("day")), day_before + 1,
			"soak: sleeping before dawn must roll the day")
	t.assert_near(float(clk.get("hour")), 5.0, 0.001, "soak: waking must land on the wake hour")
	t.assert_true(bool(save.call("has_save", save.DEFAULT_SLOT)),
			"soak: sleep must autosave the game")
	# Save/load round trip through the real serialize/apply paths.
	var state: Dictionary = save.call("read", save.DEFAULT_SLOT)
	t.assert_true(not state.is_empty(), "soak: the save must read back")
	if state.is_empty():
		return
	g.call("apply_state", state)
	var clk_dict: Dictionary = state.get("clock", {})
	t.assert_eq(int(clk.get("day")), int(clk_dict.get("day", day_before)),
			"soak: apply_state must restore the saved day")
	t.assert_true(is_finite(float(clk.get("hour"))), "soak: the restored hour must be finite")


## One area's full soak pass. Returns catches landed inside the pass.
func _soak_area(t, g: Node, clk: Node, fsh: Node, save: Node, area_id: String,
		counts: Dictionary) -> int:
	var area: Dictionary = g.call("load_area", area_id)
	if area.is_empty():
		t.assert_true(false, "soak: area %s must load" % area_id)
		return 0
	# Park the clock in a safe band: the 2 AM auto-sleep travel must not fire
	# mid-tick (it travels asynchronously, which a synchronous soak cannot see).
	clk.set("hour", 9.0)
	g.set("pending_spawn", null)
	var scene_path := str(g.call("scene_path_for_area", area_id))
	var cur: Node = _load_scene(t, scene_path)
	if cur == null or cur.get_node_or_null("Angler") == null:
		t.assert_true(false, "soak: %s must load and spawn an angler" % area_id)
		return 0
	counts["loads"] = int(counts.get("loads", 0)) + 1
	# Real per-frame code, then a full day of clock.
	for _i in TICKS_PER_AREA:
		cur.call("_process", 1.0 / 60.0)
	var day0 := int(clk.get("day"))
	clk.call("advance_hours", 24.0)
	t.assert_eq(int(clk.get("day")), day0 + 1, "soak: advancing a day must roll the day in %s" % area_id)
	for _i in 5:
		cur.call("_process", 1.0 / 60.0)
	_open_close_everything(t, g, clk, area_id)
	# Fishing: the hand loop in every area, plus the full Autoplay economy
	# loop where the area has lanes (Autoplay indexes lanes[0] blindly).
	var lanes: Array = area.get("lanes", [])
	var catches := _fishing_loop(t, fsh, area)
	if not lanes.is_empty():
		# The full economy loop on top of the hand loop. The bot's own verdict
		# (finished/stuck) is a policy outcome of the test harness, not a game
		# stuck state: it is recorded, never failed here — the hand loop above
		# is the strict bite/strike/fight gate.
		var report: Dictionary = Autoplay.run(area_id, 7, "balanced")
		t.assert_true(not report.is_empty(), "soak: autoplay in %s must return a verdict" % area_id)
		catches += int(report.get("catches", 0))
		fsh.call("reset")
	counts["catches"] = int(counts.get("catches", 0)) + catches
	# Exits, then sleep + save/load (the scene is back at the origin area).
	_walk_exits(t, g, fsh, area_id, area, counts)
	_sleep_and_save_load(t, g, clk, save)
	# Stuck-state checks: no travel flag, fishing idle, no modal, finite clock.
	t.assert_true(not bool(g.get("is_traveling")), "soak: travel must not stay armed after %s" % area_id)
	t.assert_eq(str(fsh.call("get_state")), "IDLE", "soak: fishing must be idle after %s" % area_id)
	var cur2: Node = _cur_area
	if cur2 != null:
		t.assert_true(not bool(cur2.call("_any_modal_open")), "soak: no modal may stay open after %s" % area_id)
	t.assert_true(is_finite(float(clk.get("hour"))) and float(clk.get("hour")) >= 0.0
			and float(clk.get("hour")) < 24.0, "soak: the clock hour must stay in [0, 24)")
	return catches


func run(t) -> Dictionary:
	var tree := _tree()
	var root := tree.root
	var g := root.get_node_or_null("Game")
	var clk := root.get_node_or_null("Clock")
	var fsh := root.get_node_or_null("Fishing")
	var save := root.get_node_or_null("Save")
	t.assert_true(g != null and clk != null and fsh != null and save != null,
			"soak: the Game/Clock/Fishing/Save autoloads must exist")
	if g == null or clk == null or fsh == null or save == null:
		return {}
	# Snapshot the world before the soak and clear the travel flag (an earlier
	# test in the suite may have left it armed): the soak restores both at the
	# end through the real serialize/apply (Continue) path, so its economy,
	# clock and feature side effects never leak into the tests that follow.
	var pre_state: Dictionary = g.call("serialize_state")
	g.set("is_traveling", false)
	var baseline := _node_count(root)
	var watch := ErrorWatch.new()
	OS.add_logger(watch)
	var areas := _reachable_areas(t, g)
	t.assert_true(areas.size() >= 6, "soak: the reachable area graph must hold at least 6 areas (got %d)" % areas.size())
	var seasons_data := _json_file(SEASONS_JSON)
	var seasons: Array = seasons_data.get("seasons", [])
	t.assert_eq(seasons.size(), 4, "soak: data/seasons.json must list four seasons")
	var counts := {"loads": 0, "exits": 0, "catches": 0}
	var areas_soaked := 0
	var cycle := 0
	## Node counts per area: first sighting sets the reference; a jump of up
	## to +256 on one visit is tolerated (autoload nodes mounting lazily on a
	## later visit) and the cumulative growth across all visits must stay under
	## +256, so a leak that grows every visit still fails by the last season.
	var area_node_first: Dictionary = {}
	var area_node_max: Dictionary = {}
	for season_raw in seasons:
		if not (season_raw is Dictionary):
			continue
		for area_id in areas:
			# Autoplay's trophy section rewrites Clock.season_id, so the season
			# is re-pinned before EVERY area, not once per season.
			clk.set("season_index", cycle)
			clk.set("season_id", str(season_raw.get("id", "")))
			clk.call("emit_signal", "season_changed", str(season_raw.get("id", "")))
			_soak_area(t, g, clk, fsh, save, area_id, counts)
			areas_soaked += 1
			var nodes_now := _node_count(root)
			var first_seen: int = int(area_node_first.get(area_id, -1))
			var max_seen: int = int(area_node_max.get(area_id, -1))
			if first_seen < 0:
				area_node_first[area_id] = nodes_now
				area_node_max[area_id] = nodes_now
			else:
				t.assert_true(nodes_now <= max_seen + 256,
						"soak: node count jumped on re-entry (area %s: %d nodes now, %d seen before)"
						% [area_id, nodes_now, max_seen])
				area_node_max[area_id] = maxi(max_seen, nodes_now)
				t.assert_true(nodes_now - first_seen <= 256,
						"soak: node count grew without bound (area %s: %d nodes now, %d first seen)"
						% [area_id, nodes_now, first_seen])
		cycle += 1
	# Drain the watch: any SCRIPT ERROR / push_error during the soak fails.
	var errs: Array = watch.take()
	OS.remove_logger(watch)
	for e in errs[0] as Array:
		t.assert_true(false, "soak SCRIPT ERROR: %s" % str(e))
	for e in errs[1] as Array:
		t.assert_true(false, "soak push_error: %s" % str(e))
	# Restore the pre-soak world (money, clock, creel, economy, features).
	g.call("apply_state", pre_state)
	return {
		"seasons": cycle,
		"areas_visited": areas.size() * cycle,
		"areas_soaked": areas_soaked,
		"loads": int(counts.get("loads", 0)),
		"exits_walked": int(counts.get("exits", 0)),
		"catches": int(counts.get("catches", 0)),
		"nodes_baseline": baseline,
		"nodes_final": _node_count(root),
	}