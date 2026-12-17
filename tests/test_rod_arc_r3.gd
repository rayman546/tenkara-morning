extends RefCounted

# Rod arc r3 (docs/design/2026-12-17-playtest-r3.md section A). RED tests: Topher's
# playtest 2026-12-17 16:41 (note 164106, steering LEFT / fish running RIGHT) shows
# the whole rod swinging right as one hump: steering and fish pull are summed into a
# single side vector, nothing swings the butt. Targets, all on the pure helper below:
#   - steer left + fish 2 m right: first segment points camera-LEFT (dot < -0.25) and
#     the arc crosses back so the last segment points camera-RIGHT (dot > +0.15),
#   - steer right + fish right: first and last segments both camera-right (dot > 0),
#   - steer 0 + fish right: first segment stays ~fwd (|dot| < 0.1), last > 0,
#   - flex 0.3 vs 0.5 at the same load: with 0.3 the bottom 70% bends < 1.5 deg per
#     segment; with 0.5 bending starts well before the tip; total tip angle matches
#     within 2 deg,
#   - live: equipping rod_master_t3 makes the drawn rod use flex 0.3.
# No `await` anywhere; new args/APIs are reached through Variant.call() (guarded by
# the argument-name check in _bend()) so a missing file/method/argument is a FAIL
# line, never a SCRIPT ERROR. Measured dots/angles print (ROD_ARC_R3 ...) so the
# implementation job can see the gap.
#
# HELPER CONTRACT (this file defines it; the impl job must match):
#   rod_visual.bend_points() gains two trailing optional arguments:
#     bend_points(hand, fwd, up, side, load, length, cfg,
#                 butt_dir := Vector3.ZERO, fish_dir := Vector3.ZERO)
#   - butt_dir: world direction the hand pushes the UNBENT rod (the steering side);
#     Vector3.ZERO = no steering (use fwd). The rod's first segment points along it
#     (the impl derives it from rod_angle * rod.butt_lean_deg; the test passes the
#     resulting direction directly). Steering no longer goes into the bend vector.
#   - fish_dir: world vector from rod tip toward the fish (direction, magnitude =
#     metres); Vector3.ZERO = classic droop-only bend. The bend accumulates toward
#     fish_dir along the flexing section only.
#   - Per-rod flex: bend_points reads cfg["rod"]["flex"] (fraction of the rod that
#     bends; 5:5 -> 0.5, 7:3 -> 0.3), falling back to cfg["rod"]["action"].
#   - Live readback: area_base exposes the flex it draws with as the float property
#     `_rod_flex` (set from the equipped rod's items.json "flex").

const ROD_SCRIPT := "res://game/scripts/fishing/rod_visual.gd"
const CFG_PATH := "res://data/rod_line.json"
const ITEMS_PATH := "res://data/items.json"

const HAND := Vector3(0.0, 1.2, 0.0)
const FWD := Vector3(0.0, 0.0, -1.0)
const UP := Vector3.UP
const CAM_RIGHT := Vector3.RIGHT
const LENGTH := 3.9


# --- helpers ----------------------------------------------------------------


