extends RefCounted
# Failing tests for the mouse fight-steering fix/A-B (DESIGN.md "Fight"):
#   1. data/tuning.json gains fight_mouse_steer_mode ("relative" default,
#      "screen" allowed) + fight_mouse_sensitivity_px_per_full (default 220).
#   2. AreaBase gains pure helpers: fight_mouse_screen_angle(mouse_x, w) and
#      fight_mouse_relative_step(current, dx, sens).
#   3. The real fight input path (_process_aim_and_cast / _input /
#      _on_fishing_state_changed) steers Fishing.rod_angle_input from the mouse
#      in both modes; relative mode has NO wind-up (reverse responds at once),
#      a fresh FIGHTING resets the accumulator, keyboard aim keeps precedence.
# Everything is reached dynamically (has_method / .get / .call / `in`) so the
# script loads and fails as FAIL lines while the helpers/modes do not exist —
# never a parse/SCRIPT ERROR. The runner is synchronous: NO await anywhere.

const SCENE_PATH := "res://game/scenes/stream2.tscn"
const TUNING_PATH := "res://data/tuning.json"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	var r := _root()
	return r.get_node_or_null("Game")


func _fishing() -> Node:
	var r := _root()
	return r.get_node_or_null("Fishing")


func _viewport_w(t) -> float:
	var vp := _root().get_viewport()
	var w := vp.get_visible_rect().size.x if vp != null else 0.0
	if w <= 0.0:
		w = float(ProjectSettings.get_setting("display/window/size/viewport_width", 1280))
	t.assert_true(w > 0.0, "viewport width must be > 0")
	return w


# Resolve a pure helper on AreaBase: instance first, then the script class
# (works whether it is implemented as an instance or a static method). Returns
# null (after one FAIL) when the helper does not exist yet.
func _helper(t, name: String) -> Object:
	var script := load("res://game/scripts/area_base.gd") as Script
	if script != null:
		var probe: Node = script.new()
		if probe.has_method(name):
			return probe
		if script.has_method(name):
			return script
	t.assert_true(false, "AreaBase must provide helper method '%s'" % name)
	return null


func _call2(t, obj: Object, name: String, a: float, b: float) -> float:
	if obj == null:
		return NAN
	return float(obj.call(name, a, b))


func _call3(t, obj: Object, name: String, a: float, b: float, c: float) -> float:
	if obj == null:
		return NAN
	return float(obj.call(name, a, b, c))


func _set_if_prop(t, obj: Object, prop: String, value: Variant) -> void:
	if prop in obj:
		obj.set(prop, value)
	else:
		t.assert_true(false, "AreaBase must have property '%s'" % prop)


func _hook_a_fish(t, f: Node) -> void:
	f.set_seed(1)
	f.reset()
	f.cast_to(Vector3(0.0, -0.04, -2.7))
	for _i in 40:
		var st: String = f.get_state()
		if st == "DRIFTING" or st == "RISING":
			break
		f.advance_time(0.1)
	t.assert_eq(f.get_state(), "DRIFTING", "fly must reach DRIFTING before trigger_rise")
	if f.get_state() != "DRIFTING":
		return
	f.trigger_rise("fish_iwana_t1", true)
	t.assert_true(f.strike(), "strike() must hook the risen fish")
	t.assert_eq(f.get_state(), "FIGHTING", "hooked fish must put Fishing in FIGHTING")


func test_tuning_fight_mouse_steer_config(t) -> void:
	var cfg: Variant = DataLoader.load_json(TUNING_PATH)
	t.assert_true(cfg is Dictionary, "%s must load as a JSON object" % TUNING_PATH)
	if not (cfg is Dictionary):
		return
	t.assert_true(cfg.has("fight_mouse_steer_mode"),
		"%s must define 'fight_mouse_steer_mode'" % TUNING_PATH)
	t.assert_true(cfg.has("fight_mouse_sensitivity_px_per_full"),
		"%s must define 'fight_mouse_sensitivity_px_per_full'" % TUNING_PATH)
	var mode: String = str(cfg.get("fight_mouse_steer_mode", "relative"))
	t.assert_true(mode == "relative" or mode == "screen",
		"fight_mouse_steer_mode must be 'relative' or 'screen' (got '%s')" % mode)
	t.assert_eq(cfg.get("fight_mouse_steer_mode", "relative"), "relative",
		"fight_mouse_steer_mode default must be 'relative'")
	var sens: float = float(cfg.get("fight_mouse_sensitivity_px_per_full", 220.0))
	t.assert_true(sens > 0.0, "fight_mouse_sensitivity_px_per_full must be > 0 (got %s)" % str(sens))
	t.assert_near(sens, 220.0, 0.001, "fight_mouse_sensitivity_px_per_full default must be 220.0")


