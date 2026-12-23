extends RefCounted
# Two-view camera sprite correction tests (docs/design/2026-12-22-two-view-camera-fish-shadows.md):
# a BILLBOARD_FIXED_Y sprite loses height as the camera swings overhead, so CharacterSprite gains
# set_view_pitch(pitch_deg, mode) with 'stretch' (scale.y = cos(13.3)/cos(pitch), feet fixed, hand
# scaled) and 'tilt' (scale 1, lean back toward the camera about the feet, hand rotates).
# Red until the build lands; the new API is reached dynamically (has_method + assert) so it fails
# through assertion lines, not parse errors.


# Baseline: the walking camera pitch is 13.3 deg; that must be the identity for both modes.
func test_sprite_view_pitch_stretch_identity_at_walk_pitch(t) -> void:
	var c := _make_sprite(t)
	if c == null:
		return
	t.assert_true(c.has_method("set_view_pitch"), "CharacterSprite.set_view_pitch(pitch_deg, mode) must exist")
	if not c.has_method("set_view_pitch"):
		c.free()
		return
	var feet0: float = c.get_feet_world_y()
	var hand0: float = c.hand_position().y
	c.call("set_view_pitch", 13.3, "stretch")
	t.assert_near(c.scale.y, 1.0, 0.001, "stretch at the walking pitch 13.3 deg must be identity (scale.y ~1)")
	t.assert_near(c.get_feet_world_y(), feet0, 0.001, "stretch must keep the feet (bottom pixel row) at the same world point")
	t.assert_near(c.hand_position().y, hand0, 0.001, "hand height must not move at the walking pitch")
	c.free()


# Stretch: at the fishing pitch the sprite gains height 1/cos(pitch) relative to the 13.3 deg
# walking pitch, feet stay on the ground, and the drawn hand height scales by the same factor.
func test_sprite_view_pitch_stretch_scales_and_keeps_feet(t) -> void:
	var c := _make_sprite(t)
	if c == null:
		return
	t.assert_true(c.has_method("set_view_pitch"), "CharacterSprite.set_view_pitch(pitch_deg, mode) must exist")
	if not c.has_method("set_view_pitch"):
		c.free()
		return
	var feet0: float = c.get_feet_world_y()
	var hand0: float = c.hand_position().y
	var want_scale: float = cos(deg_to_rad(13.3)) / cos(deg_to_rad(50.0))
	c.call("set_view_pitch", 50.0, "stretch")
	t.assert_near(c.scale.y, want_scale, 0.01, "stretch at 50 deg must give scale.y = cos(13.3)/cos(50)")
	t.assert_near(c.get_feet_world_y(), feet0, 0.001, "stretch must keep the feet (bottom pixel row) at the same world point (waterline stays)")
	t.assert_near(c.hand_position().y, hand0 * want_scale, 0.01, "stretch must scale the hand height by the same factor")
	c.free()


# Tilt: scale stays 1; the sprite leans back toward the camera about the feet, so the hand moves
# toward the camera (+z is the camera side) and loses height.
func test_sprite_view_pitch_tilt_leans_toward_camera(t) -> void:
	var c := _make_sprite(t)
	if c == null:
		return
	t.assert_true(c.has_method("set_view_pitch"), "CharacterSprite.set_view_pitch(pitch_deg, mode) must exist")
	if not c.has_method("set_view_pitch"):
		c.free()
		return
	var hand0: float = c.hand_position().y
	c.call("set_view_pitch", 50.0, "tilt")
	t.assert_eq(c.scale, Vector3.ONE, "tilt must keep the sprite scale at 1")
	var hand: Vector3 = c.hand_position()
	t.assert_true(hand.z > 0.05, "tilt must move the hand toward the camera (+z), got %s" % str(hand))
	t.assert_true(hand.y < hand0, "tilt must lower the hand about the feet, got y=%s baseline=%s" % [str(hand.y), str(hand0)])
	c.free()


func _make_sprite(t) -> CharacterSprite:
	var root := (Engine.get_main_loop() as SceneTree).root
	if root == null:
		t.assert_true(false, "SceneTree root missing")
		return null
	var c := CharacterSprite.new()
	root.add_child(c)
	c.setup("angler")
	c.play("idle")
	c.set_process(false)   # freeze the clock; frame_index stays 0
	return c