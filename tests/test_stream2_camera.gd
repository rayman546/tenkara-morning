extends RefCounted
# Failing test: stream2's camera must frame the angler AND the far bank.
# After the area's "camera": {"offset_y", "offset_z", "look_y"} support lands,
# stream2's camera pulls back / looks up enough to see the cliffs and tiers
# behind the spit, while the angler stays >= 150 px tall on screen. The camera
# floor becomes relative (>= angler y + 1.8) and stream.tscn's camera offset
# stays exactly the tuning values.
# GODOT axes: x right (downstream), y up, z toward the camera.

const STREAM2_PATH := "res://game/scenes/stream2.tscn"
const STREAM_PATH := "res://game/scenes/stream.tscn"

const SPAWN := Vector3(2.5, 0.25, 5.0)
const HEAD := Vector3(2.5, 1.95, 5.0)
const CLIFF_TOP := Vector3(2.5, 2.1, -6.0)
const TIER1_FRONT := Vector3(2.5, 2.4, -8.7)
const TIER2_FRONT := Vector3(2.5, 4.4, -11.2)


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


# Run the area's own _process for N fixed frames so the camera lerp settles
# (the headless runner drives frames synchronously, so we pump it by hand).
func _settle(area: Node3D, frames: int = 40) -> void:
	for _i in frames:
		area._process(1.0 / 60.0)


func _camera_of(area: Node3D) -> Camera3D:
	var cam: Variant = area.get("_camera")
	return cam as Camera3D


# 1) stream2: the settled camera must frame the angler's feet AND head, the
# cliff top, the tier-1 front edge and the tier-2 front, and the angler must
# be at least 150 px tall on screen (scaled to the test viewport height).
func test_stream2_camera_frames_angler_and_far_bank(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(STREAM2_PATH) as PackedScene
	t.assert_true(scene != null, "%s must load" % STREAM2_PATH)
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % STREAM2_PATH)
	if area == null:
		return
	root.add_child(area)
	_settle(area)

	var camera := _camera_of(area)
	t.assert_true(camera != null, "stream2 area must have a Camera3D (_camera)")
	if camera == null:
		area.free()
		return

	var points := {
		"angler feet": SPAWN,
		"angler head": HEAD,
		"cliff top": CLIFF_TOP,
		"tier-1 front edge": TIER1_FRONT,
		"tier-2 front": TIER2_FRONT,
	}
	for label in points:
		var p: Vector3 = points[label]
		t.assert_true(
			camera.is_position_in_frustum(p),
			"stream2 camera must frame the %s at %s" % [label, str(p)]
		)

	# Angler screen height: >= 150 px at 900 p, scaled down for smaller viewports.
	var vp_h := float(root.get_visible_rect().size.y)
	var min_px := 150.0 * vp_h / 900.0
	var feet_px := camera.unproject_position(SPAWN).y
	var head_px := camera.unproject_position(HEAD).y
	var height_px := absf(head_px - feet_px)
	t.assert_true(
		height_px >= min_px,
		"the angler must be >= %.0f px tall on screen at viewport height %.0f (got %.1f px)"
			% [min_px, vp_h, height_px]
	)
	area.free()


# 2) stream (old area): the camera's offset from the angler must stay exactly
# the tuning base offset (0, cam_base_offset_y, cam_base_offset_z).
func test_stream_camera_offset_unchanged(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var tuning: Dictionary = g.tuning
	var base_offset := Vector3(
		0.0,
		float(tuning.get("cam_base_offset_y", 6.4)),
		float(tuning.get("cam_base_offset_z", 9.2))
	)

	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(STREAM_PATH) as PackedScene
	t.assert_true(scene != null, "%s must load" % STREAM_PATH)
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % STREAM_PATH)
	if area == null:
		return
	root.add_child(area)
	_settle(area)

	var camera := _camera_of(area)
	var angler: Variant = area.get("_angler")
	t.assert_true(camera != null, "stream area must have a Camera3D (_camera)")
	t.assert_true(angler is Node3D, "stream area must have an angler (_angler)")
	if camera == null or not (angler is Node3D):
		area.free()
		return

	var actual_offset: Vector3 = camera.global_position - (angler as Node3D).global_position
	t.assert_near(actual_offset.x, base_offset.x, 0.05, "stream camera offset.x must stay the tuning base")
	t.assert_near(actual_offset.y, base_offset.y, 0.05, "stream camera offset.y must stay the tuning base")
	t.assert_near(actual_offset.z, base_offset.z, 0.05, "stream camera offset.z must stay the tuning base")
	area.free()
