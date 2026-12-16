extends RefCounted
# Pause menu A/B toggle for mouse fight steering (DESIGN.md "Fight"):
# PauseMenu/VBox/MouseSteerToggle is a CheckButton that flips
# Game.tuning["fight_mouse_steer_mode"] between "relative" (off) and "screen"
# (on), and open() syncs the checkbox to the live tuning value. No await.

const MENU_PATH := "res://game/ui/pause_menu.tscn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	var r := _root()
	return r.get_node_or_null("Game")


func _mode(g: Node) -> String:
	return str(g.tuning.get("fight_mouse_steer_mode", "relative"))


func test_pause_mouse_steer_toggle(t) -> void:
	var g := _game()
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var prev := _mode(g)
	var scene := load(MENU_PATH) as PackedScene
	if scene == null:
		t.assert_true(false, "pause_menu.tscn must load")
		return
	var menu: Node = scene.instantiate()
	_root().add_child(menu)
	var btn := menu.get_node_or_null("PauseBox/VBox/MouseSteerToggle") as CheckButton
	t.assert_true(btn != null, "PauseBox/VBox/MouseSteerToggle must exist")
	if btn == null:
		_root().remove_child(menu)
		menu.free()
		return

	# Default relative mode opens with the toggle off.
	g.tuning["fight_mouse_steer_mode"] = "relative"
	menu.call("open")
	t.assert_true(not btn.button_pressed, "relative mode must show the toggle off")
	t.assert_eq(btn.text, "Mouse Steering: Relative", "the label names the mode in use (relative)")
	# Clicking on -> screen, live in Game.tuning (area_base reads it every frame).
	btn.button_pressed = true
	t.assert_eq(_mode(g), "screen", "toggling on must set fight_mouse_steer_mode to screen")
	t.assert_eq(btn.text, "Mouse Steering: Screen", "the label names the mode in use (screen)")
	menu.call("close")
	# Reopening in screen mode shows the toggle on.
	menu.call("open")
	t.assert_true(btn.button_pressed, "screen mode must show the toggle on when reopened")
	# Clicking off -> relative.
	btn.button_pressed = false
	t.assert_eq(_mode(g), "relative", "toggling off must set fight_mouse_steer_mode to relative")

	menu.call("close")
	g.tuning["fight_mouse_steer_mode"] = prev
	_root().remove_child(menu)
	menu.free()
