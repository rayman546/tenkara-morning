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