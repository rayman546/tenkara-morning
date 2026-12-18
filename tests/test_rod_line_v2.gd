extends RefCounted

# Rod + line v2 (docs/design/2026-12-16-rod-line-v2.md, section "Tests"). Red test-first:
# the impl lands game/scripts/fishing/rod_visual.gd, game/scripts/fishing/line_chain.gd
# and data/rod_line.json. No `await` anywhere. Scripts are loaded with load() and called
# dynamically through Variant.call() so a missing file/method is a FAIL line, never a
# SCRIPT ERROR. This file also pins the data/rod_line.json key contract the impl follows:
#   { "rod":  { "bend_table": [[0.0,0.0],[0.30,25.0],[0.75,65.0],[1.2,90.0]],
#              "action": 0.6, "spring_omega": 28.0, "spring_zeta": 0.45 },
#     "line": { "nodes": 16, "slack": 0.04, "substeps": 6, "iterations": 1,
#               "taut_from": 0.2, "taut_to": 0.6, "drag_air": 1.0, "drag_water": 3.0 } }

const ROD_SCRIPT := "res://game/scripts/fishing/rod_visual.gd"
const LINE_SCRIPT := "res://game/scripts/fishing/line_chain.gd"
const CFG_PATH := "res://data/rod_line.json"


# --- helpers ----------------------------------------------------------------


func _load_cfg(t) -> Dictionary:
	if not FileAccess.file_exists(CFG_PATH):
		t.assert_true(false, "data/rod_line.json must exist (all 3a tunables)")
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
	if not (parsed is Dictionary):
		t.assert_true(false, "data/rod_line.json must parse to a Dictionary")
		return {}
	return parsed


func _script_or_fail(t, path: String, what: String, methods: Array) -> Variant:
	var script: Variant = load(path)
	if script == null or not (script is GDScript):
		t.assert_true(false, "%s must exist and load as a GDScript (%s)" % [path, what])
		return null
	var inst: Variant = script.new()
	if inst == null:
		t.assert_true(false, "%s must instantiate (RefCounted, no nodes)" % path)
		return inst
	for m: String in methods:
		if not inst.has_method(m):
			t.assert_true(false, "%s must provide %s()" % [path, m])
			return null
	return inst


func _rod(t) -> Variant:
	return _script_or_fail(t, ROD_SCRIPT, "rod_visual.gd",
			["bend_points", "tip_bend_deg", "kick", "step", "reset"])


func _line(t) -> Variant:
	return _script_or_fail(t, LINE_SCRIPT, "line_chain.gd", ["setup", "step", "points"])


func _assert_deg_in(t, inst: Variant, cfg: Dictionary, load: float, deg: float, tol: float, where: String) -> void:
	var d: float = float(inst.call("tip_bend_deg", load, cfg))
	t.assert_near(d, deg, tol, "%s: tip_bend_deg(%.2f) expected ~%.1f +/- %.1f" % [where, load, deg, tol])


func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var u := clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0) if ab.length_squared() > 1e-9 else 0.0
	return (p - (a + ab * u)).length()


func _run_line_for(lc: Variant, a: Vector3, b: Vector3, dt: float, n: int, load: float, water_y: float) -> PackedVector3Array:
	for _i in n:
		lc.call("step", dt, a, b, load, water_y)
	return lc.call("points")


# --- data/rod_line.json -----------------------------------------------------


func test_rod_line_json_has_spec_starting_values(t) -> void:
	var cfg := _load_cfg(t)
	if cfg.is_empty():
		return
	for section in ["rod", "line"]:
		t.assert_true(cfg.has(section) and cfg.get(section) is Dictionary,
				"rod_line.json needs a '%s' section" % section)
	var rod: Dictionary = cfg.get("rod", {})
	var line: Dictionary = cfg.get("line", {})
	# Rod: bend table knots (load, degrees) straight from the spec's state table.
	var table: Array = rod.get("bend_table", [])
	t.assert_eq(table.size(), 4, "rod.bend_table needs 4 knots (0.0/0.30/0.75/1.2 load)")
	if table.size() == 4:
		var expect := [[0.0, 0.0], [0.30, 25.0], [0.75, 65.0], [1.2, 90.0]]
		for i in 4:
			var knot: Array = table[i]
			t.assert_eq(knot.size(), 2, "bend_table knot %d must be [load, deg]" % i)
			if knot.size() == 2:
				t.assert_near(float(knot[0]), float(expect[i][0]), 1e-6, "bend_table knot %d load" % i)
				t.assert_near(float(knot[1]), float(expect[i][1]), 1e-6, "bend_table knot %d deg" % i)
	# r3 correction: rod.action is the BENDING fraction, so 0.6 is really 4:6 (not
	# the 6:4 its old comment claimed); the per-rod data/items.json "flex" is the
	# value the drawn rod uses, action stays the fallback for rods without one.
	t.assert_near(float(rod.get("action", 0.0)), 0.6, 1e-6, "rod.action: 0.6 fallback bending fraction (really 4:6, r3)")
	t.assert_near(float(rod.get("spring_omega", 0.0)), 28.0, 1e-6, "rod.spring_omega: 28 rad/s")
	t.assert_near(float(rod.get("spring_zeta", 0.0)), 0.45, 1e-6, "rod.spring_zeta: 0.45")
	# Line: XPBD + slack + taut blend + drag constants.
	t.assert_eq(int(line.get("nodes", 0)), 16, "line.nodes: 16")
	t.assert_near(float(line.get("slack", 0.0)), 0.04, 1e-6, "line.slack: 0.04 on a clean drift (Topher 12-16: tighter)")
	t.assert_eq(int(line.get("substeps", 0)), 6, "line.substeps: 6")
	t.assert_eq(int(line.get("iterations", 0)), 1, "line.iterations: 1")
	t.assert_near(float(line.get("taut_from", 0.0)), 0.2, 1e-6, "line.taut_from: taut blend starts at load 0.2 (Topher 12-16)")
	t.assert_near(float(line.get("taut_to", 0.0)), 0.6, 1e-6, "line.taut_to: straight by load 0.6 (Topher 12-16)")
	t.assert_near(float(line.get("drag_air", 0.0)), 1.0, 1e-6, "line.drag_air: 1x")
	t.assert_near(float(line.get("drag_water", 0.0)), 3.0, 1e-6, "line.drag_water: 3x at/below water")


