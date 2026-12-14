extends RefCounted
## B9 item 1: the angler must face the fly (screen-space direction) while fishing.


func test_fly_screen_dir_back_when_fly_upscreen(t) -> void:
	var cam := Camera3D.new() # identity basis: screen y-down == world +z
	var d := AreaBase.fly_screen_dir(cam, Vector3.ZERO, Vector3(0.0, 0.0, -5.0))
	t.assert_near(d.x, 0.0, 0.001, "x comp")
	t.assert_near(d.y, -1.0, 0.001, "fly up-screen must map to negative screen y (back view)")


func test_fly_screen_dir_side_when_fly_right(t) -> void:
	var cam := Camera3D.new()
	var d := AreaBase.fly_screen_dir(cam, Vector3.ZERO, Vector3(5.0, 0.0, -1.0))
	t.assert_true(d.x > 0.9 * absf(d.y) + 0.5, "fly right of angler must map to positive screen x (side view), got %s" % str(d))


func test_fly_screen_dir_side_when_fly_left(t) -> void:
	var cam := Camera3D.new()
	var d := AreaBase.fly_screen_dir(cam, Vector3.ZERO, Vector3(-5.0, 0.0, 0.0))
	t.assert_true(d.x < -0.9, "fly left of angler must map to negative screen x, got %s" % str(d))


func test_character_sprite_view_from_screen_dir(t) -> void:
	var cs := CharacterSprite.new()
	cs.setup("angler")
	cs.set_facing(Vector2(0.0, -1.0))
	t.assert_eq(cs.view, "back", "up-screen fly -> back view")
	cs.set_facing(Vector2(0.0, 1.0))
	t.assert_eq(cs.view, "front", "down-screen fly -> front view")
	cs.set_facing(Vector2(1.0, 0.0))
	t.assert_eq(cs.view, "side", "right fly -> side view")
	cs.queue_free()

func test_angler_resolve_circle_pushes_out(t) -> void:
	var colliders: Array = [{"type": "circle", "pos": Vector3(0.5, 0.0, 0.0), "radius": 0.3}]
	var p := Angler.resolve_collisions(Vector3.ZERO, 0.3, colliders)
	t.assert_true(p.distance_to(Vector3(0.5, 0.0, 0.0)) >= 0.6 - 0.001, "circle push-out must keep radii apart, got %s" % str(p))


func test_angler_resolve_box_pushes_out(t) -> void:
	var colliders: Array = [{"type": "box", "pos": Vector3(1.0, 0.5, -0.8), "size": Vector3(2.6, 1.0, 0.8)}]
	var p := Angler.resolve_collisions(Vector3(1.0, 0.0, -0.2), 0.28, colliders)
	t.assert_true(p.z >= -0.4 + 0.28 - 0.001, "box push-out must keep angler in front of the box, got %s" % str(p))


func test_angler_resolve_no_push_when_clear(t) -> void:
	var colliders: Array = [{"type": "circle", "pos": Vector3(5.0, 0.0, 0.0), "radius": 0.3}]
	var p := Angler.resolve_collisions(Vector3.ZERO, 0.28, colliders)
	t.assert_true(p.is_equal_approx(Vector3.ZERO), "clear path must not move the angler, got %s" % str(p))


# Dot moved from the retired hub to Cedar Town (she stands at the rod shop L4
# door). The old hub-counter assertions become: the shop lot is a box collider
# the angler cannot walk through, Dot stands in front of the shop, and -- per
# the door exemption in AreaBase._spawn_npcs -- no collider blocks the door she
# stands on.
func test_town_dot_stands_in_front_of_her_shop_with_colliders(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene: Node = load("res://game/scenes/town.tscn").instantiate()
	root.add_child(scene)
	var angler: Angler = scene.get_node("Angler") as Angler
	var dot: Node3D = scene.get_node_or_null("Npc_shopkeeper") as Node3D
	t.assert_true(angler != null and dot != null, "town scene must have Angler and Npc_shopkeeper")
	if angler == null or dot == null:
		scene.queue_free()
		return
	t.assert_true(not angler.colliders.is_empty(), "angler must receive collider list")
	var has_shop_box := false
	var dot_blocker := false
	var door_blocker := false
	var door: Node3D = scene.get_node_or_null("Door_L4") as Node3D
	for raw in angler.colliders:
		var c := raw as Dictionary
		var cp: Vector3 = c["pos"]
		if str(c.get("type", "")) == "box" and cp.distance_to(Vector3(21.2, 0.0, -7.33)) < 0.2:
			has_shop_box = true
		if str(c.get("type", "")) == "circle" and cp.distance_to(dot.global_position) < 0.2:
			dot_blocker = true
		if door != null and str(c.get("type", "")) == "circle" \
				and cp.distance_to(Vector3(door.global_position.x, 0.0, door.global_position.z)) < 0.2:
			door_blocker = true
	t.assert_true(has_shop_box, "Dot's shop lot (L4) must be a box collider")
	t.assert_true(dot.global_position.z > -7.33 + 4.0, "Dot must stand in front of her shop (z well south of the lot centre), got %s" % str(dot.global_position))
	t.assert_true(door != null, "the town scene must keep the Door_L4 marker")
	t.assert_true(not door_blocker, "no collider may block the Door_L4 tile Dot stands on (door exemption)")
	if door != null:
		t.assert_true(not dot_blocker,
				"Dot spawns on her door tile, so the door exemption must drop her circle collider (got one at %s)" % str(dot.global_position))
	scene.queue_free()
