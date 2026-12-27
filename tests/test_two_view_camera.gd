extends RefCounted
# Failing test: two-view camera (docs/design/2026-12-22-two-view-camera-fish-shadows.md).
# Reed Marsh (Heron Reach) gains camera.fishing = {pitch_deg: 45, distance_m: 12, fov: 32};
# AreaBase blends walk -> overhead fishing view when Fishing leaves IDLE, holds while IDLE
# and the angler has not moved, releases on move or aim cancel, exposes
# set_view_override(''|'walk'|'fishing'|'mid') + view_blend() -> 0..1, corrects the
# angler sprite per frame via set_view_pitch(pitch, 'fishing_sprite_mode' default 'stretch';
# the locked game setting is 'tilt'), and hides the foreground strip past blend 0.5. Areas
# without camera.fishing (stream2) behave exactly as today. Red until the camera build lands;
# new APIs are reached dynamically (has_method + call) so failures are assertion lines, not
# parse errors.


const REED_MARSH_SCENE := "res://game/scenes/reed_marsh.tscn"
const STREAM2_SCENE := "res://game/scenes/stream2.tscn"
# Aim points inside each area's water, within casting reach of the spawn.
const REED_AIM := Vector3(-5.0, 0.0, 2.5)
const STREAM2_AIM := Vector3(2.5, 0.55, 2.0)
const WALK_PITCH_DEG := 13.3
const BLEND_FRAMES := 60  # 1.0 s at 60 fps > the 0.7 s blend.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _game() -> Node:
	return _autoload("Game")


func _fishing() -> Node:
	return _autoload("Fishing")


func _settle(area: Node3D, frames: int = BLEND_FRAMES) -> void:
	for _i in frames:
		area._process(1.0 / 60.0)


func _camera_of(area: Node3D) -> Camera3D:
	return area.get("_camera") as Camera3D


func _angler_of(area: Node3D) -> Node3D:
	return area.get("_angler") as Node3D


func _foreground_of(area: Node3D) -> Node:
	return area.get("_foreground") as Node


## Camera pitch in degrees above the horizon, from the look direction.
func _pitch_deg(cam: Camera3D) -> float:
	var fwd: Vector3 = -cam.global_transform.basis.z
	return rad_to_deg(asin(clampf(-fwd.y, -1.0, 1.0)))


func _spawn_area(scene_path: String) -> Node3D:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(scene_path) as PackedScene
	var area := scene.instantiate() as Node3D
	root.add_child(area)
	return area


func _engage(f: Node, area: Node3D, aim: Vector3) -> void:
	f.call("reset")
	f.call("lock_aim", _angler_of(area).global_position, aim)


# The area data carries the locked fishing view: pitch 45 deg, 12 m, fov 32.
func test_reed_marsh_has_fishing_camera_data(t) -> void:
	var d := DataLoader.load_area("reed_marsh")
	var cam: Dictionary = d.get("camera", {})
	t.assert_true(cam.has("fishing"), "reed_marsh camera data must gain a 'fishing' view")
	if not cam.has("fishing"):
		return
	var fsh: Dictionary = cam.get("fishing", {})
	t.assert_true(fsh.has("pitch_deg") and fsh.has("distance_m") and fsh.has("fov"),
			"camera.fishing must carry pitch_deg, distance_m and fov")
	if fsh.has("pitch_deg"):
		t.assert_near(float(fsh.get("pitch_deg")), 45.0, 0.001, "fishing pitch_deg must be 45")
	if fsh.has("distance_m"):
		t.assert_near(float(fsh.get("distance_m")), 12.0, 0.001, "fishing distance_m must be 12")
	if fsh.has("fov"):
		t.assert_near(float(fsh.get("fov")), 32.0, 0.001, "fishing fov must be 32")