func _load_cfg() -> Dictionary:
	if not FileAccess.file_exists(CFG_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
	return parsed if parsed is Dictionary else {}


func _rod(t) -> Variant:
	var script: Variant = load(ROD_SCRIPT)
	if script == null or not (script is GDScript):
		t.assert_true(false, "%s must exist and load as a GDScript" % ROD_SCRIPT)
		return null
	var inst: Variant = script.new()
	if inst == null or not inst.has_method("bend_points"):
		t.assert_true(false, "rod_visual.gd must provide bend_points()")
		return null
	return inst


## bend_points through the documented contract. If the impl has not added
## butt_dir/fish_dir yet: one FAIL line (contract), then the call falls back to
## the old 7-arg signature so the geometry assertions still print measurements.
## In the fallback the r3 inputs are mapped onto the old single `side` vector the
## way pre-r3 area_base did (steering + fish pull summed into one camera-right
## offset), so the printed dots show the current bug (steer-left/fish-right
## swinging right) instead of zeros.
func _bend(t, inst: Variant, cfg: Dictionary, load: float, butt_dir: Vector3, fish_dir: Vector3) -> PackedVector3Array:
	var n_args := -1
	for m in inst.get_method_list():
		if str(m.get("name", "")) == "bend_points":
			n_args = int((m.get("args", []) as Array).size())
			if n_args >= 9:
				var names: Array = m.get("args", [])
				if str((names[7] as Dictionary).get("name", "")) == "butt_dir" and str((names[8] as Dictionary).get("name", "")) == "fish_dir":
					return inst.call("bend_points", HAND, FWD, UP, Vector3.ZERO, load, LENGTH, cfg, butt_dir, fish_dir)
	t.assert_true(false,
			"bend_points must follow the r3 contract: trailing optional butt_dir, fish_dir arguments (found %d args)" % n_args)
	var side := fish_dir + Vector3(butt_dir.x, 0.0, 0.0) * 2.0
	return inst.call("bend_points", HAND, FWD, UP, side, load, LENGTH, cfg)


## cfg with rod.flex injected (deep copy, data file untouched).
func _cfg_with_flex(base: Dictionary, flex: float) -> Dictionary:
	var cfg := base.duplicate(true)
	var rod: Dictionary = cfg.get("rod", {})
	rod["flex"] = flex
	cfg["rod"] = rod
	return cfg


func _seg_dirs(pts: PackedVector3Array) -> Array[Vector3]:
	var dirs: Array[Vector3] = []
	for i in range(pts.size() - 1):
		var d := pts[i + 1] - pts[i]
		dirs.append(d.normalized() if d.length_squared() > 1e-12 else Vector3.FORWARD)
	return dirs


func _seg_deg(dirs: Array[Vector3], i: int) -> float:
	return rad_to_deg(dirs[i].angle_to(dirs[i + 1])) if i + 1 < dirs.size() else 0.0


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


# --- pure bend_points: butt follows the hand, arc crosses to the fish ----------


func test_bend_points_steer_left_fish_right_arc_crosses_back(t) -> void:
	var inst: Variant = _rod(t)
	if inst == null:
		return
	# Topher's exact pose: steer LEFT (rod_angle -1, butt pushed camera-left),
	# fish 2 m camera-RIGHT, fighting load 0.65.
	var butt_dir := FWD.rotated(UP, deg_to_rad(40.0)).normalized()  # fwd leaned camera-left
	var pts: PackedVector3Array = _bend(t, inst, _load_cfg(), 0.65, butt_dir, Vector3(2.0, 0.0, 0.0))
	if pts.size() != 12:
		t.assert_true(false, "bend_points must return a 12-point polyline (got %d)" % pts.size())
		return
	var dirs := _seg_dirs(pts)
	var d_first: float = dirs[0].dot(CAM_RIGHT)
	var d_last: float = dirs[10].dot(CAM_RIGHT)
	print("ROD_ARC_R3 steer-left/fish-right: first seg dot(cam_right) %.3f (want < -0.25), last %.3f (want > +0.15)" % [d_first, d_last])
	t.assert_true(d_first < -0.25,
			"steer left: the first rod segment must point camera-left, toward the hand's push (dot %.3f, want < -0.25; printed as ROD_ARC_R3)" % d_first)
	t.assert_true(d_last > 0.15,
			"steer left + fish right: the arc must cross back so the last segment points camera-right at the fish (dot %.3f, want > +0.15; printed as ROD_ARC_R3)" % d_last)


func test_bend_points_steer_right_fish_right_both_camera_right(t) -> void:
	var inst: Variant = _rod(t)
	if inst == null:
		return
	var butt_dir := FWD.rotated(UP, deg_to_rad(-40.0)).normalized()  # fwd leaned camera-right
	var pts: PackedVector3Array = _bend(t, inst, _load_cfg(), 0.65, butt_dir, Vector3(2.0, 0.0, 0.0))
	if pts.size() != 12:
		t.assert_true(false, "bend_points must return a 12-point polyline (got %d)" % pts.size())
		return
	var dirs := _seg_dirs(pts)
	var d_first: float = dirs[0].dot(CAM_RIGHT)
	var d_last: float = dirs[10].dot(CAM_RIGHT)
	print("ROD_ARC_R3 steer-right/fish-right: first %.3f (want > 0), last %.3f (want > 0)" % [d_first, d_last])
	t.assert_true(d_first > 0.0,
			"steer right: first segment must point camera-right with the hand (dot %.3f; printed as ROD_ARC_R3)" % d_first)
	t.assert_true(d_last > 0.0,
			"steer right + fish right: last segment must point camera-right at the fish (dot %.3f; printed as ROD_ARC_R3)" % d_last)


func test_bend_points_steer_zero_fish_right_first_stays_fwd(t) -> void:
	var inst: Variant = _rod(t)
	if inst == null:
		return
	# No steering: the first segment is fwd, only the bend section swings to the fish.
	var pts: PackedVector3Array = _bend(t, inst, _load_cfg(), 0.65, Vector3.ZERO, Vector3(2.0, 0.0, 0.0))
	if pts.size() != 12:
		t.assert_true(false, "bend_points must return a 12-point polyline (got %d)" % pts.size())
		return
	var dirs := _seg_dirs(pts)
	var d_first: float = dirs[0].dot(CAM_RIGHT)
	var d_last: float = dirs[10].dot(CAM_RIGHT)
	print("ROD_ARC_R3 steer-0/fish-right: first %.3f (want |.| < 0.1), last %.3f (want > 0)" % [d_first, d_last])
	t.assert_true(absf(d_first) < 0.1,
			"steer 0: the first segment must stay along fwd (|dot(cam_right)| %.3f, want < 0.1; printed as ROD_ARC_R3)" % absf(d_first))
	t.assert_true(d_last > 0.0,
			"steer 0 + fish right: the bend must still carry the tip segment toward the fish (dot %.3f; printed as ROD_ARC_R3)" % d_last)


# --- pure bend_points: per-rod flex -------------------------------------------


func test_bend_points_flex_03_vs_05_bend_location_same_total(t) -> void:
	var inst: Variant = _rod(t)
	if inst == null:
		return
	var cfg := _load_cfg()
	if cfg.is_empty():
		t.assert_true(false, "data/rod_line.json must exist")
		return
	# Same load, no steering, no fish: only WHERE the angle accumulates differs.
	var pts3: PackedVector3Array = _bend(t, inst, _cfg_with_flex(cfg, 0.3), 0.65, Vector3.ZERO, Vector3.ZERO)
	var pts5: PackedVector3Array = _bend(t, inst, _cfg_with_flex(cfg, 0.5), 0.65, Vector3.ZERO, Vector3.ZERO)
	if pts3.size() != 12 or pts5.size() != 12:
		t.assert_true(false, "bend_points must return 12 points for both flexes (%d / %d)" % [pts3.size(), pts5.size()])
		return
	var dirs3 := _seg_dirs(pts3)
	var dirs5 := _seg_dirs(pts5)
	var deg3: Array[float] = []
	var deg5: Array[float] = []
	for i in 11:
		deg3.append(_seg_deg(dirs3, i))
		deg5.append(_seg_deg(dirs5, i))
	var tot3 := 0.0
	for d: float in deg3:
		tot3 += d
	var tot5 := 0.0
	for d: float in deg5:
		tot5 += d
	print("ROD_ARC_R3 flex 0.3 per-seg deg: %s total %.1f" % [str(deg3), tot3])
	print("ROD_ARC_R3 flex 0.5 per-seg deg: %s total %.1f" % [str(deg5), tot5])
	# 7:3 (flex 0.3): the bottom 70% of the rod stays straight. _seg_deg(dirs, i)
	# is the turn INTO segment i+1, so deg[0..6] covers the bends into segments
	# 1..7 -- all fully inside the bottom 70% (~segments 0..7 of 11). deg[7] is
	# the bend of segment 8, which legitimately bends in a correct 7:3 impl.
	var soft_max := 0.0
	for i in 7:
		soft_max = maxf(soft_max, deg3[i])
	t.assert_true(soft_max < 1.5,
			"flex 0.3 (7:3): segments in the bottom 70%% must each bend < 1.5 deg (max %.2f deg; printed as ROD_ARC_R3)" % soft_max)
	# 5:5 (flex 0.5): bending starts by the midpoint (design r3 §A: "with 0.5,
	# bending starts by the midpoint"; segment 5/11 has its centre at the midpoint).
	var stiff_start := -1
	for i in 8:
		if deg5[i] >= 1.5:
			stiff_start = i
			break
	t.assert_true(stiff_start >= 0 and stiff_start <= 6,
			"flex 0.5 (5:5): bending must start by the midpoint (first segment bending >= 1.5 deg must be <= 6 of 11, got %d; printed as ROD_ARC_R3)" % stiff_start)
	# Same total tip angle for both rods at the same load.
	t.assert_near(tot5, tot3, 2.0,
			"flex 0.3 vs 0.5 at the same load: total tip angle must match within 2 deg (%.2f vs %.2f; printed as ROD_ARC_R3)" % [tot3, tot5])


# --- live: equipping rod_master_t3 draws with flex 0.3 -------------------------


func test_equipping_rod_master_t3_drawn_rod_uses_flex_0_3(t) -> void:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoload missing")
		return
	# items.json must carry the per-rod flex the live check reads back.
	var items_parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ITEMS_PATH)) if FileAccess.file_exists(ITEMS_PATH) else null
	var found_flex := -1.0
	if items_parsed is Dictionary:
		for raw in (items_parsed.get("items", []) as Array):
			var item := raw as Dictionary
			if str(item.get("id", "")) == "rod_master_t3":
				found_flex = float(item.get("flex", -1.0))
	t.assert_near(found_flex, 0.3, 1e-6, "data/items.json rod_master_t3 needs flex 0.3 (7:3), got %s" % str(found_flex))
	g.call("load_area", "stream2")
	f.call("reset")
	f.call("set_seed", 4)
	var lo: Variant = g.get("active_loadout")
	var prev_rod_id: String = str(lo.get("rod_id"))
	var prev_bites: bool = bool(f.get("natural_bites_enabled"))
	var prev_tip: float = float(f.call("get_rod_tip_height"))
	lo.set("rod_id", "rod_master_t3")
	g.call("sync_loadout_modifiers")
	# Clean drift so the rod draws.
	f.set("natural_bites_enabled", false)
	f.call("set_rod_tip_height", 0.70)
	f.call("cast_to", Vector3(-4.8, -0.04, -2.0))
	f.call("advance_time", 0.4)
	var st: String = str(f.call("get_state"))
	if st != "DRIFTING":
		t.assert_true(false, "fly must drift after cast lands (got %s)" % st)
		_cleanup_live(g, lo, prev_rod_id, prev_bites, prev_tip, f)
		return
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	if scene == null:
		t.assert_true(false, "stream2.tscn must load")
		_cleanup_live(g, lo, prev_rod_id, prev_bites, prev_tip, f)
		return
	var area: Node = scene.instantiate()
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(area)
	area.call("_update_fishing_visuals", 0.016)
	var props: Array[String] = []
	for p in area.get_property_list():
		props.append(str(p["name"]))
	var flex_drawn := -999.0
	if props.has("_rod_flex"):
		flex_drawn = float(area.get("_rod_flex"))
	print("ROD_ARC_R3 live: equipped rod_master_t3, drawn-rod flex readback = %s (want 0.3 via _rod_flex)" % str(flex_drawn))
	t.assert_near(flex_drawn, 0.3, 1e-6,
			"equipping rod_master_t3 must make the drawn rod use flex 0.3 (area_base._rod_flex readback %.3f; printed as ROD_ARC_R3)" % flex_drawn)
	# Synchronous runner: queue_free() would never process; free like test_area_stream2.gd.
	root.remove_child(area)
	area.free()
	_cleanup_live(g, lo, prev_rod_id, prev_bites, prev_tip, f)


## Restore the equipped rod (and its length modifier), the Fishing state and the
## live-test flags on EVERY exit path so this test never leaks rod_master_t3 or
## modified state into later test files.
func _cleanup_live(g: Node, lo: Variant, prev_rod_id: String, prev_bites: bool, prev_tip: float, f: Node) -> void:
	lo.set("rod_id", prev_rod_id)
	g.call("sync_loadout_modifiers")
	# reset() overwrites rod_tip_height to the band midpoint, so restore tip/bites AFTER it.
	f.call("reset")
	f.set("natural_bites_enabled", prev_bites)
	f.call("set_rod_tip_height", prev_tip)