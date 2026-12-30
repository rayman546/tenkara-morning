extends RefCounted
# Tests for the m27 interiors slice: the plain-box "test_interior" fixture,
# the town HOUSE door into it, the per-area occlusion bubble override, the
# camera-yaw zone easing, deck climbing / blocked-box stopping through
# Angler.walk_step + resolve_collisions, the door round trip (town <-> interior)
# and the save/load path (room-2 restore, missing-interior fallback to town).

const INTERIOR_SCENE := "res://game/scenes/test_interior.tscn"
const TOWN_SCENE := "res://game/scenes/town.tscn"
# The town HOUSE door points at the real player house since m28 (the plain-box
# test_interior fixture stays as a loadable test area; its own tests below keep
# instantiating it directly).
const HOUSE_SCENE := "res://game/scenes/player_house.tscn"
const HOUSE_SPAWN := [0.9, 0.0, -0.7]
const SAVE_SLOT := 1 # never touch slot 0 (the player's real save)


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _save() -> Node:
	return _root().get_node_or_null("Save")


func _instantiate_area(t, path: String) -> Node3D:
	var scene := load(path) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load" % path)
		return null
	var area := scene.instantiate() as Node3D
	if area == null:
		t.assert_true(false, "%s must instantiate" % path)
		return null
	_root().add_child(area)
	return area


func _free(area: Node3D) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


func _arr_near(t, arr: Variant, expected: Array, tol: float, msg: String) -> void:
	if not (typeof(arr) == TYPE_ARRAY and (arr as Array).size() == 3):
		t.assert_true(false, "%s: expected a 3-element array, got %s" % [msg, str(arr)])
		return
	var a := arr as Array
	for i in range(3):
		t.assert_near(float(a[i]), float(expected[i]), tol, "%s element %d" % [msg, i])


