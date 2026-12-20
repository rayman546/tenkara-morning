extends RefCounted

# DOF retune (docs/design/2026-12-19-dof-tune.md): the far blur was "insane"
# (dof_amount 0.7, area dof_band_far_m 5.0, dof_far_transition 4.0), melting
# the far bank and hillside behind Circumference Pond. The data fix caps the
# blur ceiling and widens the far band/transition. These tests are RED until:
#   - data/look.json: 0.2 <= dof_amount <= 0.30 and dof_far_transition >= 6.0
#   - circumference_pond/stream2/town area json: look.dof_band_far_m >= 8.0
#     and look.dof_far_transition >= 8.0
#   - live Camera3D attributes: dof_blur_amount <= 0.30 and
#     dof_blur_far_transition >= 8.0
# Game/SceneLook state is snapshotted before each area check and restored
# after, and every instantiated area scene is freed.


const AREA_IDS: Array[String] = ["circumference_pond", "stream2", "town"]


func _base_look() -> Dictionary:
	var f := FileAccess.open("res://data/look.json", FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _area_look(area_id: String) -> Dictionary:
	var f := FileAccess.open("res://data/areas/%s.json" % area_id, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return {}
	var look: Variant = (parsed as Dictionary).get("look", {})
	return look as Dictionary if look is Dictionary else {}


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


func _find_camera(node: Node) -> Camera3D:
	for c in node.get_children():
		if c is Camera3D:
			return c
		var found := _find_camera(c)
		if found != null:
			return found
	return null


func _restore_game_state(g: Node, prev_id: String, prev_data: Dictionary, prev_area_look: Dictionary) -> void:
	g.set("current_area_id", prev_id)
	g.set("current_area_data", prev_data)
	SceneLook.set_area_look(prev_area_look)


func _check_area_dof(t, area_id: String) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	# Snapshot for clean restore: Game's area state and SceneLook's overrides.
	var prev_id: String = g.get("current_area_id")
	var prev_data: Dictionary = g.get("current_area_data")
	var prev_area_look: Dictionary = SceneLook._area_look.duplicate(true)

	# 1. The area json's own look overrides.
	var look := _area_look(area_id)
	t.assert_true(not look.is_empty(), "data/areas/%s.json must carry a look dict" % area_id)
	t.assert_true(
		float(look.get("dof_band_far_m", -1.0)) >= 8.0,
		"%s look.dof_band_far_m must be >= 8.0 (wider far sharp band), got %s" % [area_id, str(look.get("dof_band_far_m", null))]
	)
	t.assert_true(
		float(look.get("dof_far_transition", -1.0)) >= 8.0,
		"%s look.dof_far_transition must be >= 8.0 (wider far transition), got %s" % [area_id, str(look.get("dof_far_transition", null))]
	)

	# 2. The live camera attributes with the area loaded (its overrides applied).
	g.load_area(area_id)
	var scene := load("res://game/scenes/%s.tscn" % area_id) as PackedScene
	t.assert_true(scene != null, "game/scenes/%s.tscn must load" % area_id)
	if scene != null:
		var area := scene.instantiate() as Node3D
		t.assert_true(area != null, "%s.tscn must instantiate" % area_id)
		if area != null:
			(Engine.get_main_loop() as SceneTree).root.add_child(area)
			var cam := _find_camera(area)
			var attr := cam.attributes if cam != null else null
			t.assert_true(cam != null, "%s must contain a Camera3D node" % area_id)
			t.assert_true(
				attr is CameraAttributesPractical,
				"%s Camera3D attributes must be CameraAttributesPractical for DOF" % area_id
			)
			if attr is CameraAttributesPractical:
				var practical := attr as CameraAttributesPractical
				t.assert_true(
					practical.dof_blur_amount <= 0.30,
					"%s dof_blur_amount must be <= 0.30 (softer blur ceiling), got %s" % [area_id, str(practical.dof_blur_amount)]
				)
				t.assert_true(
					practical.dof_blur_far_transition >= 8.0,
					"%s dof_blur_far_transition must be >= 8.0 (wider far transition), got %s" % [area_id, str(practical.dof_blur_far_transition)]
				)
			if area.get_parent() != null:
				area.get_parent().remove_child(area)
			area.free()

	_restore_game_state(g, prev_id, prev_data, prev_area_look)


func test_look_json_dof_amount_capped(t) -> void:
	var look := _base_look()
	t.assert_true(not look.is_empty(), "data/look.json must parse")
	if look.is_empty():
		return
	var amount := float(look.get("dof_amount", -1.0))
	t.assert_true(
		amount >= 0.2,
		"look.dof_amount must stay >= 0.2 for the tilt-shift look, got %s" % str(amount)
	)
	t.assert_true(
		amount <= 0.30,
		"look.dof_amount must be <= 0.30 (softer blur ceiling, ~3x under 0.7), got %s" % str(amount)
	)


func test_look_json_dof_far_transition_widened(t) -> void:
	var look := _base_look()
	t.assert_true(not look.is_empty(), "data/look.json must parse")
	if look.is_empty():
		return
	var transition := float(look.get("dof_far_transition", -1.0))
	t.assert_true(
		transition >= 6.0,
		"look.dof_far_transition must be >= 6.0 (fallback for areas without override), got %s" % str(transition)
	)


func test_circumference_pond_dof_tuned(t) -> void:
	_check_area_dof(t, "circumference_pond")


func test_stream2_dof_tuned(t) -> void:
	_check_area_dof(t, "stream2")


func test_town_dof_tuned(t) -> void:
	_check_area_dof(t, "town")