# --- rod: load-driven bend --------------------------------------------------


func test_rod_bend_points_and_tip_angle_bands(t) -> void:
	var cfg := _load_cfg(t)
	var inst: Variant = _rod(t)
	if inst == null:
		return
	var hand := Vector3(0.0, 1.2, 0.0)
	var fwd := Vector3(0.0, 0.0, -1.0)
	var up := Vector3.UP
	# Base point fixed at the hand for every load; tip bend angle increases monotonically.
	var last_deg := -1.0
	for load in [0.0, 0.15, 0.3, 0.45, 0.6, 0.75, 0.9, 1.2]:
		var pts: PackedVector3Array = inst.call("bend_points", hand, fwd, up, Vector3.ZERO, float(load), 3.0, cfg)
		t.assert_eq(pts.size(), 12, "bend_points must return a 12-point polyline (load %s)" % str(load))
		if pts.size() == 12:
			t.assert_true(pts[0] == hand, "bend_points[0] must be exactly the hand at every load (load %s: got %s)" % [str(load), str(pts[0])])
		var deg: float = float(inst.call("tip_bend_deg", float(load), cfg))
		t.assert_true(deg > last_deg,
				"tip_bend_deg must increase monotonically with load (load %s: %.3f <= %.3f)" % [str(load), deg, last_deg])
		last_deg = deg
	# Three readable states map to the spec table within +/- 3 degrees.
	_assert_deg_in(t, inst, cfg, 0.0, 0.0, 3.0, "unloaded band start")
	_assert_deg_in(t, inst, cfg, 0.30, 25.0, 3.0, "unloaded/sweet-spot boundary")
	_assert_deg_in(t, inst, cfg, 0.75, 65.0, 3.0, "sweet-spot/overloaded boundary")
	_assert_deg_in(t, inst, cfg, 1.2, 90.0, 3.0, "overloaded max")
	var sweet: float = float(inst.call("tip_bend_deg", 0.5, cfg))
	t.assert_true(sweet >= 12.0 and sweet <= 58.0,
			"sweet-spot band (load 0.31-0.75) must map to 15-55 deg +/-3, got %.2f" % sweet)


# Name kept ("six_four"): the butt-share assert below is unchanged from rod v2;
# r3 only corrected the LABEL of rod.action (0.6 = 4:6, see above).
func test_rod_six_four_action_and_side_pressure(t) -> void:
	var cfg := _load_cfg(t)
	var inst: Variant = _rod(t)
	if inst == null:
		return
	var hand := Vector3.ZERO
	var fwd := Vector3(0.0, 0.0, -1.0)
	var up := Vector3.UP
	var pts: PackedVector3Array = inst.call("bend_points", hand, fwd, up, Vector3.ZERO, 0.2, 3.0, cfg)
	if pts.size() == 12:
		var dirs: Array[Vector3] = []
		for i in 11:
			dirs.append((pts[i + 1] - pts[i]).normalized())
		var total_deg: float = rad_to_deg(dirs[0].angle_to(dirs[10]))
		# Butt share: turning accumulated through the first 4 segment transitions
		# (points 0..5, ~40% of the rod).
		var butt_deg: float = 0.0
		for i in 4:
			butt_deg += rad_to_deg(dirs[i].angle_to(dirs[i + 1]))
		t.assert_true(total_deg > 0.01, "a loaded rod must actually bend (load 0.2 gave %.3f deg)" % total_deg)
		t.assert_true(butt_deg < 0.10 * total_deg,
				"6:4 action: at load 0.2 the butt 40%% bends < 10%% of the total (butt %.3f of %.3f deg)" % [butt_deg, total_deg])
	# Legacy `side` pressure still bends laterally along the side vector: r3 moved
	# steering/fish-pull OFF that path (butt_dir + fish_dir instead), the helper
	# argument itself stays for the pure rod maths.
	var plain: PackedVector3Array = inst.call("bend_points", hand, fwd, up, Vector3.ZERO, 0.5, 3.0, cfg)
	var pushed: PackedVector3Array = inst.call("bend_points", hand, fwd, up, Vector3.RIGHT, 0.5, 3.0, cfg)
	if plain.size() == 12 and pushed.size() == 12:
		var max_lateral := 0.0
		for i in 12:
			max_lateral = maxf(max_lateral, (pushed[i] - plain[i]).dot(Vector3.RIGHT))
		t.assert_true(max_lateral > 0.01,
				"side pressure must bend the rod toward the side vector (max lateral offset %.4f m)" % max_lateral)


# --- rod: tip spring --------------------------------------------------------


