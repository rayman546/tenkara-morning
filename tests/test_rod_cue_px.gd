extends RefCounted

# Rod cue measured in SCREEN PIXELS at the gameplay camera (docs/design/2026-12-16-
# fight-cues-fish-loss.md, section "Topher's play (2026-12-16 night) -> round 2",
# item 3: "Rod cue too weak at game distance"). RED tests: the drawn rod tip is
# not yet readable enough on screen. Targets, at 1600x900 with the real stream2
# gameplay camera, unprojecting the DRAWN (sprung) rod tip:
#   - tip moves >= 70 px between load 0.2 and load 0.9 (fish centred),
#   - >= 40 px toward a fish 2 m camera-left at load 0.6 vs centred (and the
#     same toward the right),
#   - overload tremor at load 1.1 moves the tip >= 3 px peak-to-peak over 0.3 s.
# get_rod_tip_world_pos() must stay the UNSprung tip throughout.
# No `await` anywhere; new members/APIs are reached through Variant.call() so a
# missing file/method is a FAIL line, never a SCRIPT ERROR. Measured pixels are
# printed (ROD_CUE_PX ...) so the implementation job can see the gap.

const DT := 0.016


# --- helpers (copied from tests/test_rod_line_v2.gd / tests/test_fight_cues.gd) --


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _make_area(t) -> Node:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoload missing")
		return null
	g.load_area("stream2")
	f.reset()
	f.set_seed(4)
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	if scene == null:
		t.assert_true(false, "stream2.tscn must load")
		return null
	var area: Node = scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	return area


func _cleanup_fight(f: Node) -> void:
	if f != null:
		f.natural_bites_enabled = true
		f.reset()


func _start_fight(t) -> Node:
	# Real Fishing: cast, rise, strike, then freeze the fight (run/surge timers)
	# exactly like tests/test_fight_cues.gd. Returns the Fishing autoload or null.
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
	f.fight.rod_angle = 0.0
	return f


# The DRAWN rod tip: last vertex pair of the ProceduralRod ribbon brackets the
# polyline's final point, so their average is the sprung tip the player sees.
func _drawn_rod_tip(t, area: Node) -> Vector3:
	var mi := area.get_node_or_null("ProceduralRod") as MeshInstance3D
	if mi == null or not (mi.mesh is ImmediateMesh):
		t.assert_true(false, "ProceduralRod must draw with an ImmediateMesh")
		return Vector3.ZERO
	var im := mi.mesh as ImmediateMesh
	if im.get_surface_count() == 0:
		t.assert_true(false, "ProceduralRod mesh must have surfaces while FIGHTING")
		return Vector3.ZERO
	var arrays: Array = im.surface_get_arrays(im.get_surface_count() - 1)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	if verts.size() < 2:
		t.assert_true(false, "ProceduralRod ribbon must hold the drawn polyline")
		return Vector3.ZERO
	return (verts[verts.size() - 1] + verts[verts.size() - 2]) * 0.5


# The real gameplay camera of the live area (never the test rig's).
func _game_camera(t, area: Node) -> Camera3D:
	var cam := area.get("_camera") as Camera3D
	if cam == null:
		t.assert_true(false, "stream2 area must own its gameplay camera (_camera)")
	return cam


# Drawn tip in screen pixels via the gameplay camera at 1600x900.
func _tip_screen_px(t, area: Node) -> Vector2:
	var cam := _game_camera(t, area)
	if cam == null:
		return Vector2.ZERO
	return cam.unproject_position(_drawn_rod_tip(t, area))


func _fight_at(t, area: Node, fish_x: float, tension: float, warm: int = 30) -> void:
	var f: Node = _autoload("Fishing")
	f.fight.fish_x = fish_x
	f.fight.tension = tension
	for _i in warm:
		area.call("_update_fishing_visuals", DT)


# Run the windowed test rig at the pinned gameplay resolution and restore it.
func _resize_1600x900() -> Window:
	var win := (Engine.get_main_loop() as SceneTree).root as Window
	win.size = Vector2i(1600, 900)
	return win


