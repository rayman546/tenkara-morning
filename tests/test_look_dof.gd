extends RefCounted

# DOF focus modes (docs/archive/art/hd2d-look-target.md): the sharp band of the
# tilt-shift DOF must follow the fly while fishing, with two switchable
# designs. New API: area.update_dof_focus(focus_pos: Vector3, near_subject_pos: Vector3)
# on the area script. Mode = Game.get_meta("dof_focus_mode") if Game has that
# meta, else look.json dof_focus_mode. Keys in data/look.json: dof_focus_mode
# ("split" or "offset"), dof_band_near_m, dof_band_far_m, dof_focus_band_m,
# dof_focus_offset_m, dof_amount (heavy, >= 0.2). These tests fail while the
# API and the keys are missing.
#
#   split:  far = df + dof_band_far_m
#           near = max(0.5, min(ds, df) - dof_band_near_m)
#   offset: c = max(0.5, df - dof_focus_offset_m)
#           far = c + dof_focus_band_m
#           near = max(0.5, c - dof_focus_band_m)
# (df = camera distance to focus_pos, ds = camera distance to near_subject_pos;
# far/near = camera.attributes.dof_blur_far_distance / dof_blur_near_distance.)

const FOCUS_TOL := 0.05
const DRIFT_TOL := 0.3

const REQUIRED_KEYS: Array[String] = [
	"dof_focus_mode",
	"dof_band_near_m",
	"dof_band_far_m",
	"dof_focus_band_m",
	"dof_focus_offset_m",
	"dof_amount",
]


func _load_look() -> Dictionary:
	var f := FileAccess.open("res://data/look.json", FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return _merge_area_look(parsed as Dictionary)
	return {}


## The effective look of the scene under test: data/look.json with the
## stream2 area's own "look" overrides merged on top (the scene instantiates
## with those overrides applied).
func _merge_area_look(look: Dictionary) -> Dictionary:
	var out := look.duplicate(true)
	var f := FileAccess.open("res://data/areas/stream2.json", FileAccess.READ)
	if f != null:
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if parsed is Dictionary:
			var area_look: Variant = (parsed as Dictionary).get("look", {})
			if area_look is Dictionary:
				for k in (area_look as Dictionary).keys():
					out[str(k)] = (area_look as Dictionary)[k]
	return out


func _find_camera(node: Node) -> Camera3D:
	for c in node.get_children():
		if c is Camera3D:
			return c
		var found := _find_camera(c)
		if found != null:
			return found
	return null


func _make_area(t, label: String) -> Node3D:
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "stream2.tscn must load")
	if scene == null:
		return null
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "stream2.tscn must instantiate")
	if area == null:
		return null
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	return area


func _camera_attr(t, cam: Camera3D) -> CameraAttributesPractical:
	t.assert_true(cam != null, "stream2 must contain a Camera3D node")
	if cam == null:
		return null
	var attr := cam.attributes
	t.assert_true(attr is CameraAttributesPractical, "Camera3D attributes must be CameraAttributesPractical for DOF")
	return attr as CameraAttributesPractical


func _game() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Game")


# Mode the area code must use: Game meta wins over look.json.
func _active_mode(t, look: Dictionary) -> String:
	var g := _game()
	if g != null and g.has_meta("dof_focus_mode"):
		return str(g.get_meta("dof_focus_mode"))
	return str(look.get("dof_focus_mode", ""))


func _mode_is_valid(t, mode: String) -> bool:
	var ok := mode == "split" or mode == "offset"
	t.assert_true(ok, "dof_focus_mode must be \"split\" or \"offset\", got <%s>" % mode)
	return ok


# Expected (far, near) band edges for the mode's formula.
func _expected_band(mode: String, look: Dictionary, df: float, ds: float) -> Vector2:
	if mode == "split":
		var far_s := df + float(look.get("dof_band_far_m", 0.0))
		var near_s := maxf(0.5, minf(ds, df) - float(look.get("dof_band_near_m", 0.0)))
		return Vector2(far_s, near_s)
	var c := maxf(0.5, df - float(look.get("dof_focus_offset_m", 0.0)))
	var far_o := c + float(look.get("dof_focus_band_m", 0.0))
	var near_o := maxf(0.5, c - float(look.get("dof_focus_band_m", 0.0)))
	return Vector2(far_o, near_o)