func test_rod_tip_spring_kicks_then_settles(t) -> void:
	var cfg := _load_cfg(t)
	var inst: Variant = _rod(t)
	if inst == null:
		return
	inst.call("reset")
	var zero: Vector3 = inst.call("step", 1.0 / 60.0, 0.12)
	t.assert_true(zero.length() < 1e-6, "reset() must zero the spring, got offset %s" % str(zero))
	inst.call("kick", Vector3(0.0, 0.3, 0.0))
	var dt := 1.0 / 60.0
	var peak := 0.0
	var elapsed := 0.0
	while elapsed < 0.4 - 1e-9:
		var off: Vector3 = inst.call("step", dt, 0.12)
		peak = maxf(peak, off.length())
		elapsed += dt
	t.assert_true(peak > 0.002, "a kick must visibly deflect the drawn tip (peak %.4f m)" % peak)
	var settled: Vector3 = inst.call("step", dt, 0.12)
	t.assert_true(settled.length() < 0.01,
			"spring must settle within 0.4 s of the kick, offset after 0.4 s is %.4f m" % settled.length())


func test_rod_tip_spring_same_at_60_and_144_fps(t) -> void:
	var cfg := _load_cfg(t)
	var inst: Variant = _rod(t)
	if inst == null:
		return
	# Same wall-clock window (1/3 s = 20 ticks @ 60, 48 ticks @ 144) from the same kick.
	var peaks: Array[float] = []
	var finals: Array[float] = []
	for dt in [1.0 / 60.0, 1.0 / 144.0]:
		var n := int(round((1.0 / 3.0) / dt))
		inst.call("reset")
		inst.call("kick", Vector3(0.0, 0.3, 0.0))
		var peak := 0.0
		var last := Vector3.ZERO
		for _i in n:
			last = inst.call("step", dt, 0.12)
			peak = maxf(peak, last.length())
		peaks.append(peak)
		finals.append(last.length())
	t.assert_near(peaks[1], peaks[0], peaks[0] * 0.05 + 1e-4,
			"tip spring peak deflection must match at 60 vs 144 fps within 5%% (%.4f vs %.4f)" % [peaks[0], peaks[1]])
	t.assert_near(finals[1], finals[0], finals[0] * 0.05 + 1e-4,
			"tip spring settled offset must match at 60 vs 144 fps within 5%% (%.4f vs %.4f)" % [finals[0], finals[1]])


# --- line: segmented chain --------------------------------------------------


func test_line_chain_pins_both_ends_exactly(t) -> void:
	var cfg := _load_cfg(t)
	var lc: Variant = _line(t)
	if lc == null:
		return
	var a := Vector3(0.0, 2.0, 0.0)
	var b := Vector3(0.0, 1.8, 3.5)
	lc.call("setup", a, b)
	var pts: PackedVector3Array = lc.call("points")
	t.assert_eq(pts.size(), 16, "line_chain defaults to 16 nodes")
	if pts.size() == 16:
		t.assert_true(pts[0] == a, "node 0 must be pinned exactly to the rod tip, got %s" % str(pts[0]))
		t.assert_true(pts[15] == b, "node 15 must be pinned exactly to the fly, got %s" % str(pts[15]))
	# Moving anchors keep both ends pinned exactly while the middle relaxes.
	var a2 := a + Vector3(0.3, 0.1, -0.2)
	var b2 := b + Vector3(-0.1, 0.0, 0.4)
	pts = _run_line_for(lc, a2, b2, 1.0 / 60.0, 30, 0.12, -1.0)
	if pts.size() == 16:
		t.assert_true(pts[0] == a2, "after stepping, node 0 must equal the new tip exactly, got %s" % str(pts[0]))
		t.assert_true(pts[15] == b2, "after stepping, node 15 must equal the new fly exactly, got %s" % str(pts[15]))


func test_line_chain_slack_sags_at_midpoint(t) -> void:
	var cfg := _load_cfg(t)
	var lc: Variant = _line(t)
	if lc == null:
		return
	var a := Vector3(0.0, 2.0, 0.0)
	var b := Vector3(0.0, 2.0, 4.0)
	lc.call("setup", a, b)
	var pts := _run_line_for(lc, a, b, 1.0 / 60.0, 240, 0.12, -1.0)
	if pts.size() == 16:
		var chord_y := a.lerp(b, 8.0 / 15.0).y
		var sag := chord_y - pts[8].y
		t.assert_true(sag > 0.005,
				"slack drift must sag below the straight chord at the midpoint (sag %.4f m)" % sag)


func test_line_chain_taut_at_high_load(t) -> void:
	var cfg := _load_cfg(t)
	var lc: Variant = _line(t)
	if lc == null:
		return
	var a := Vector3(0.0, 2.0, 0.0)
	var b := Vector3(0.0, 2.0, 4.0)
	var straight_len := a.distance_to(b)
	# Pin the load >= 0.6 threshold (taut_to): 0.6 and 0.9 must draw straight.
	for load in [0.6, 0.9]:
		lc.call("setup", a, b)
		var pts := _run_line_for(lc, a, b, 1.0 / 60.0, 240, load, -1.0)
		if pts.size() == 16:
			var max_dev := 0.0
			var poly_len := 0.0
			for i in 16:
				max_dev = maxf(max_dev, _seg_dist(pts[i], a, b))
				if i > 0:
					poly_len += pts[i].distance_to(pts[i - 1])
			t.assert_true(max_dev <= 0.01,
					"load %.1f (>= taut_to 0.6) must pull the line straight to within 1 cm (max deviation %.4f m)" % [load, max_dev])
			var len_err := absf(poly_len - straight_len) / straight_len
			t.assert_true(len_err <= 0.02,
					"load %.1f line length error must stay <= 2%% (got %.4f)" % [load, len_err])