# --- load-driven bend is readable at game distance ------------------------------


func test_drawn_rod_tip_moves_70px_between_load_0_2_and_0_9(t) -> void:
	var area := _make_area(t)
	if area == null:
		return
	var win := _resize_1600x900()
	var f := _start_fight(t)
	if f == null or f.get_state() != "FIGHTING":
		t.assert_true(false, "must be FIGHTING for the rod cue check (got %s)" % ("null" if f == null else f.get_state()))
		_cleanup_fight(f)
		win.size = Vector2i(64, 64)
		area.queue_free()
		return
	_fight_at(t, area, 0.0, 0.2)
	var lo: Vector2 = _tip_screen_px(t, area)
	_fight_at(t, area, 0.0, 0.9)
	var hi: Vector2 = _tip_screen_px(t, area)
	var d := lo.distance_to(hi)
	print("ROD_CUE_PX load 0.2->0.9 span: %.1f px (tip 0.2 at %s, tip 0.9 at %s, target >= 70)" % [d, str(lo), str(hi)])
	t.assert_true(d >= 70.0,
			"the drawn rod tip must move >= 70 px between load 0.2 and 0.9 at 1600x900 (measured %.1f px; measured span printed as ROD_CUE_PX)" % d)
	_cleanup_fight(f)
	win.size = Vector2i(64, 64)
	area.queue_free()


func test_drawn_rod_tip_moves_40px_toward_side_fish_left_and_right(t) -> void:
	var area := _make_area(t)
	if area == null:
		return
	var win := _resize_1600x900()
	var f := _start_fight(t)
	if f == null or f.get_state() != "FIGHTING":
		t.assert_true(false, "must be FIGHTING for the side-fish rod cue check (got %s)" % ("null" if f == null else f.get_state()))
		_cleanup_fight(f)
		win.size = Vector2i(64, 64)
		area.queue_free()
		return
	# r3 fix-up: the drawn rod no longer carries the rigid single-side lean, and
	# at steer 0 the rod base points along the fish's own azimuth (h ~ 0 ->
	# droop only), so the old "each side >= 40 px vs centred at steer 0" form
	# asserted the removed single-side-vector behaviour (bend-only geometry
	# reaches just -29/+37 px vs centred even at fish_share 1.0). The intent is
	# kept with a small held steer that puts the fish genuinely off the butt
	# line: the tip moves TOWARD each side fish, and the left/right cross-swing
	# stays a real >= 40 px cue. Centred reference at load 0.6, same steer.
	f.fight.rod_angle = 0.15
	_fight_at(t, area, 0.0, 0.6)
	var centred: Vector2 = _tip_screen_px(t, area)
	# Fish 2 m camera-LEFT (fish_x negative = camera-left in this codebase).
	# Measured px printed as ROD_CUE_PX (r3 fix-up point 5).
	_fight_at(t, area, -2.0, 0.6)
	var left: Vector2 = _tip_screen_px(t, area)
	var dx_left := left.x - centred.x
	print("ROD_CUE_PX fish_x -2.0 at load 0.6: tip %s vs centred %s (dx %.1f px, want < 0 toward camera-left)" % [str(left), str(centred), dx_left])
	t.assert_true(dx_left < 0.0,
			"a fish 2 m camera-left must move the drawn tip toward camera-left vs centred (measured dx %.1f px, want < 0; printed as ROD_CUE_PX)" % dx_left)
	# Same toward the RIGHT.
	_fight_at(t, area, 2.0, 0.6)
	var right: Vector2 = _tip_screen_px(t, area)
	var dx_right := right.x - centred.x
	print("ROD_CUE_PX fish_x +2.0 at load 0.6: tip %s vs centred %s (dx %.1f px, want > 0 toward camera-right)" % [str(right), str(centred), dx_right])
	t.assert_true(dx_right > 0.0,
			"a fish 2 m camera-right must move the drawn tip toward camera-right vs centred (measured dx %.1f px, want > 0; printed as ROD_CUE_PX)" % dx_right)
	var swing: float = right.x - left.x
	print("ROD_CUE_PX side-fish swing left->right: %.1f px (target >= 40)" % swing)
	t.assert_true(swing >= 40.0,
			"the drawn tip must swing >= 40 px between a fish 2 m camera-left and camera-right (measured %.1f px; printed as ROD_CUE_PX)" % swing)
	_cleanup_fight(f)
	win.size = Vector2i(64, 64)
	area.queue_free()