# 1) The interior area builds: no terrain, water or foreground strip, its own
# occlusion screen fraction (0.22) reaches the wrapped wall materials, and the
# room-1 spawn keeps the default yaw 0.
func test_interior_loads_and_bubble_override(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	g.load_area("test_interior")
	var area := _instantiate_area(t, INTERIOR_SCENE)
	if area == null:
		return
	t.assert_true(area.get_node_or_null("Terrain") == null, "interior must not build a Terrain node")
	t.assert_true(area.get_node_or_null("Water") == null, "interior must not build a Water node")
	t.assert_true(area.get_node_or_null("WaterMist") == null, "interior must not build water mist")
	t.assert_true(area.get("_foreground") == null, "interior must skip the foreground strip")
	t.assert_near(float(area.call("get_occlusion_screen_fraction")), 0.22, 0.0001,
			"the area's own occlusion_screen_fraction must win")
	var wall: MeshInstance3D = null
	for ch in area.get_children():
		var mi := ch as MeshInstance3D
		if mi != null and mi.name.begins_with("Walls"):
			wall = mi
			break
	t.assert_true(wall != null, "interior must build wall boxes ('Walls*')")
	if wall != null:
		var sm := wall.material_override as ShaderMaterial
		t.assert_true(sm != null, "wall material must be the wrapped occlusion ShaderMaterial")
		if sm != null:
			t.assert_near(float(sm.get_shader_parameter("cutout_screen_fraction")), 0.22, 0.0001,
					"wrapped wall material carries the area's cutout_screen_fraction")
	t.assert_near(float(area.call("get_camera_yaw_deg")), 0.0, 0.001,
			"room 1 spawn keeps yaw 0 (the room2 zone does not cover it)")
	_free(area)


# 2) A held movement key keeps its world heading through a camera-yaw zone
# transition (no mid-step U-turn): (1,0) latched at yaw 0 stays (1,0) while the
# yaw eases to PI/2; after release a fresh press at PI/2 maps to (0,-1).
func test_held_key_through_threshold_keeps_heading(t) -> void:
	var a := Angler.new()
	var d1: Vector2 = a.resolve_move_dir(Vector2(1.0, 0.0), 0.0)
	t.assert_eq(d1, Vector2(1.0, 0.0), "first press at yaw 0 maps to world +x")
	var d2: Vector2 = a.resolve_move_dir(Vector2(1.0, 0.0), PI / 2.0)
	t.assert_eq(d2, Vector2(1.0, 0.0), "held through yaw 0 -> PI/2 keeps +x (no U-turn)")
	var d3: Vector2 = a.resolve_move_dir(Vector2.ZERO, PI / 2.0)
	t.assert_eq(d3, Vector2.ZERO, "release clears the latch")
	var d4: Vector2 = a.resolve_move_dir(Vector2(1.0, 0.0), PI / 2.0)
	t.assert_near(d4.x, 0.0, 0.0001, "a fresh press at yaw PI/2 maps +x to -z (x)")
	t.assert_near(d4.y, -1.0, 0.0001, "a fresh press at yaw PI/2 maps +x to -z (y)")
	a.free()


# 3) Angler.walk_step + resolve_collisions on the interior data: stepping onto
# the corner_deck lands on its top (y 0.15), and walking into the hearth
# blocked box stops the angler at the box face.
func test_interior_deck_climb_and_blocked_box(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var data: Dictionary = g.load_area("test_interior")
	var geo := AreaGeo.for_area(data)
	var bounds: Dictionary = data.get("bounds", {})
	var colliders: Array = []
	for raw in data.get("blocked_boxes", []):
		var b := raw as Dictionary
		var bp: Array = b.get("pos", [])
		var bs: Array = b.get("size", [])
		colliders.append({"type": "box", "pos": Vector3(float(bp[0]), 0.0, float(bp[2])),
				"size": Vector3(float(bs[0]), 0.0, float(bs[2]))})
	# Climb onto the corner deck (x [2.5, 4.7], z [-1.8, -0.2], top 0.15).
	var p := Vector3(2.2, 0.0, -1.0)
	for i in range(24):
		p = Angler.walk_step(p, Vector2(1.0, 0.0), 2.0, 1.0 / 60.0, geo, bounds, {})
		p = Angler.resolve_collisions(p, 0.3, colliders)
	t.assert_near(p.y, 0.15, 0.001, "stepping onto corner_deck lands on its top (y 0.15)")
	t.assert_true(p.x > 2.5 and p.x < 4.7 and p.z > -1.8 and p.z < -0.2,
			"the angler ends on the deck footprint (got %s)" % str(p))
	# Walking into the hearth block (z face 0.4, x [1.8, 3.0]) stops the walk.
	var q := Vector3(2.4, 0.0, -0.4)
	for i in range(30):
		q = Angler.walk_step(q, Vector2(0.0, 1.0), 2.0, 1.0 / 60.0, geo, bounds, {})
		q = Angler.resolve_collisions(q, 0.3, colliders)
	t.assert_true(q.z <= 0.4 + 0.001, "hearth_block stops the walk at its -z face (z <= 0.4, got %.3f)" % q.z)
	t.assert_true(q.z > -0.5, "the block stops the walk without pushing backwards (got %.3f)" % q.z)


# 4) Door round trip: at the town Door_HOUSE the nearest door targets the real
# player house scene (m28) + its spawn; entering it lands the angler there and
# its exit door targets town.tscn with the saved spawn; respawning in town
# lands at that spawn (y is snapped to the terrain). The plain-box
# test_interior fixture has its own tests above/below and is no longer wired
# to the town HOUSE door.
func test_door_round_trip_town_and_player_house(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	g.load_area("town")
	var town := _instantiate_area(t, TOWN_SCENE)
	if town == null:
		return
	var door_marker := town.get_node_or_null("Door_HOUSE") as Node3D
	t.assert_true(door_marker != null, "town must build the Door_HOUSE marker")
	var an := town.get("_angler") as Node3D
	t.assert_true(an != null, "town must spawn an angler")
	if door_marker == null or an == null:
		_free(town)
		return
	an.global_position = door_marker.global_position
	var door := town.call("_nearest_door", 2.0) as Dictionary
	t.assert_eq(str(door.get("target_scene", "")), HOUSE_SCENE, "Door_HOUSE must target the player_house scene")
	_arr_near(t, door.get("target_spawn", null), HOUSE_SPAWN, 0.001, "Door_HOUSE target_spawn")
	_free(town)
	# Enter the real player house at the door's target_spawn and find its exit
	# door back to town. pending_spawn is consumed by _spawn_angler; clear it on
	# every path so later tests never inherit it.
	g.pending_spawn = Vector3(HOUSE_SPAWN[0], HOUSE_SPAWN[1], HOUSE_SPAWN[2])
	var interior := _instantiate_area(t, HOUSE_SCENE)
	if interior == null:
		g.pending_spawn = null
		return
	var ian := interior.get("_angler") as Node3D
	t.assert_true(ian != null, "player_house must spawn an angler")
	if ian != null:
		t.assert_near(ian.global_position.x, HOUSE_SPAWN[0], 0.01, "pending_spawn places the angler in the house")
		t.assert_near(ian.global_position.z, HOUSE_SPAWN[2], 0.01, "pending_spawn places the angler in the house (z)")
		# The exit sits near the south end of the doma (the layout's exit trigger
		# box x 0.2..1.8 at the front edge).
		ian.global_position = Vector3(1.0, 0.0, -0.2)
	var exit := interior.call("_nearest_door", 2.0) as Dictionary
	t.assert_eq(str(exit.get("target_scene", "")), TOWN_SCENE, "the house exit door must target town.tscn")
	# The docs accept any spawn ~0.6 m from the HOUSE door socket (-35.56, -2.04):
	# the fixture's [-35.56, 0.32, -1.5] and the door itself both qualify.
	_arr_near(t, exit.get("target_spawn", null), [-35.56, 0.32, -1.5], 0.6, "exit_to_town target_spawn")
	_free(interior)
	# Spawning back in town lands at the saved x/z (y snaps to the terrain).
	g.pending_spawn = Vector3(-35.56, 0.32, -1.5)
	var town2 := _instantiate_area(t, TOWN_SCENE)
	g.pending_spawn = null
	if town2 == null:
		return
	var an2 := town2.get("_angler") as Node3D
	t.assert_true(an2 != null, "town respawn must spawn an angler")
	if an2 != null:
		t.assert_near(an2.global_position.x, -35.56, 0.001, "respawn x matches the saved spawn")
		t.assert_near(an2.global_position.z, -1.5, 0.001, "respawn z matches the saved spawn")
	_free(town2)

# 5) Save/load: a room-2 state written to slot 1 migrates and applies back to
# test_interior with the saved position, and instantiating the area from it
# spawns in room 2 whose zone snaps the yaw to 90; a missing interior id
# migrates to town and clears angler_pos. Slot 0 is never written.
func test_save_load_in_room2_and_missing_interior_fallback(t) -> void:
	var g := _game()
	var s := _save()
	t.assert_true(g != null and s != null, "Game and Save autoloads must exist")
	if g == null or s == null:
		return
	var save := s as Node
	var old_money: int = g.money
	var old_owned: Array[String] = g.owned_items.duplicate()
	var slot0 := str(save.call("slot_path", 0))
	var had_slot0 := FileAccess.file_exists(slot0)
	var state := {
		"version": 1,
		"money": 12,
		"area_id": "test_interior",
		"angler_pos": [3.2, 0.0, 0.4],
	}
	t.assert_true(bool(save.call("write", SAVE_SLOT, state)), "Save.write(slot 1) must succeed")
	var loaded: Dictionary = save.call("read", SAVE_SLOT)
	t.assert_eq(str(loaded.get("area_id", "")), "test_interior", "migrate keeps a live interior id")
	_arr_near(t, loaded.get("angler_pos", null), [3.2, 0.0, 0.4], 0.001, "migrate keeps the saved angler_pos")
	g.pending_spawn = null
	g.apply_state(loaded)
	t.assert_eq(g.current_area_id, "test_interior", "apply_state restores the interior area")
	var ps: Variant = g.pending_spawn
	t.assert_true(ps is Vector3 and (ps as Vector3).is_equal_approx(Vector3(3.2, 0.0, 0.4)),
			"apply_state sets pending_spawn to the saved room-2 position")
	# Instantiating the interior from that state spawns in room 2, whose zone
	# snaps the camera yaw to 90 (no blend at spawn).
	var area := _instantiate_area(t, INTERIOR_SCENE)
	if area != null:
		var an := area.get("_angler") as Node3D
		t.assert_true(an != null, "interior must spawn an angler")
		if an != null:
			t.assert_near(an.global_position.x, 3.2, 0.001, "room-2 x restored")
			t.assert_near(an.global_position.z, 0.4, 0.001, "room-2 z restored")
		t.assert_near(float(area.call("get_camera_yaw_deg")), 90.0, 0.001, "room 2 snaps the yaw to 90")
		_free(area)
	# A missing interior id migrates to town and clears angler_pos.
	var ghost := {
		"version": 1,
		"area_id": "test_interior_missing",
		"angler_pos": [1.0, 0.0, 1.0],
	}
	t.assert_true(bool(save.call("write", SAVE_SLOT, ghost)), "Save.write(slot 1) must succeed")
	var migrated: Dictionary = save.call("read", SAVE_SLOT)
	t.assert_eq(str(migrated.get("area_id", "")), "town", "a missing interior area migrates to town")
	t.assert_true(not migrated.has("angler_pos"), "migrating to town clears angler_pos")
	g.pending_spawn = null
	g.apply_state(migrated)
	t.assert_eq(g.current_area_id, "town", "apply_state falls back to town")
	t.assert_true(g.pending_spawn == null, "the cleared angler_pos leaves pending_spawn null")
	# Slot 0 untouched, slot 1 cleaned up (.bak and .tmp included: write()
	# rotates the last good save to .bak, and a leftover makes has_save(1)
	# true for later tests such as test_save_slot.gd), Game state restored.
	t.assert_eq(FileAccess.file_exists(slot0), had_slot0, "the test never writes save slot 0")
	for suffix in ["", ".bak", ".tmp"]:
		var slot1 := "user://save_%d.json%s" % [SAVE_SLOT, suffix]
		if FileAccess.file_exists(slot1):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(slot1))
	g.money = old_money
	g.owned_items = old_owned
	g.current_area_id = "town"
	g.pending_spawn = null