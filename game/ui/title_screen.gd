extends Control


func _ready() -> void:
	var new_btn := find_child("NewMorningButton", true, false) as Button
	if new_btn != null:
		new_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://game/scenes/hub.tscn"))
	var quit_btn := find_child("QuitButton", true, false) as Button
	if quit_btn != null:
		quit_btn.pressed.connect(func() -> void: get_tree().quit(0))
