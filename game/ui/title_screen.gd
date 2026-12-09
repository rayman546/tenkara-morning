extends Control


func _ready() -> void:
	var new_btn := find_child("NewMorningButton", true, false) as Button
	if new_btn != null:
		new_btn.pressed.connect(_start_game)
		new_btn.grab_focus()
	var quit_btn := find_child("QuitButton", true, false) as Button
	if quit_btn != null:
		quit_btn.pressed.connect(func() -> void: get_tree().quit(0))


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("cast"):
		_start_game()
		get_viewport().set_input_as_handled()


func _start_game() -> void:
	if get_tree().root.has_node("Game"):
		get_tree().root.get_node("Game").travel_to("res://game/scenes/hub.tscn")
	else:
		get_tree().change_scene_to_file("res://game/scenes/hub.tscn")