# Reed Marsh IDLE: the walk view is exactly today's (data offset, tuning fov),
# blend 0, foreground strip visible.
func test_walk_view_unchanged_in_idle(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	g.call("load_area", "reed_marsh")
	var area := _spawn_area(REED_MARSH_SCENE)
	t.assert_true(area != null, "reed_marsh must instantiate")
	if area == null:
		return
	_settle(area)
	t.assert_true(area.has_method("view_blend"), "AreaBase.view_blend() must exist")
	t.assert_true(area.has_method("set_view_override"), "AreaBase.set_view_override(v) must exist")
	if not area.has_method("view_blend") or not area.has_method("set_view_override"):
		area.free()
		return
	var blend: float = float(area.call("view_blend"))
	t.assert_true(blend >= 0.0 and blend <= 1.0, "view_blend must be 0..1, got %s" % str(blend))
	t.assert_near(blend, 0.0, 0.001, "IDLE walk view blend must be 0")
	var cam := _camera_of(area)
	var angler := _angler_of(area)
	t.assert_true(cam != null and angler != null, "area must have _camera and _angler")
	if cam == null or angler == null:
		area.free()
		return
	var cam_d: Dictionary = DataLoader.load_area("reed_marsh").get("camera", {})
	var want := angler.global_position + Vector3(0.0, float(cam_d.get("offset_y", 5.0)),
			float(cam_d.get("offset_z", 11.0)))
	t.assert_near(cam.global_position.x, want.x, 0.05, "walk camera x must sit on the data offset")
	t.assert_near(cam.global_position.y, want.y, 0.05, "walk camera y must sit on the data offset")
	t.assert_near(cam.global_position.z, want.z, 0.05, "walk camera z must sit on the data offset")
	t.assert_near(cam.fov, float(g.get("tuning").get("cam_fov", 32.0)), 0.001,
			"walk fov must stay the tuning cam_fov")
	var fg := _foreground_of(area)
	if fg != null:
		t.assert_true(bool(fg.get("visible")), "foreground strip must stay visible in the walk view")
	area.free()


# Leaving IDLE engages the fishing view: blend reaches 1 within the 0.7 s smoothstep,
# camera pitch is 45 deg within 1, sprite stretched for the overhead pitch (stretch mode set
# explicitly — the game default is now 'tilt'), foreground strip hidden past blend 0.5.
func test_fishing_start_blends_to_overhead_pitch_45(t) -> void:
	var g := _game()
	var f := _fishing()
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	var tuning: Dictionary = g.get("tuning")
	var old_mode := str(tuning.get("fishing_sprite_mode", "stretch"))
	tuning["fishing_sprite_mode"] = "stretch"
	g.call("load_area", "reed_marsh")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null or not area.has_method("view_blend"):
		tuning["fishing_sprite_mode"] = old_mode
		t.assert_true(false, "reed_marsh area with view_blend() must exist")
		if area != null:
			area.free()
		return
	_settle(area)
	_engage(f, area, REED_AIM)
	t.assert_eq(str(f.get("state")), "AIMING", "lock_aim must leave IDLE")
	_settle(area)
	var blend: float = float(area.call("view_blend"))
	t.assert_near(blend, 1.0, 0.01, "blend must reach 1 about 0.7 s after fishing starts")
	var cam := _camera_of(area)
	t.assert_true(cam != null, "area must have a camera")
	if cam == null:
		tuning["fishing_sprite_mode"] = old_mode
		area.free()
		return
	t.assert_near(_pitch_deg(cam), 45.0, 1.0, "fishing camera pitch must be 45 deg within 1 deg")
	# Sprite overhead correction: set_view_pitch(pitch, 'stretch') stretches scale.y by
	# cos(13.3)/cos(pitch) ~ 1.38 at 45 deg; mode pinned to 'stretch' for this test only.
	var angler := _angler_of(area)
	var sprite: Node = angler.get_node_or_null("SpriteLayers/Body") if angler != null else null
	t.assert_true(sprite != null, "angler must have a SpriteLayers/Body sprite")
	if sprite != null:
		var want_stretch := cos(deg_to_rad(WALK_PITCH_DEG)) / cos(deg_to_rad(45.0))
		t.assert_near(float((sprite as Sprite3D).scale.y), want_stretch, 0.15,
				"sprite must be stretched for the 45 deg view ('stretch' mode)")
	var fg := _foreground_of(area)
	if fg != null:
		t.assert_true(not bool(fg.get("visible")),
				"foreground strip must hide once blend > 0.5")
	tuning["fishing_sprite_mode"] = old_mode
	area.free()


# Returning to IDLE without moving holds the fishing view; moving the angler releases it.
func test_blend_holds_idle_no_move_and_releases_on_move(t) -> void:
	var g := _game()
	var f := _fishing()
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoload missing")
		return
	g.call("load_area", "reed_marsh")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null or not area.has_method("view_blend"):
		t.assert_true(false, "reed_marsh area with view_blend() must exist")
		if area != null:
			area.free()
		return
	_settle(area)
	_engage(f, area, REED_AIM)
	_settle(area)
	t.assert_near(float(area.call("view_blend")), 1.0, 0.01, "setup: blend must reach 1")
	# Back to IDLE with no movement: the fishing view must hold. reset() is the
	# real "return to IDLE" path (Game.load_area uses it; it clears the aim),
	# while cancel_aim keeps the aim locked — that fingerprint is what releases.
	f.call("reset")
	_settle(area, 30)
	t.assert_near(float(area.call("view_blend")), 1.0, 0.01,
			"returning to IDLE without moving must stay engaged")
	# The angler moves while IDLE: disengage back to the walk view.
	var angler := _angler_of(area)
	angler.global_position += Vector3(1.5, 0.0, 0.0)
	_settle(area)
	t.assert_near(float(area.call("view_blend")), 0.0, 0.01,
			"moving the angler while IDLE must release the fishing view")
	area.free()


# Cancelling the aim disengages the fishing view.
func test_cancel_disengages(t) -> void:
	var g := _game()
	var f := _fishing()
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoload missing")
		return
	g.call("load_area", "reed_marsh")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null or not area.has_method("view_blend"):
		t.assert_true(false, "reed_marsh area with view_blend() must exist")
		if area != null:
			area.free()
		return
	_settle(area)
	_engage(f, area, REED_AIM)
	_settle(area)
	t.assert_near(float(area.call("view_blend")), 1.0, 0.01, "setup: blend must reach 1")
	f.call("cancel_aim")
	t.assert_eq(str(f.get("state")), "IDLE", "cancel_aim must return to IDLE")
	_settle(area)
	t.assert_near(float(area.call("view_blend")), 0.0, 0.01,
			"cancelled aim must ease the camera back to the walk view")
	area.free()


# set_view_override snaps and holds: 'fishing' -> 1, 'mid' -> 0.5, 'walk' -> 0,
# '' resumes automatic behaviour.
func test_view_override_values(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	g.call("load_area", "reed_marsh")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null or not area.has_method("set_view_override") \
			or not area.has_method("view_blend"):
		t.assert_true(false, "reed_marsh area with set_view_override()/view_blend() must exist")
		if area != null:
			area.free()
		return
	_settle(area)
	area.call("set_view_override", "fishing")
	_settle(area, 2)
	t.assert_near(float(area.call("view_blend")), 1.0, 0.001, "'fishing' override snaps to blend 1")
	var cam := _camera_of(area)
	if cam != null:
		t.assert_near(_pitch_deg(cam), 45.0, 1.0, "'fishing' override must sit at the 45 deg view")
	area.call("set_view_override", "mid")
	_settle(area, 2)
	t.assert_near(float(area.call("view_blend")), 0.5, 0.05, "'mid' override snaps to blend 0.5")
	area.call("set_view_override", "walk")
	_settle(area, 2)
	t.assert_near(float(area.call("view_blend")), 0.0, 0.001, "'walk' override snaps to blend 0")
	area.call("set_view_override", "")
	_settle(area)
	t.assert_near(float(area.call("view_blend")), 0.0, 0.01,
			"empty override must resume automatic behaviour (IDLE walk view)")
	area.free()


# stream2 has no camera.fishing: the two-view feature must never change it.
func test_stream2_without_fishing_camera_never_changes(t) -> void:
	var g := _game()
	var f := _fishing()
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoload missing")
		return
	var cam_d: Dictionary = DataLoader.load_area("stream2").get("camera", {})
	t.assert_true(not cam_d.has("fishing"), "stream2 must keep its camera data without 'fishing'")
	g.call("load_area", "stream2")
	# Clean Fishing state first: a previous test may have left it AIMING, and
	# the walk-view baseline below must not see that residue.
	f.call("reset")
	var area := _spawn_area(STREAM2_SCENE)
	if area == null:
		t.assert_true(false, "stream2 must instantiate")
		return
	_settle(area)
	t.assert_true(area.has_method("view_blend"), "stream2 area must still expose view_blend()")
	if not area.has_method("view_blend"):
		area.free()
		return
	var cam := _camera_of(area)
	if cam == null:
		area.free()
		return
	var before := cam.global_position
	t.assert_near(float(area.call("view_blend")), 0.0, 0.001, "stream2 walk blend must be 0")
	_engage(f, area, STREAM2_AIM)
	_settle(area)
	t.assert_near(float(area.call("view_blend")), 0.0, 0.001,
			"stream2 must never engage the fishing view")
	f.call("_set_state", "IDLE")
	_settle(area)
	t.assert_near(cam.global_position.distance_to(before), 0.0, 0.05,
			"stream2 camera must return to exactly the walk view after fishing state")
	t.assert_near(cam.fov, float(g.get("tuning").get("cam_fov", 32.0)), 0.001,
			"stream2 fov must stay the tuning cam_fov")
	area.free()

## look.json with the area's own "look" overrides merged on top.
func _look_for_area(area_id: String) -> Dictionary:
	var out := {}
	var lf := FileAccess.open("res://data/look.json", FileAccess.READ)
	if lf != null:
		var parsed: Variant = JSON.parse_string(lf.get_as_text())
		if parsed is Dictionary:
			out = parsed as Dictionary
	var af := FileAccess.open("res://data/areas/%s.json" % area_id, FileAccess.READ)
	if af != null:
		var ap: Variant = JSON.parse_string(af.get_as_text())
		if ap is Dictionary and ap.get("look") is Dictionary:
			for k in (ap.get("look") as Dictionary).keys():
				out[str(k)] = (ap.get("look") as Dictionary)[k]
	return out


# The fishing-view DOF band (blend > 0) must cover the WHOLE angler (feet to hat) and the aim
# point, so the overhead camera never blurs the hat; the walk view keeps today's band.
func test_fishing_view_dof_band_covers_angler_and_aim(t) -> void:
	var g := _game()
	var f := _fishing()
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoload missing")
		return
	g.call("load_area", "reed_marsh")
	f.call("reset")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null or not area.has_method("view_blend"):
		t.assert_true(false, "reed_marsh area with view_blend() must exist")
		if area != null:
			area.free()
		return
	_settle(area)
	var cam := _camera_of(area)
	var angler := _angler_of(area)
	if cam == null or angler == null:
		t.assert_true(false, "area must have _camera and _angler")
		area.free()
		return
	var attr := cam.attributes as CameraAttributesPractical
	t.assert_true(attr != null, "camera must carry CameraAttributesPractical for DOF")
	if attr == null:
		area.free()
		return
	var look := _look_for_area("reed_marsh")
	# Walk view (blend 0): today's idle band, angler distance + dof_idle_band_far_m.
	var da := cam.global_position.distance_to(angler.global_position)
	t.assert_near(attr.dof_blur_far_distance, da + float(look.get("dof_idle_band_far_m", 8.0)), 0.3,
			"walk view must keep today's idle band")
	_engage(f, area, REED_AIM)
	_settle(area)
	t.assert_near(float(area.call("view_blend")), 1.0, 0.01, "setup: blend must reach 1")
	# Fishing view: the band must span feet, hat and the aim point.
	var body := angler.get_node_or_null("SpriteLayers/Body") as CharacterSprite
	var top_m: float = body.get_world_height_m() * body.scale.y if body != null else 1.75
	var feet_d := cam.global_position.distance_to(angler.global_position)
	var hat_d := cam.global_position.distance_to(angler.global_position + Vector3.UP * top_m)
	var aim_d := cam.global_position.distance_to(f.get_aim_pos())
	var lo := minf(minf(feet_d, hat_d), aim_d)
	var hi := maxf(maxf(feet_d, hat_d), aim_d)
	t.assert_true(attr.dof_blur_near_distance <= lo + 0.01,
			"fishing-view near edge must cover the nearest of feet/hat/aim, got %s vs %s" % [str(attr.dof_blur_near_distance), str(lo)])
	t.assert_true(attr.dof_blur_far_distance >= hi - 0.01,
			"fishing-view far edge must cover the farthest of feet/hat/aim, got %s vs %s" % [str(attr.dof_blur_far_distance), str(hi)])
	area.free()


## The first MeshInstance3D under `area` drawn with an occlusion-cutout
## ShaderMaterial (material_override or a surface override; the pier/bridge
## wrap); null when none.
func _find_occlusion_material(area: Node3D) -> ShaderMaterial:
	var stack: Array[Node] = [area]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var cands: Array[Material] = []
		if mi.material_override != null:
			cands.append(mi.material_override)
		for si in mi.mesh.get_surface_count():
			var so := mi.get_surface_override_material(si)
			if so != null:
				cands.append(so)
		for m in cands:
			var mo := m as ShaderMaterial
			if mo != null and mo.shader != null \
					and mo.shader.resource_path.find("occlusion_cutout") >= 0:
				return mo
	return null


# Fishing view: the occlusion bubble fades out with view_blend() — its dithered
# cutout reads as a see-through band across the pier from the overhead camera —
# by growing the shader's depth margin; the walk view keeps the tuned margin.
func test_fishing_view_fades_occlusion_bubble(t) -> void:
	var g := _game()
	var f := _fishing()
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoload missing")
		return
	g.call("load_area", "reed_marsh")
	f.call("reset")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null:
		t.assert_true(false, "reed_marsh must instantiate")
		return
	_settle(area)
	var mat := _find_occlusion_material(area)
	t.assert_true(mat != null, "reed_marsh must carry occlusion-wrapped materials (the pier)")
	if mat == null:
		area.free()
		return
	var want := float(g.get("tuning").get("occlusion_depth_margin_m", 0.35))
	t.assert_near(float(mat.get_shader_parameter("depth_margin_m")), want, 0.001,
			"walk view must keep the tuned occlusion depth margin")
	_engage(f, area, REED_AIM)
	_settle(area)
	t.assert_near(float(area.call("view_blend")), 1.0, 0.01, "setup: blend must reach 1")
	t.assert_true(float(mat.get_shader_parameter("depth_margin_m")) > want * 100.0,
			"fishing view must fade the occlusion bubble out (depth margin grown), got %s" % str(mat.get_shader_parameter("depth_margin_m")))
	area.free()


# Fishing view: the NEAR depth-of-field blur fades off as view_blend() goes to 1
# (the overhead camera must not blur the foreground pier or the aim marker); the
# walk view keeps today's near band exactly.
func test_fishing_view_disables_near_dof_blur(t) -> void:
	var g := _game()
	var f := _fishing()
	if g == null or f == null:
		t.assert_true(false, "Game/Fishing autoload missing")
		return
	g.call("load_area", "reed_marsh")
	f.call("reset")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null:
		t.assert_true(false, "reed_marsh must instantiate")
		return
	_settle(area)
	var cam := _camera_of(area)
	var attr := cam.attributes as CameraAttributesPractical
	if attr == null:
		t.assert_true(false, "camera must carry CameraAttributesPractical for DOF")
		area.free()
		return
	var floor_m := float(_look_for_area("reed_marsh").get("dof_near_distance", 0.5))
	t.assert_true(attr.dof_blur_near_distance > floor_m + 0.01,
			"walk view must keep its near band, got %s vs floor %s" % [str(attr.dof_blur_near_distance), str(floor_m)])
	_engage(f, area, REED_AIM)
	_settle(area)
	t.assert_near(float(area.call("view_blend")), 1.0, 0.01, "setup: blend must reach 1")
	t.assert_true(attr.dof_blur_near_distance <= floor_m + 0.001,
			"fishing view must turn the near DOF blur off (near edge at the floor), got %s" % str(attr.dof_blur_near_distance))
	area.free()


# The locked camera: reed_marsh camera.fishing.pitch_deg is 45, Game.tuning
# fishing_sprite_mode is "tilt", and the live angler in the reed_marsh fishing view is TILTED
# (scale stays 1, the top leans away from the camera), not stretched.
func test_reed_marsh_locked_45deg_tilt_fishing_view(t) -> void:
	var d := DataLoader.load_area("reed_marsh")
	var fsh: Dictionary = (d.get("camera", {}) as Dictionary).get("fishing", {})
	t.assert_near(float(fsh.get("pitch_deg", 0.0)), 45.0, 0.001,
			"reed_marsh camera.fishing.pitch_deg must be 45")
	t.assert_near(float(fsh.get("distance_m", 0.0)), 12.0, 0.001,
			"locked view keeps distance_m 12")
	t.assert_near(float(fsh.get("fov", 0.0)), 32.0, 0.001,
			"locked view keeps fov 32")
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	t.assert_eq(str((g.get("tuning") as Dictionary).get("fishing_sprite_mode", "")), "tilt",
			"Game.tuning fishing_sprite_mode must be 'tilt'")
	var f := _fishing()
	if f == null:
		t.assert_true(false, "Fishing autoload missing")
		return
	g.call("load_area", "reed_marsh")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null or not area.has_method("view_blend"):
		t.assert_true(false, "reed_marsh area with view_blend() must exist")
		if area != null:
			area.free()
		return
	_settle(area)
	_engage(f, area, REED_AIM)
	_settle(area)
	t.assert_near(float(area.call("view_blend")), 1.0, 0.01, "setup: blend must reach 1")
	var cam := _camera_of(area)
	if cam == null:
		area.free()
		return
	t.assert_near(_pitch_deg(cam), 45.0, 1.0, "live fishing camera pitch must be 45 deg within 1 deg")
	var angler := _angler_of(area)
	var sprite: Node = angler.get_node_or_null("SpriteLayers/Body") if angler != null else null
	t.assert_true(sprite != null, "angler must have a SpriteLayers/Body sprite")
	if sprite == null:
		area.free()
		return
	var s := sprite as CharacterSprite
	t.assert_near(float(s.scale.y), 1.0, 0.02, "tilt mode must keep the sprite unstretched (scale.y 1)")
	# Tilt: the sprite leans its top away from the camera — the local +Y basis axis points to
	# -z (camera side is +z) by sin(45 - 13.3) ~ 0.53, and the drawn hand goes with it.
	t.assert_true(s.basis.y.z < -0.05,
			"tilted angler must lean away from the camera, basis.y.z got %s" % str(s.basis.y.z))
	var hand := s.hand_position()
	t.assert_true(hand.z - s.global_position.z < -0.05,
			"tilted angler hand must lean behind the sprite origin (-z), got rel %s" % str(hand - s.global_position))
	area.free()