# One fresh-instance check: focus `focus_dist` and the near subject `subject_dist`
# metres straight ahead of the camera, then check far and near against the formula.
func _check_focus_at(t, look: Dictionary, focus_dist: float, subject_dist: float) -> void:
	var mode := _active_mode(t, look)
	if not _mode_is_valid(t, mode):
		return
	var area := _make_area(t, "%.0fm" % focus_dist)
	if area == null:
		return
	t.assert_true(area.has_method("update_dof_focus"),
		"the area script must implement update_dof_focus(focus_pos: Vector3, near_subject_pos: Vector3)")
	var cam := _find_camera(area)
	var attr := _camera_attr(t, cam)
	if not area.has_method("update_dof_focus") or attr == null or cam == null:
		area.free()
		return
	var focus_pos := cam.global_position + Vector3(0.0, 0.0, -focus_dist)
	var subject_pos := cam.global_position + Vector3(0.0, 0.0, -subject_dist)
	# The first call after the area enters the tree applies exactly, no smoothing.
	area.update_dof_focus(focus_pos, subject_pos)
	var df := cam.global_position.distance_to(focus_pos)
	var ds := cam.global_position.distance_to(subject_pos)
	var want := _expected_band(mode, look, df, ds)
	t.assert_near(attr.dof_blur_far_distance, want.x, FOCUS_TOL,
		"dof_blur_far_distance must follow the %s formula for focus at %.0fm" % [mode, focus_dist])
	t.assert_near(attr.dof_blur_near_distance, want.y, FOCUS_TOL,
		"dof_blur_near_distance must follow the %s formula for a subject at %.0fm" % [mode, subject_dist])
	area.free()


func test_dof_keys_in_look_json(t) -> void:
	var look := _load_look()
	t.assert_true(not look.is_empty(), "data/look.json must parse")
	for key in REQUIRED_KEYS:
		t.assert_true(look.has(key), "data/look.json must contain %s" % key)
	if look.has("dof_focus_mode"):
		_mode_is_valid(t, str(look.get("dof_focus_mode", "")))


func test_dof_amount_is_heavy(t) -> void:
	var look := _load_look()
	if look.is_empty():
		return
	var amount := float(look.get("dof_amount", -1.0))
	t.assert_true(amount >= 0.2, "look.dof_amount must be >= 0.2 for the heavy tilt-shift look, got %s" % str(amount))


func test_update_dof_focus_split_modes(t) -> void:
	# Split mode: focus 10 m and 16 m straight ahead, near subject 6 m ahead.
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var look := _load_look()
	t.assert_true(look.has("dof_focus_mode"), "data/look.json must contain dof_focus_mode")
	g.set_meta("dof_focus_mode", "split")
	_check_focus_at(t, look, 10.0, 6.0)
	_check_focus_at(t, look, 16.0, 6.0)
	g.remove_meta("dof_focus_mode")


func test_update_dof_focus_offset_modes(t) -> void:
	# Offset mode: focus 10 m and 16 m straight ahead, near subject 6 m ahead.
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var look := _load_look()
	t.assert_true(look.has("dof_focus_mode"), "data/look.json must contain dof_focus_mode")
	g.set_meta("dof_focus_mode", "offset")
	_check_focus_at(t, look, 10.0, 6.0)
	_check_focus_at(t, look, 16.0, 6.0)
	g.remove_meta("dof_focus_mode")


func test_drift_focuses_on_fly(t) -> void:
	# While DRIFTING, the far edge must follow the fly; the near subject is the angler.
	var g := _game()
	var f := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	var look := _load_look()
	for key in ["dof_focus_mode", "dof_band_near_m", "dof_band_far_m", "dof_focus_band_m", "dof_focus_offset_m"]:
		t.assert_true(look.has(key), "data/look.json must contain %s" % key)
	for mode in ["split", "offset"]:
		if not _mode_is_valid(t, mode):
			continue
		g.set_meta("dof_focus_mode", mode)
		var area := _make_area(t, "drift-%s" % mode)
		if area == null:
			g.remove_meta("dof_focus_mode")
			continue
		t.assert_true(area.has_method("update_dof_focus"),
			"the area script must implement update_dof_focus(focus_pos: Vector3, near_subject_pos: Vector3)")
		if not area.has_method("update_dof_focus"):
			f.reset()
			g.remove_meta("dof_focus_mode")
			area.free()
			continue
		g.load_area("stream2")
		f.reset()
		f.set_seed(4)
		f.natural_bites_enabled = false
		f.cast_to(Vector3(-3.4, 0.27, -1.0))
		for _i in range(80):
			if f.get_state() == "DRIFTING":
				break
			f.advance_time(0.05)
		t.assert_eq(f.get_state(), "DRIFTING", "fly must be DRIFTING for this test")
		if f.get_state() != "DRIFTING":
			f.natural_bites_enabled = true
			f.reset()
			g.remove_meta("dof_focus_mode")
			area.free()
			continue
		var cam := _find_camera(area)
		var attr := _camera_attr(t, cam)
		area._process(0.016)
		if attr == null or cam == null or area.get("_angler") == null:
			f.natural_bites_enabled = true
			f.reset()
			g.remove_meta("dof_focus_mode")
			area.free()
			continue
		var angler := area.get("_angler") as Node3D
		var df := cam.global_position.distance_to(f.drift.fly_pos)
		var ds := cam.global_position.distance_to(angler.global_position)
		var want := _expected_band(mode, look, df, ds)
		t.assert_near(attr.dof_blur_far_distance, want.x, DRIFT_TOL,
			"while DRIFTING in %s mode, the DOF far edge must follow the fly by the mode's formula" % mode)
		f.natural_bites_enabled = true
		f.reset()
		g.remove_meta("dof_focus_mode")
		area.free()