func test_line_chain_water_constraint(t) -> void:
	var cfg := _load_cfg(t)
	var lc: Variant = _line(t)
	if lc == null:
		return
	# Tip high, fly resting on the surface: no node may dip below water except the last 2.
	var a := Vector3(0.0, 2.0, 0.0)
	var b := Vector3(0.0, 0.0, 3.5)
	lc.call("setup", a, b)
	var pts := _run_line_for(lc, a, b, 1.0 / 60.0, 240, 0.12, 0.0)
	if pts.size() == 16:
		for i in 14:
			t.assert_true(pts[i].y >= -1e-6,
					"node %d of 16 must not go below the water surface (y = %.4f)" % [i, pts[i].y])


func test_line_chain_deterministic_and_framerate_stable(t) -> void:
	var cfg := _load_cfg(t)
	var lc: Variant = _line(t)
	if lc == null:
		return
	var a := Vector3(0.0, 2.0, 0.0)
	var b := Vector3(0.0, 2.0, 3.5)
	# Deterministic: identical runs on fresh instances give identical shapes.
	var lc1: Variant = _line(t)
	var lc2: Variant = _line(t)
	if lc1 == null or lc2 == null:
		return
	for l: Variant in [lc1, lc2]:
		l.call("setup", a, b)
	var p1: PackedVector3Array = _run_line_for(lc1, a, b, 1.0 / 60.0, 120, 0.12, -1.0)
	var p2: PackedVector3Array = _run_line_for(lc2, a, b, 1.0 / 60.0, 120, 0.12, -1.0)
	if p1.size() == 16 and p2.size() == 16:
		for i in 16:
			t.assert_true(p1[i] == p2[i],
					"line chain must be deterministic for a fixed dt (node %d: %s vs %s)" % [i, str(p1[i]), str(p2[i])])
	# 60 vs 144 fps: same wall-clock 1/3 s (20 vs 48 ticks), shapes within 2 cm.
	lc.call("setup", a, b)
	var p60 := _run_line_for(lc, a, b, 1.0 / 60.0, 20, 0.12, -1.0)
	lc.call("setup", a, b)
	var p144 := _run_line_for(lc, a, b, 1.0 / 144.0, 48, 0.12, -1.0)
	if p60.size() == 16 and p144.size() == 16:
		var max_d := 0.0
		for i in 16:
			max_d = maxf(max_d, p60[i].distance_to(p144[i]))
		t.assert_true(max_d <= 0.02,
				"line shape must match at 60 vs 144 fps within 2 cm (max %.4f m)" % max_d)


# --- integration: area_base ------------------------------------------------


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _make_area(t) -> Node:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return null
	g.load_area("stream2")
	f.reset()
	f.set_seed(4)
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "stream2.tscn must load")
	if scene == null:
		return null
	var area: Node = scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	return area


func _cleanup(area: Node, f: Node) -> void:
	if area != null:
		area.queue_free()
	if f != null:
		f.natural_bites_enabled = true
		f.reset()


