extends RefCounted

# Idle DOF band (Topher, 2026-12-11): while the angler is just standing
# (Fishing state IDLE: not AIMING/DRIFTING/RISING/FIGHTING) the focus sits on
# the angler and the far blur must reach far enough ahead to keep the pond or
# stream readable. New look.json key dof_idle_band_far_m: while IDLE, the far
# edge = camera distance to the angler + dof_idle_band_far_m (the near edge
# keeps the active mode's formula). While DRIFTING the idle band must NOT
# apply: the far edge keeps the mode's formula with dof_band_far_m /
# dof_focus_band_m. These tests fail while the key is missing.

const IDLE_TOL := 0.3
const DRIFT_TOL := 0.3
const MIN_IDLE_BAND_M := 6.0

const SCENES: Dictionary = {
	"stream2": "res://game/scenes/stream2.tscn",
	"pond": "res://game/scenes/pond.tscn",
}


func _load_look() -> Dictionary:
	var f := FileAccess.open("res://data/look.json", FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


## The effective look of one area: data/look.json with that area's own
## "look" overrides merged on top (the scene instantiates with them applied).
func _look_for(area_id: String) -> Dictionary:
	var out := _load_look()
	var f := FileAccess.open("res://data/areas/%s.json" % area_id, FileAccess.READ)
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


func _make_area(t, area_id: String, label: String) -> Node3D:
	var path: String = str(SCENES.get(area_id, ""))
	var scene := load(path) as PackedScene
	t.assert_true(scene != null, "%s must load" % area_id)
	if scene == null:
		return null
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % area_id)
	if area == null:
		return null
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	return area


func _camera_attr(t, cam: Camera3D) -> CameraAttributesPractical:
	t.assert_true(cam != null, "area must contain a Camera3D node")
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


# Expected (far, near) band edges for the mode's fishing formula.
func _expected_band(mode: String, look: Dictionary, df: float, ds: float) -> Vector2:
	if mode == "split":
		var far_s := df + float(look.get("dof_band_far_m", 0.0))
		var near_s := maxf(0.5, minf(ds, df) - float(look.get("dof_band_near_m", 0.0)))
		return Vector2(far_s, near_s)
	var c := maxf(0.5, df - float(look.get("dof_focus_offset_m", 0.0)))
	var far_o := c + float(look.get("dof_focus_band_m", 0.0))
	var near_o := maxf(0.5, c - float(look.get("dof_focus_band_m", 0.0)))
	return Vector2(far_o, near_o)


# One IDLE check for one area: fresh instance, state IDLE, one manual
# _process tick; the far edge must sit dof_idle_band_far_m beyond the angler
# in BOTH modes, the near edge keeps the mode's formula.
func _check_idle_band(t, area_id: String, look: Dictionary, mode: String) -> void:
	var g := _game()
	var f := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.set_meta("dof_focus_mode", mode)
	g.load_area(area_id)
	f.reset()
	var area := _make_area(t, area_id, "idle-%s-%s" % [area_id, mode])
	if area == null:
		g.remove_meta("dof_focus_mode")
		f.reset()
		return
	t.assert_eq(f.get_state(), "IDLE", "Fishing must be IDLE for the idle-band test")
	var cam := _find_camera(area)
	var attr := _camera_attr(t, cam)
	var angler := area.get("_angler") as Node3D
	if attr == null or cam == null or angler == null:
		f.reset()
		g.remove_meta("dof_focus_mode")
		area.free()
		return
	var idle_band := float(look.get("dof_idle_band_far_m", -1.0))
	area._process(0.016)
	var da := cam.global_position.distance_to(angler.global_position)
	var want_far := da + idle_band
	t.assert_near(attr.dof_blur_far_distance, want_far, IDLE_TOL,
		"while IDLE in %s mode, the far edge must be the angler distance + dof_idle_band_far_m" % mode)
	# The near edge keeps the active mode's formula (focus = angler while idle).
	var want := _expected_band(mode, look, da, da)
	t.assert_near(attr.dof_blur_near_distance, minf(want.y, want.x), IDLE_TOL,
		"while IDLE in %s mode, the near edge must keep the mode's formula" % mode)
	f.reset()
	g.remove_meta("dof_focus_mode")
	area.free()


func test_idle_key_in_look_json(t) -> void:
	var look := _load_look()
	t.assert_true(not look.is_empty(), "data/look.json must parse")
	t.assert_true(look.has("dof_idle_band_far_m"), "data/look.json must contain dof_idle_band_far_m")
	if look.has("dof_idle_band_far_m"):
		var band := float(look.get("dof_idle_band_far_m", -1.0))
		t.assert_true(band >= MIN_IDLE_BAND_M,
			"look.dof_idle_band_far_m must be >= %s so the water ahead stays sharp, got %s" % [str(MIN_IDLE_BAND_M), str(band)])


func test_idle_band_stream(t) -> void:
	var look := _load_look()
	t.assert_true(look.has("dof_idle_band_far_m"), "data/look.json must contain dof_idle_band_far_m")
	for mode in ["split", "offset"]:
		if not _mode_is_valid(t, mode):
			continue
		_check_idle_band(t, "stream2", _look_for("stream2"), mode)


func test_idle_band_pond(t) -> void:
	var look := _load_look()
	t.assert_true(look.has("dof_idle_band_far_m"), "data/look.json must contain dof_idle_band_far_m")
	for mode in ["split", "offset"]:
		if not _mode_is_valid(t, mode):
			continue
		_check_idle_band(t, "pond", _look_for("pond"), mode)


func test_drift_far_edge_ignores_idle_band(t) -> void:
	# While DRIFTING, the far edge must NOT use the idle band: it still matches
	# the split formula with dof_band_far_m (focus on the fly).
	var g := _game()
	var f := (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	var look := _look_for("stream2")
	t.assert_true(look.has("dof_idle_band_far_m"), "data/look.json must contain dof_idle_band_far_m")
	if not _mode_is_valid(t, "split"):
		return
	g.set_meta("dof_focus_mode", "split")
	var area := _make_area(t, "stream2", "drift-idle-check")
	if area == null:
		g.remove_meta("dof_focus_mode")
		f.reset()
		return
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
		return
	var cam := _find_camera(area)
	var attr := _camera_attr(t, cam)
	var angler := area.get("_angler") as Node3D
	area._process(0.016)
	if attr == null or cam == null or angler == null:
		f.natural_bites_enabled = true
		f.reset()
		g.remove_meta("dof_focus_mode")
		area.free()
		return
	var df := cam.global_position.distance_to(f.drift.fly_pos)
	var ds := cam.global_position.distance_to(angler.global_position)
	var want := _expected_band("split", look, df, ds)
	t.assert_near(attr.dof_blur_far_distance, want.x, DRIFT_TOL,
		"while DRIFTING, the far edge must keep the split formula with dof_band_far_m, not the idle band")
	var idle_far := da_plus_idle(look, cam, angler)
	t.assert_true(absf(attr.dof_blur_far_distance - idle_far) > DRIFT_TOL,
		"while DRIFTING, the far edge must not sit at the angler distance + dof_idle_band_far_m")
	f.natural_bites_enabled = true
	f.reset()
	g.remove_meta("dof_focus_mode")
	area.free()


func da_plus_idle(look: Dictionary, cam: Camera3D, angler: Node3D) -> float:
	return cam.global_position.distance_to(angler.global_position) + float(look.get("dof_idle_band_far_m", 0.0))