func test_fight_mouse_screen_angle_helper(t) -> void:
	var obj := _helper(t, "fight_mouse_screen_angle")
	if obj == null:
		return
	var w := 1280.0
	t.assert_near(_call2(t, obj, "fight_mouse_screen_angle", w * 0.5, w), 0.0, 0.01, "center (w/2) must map to 0")
	t.assert_near(_call2(t, obj, "fight_mouse_screen_angle", w * 0.75, w), 0.5, 0.01, "3/4 w must map to +0.5")
	t.assert_near(_call2(t, obj, "fight_mouse_screen_angle", w * 0.875, w), 0.75, 0.01, "7/8 w must map to +0.75")
	t.assert_near(_call2(t, obj, "fight_mouse_screen_angle", w, w), 1.0, 0.01, "right edge must map to +1")
	t.assert_near(_call2(t, obj, "fight_mouse_screen_angle", 0.0, w), -1.0, 0.01, "left edge must map to -1")
	t.assert_near(_call2(t, obj, "fight_mouse_screen_angle", w * 0.25, w), -0.5, 0.01, "1/4 w must map to -0.5")
	t.assert_near(_call2(t, obj, "fight_mouse_screen_angle", -300.0, w), -1.0, 0.01, "left of 0 must clamp to -1")
	t.assert_near(_call2(t, obj, "fight_mouse_screen_angle", w + 300.0, w), 1.0, 0.01, "right of w must clamp to +1")
	# Strictly monotonic across the viewport (no dead zones, no angler argument).
	var prev := _call2(t, obj, "fight_mouse_screen_angle", 0.0, w)
	var monotonic := true
	var i := 1
	while i <= 32:
		var v := _call2(t, obj, "fight_mouse_screen_angle", w * float(i) / 32.0, w)
		if not v > prev:
			monotonic = false
		prev = v
		i += 1
	t.assert_true(monotonic, "fight_mouse_screen_angle must be strictly increasing across [0, w]")


func test_fight_mouse_relative_step_helper(t) -> void:
	var obj := _helper(t, "fight_mouse_relative_step")
	if obj == null:
		return
	t.assert_near(_call3(t, obj, "fight_mouse_relative_step", 0.0, 110.0, 220.0), 0.5, 0.01, "(0, 110, 220) -> 0.5")
	t.assert_near(_call3(t, obj, "fight_mouse_relative_step", 0.0, 55.0, 220.0), 0.25, 0.01, "(0, 55, 220) -> 0.25")
	t.assert_near(_call3(t, obj, "fight_mouse_relative_step", 0.9, 100.0, 220.0), 1.0, 0.01, "(0.9, 100, 220) clamps to 1.0")
	# Reverse at the edge responds immediately: no wind-up/sliding of the excess.
	t.assert_near(_call3(t, obj, "fight_mouse_relative_step", 1.0, -55.0, 220.0), 0.75, 0.01,
		"(1.0, -55, 220) -> 0.75 immediately, no wind-up from excess past the edge")
	t.assert_near(_call3(t, obj, "fight_mouse_relative_step", -1.0, 55.0, 220.0), -0.75, 0.01,
		"(-1.0, 55, 220) -> -0.75 immediately")
	t.assert_near(_call3(t, obj, "fight_mouse_relative_step", 0.3, 0.0, 220.0), 0.3, 0.01, "zero delta must hold 0.3")
	# Bad sensitivity must not divide by zero / produce NaN.
	var bad0: float = _call3(t, obj, "fight_mouse_relative_step", 0.0, 110.0, 0.0)
	t.assert_true(is_finite(bad0) and absf(bad0) <= 1.0,
		"sensitivity 0 must fall back safely (got %s)" % str(bad0))
	var badneg: float = _call3(t, obj, "fight_mouse_relative_step", 0.0, 110.0, -50.0)
	t.assert_true(is_finite(badneg) and absf(badneg) <= 1.0,
		"negative sensitivity must fall back safely (got %s)" % str(badneg))