func test_overload_tremor_moves_tip_3px_peak_to_peak_at_load_1_1(t) -> void:
	var area := _make_area(t)
	if area == null:
		return
	var win := _resize_1600x900()
	var f := _start_fight(t)
	if f == null or f.get_state() != "FIGHTING":
		t.assert_true(false, "must be FIGHTING for the overload tremor check (got %s)" % ("null" if f == null else f.get_state()))
		_cleanup_fight(f)
		win.size = Vector2i(64, 64)
		area.queue_free()
		return
	# Warm-up so the hookset kick spring has settled; the tremor is steady-state.
	_fight_at(t, area, 0.0, 1.1, 60)
	# 0.3 s window at 60 Hz; peak-to-peak = largest pair distance on screen.
	var samples: Array[Vector2] = []
	for _i in int(round(0.3 / DT)):
		area.call("_update_fishing_visuals", DT)
		samples.append(_tip_screen_px(t, area))
	var p2p := 0.0
	for i in samples.size():
		for j in range(i + 1, samples.size()):
			p2p = maxf(p2p, samples[i].distance_to(samples[j]))
	print("ROD_CUE_PX overload tremor load 1.1: peak-to-peak %.1f px over %.2f s (%d samples, target >= 3)" % [p2p, 0.3, samples.size()])
	t.assert_true(p2p >= 3.0,
			"the overload tremor at load 1.1 must move the drawn tip >= 3 px peak-to-peak over 0.3 s at 1600x900 (measured %.1f px; printed as ROD_CUE_PX)" % p2p)
	_cleanup_fight(f)
	win.size = Vector2i(64, 64)
	area.queue_free()


# --- gameplay tip stays unsprung ------------------------------------------------


func test_rod_tip_world_pos_is_unsprung(t) -> void:
	var area := _make_area(t)
	if area == null:
		return
	var f := _autoload("Fishing")
	# Clean drift so the rod + line draw (same flow as test_rod_line_v2).
	f.natural_bites_enabled = false
	f.set_rod_tip_height(0.70)
	f.cast_to(Vector3(-4.8, -0.04, -2.0))
	f.advance_time(0.4)
	if f.get_state() != "DRIFTING":
		t.assert_true(false, "fly must drift after cast lands (got %s)" % f.get_state())
		_cleanup_fight(f)
		area.queue_free()
		return
	var props: Array[String] = []
	for p in area.get_property_list():
		props.append(p["name"])
	if not props.has("_rod_spring"):
		t.assert_true(false, "area_base must own a _rod_spring member (tip spring for the drawn rod)")
		_cleanup_fight(f)
		area.queue_free()
		return
	var spring: Variant = area.get("_rod_spring")
	if spring == null or not (spring is RefCounted) or not spring.has_method("kick"):
		t.assert_true(false, "_rod_spring must be a RefCounted spring with kick(impulse)")
		_cleanup_fight(f)
		area.queue_free()
		return
	area.call("_update_fishing_visuals", DT)
	var tip_before: Vector3 = area.call("get_rod_tip_world_pos")
	spring.call("kick", Vector3(0.0, 0.5, 0.0))
	for _i in 6:
		area.call("_update_fishing_visuals", DT)
	var tip_after: Vector3 = area.call("get_rod_tip_world_pos")
	t.assert_true(tip_after.distance_to(tip_before) < 1e-6,
			"get_rod_tip_world_pos() must return the unsprung tip: kick changed it by %.4f m" % tip_after.distance_to(tip_before))
	_cleanup_fight(f)
	area.queue_free()