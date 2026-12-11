extends RefCounted

# DOF focus band (docs/art/hd2d-look-target.md): the sharp band of the
# tilt-shift DOF must follow the fly while fishing. New API:
# area.update_dof_focus(focus_pos: Vector3) on the area script, and the keys
# dof_focus_band_m (half-width of the sharp band, metres) and dof_amount
# (heavy, >= 0.2) in data/look.json. These tests fail while the API and the
# keys are missing.

const FOCUS_TOL := 0.05
const DRIFT_TOL := 0.3


func _load_look() -> Dictionary:
	var f := FileAccess.open("res://data/look.json", FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


func _find_camera(node: Node) -> Camera3D:
	for c in node.get_children():
		if c is Camera3D:
			return c
		var found := _find_camera(c)
		if found != null:
			return found
	return null


func _make_area(t, label: String) -> Node3D:
	var scene := load("res://game/scenes/stream.tscn") as PackedScene
	t.assert_true(scene != null, "stream.tscn must load")
	if scene == null:
		return null
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "stream.tscn must instantiate")
	if area == null:
		return null
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	return area


func _camera_attr(t, cam: Camera3D) -> CameraAttributesPractical:
	t.assert_true(cam != null, "stream must contain a Camera3D node")
	if cam == null:
		return null
	var attr := cam.attributes
	t.assert_true(attr is CameraAttributesPractical, "Camera3D attributes must be CameraAttributesPractical for DOF")
	return attr as CameraAttributesPractical


# Focus on a point `dist` metres from the camera and check the DOF band
# brackets it: far edge at dist + band, near edge at max(0.5, dist - band).
func _check_focus(t, area: Node3D, attr: CameraAttributesPractical, cam: Camera3D, dist: float) -> void:
	var look := _load_look()
	t.assert_true(look.has("dof_focus_band_m"), "data/look.json must contain dof_focus_band_m")
	var band := float(look.get("dof_focus_band_m", 0.0))
	var p := cam.global_position + Vector3(0.0, 0.0, -dist)
	area.update_dof_focus(p)
	t.assert_near(attr.dof_blur_far_distance, dist + band, FOCUS_TOL,
		"dof_blur_far_distance must be distance to focus point plus the band half-width")
	t.assert_near(attr.dof_blur_near_distance, maxf(0.5, dist - band), FOCUS_TOL,
		"dof_blur_near_distance must be max(0.5, distance to focus point minus the band half-width)")


func test_dof_keys_in_look_json(t) -> void:
	var look := _load_look()
	t.assert_true(not look.is_empty(), "data/look.json must parse")
	t.assert_true(look.has("dof_focus_band_m"), "data/look.json must contain dof_focus_band_m")
	t.assert_true(look.has("dof_amount"), "data/look.json must contain dof_amount")


func test_dof_amount_is_heavy(t) -> void:
	var look := _load_look()
	if look.is_empty():
		return
	var amount := float(look.get("dof_amount", -1.0))
	t.assert_true(amount >= 0.2, "look.dof_amount must be >= 0.2 for the heavy tilt-shift look, got %s" % str(amount))


func test_update_dof_focus_at_10m(t) -> void:
	var area := _make_area(t, "10m")
	if area == null:
		return
	t.assert_true(area.has_method("update_dof_focus"), "the area script must implement update_dof_focus(focus_pos: Vector3)")
	var cam := _find_camera(area)
	var attr := _camera_attr(t, cam)
	if not area.has_method("update_dof_focus") or attr == null:
		area.free()
		return
	_check_focus(t, area, attr, cam, 10.0)
	area.free()


func test_update_dof_focus_at_16m(t) -> void:
	# The band moves with the focus point, not stuck at a fixed far distance.
	var area := _make_area(t, "16m")
	if area == null:
		return
	t.assert_true(area.has_method("update_dof_focus"), "the area script must implement update_dof_focus(focus_pos: Vector3)")
	var cam := _find_camera(area)
	var attr := _camera_attr(t, cam)
	if not area.has_method("update_dof_focus") or attr == null:
		area.free()
		return
	_check_focus(t, area, attr, cam, 16.0)
	area.free()


func test_drift_focuses_on_fly(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var g := root.get_node_or_null("Game")
	var f := root.get_node_or_null("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	var look := _load_look()
	t.assert_true(look.has("dof_focus_band_m"), "data/look.json must contain dof_focus_band_m")
	var area := _make_area(t, "drift")
	if area == null:
		return
	t.assert_true(area.has_method("update_dof_focus"), "the area script must implement update_dof_focus(focus_pos: Vector3)")
	if not area.has_method("update_dof_focus"):
		f.reset()
		area.free()
		return
	g.load_area("stream")
	f.reset()
	f.set_seed(4)
	f.natural_bites_enabled = false
	f.cast_to(Vector3(-4.8, -0.04, -2.0))
	for _i in range(80):
		if f.get_state() == "DRIFTING":
			break
		f.advance_time(0.05)
	t.assert_eq(f.get_state(), "DRIFTING", "fly must be DRIFTING for this test")
	if f.get_state() != "DRIFTING":
		f.natural_bites_enabled = true
		f.reset()
		area.free()
		return
	var cam := _find_camera(area)
	var attr := _camera_attr(t, cam)
	area._process(0.016)
	if attr == null or cam == null:
		f.natural_bites_enabled = true
		f.reset()
		area.free()
		return
	var band := float(look.get("dof_focus_band_m", 0.0))
	var dist := cam.global_position.distance_to(f.drift.fly_pos)
	t.assert_near(attr.dof_blur_far_distance, dist + band, DRIFT_TOL,
		"while DRIFTING, the DOF far edge must sit at camera distance to the fly plus the band half-width")
	f.natural_bites_enabled = true
	f.reset()
	area.free()