func test_area_base_v2_rod_line_integration(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null:
		_cleanup(area, f)
		return
	# Get into a clean drift so the rod + line are drawn.
	f.natural_bites_enabled = false
	t.assert_true(f.has_method("set_rod_tip_height") and f.has_method("cast_to"),
			"Fishing.set_rod_tip_height(height)/cast_to(target) must exist")
	f.set_rod_tip_height(0.70)
	f.cast_to(Vector3(-4.8, -0.04, -2.0))
	f.advance_time(0.4)
	t.assert_eq(f.get_state(), "DRIFTING", "fly drifts after cast lands")
	if f.get_state() != "DRIFTING":
		_cleanup(area, f)
		return
	# Rod + line still draw as triangle-strip ribbons (test_r3_visuals rules).
	area.call("_update_fishing_visuals", 0.016)
	for nm in ["FishingLine", "ProceduralRod"]:
		var mi := area.get_node_or_null(nm) as MeshInstance3D
		t.assert_true(mi != null and mi.mesh is ImmediateMesh, nm + " must draw with an ImmediateMesh")
		if mi != null and mi.mesh is ImmediateMesh:
			t.assert_true((mi.mesh as ImmediateMesh).get_surface_count() > 0, nm + " mesh must have surfaces during drift")
			t.assert_eq(int((mi.mesh as ImmediateMesh).surface_get_primitive_type(0)), int(Mesh.PRIMITIVE_TRIANGLE_STRIP),
					nm + " ribbon must be a triangle strip")
	# Gameplay never reads the spring: get_rod_tip_world_pos() is unchanged by a kick.
	# _rod_spring is the documented member name for the area's tip spring (spec: only the
	# drawn rod/line use the sprung tip); asserted by property name, nothing new is exposed.
	var props: Array[String] = []
	for p in area.get_property_list():
		props.append(p["name"])
	if not props.has("_rod_spring"):
		t.assert_true(false, "area_base must own a _rod_spring member (tip spring for the drawn rod)")
		_cleanup(area, f)
		return
	var spring: Variant = area.get("_rod_spring")
	if spring == null or not (spring is RefCounted) or not spring.has_method("kick"):
		t.assert_true(false, "_rod_spring must be a RefCounted spring with kick(impulse)")
		_cleanup(area, f)
		return
	area.call("_update_fishing_visuals", 0.016)
	var tip_before: Vector3 = area.call("get_rod_tip_world_pos")
	spring.call("kick", Vector3(0.0, 0.5, 0.0))
	for _i in 6:
		area.call("_update_fishing_visuals", 0.016)
	var tip_after: Vector3 = area.call("get_rod_tip_world_pos")
	t.assert_true(tip_after.distance_to(tip_before) < 1e-6,
			"get_rod_tip_world_pos() must return the unsprung tip: kick changed it by %.4f m" % tip_after.distance_to(tip_before))
	_cleanup(area, f)

# --- live drawn rod: r3 arc, butt with the hand / blade across to the fish -----


# Real stream2 fight frozen exactly like tests/test_rod_cue_px.gd, with the
# steer/fish pose r3 section A describes (steer LEFT, fish camera-RIGHT of the
# rod tip). r3 fix-up spec (4): the fish must be PHYSICALLY camera-right of the
# tip -- fish_x = 3.0 puts it ~0.8 m camera-right in this fixture (measured;
# fish_x = 2.0 left it ~level with the tip, and the old +2.0 comment about a
# camera-LEFT fish lost the live cross-back check entirely).
func _start_steer_left_fish_right(t) -> Node:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoload missing")
		return null
	g.load_area("stream2")
	f.set_seed(4)
	f.reset()
	f.natural_bites_enabled = false
	f.cast_to(Vector3(0.0, -0.04, -2.7))
	f.advance_time(0.4)
	f.trigger_rise("fish_iwana_t1", true)
	f.strike()
	f.fight.run_dir = 1
	f.fight.run_timer = 999.0
	f.fight.surge_cooldown = 999.0
	f.fight.is_surging = false
	f.fight.surge_timer = 0.0
	f.fight.rod_angle = -1.0
	f.fight.fish_x = 3.0
	f.fight.tension = 0.65
	return f


# The DRAWN rod tip: last vertex pair of the ProceduralRod ribbon brackets the
# polyline's final point, so their average is the sprung tip the player sees.
func _drawn_rod_tip(area: Node) -> Vector3:
	var mi := area.get_node_or_null("ProceduralRod") as MeshInstance3D
	if mi == null or not (mi.mesh is ImmediateMesh):
		return Vector3.ZERO
	var im := mi.mesh as ImmediateMesh
	if im.get_surface_count() == 0:
		return Vector3.ZERO
	var verts: PackedVector3Array = (im.surface_get_arrays(im.get_surface_count() - 1) as Array)[Mesh.ARRAY_VERTEX]
	if verts.size() < 2:
		return Vector3.ZERO
	return (verts[verts.size() - 1] + verts[verts.size() - 2]) * 0.5


# Segment directions of the DRAWN rod ribbon (pairs of vertices per polyline point).
func _drawn_rod_dirs(area: Node) -> Array[Vector3]:
	var mi := area.get_node_or_null("ProceduralRod") as MeshInstance3D
	var out: Array[Vector3] = []
	if mi == null or not (mi.mesh is ImmediateMesh):
		return out
	var im := mi.mesh as ImmediateMesh
	if im.get_surface_count() == 0:
		return out
	var arrays: Array = im.surface_get_arrays(im.get_surface_count() - 1)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var n := verts.size() / 2
	for i in range(1, n):
		var c0 := (verts[(i - 1) * 2] + verts[(i - 1) * 2 + 1]) * 0.5
		var c1 := (verts[i * 2] + verts[i * 2 + 1]) * 0.5
		var d := c1 - c0
		out.append(d.normalized() if d.length_squared() > 1e-12 else Vector3.FORWARD)
	return out


## r3 regression guard on the LIVE scene: test_rod_arc_r3.gd feeds butt_dir to the
## helper directly, so a reversed steering sign in area_base (butt leaning opposite
## the steer, or leaning with a right-running fish) passes there. This measures the
## drawn polyline itself: steer left + fish 2 m right must put the first segment
## camera-LEFT and the last segment camera-RIGHT (the cross-back).
func test_live_steer_left_fish_right_drawn_rod_arcs_back(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null:
		_cleanup(area, f)
		return
	if _start_steer_left_fish_right(t) == null or f.get_state() != "FIGHTING":
		t.assert_true(false, "must be FIGHTING for the live rod-arc check (got %s)" % ("null" if f == null else f.get_state()))
		_cleanup(area, f)
		return
	var cam := area.get("_camera") as Camera3D
	t.assert_true(cam != null, "stream2 area must own its gameplay camera (_camera)")
	if cam == null:
		_cleanup(area, f)
		return
	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized() if cam_right.length_squared() > 0.0001 else Vector3.RIGHT
	for _i in 30:
		area.call("_update_fishing_visuals", 0.016)
	var dirs := _drawn_rod_dirs(area)
	t.assert_eq(dirs.size(), 11, "the drawn rod ribbon must hold 11 segments")
	if dirs.size() != 11:
		_cleanup(area, f)
		return
	var d_first: float = dirs[0].dot(cam_right)
	var d_last: float = dirs[10].dot(cam_right)
	# r3 fix-up spec (4): the fish sits physically camera-RIGHT of the tip
	# (fish_x = 3.0), so the REAL cross-back assertion is back: the last drawn
	# segment must point camera-right (> +0.15) while the first pushes
	# camera-left with the hand.
	print("ROD_LINE_R3 live steer-left/fish-right: first seg dot(cam_right) %.3f (want < -0.25), last %.3f (want > +0.15)" % [d_first, d_last])
	t.assert_true(d_first < -0.25,
			"live steer left: the drawn rod's first segment must point camera-left with the hand's push (dot %.3f, want < -0.25; printed as ROD_LINE_R3)" % d_first)
	t.assert_true(d_last > 0.15,
			"live steer left + fish right: the arc must cross back so the last segment points camera-right at the fish (dot %.3f, want > +0.15; printed as ROD_LINE_R3)" % d_last)
	_cleanup(area, f)


## r3 fix-up (SPEC A step 1, corrected): the butt's neutral azimuth is captured
## ONCE at the hookset, not tracked live. Hook straight ahead, then the fish
## runs camera-right with steer 0: the butt keeps the hookset azimuth (the first
## segment must not swing with the running fish) while the bend arcs to the fish
## (the last segment swings camera-right vs the centred pose and points right).
func test_live_steering_zero_butt_stays_ahead_arc_to_right_fish(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null:
		_cleanup(area, f)
		return
	if _start_steer_left_fish_right(t) == null or f.get_state() != "FIGHTING":
		t.assert_true(false, "must be FIGHTING for the steer-0 butt/arc check (got %s)" % ("null" if f == null else f.get_state()))
		_cleanup(area, f)
		return
	var cam := area.get("_camera") as Camera3D
	t.assert_true(cam != null, "stream2 area must own its gameplay camera (_camera)")
	if cam == null:
		_cleanup(area, f)
		return
	var cam_right := cam.global_transform.basis.x
	cam_right.y = 0.0
	cam_right = cam_right.normalized() if cam_right.length_squared() > 0.0001 else Vector3.RIGHT
	# Cast was straight ahead (_start_steer_left_fish_right); the hookset neutral
	# azimuth is that direction. Baseline: fish centred on the line (fish_x 0),
	# steer 0 -- droop-only pose.
	f.fight.rod_angle = 0.0
	f.fight.fish_x = 0.0
	for _i in 30:
		area.call("_update_fishing_visuals", 0.016)
	var dirs0 := _drawn_rod_dirs(area)
	# Then the fish runs camera-right (fish_x 3.0), steer still 0.
	f.fight.fish_x = 3.0
	for _i in 30:
		area.call("_update_fishing_visuals", 0.016)
	var dirs := _drawn_rod_dirs(area)
	t.assert_eq(dirs.size(), 11, "the drawn rod ribbon must hold 11 segments")
	if dirs.size() != 11 or dirs0.size() != 11:
		_cleanup(area, f)
		return
	var first0: float = dirs0[0].dot(cam_right)
	var first1: float = dirs[0].dot(cam_right)
	var last0: float = dirs0[10].dot(cam_right)
	var last1: float = dirs[10].dot(cam_right)
	print("ROD_LINE_R3 steer-0 arc: first seg centred %.3f -> running %.3f (butt must hold); last seg centred %.3f -> running %.3f (must swing camera-right)" % [first0, first1, last0, last1])
	t.assert_true(absf(first1 - first0) < 0.05,
			"steer 0: the butt must keep the hookset azimuth and not swing with the running fish (first seg cam_right %.3f -> %.3f, |delta| < 0.05; printed as ROD_LINE_R3)" % [first0, first1])
	t.assert_true(last1 - last0 > 0.15 and last1 > 0.0,
			"steer 0 + fish camera-right: the bend must arc to the fish so the last segment points camera-right (last seg cam_right %.3f -> %.3f, want > +0.15 swing and > 0; printed as ROD_LINE_R3)" % [last0, last1])
	_cleanup(area, f)


## r3 fix-up (reviewer): the live rod must be CONTINUOUS in steer and fish_x --
## no snap when steering is released/reapplied (the old butt_dir only existed for
## |steer| > 0) and none when fish_x crosses zero (the old 0.05 m fish_dir
## threshold). Sweeps the frozen live fight and bounds every neighbour step.
## r3 fix-up: the sweeps alone passed even with the fish share clamped constant
## at 1 (droop disabled), so this test ALSO asserts the desired blend state
## (r3 fix-up spec (2)-(4)): a fish edge-on along the rod (zero lateral offset)
## bends with droop only (no lateral last segment), and the bend side + amount
## follow the fish's lateral offset monotonically at steer 0.
## Bound rationale: the sweeps take 101 samples, so the fish_x sweep steps
## 0.6/100 = 0.006 m and the steer sweep steps 2/100 = 0.02. Worst linearised
## per-step change: fish_x 0.006 m -> fish-share ramp (fish_share 0.92 over
## fish_blend_m 0.5, tension 0.65) about 0.007 rad of end bend -> under 0.01 m
## tip travel at the 1.3 m flex lever; steer 0.02 -> 40 deg * 0.02 = 0.014 rad
## of butt yaw -> about 0.02 m at the tip, the larger of the two. Bounds carry
## ~5x headroom over that worst linear step: TIP_MAX_JUMP 0.10 m, DIR_MAX_JUMP
## 0.06 rad (~3.4 deg, ~4x the 0.014 rad steer step).
const TIP_MAX_JUMP := 0.10
const DIR_MAX_JUMP := 0.06

var _sweep_prev_tip := Vector3.ZERO
var _sweep_prev_dir := Vector3.ZERO


func _sweep_live_rod(t, area: Node, f, steer_from: float, steer_to: float,
		fix_steer: bool, steer_fixed: float, fish_from: float, fish_to: float,
		fix_fish: bool, fish_fixed: float, label: String) -> void:
	# Reset per sweep so the first neighbour comparison is inside this sweep
	# (the sweep-to-sweep pose jump is not a continuity violation).
	_sweep_prev_tip = Vector3.ZERO
	_sweep_prev_dir = Vector3.ZERO
	for i in 101:
		var u := float(i) / 100.0
		var steer := lerpf(steer_from, steer_to, u) if not fix_steer else steer_fixed
		var fish_x := lerpf(fish_from, fish_to, u) if not fix_fish else fish_fixed
		f.fight.rod_angle = steer
		f.fight.fish_x = fish_x
		area.call("_update_fishing_visuals", 0.016)
		var tip := _drawn_rod_tip(area)
		var dirs := _drawn_rod_dirs(area)
		if dirs.is_empty() or tip == Vector3.ZERO:
			t.assert_true(false, "%s: drawn rod missing at step %d" % [label, i])
			return
		if i > 0:
			var dtip := tip.distance_to(_sweep_prev_tip)
			var ddir := dirs[0].angle_to(_sweep_prev_dir)
			t.assert_true(dtip <= TIP_MAX_JUMP,
					"%s step %d (steer %.2f fish_x %.2f): drawn tip jumped %.4f m between neighbours (bound %.2f m; the live rod must be continuous)" % [label, i, steer, fish_x, dtip, TIP_MAX_JUMP])
			t.assert_true(ddir <= DIR_MAX_JUMP,
					"%s step %d (steer %.2f fish_x %.2f): butt direction jumped %.4f rad between neighbours (bound %.2f rad; the live rod must be continuous)" % [label, i, steer, fish_x, ddir, DIR_MAX_JUMP])
		_sweep_prev_tip = tip
		_sweep_prev_dir = dirs[0]


func test_live_rod_continuous_in_steer_and_fish_x(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null:
		_cleanup(area, f)
		return
	if _start_steer_left_fish_right(t) == null or f.get_state() != "FIGHTING":
		t.assert_true(false, "must be FIGHTING for the live rod-continuity check (got %s)" % ("null" if f == null else f.get_state()))
		_cleanup(area, f)
		return
	var cam := area.get("_camera") as Camera3D
	var cam_right := Vector3.RIGHT
	if cam != null:
		cam_right = cam.global_transform.basis.x
		cam_right.y = 0.0
		cam_right = cam_right.normalized() if cam_right.length_squared() > 0.0001 else Vector3.RIGHT
	# Warm the tip spring at the sweep's centre pose first so its transient does
	# not pollute the first measured step.
	f.fight.rod_angle = 0.0
	f.fight.fish_x = 0.0
	for _i in 30:
		area.call("_update_fishing_visuals", 0.016)
	# Sweep 1: steer -1..1 (through the old snap point) with the fish held to the
	# side; sweep 2: fish_x -0.3..0.3 (through the old 0.05 m threshold) with a
	# small steer held.
	_sweep_live_rod(t, area, f, -1.0, 1.0, false, 0.0, 0.2, 0.2, true, 0.2, "steer sweep")
	_sweep_live_rod(t, area, f, 0.3, 0.3, true, 0.3, -0.3, 0.3, false, 0.0, "fish_x sweep")
	# Blend-state asserts (not just continuity): the sweeps alone passed even
	# with the fish share clamped constant (droop disabled). At steer 0 the rod
	# base points along the fish's own azimuth (h = 0): the drawn last segment
	# must stay in the droop plane (no lateral kick whatever fish_x is).
	# Steering -0.3 puts the fish off the butt line: moving fish_x -1.5 -> +1.5
	# grows h, so the drawn last segment must swing further camera-right
	# (r3 fix-up spec (2): the share follows the lateral offset).
	var dirs_at := func(steer: float, fish_x: float) -> Array:
		f.fight.rod_angle = steer
		f.fight.fish_x = fish_x
		for _i in 30:
			area.call("_update_fishing_visuals", 0.016)
		var ds := _drawn_rod_dirs(area)
		if ds.size() != 11:
			return [999.0, 999.0]
		return [ds[0].dot(cam_right), ds[10].dot(cam_right)]
	var droop_pair: Array = dirs_at.call(0.0, 0.0)
	var steer_lo: Array = dirs_at.call(-0.3, -1.5)
	var steer_hi: Array = dirs_at.call(-0.3, 1.5)
	var droop_kick: float = absf(float(droop_pair[1]) - float(droop_pair[0]))
	print("ROD_LINE_R3 blend state: steer 0 fish_x 0 last.cam_right %.3f (droop kick |last-first| %.3f, want < 0.05); steer -0.3 last.cam_right fish_x -1.5 -> %.3f, +1.5 -> %.3f (want > +0.2 more on +1.5)" % [droop_pair[1], droop_kick, steer_lo[1], steer_hi[1]])
	t.assert_true(droop_kick < 0.05,
			"steer 0 + fish edge-on (fish_x 0): h = 0, the fish share must be 0 -- the drawn rod stays in the droop plane, no lateral kick (|last-first| cam_right %.3f, want < 0.05; printed as ROD_LINE_R3)" % droop_kick)
	t.assert_true(float(steer_hi[1]) > float(steer_lo[1]) + 0.2,
			"steer -0.3: the fish share must grow with the lateral offset -- fish_x +1.5 (h past lateral_full_m) must bend the last segment further camera-right than fish_x -1.5 (last cam_right %.3f vs %.3f, want > +0.2 more; printed as ROD_LINE_R3)" % [steer_hi[1], steer_lo[1]])
	t.assert_true(absf(float(steer_hi[1]) - float(steer_lo[0])) > 0.3,
			"steer -0.3 + a lateral fish: the drawn bend must be visibly off the droop plane (last.cam_right %.3f vs first %.3f; printed as ROD_LINE_R3)" % [steer_hi[1], steer_lo[0]])
	_cleanup(area, f)


# --- r3 fix-up: fish/droop share follows the LATERAL offset only ----------------


## Spec (2)-(4): h = the fish's horizontal lateral offset from the butt line
## drives the share. h == 0 (fish edge-on along the rod, or purely forward /
## vertically offset) -> share 0 -> pure droop; |h| grows -> the share grows
## monotonically, saturating at rod.lateral_full_m. Tension scales the TOTAL
## bend (via tip_bend_deg), never the share, so the same h at a lower load
## bends proportionally less.
func test_bend_points_fish_share_tracks_lateral_offset_only(t) -> void:
	var inst: Variant = _rod(t)
	if inst == null:
		return
	var cfg := _load_cfg(t)
	if cfg.is_empty():
		return
	var hand := Vector3(0.0, 1.2, 0.0)
	var fwd := Vector3(0.0, 0.0, -1.0)
	var up := Vector3.UP
	var butt := fwd.rotated(up, deg_to_rad(40.0))  # leaned butt (camera-left)
	var bp := func(bd: Vector3, fd: Vector3, ld: float) -> PackedVector3Array:
		return inst.call("bend_points", hand, fwd, up, Vector3.ZERO, ld, 3.9, cfg, bd, fd)
	var plain: PackedVector3Array = bp.call(Vector3.ZERO, Vector3.ZERO, 0.65)
	if plain.size() != 12:
		t.assert_true(false, "bend_points must return a 12-point polyline")
		return
	# h == 0 -> EXACTLY the droop-only polyline: fish straight downrange along
	# the butt direction, straight downrange of a neutral butt, and hanging
	# vertically below the rod (zero horizontal lateral component).
	var edge: PackedVector3Array = bp.call(Vector3.ZERO, Vector3(0.0, 0.0, -2.0), 0.65)
	var vert: PackedVector3Array = bp.call(Vector3.ZERO, Vector3(0.0, -2.0, 0.0), 0.65)
	var edge_lean: PackedVector3Array = bp.call(butt, butt * 2.0, 0.65)
	var plain_lean: PackedVector3Array = bp.call(butt, Vector3.ZERO, 0.65)
	t.assert_true(edge == plain and vert == plain and edge_lean == plain_lean,
		"a fish with zero lateral offset from the butt line (edge-on / vertical) must bend with droop only -- polyline identical to no-fish (max dev edge %.5f vert %.5f lean %.5f m; printed as ROD_LINE_R3)" % [
			_plain_dev(edge, plain), _plain_dev(vert, plain), _plain_dev(edge_lean, plain)])
	# Share grows monotonically with |h| and saturates at rod.lateral_full_m.
	var lat05: float = bp.call(Vector3.ZERO, Vector3(0.5, 0.0, 0.0), 0.65)[11].x
	var lat10: float = bp.call(Vector3.ZERO, Vector3(1.0, 0.0, 0.0), 0.65)[11].x
	var lat15: float = bp.call(Vector3.ZERO, Vector3(1.5, 0.0, 0.0), 0.65)[11].x
	var lat30: float = bp.call(Vector3.ZERO, Vector3(3.0, 0.0, 0.0), 0.65)[11].x
	var lat05n: float = bp.call(Vector3.ZERO, Vector3(-0.5, 0.0, 0.0), 0.65)[11].x
	print("ROD_LINE_R3 lateral law: tip.x h=0.5 -> %.3f, 1.0 -> %.3f, 1.5 -> %.3f, 3.0 -> %.3f, -0.5 -> %.3f" % [lat05, lat10, lat15, lat30, lat05n])
	t.assert_true(lat05 > 0.02 and lat10 > lat05 and lat15 > lat10,
		"the fish bend must grow monotonically with the lateral offset up to lateral_full_m (tip.x: 0.5 -> %.3f, 1.0 -> %.3f, 1.5 -> %.3f; printed as ROD_LINE_R3)" % [lat05, lat10, lat15])
	t.assert_near(lat30, lat15, 1e-6,
		"the fish share must saturate at rod.lateral_full_m = 1.5 (tip.x h=1.5 %.4f vs h=3.0 %.4f; printed as ROD_LINE_R3)" % [lat15, lat30])
	t.assert_true(lat05n < -0.02,
		"a camera-LEFT fish (negative lateral offset) must bend the rod camera-left, mirrored (tip.x %.3f; printed as ROD_LINE_R3)" % lat05n)
	# Tension scales the TOTAL bend, not the share: same h, higher load -> more.
	var lat_lo: float = bp.call(Vector3.ZERO, Vector3(1.0, 0.0, 0.0), 0.3)[11].x
	t.assert_true(lat10 > lat_lo,
		"tension (load) must scale the total fish bend at the same lateral offset (load 0.3 -> %.3f vs 0.65 -> %.3f; printed as ROD_LINE_R3)" % [lat_lo, lat10])


func _plain_dev(a: PackedVector3Array, b: PackedVector3Array) -> float:
	var d := 0.0
	for i in mini(a.size(), b.size()):
		d = maxf(d, (a[i] - b[i]).length())
	return d
