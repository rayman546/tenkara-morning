extends RefCounted
## Unit tests for CameraZones: yaw easing on zone enter/exit, edge hysteresis, screen/world input
## remapping and the 8-direction facing conversion used by CharacterSprite.

const EPS := 0.01


func test_yaw_easing_enter_and_exit(t) -> void:
	var area := {
		"camera_zones": [
			{"min": [0, -5], "max": [5, 5], "yaw_deg": 90.0, "blend_s": 0.4},
		],
	}
	var cz := CameraZones.from_area(area)
	t.assert_eq(cz.default_yaw_deg, 0.0, "default yaw starts at 0")
	t.assert_eq(cz.snap_to_position(Vector3(-10, 0, 0)), 0.0, "outside: snap keeps default yaw 0")

	# Enter the zone: blend 0 -> 90 deg over 0.4 s.
	var inside := Vector3(2.5, 0, 0)
	t.assert_near(cz.update(inside, 0.0), 0.0, EPS, "t=0 at yaw 0")
	t.assert_near(cz.update(inside, 0.2), 45.0, 0.5, "t=0.2 (half of 0.4 s) is ~45 deg")
	t.assert_near(cz.update(inside, 0.2), 90.0, EPS, "t=0.4 reaches the zone yaw 90 deg")
	t.assert_eq(cz.active_zone_index, 0, "inside zone 0")

	# Leave: blend eases back to 0 over the same 0.4 s.
	var outside := Vector3(-10, 0, 0)
	t.assert_near(cz.update(outside, 0.2), 45.0, 0.5, "exiting at half time is back to ~45 deg")
	t.assert_near(cz.update(outside, 0.2), 0.0, EPS, "exiting finishes at default yaw 0 deg")
	t.assert_eq(cz.active_zone_index, -1, "outside: no active zone")


func test_hysteresis_prevents_edge_flicker(t) -> void:
	var area := {
		"camera_zones": [
			{"min": [0, -5], "max": [5, 5], "yaw_deg": 90.0},
		],
		"camera_zone_hysteresis_m": 0.25,
	}
	var cz := CameraZones.from_area(area)
	t.assert_near(cz.hysteresis_m, 0.25, 0.0001, "hysteresis from area")
	t.assert_eq(cz.snap_to_position(Vector3(2.5, 0, 0)), 90.0, "snap inside gives the zone yaw")

	# Oscillating across the x=0 edge inside the 0.25 m dead band must not change the zone.
	t.assert_eq(cz.update(Vector3(-0.15, 0, 0), 0.1), 90.0, "just outside the edge stays in the zone")
	t.assert_eq(cz.update(Vector3(0.10, 0, 0), 0.1), 90.0, "just inside the edge stays in the zone")
	t.assert_eq(cz.update(Vector3(-0.15, 0, 0), 0.1), 90.0, "back outside the dead band edge still stays")
	t.assert_eq(cz.active_zone_index, 0, "dead band keeps the active zone")

	# One step past the dead band exits.
	t.assert_eq(cz.update(Vector3(-0.35, 0, 0), 0.0), 90.0, "first frame after exit still eases from 90")
	t.assert_eq(cz.active_zone_index, -1, "0.35 m past the edge exits the zone")


func test_center_size_zones_2d_and_3d(t) -> void:
	var area := {
		"camera_zones": [
			{"center": [2.5, 0], "size": [5, 10], "yaw_deg": 90.0, "blend_s": 0.4},
			{"center": [10, 1, 10], "size": [4, 2, 4], "yaw_deg": 180.0, "id": "3d"},
		],
		"camera_default_yaw_deg": 10.0,
	}
	var cz := CameraZones.from_area(area)
	# 2D center/size spans the y band [-100, 100]: y = 50 is inside.
	t.assert_eq(cz.snap_to_position(Vector3(2.5, 50, 0)), 90.0, "2D center/size spans y -100..100")
	t.assert_eq(cz.active_zone_index, 0, "2D center/size zone matched at high y")
	# 3D center/size uses its own y range (y 0..2 around center y = 1).
	t.assert_eq(cz.snap_to_position(Vector3(10, 1.5, 10)), 180.0, "3D center/size matched inside")
	t.assert_eq(cz.active_zone_index, 1, "3D zone active")
	# Above the 3D box (past the 0.25 m dead band): outside -> default yaw.
	t.assert_eq(cz.snap_to_position(Vector3(10, 5, 10)), 10.0, "above the 3D box falls back to default yaw")
	t.assert_eq(cz.active_zone_index, -1, "above the 3D box: no zone")
	# blend_s = 0 must not divide by zero after a snap.
	var cz2 := CameraZones.from_area({"camera_zones": [
			{"min": [0, -5], "max": [5, 5], "yaw_deg": 45.0, "blend_s": 0.0},
		]})
	t.assert_eq(cz2.snap_to_position(Vector3(2.5, 0, 0)), 45.0, "blend_s 0 zone still snaps")
	cz2.update(Vector3(2.5, 0, 0), 0.5)
	t.assert_true(not is_nan(cz2.current_yaw_deg), "blend_s 0: staying inside never NaNs")
	cz2.update(Vector3(-10, 0, 0), 0.5)
	t.assert_true(not is_nan(cz2.current_yaw_deg), "blend_s 0: exiting never NaNs")