func test_fight_mouse_screen_mode_input_path(t) -> void:
	var g := _game()
	var f := _fishing()
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoloads must exist")
		return
	var prev_mode: String = str(g.tuning.get("fight_mouse_steer_mode", "relative"))
	var scene := load(SCENE_PATH) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % SCENE_PATH)
		return
	var area := scene.instantiate() as Node3D
	if area == null:
		t.assert_true(false, "%s must instantiate" % SCENE_PATH)
		return
	g.load_area("stream2")
	_root().add_child(area)
	_hook_a_fish(t, f)
	if f.get_state() != "FIGHTING":
		f.rod_angle_input = 0.0
		f.reset()
		_root().remove_child(area)
		area.free()
		return
	var vp_w := _viewport_w(t)
	g.tuning["fight_mouse_steer_mode"] = "screen"
	_set_if_prop(t, area, "_last_device", "mouse")
	var cases := [
		[vp_w * 0.75, 0.5],
		[vp_w * 0.5, 0.0],
		[vp_w, 1.0],
	]
	for c in cases:
		var mx: float = c[0]
		var want: float = c[1]
		_set_if_prop(t, area, "_mouse_screen_pos", Vector2(mx, 360.0))
		f.rod_angle_input = 0.0
		area.call("_process_aim_and_cast", 0.016)
		t.assert_near(f.rod_angle_input, want, 0.03,
			"screen mode: mouse x %.1f (want %.2f) must steer rod to ~%.2f (got %.3f)" % [mx, want, want, f.rod_angle_input])
	# Restore before the relative-mode test (separate method, its own cleanup).
	g.tuning["fight_mouse_steer_mode"] = prev_mode
	f.rod_angle_input = 0.0
	f.reset()
	_root().remove_child(area)
	area.free()


func test_fight_mouse_relative_mode_input_path(t) -> void:
	var g := _game()
	var f := _fishing()
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoloads must exist")
		return
	var prev_mode: String = str(g.tuning.get("fight_mouse_steer_mode", "relative"))
	var scene := load(SCENE_PATH) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % SCENE_PATH)
		return
	var area := scene.instantiate() as Node3D
	if area == null:
		t.assert_true(false, "%s must instantiate" % SCENE_PATH)
		return
	g.load_area("stream2")
	_root().add_child(area)
	_hook_a_fish(t, f)
	if f.get_state() != "FIGHTING":
		f.rod_angle_input = 0.0
		f.reset()
		_root().remove_child(area)
		area.free()
		return
	var vp_w := _viewport_w(t)
	g.tuning["fight_mouse_steer_mode"] = "relative"
	_set_if_prop(t, area, "_fight_mouse_rod", 0.0)
	_set_if_prop(t, area, "_last_device", "mouse")
	_set_if_prop(t, area, "_mouse_screen_pos", Vector2(vp_w * 0.5, 360.0))
	f.rod_angle_input = 0.0

	var _motion := func(rx: float) -> void:
		var ev := InputEventMouseMotion.new()
		ev.relative = Vector2(rx, 0.0)
		ev.position = Vector2(vp_w * 0.5, 360.0)
		area.call("_input", ev)
		area.call("_process_aim_and_cast", 0.016)

	_motion.call(110.0)
	t.assert_near(f.rod_angle_input, 0.5, 0.03,
		"relative mode: +110 px must steer rod to ~0.5 (got %.3f)" % f.rod_angle_input)
	t.assert_eq(area.get("_last_device"), "mouse", "_last_device must be 'mouse' after a mouse motion")
	_motion.call(200.0)
	t.assert_near(f.rod_angle_input, 1.0, 0.01, "relative mode: +200 px more must clamp rod to 1.0 (got %.3f)" % f.rod_angle_input)
	_motion.call(-55.0)
	t.assert_near(f.rod_angle_input, 0.75, 0.03,
		"relative mode: -55 px from the 1.0 clamp must land at ~0.75 immediately (got %.3f)" % f.rod_angle_input)

	# Entering a fresh FIGHTING resets the relative accumulator to 0.
	area.call("_on_fishing_state_changed", "FIGHTING")
	f.rod_angle_input = -9.0  # stale value; _process_aim_and_cast must not leave it set
	area.call("_process_aim_and_cast", 0.016)
	t.assert_near(f.rod_angle_input, 0.0, 0.01,
		"a new FIGHTING must reset the relative rod accumulator (got %.3f)" % f.rod_angle_input)

	# Leaving the fight must not leave capture errors; headless capture is a
	# no-op, so mouse_mode must stay VISIBLE (no crash either way).
	area.call("_on_fishing_state_changed", "IDLE")
	t.assert_true(Input.mouse_mode != Input.MOUSE_MODE_CAPTURED,
		"leaving FIGHTING must not leave the mouse captured (mouse_mode=%s)" % str(Input.mouse_mode))

	# Keyboard precedence: aim_right steers the rod even in relative mode.
	Input.action_press("aim_right")
	f.rod_angle_input = 0.0
	area.call("_process_aim_and_cast", 0.016)
	Input.action_release("aim_right")
	t.assert_near(f.rod_angle_input, 1.0, 0.01,
		"aim_right must steer rod to +1 even in relative mode (got %.3f)" % f.rod_angle_input)

	g.tuning["fight_mouse_steer_mode"] = prev_mode
	f.rod_angle_input = 0.0
	f.reset()
	_root().remove_child(area)
	area.free()