func test_input_remapping_four_cardinal_yaws(t) -> void:
	var ups := {
		0: Vector2(0, -1),      # yaw 0: camera at +Z looks -Z, screen up = world -Z
		90: Vector2(-1, 0),     # yaw 90: up input maps to world -X
		180: Vector2(0, 1),     # yaw 180: up input maps to world +Z
		270: Vector2(1, 0),     # yaw 270: up input maps to world +X
	}
	var rights := {
		0: Vector2(1, 0), 90: Vector2(0, -1), 180: Vector2(-1, 0), 270: Vector2(0, 1),
	}
	var downs := {
		0: Vector2(0, 1), 90: Vector2(1, 0), 180: Vector2(0, -1), 270: Vector2(-1, 0),
	}
	var lefts := {
		0: Vector2(-1, 0), 90: Vector2(0, 1), 180: Vector2(1, 0), 270: Vector2(0, -1),
	}
	var screen_dirs := {
		"up": Vector2(0, -1),
		"right": Vector2(1, 0),
		"down": Vector2(0, 1),
		"left": Vector2(-1, 0),
	}
	var expected := {"up": ups, "right": rights, "down": downs, "left": lefts}
	for deg in [0, 90, 180, 270]:
		var yaw := deg_to_rad(float(deg))
		for name_key in ["up", "right", "down", "left"]:
			var got := CameraZones.screen_input_to_world(screen_dirs[name_key], yaw)
			var want: Vector2 = expected[name_key][deg]
			t.assert_true(got.distance_to(want) < EPS,
				"yaw %d: screen %s maps to world %s (got %s)" % [deg, name_key, want, got])
		# Round-trip: world_to_screen undoes screen_input_to_world, for all four cardinals.
		for v in [Vector2(0, -1), Vector2(1, 0), Vector2(0, 1), Vector2(-1, 0),
				Vector2(0.3, -0.7), Vector2(-0.4, 0.9)]:
			var rt := CameraZones.world_to_screen(CameraZones.screen_input_to_world(v, yaw), yaw)
			t.assert_true(rt.distance_to(v) < EPS, "yaw %d: round-trip of %s (got %s)" % [deg, v, rt])


func test_eight_direction_facing_conversion(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var c := CharacterSprite.new()
	root.add_child(c)
	c.setup("angler")
	var yaw := deg_to_rad(90.0)
	# World headings (x, z): N = -Z (away from camera at yaw 0), E = +X, diagonals mixed.
	# screen = world_to_screen((x, z), 90 deg) = (-z, x); the facing table maps sectors to views.
	var cases := [
		[Vector2(1, 0), "front", false],       # E  -> screen down
		[Vector2(1, -1), "front34", true],     # NE -> screen down-right
		[Vector2(0, -1), "side", true],        # N  -> screen right
		[Vector2(-1, -1), "back34", true],     # NW -> screen up-right
		[Vector2(-1, 0), "back", false],       # W  -> screen up
		[Vector2(-1, 1), "back34", false],     # SW -> screen up-left
		[Vector2(0, 1), "side", false],        # S  -> screen left
		[Vector2(1, 1), "front34", false],     # SE -> screen down-left
	]
	for case in cases:
		var world_dir: Vector2 = case[0]
		var screen_dir := CameraZones.world_to_screen(world_dir, yaw)
		c.set_facing(screen_dir)
		t.assert_eq(c.view, case[1], "yaw 90: world %s -> view %s (got %s)" % [world_dir, case[1], c.view])
		t.assert_eq(c.flip_h, case[2], "yaw 90: world %s -> flip_h %s (got %s)" % [world_dir, case[2], c.flip_h])
	root.remove_child(c)
	c.free()