extends CanvasLayer

@onready var _box: PanelContainer = $EndBox
@onready var _details: Label = $EndBox/VBox/DetailsLabel


func _ready() -> void:
	var btn := get_node_or_null("EndBox/VBox/ContinueButton") as Button
	if btn != null:
		btn.pressed.connect(_on_continue)


func open_with(trophy_fish: Dictionary = {}) -> void:
	if _details != null:
		var nm := str(trophy_fish.get("name", "Golden Pond Koi"))
		var cm := float(trophy_fish.get("length_cm", 55.0))
		_details.text = "You landed %s (%.1f cm)!\nCircumference Pond's finest catch is in the journal." % [nm, cm]
	if _box != null:
		_box.visible = true


func _on_continue() -> void:
	if get_tree().root.has_node("Game"):
		get_tree().root.get_node("Game").free_play = true
	if _box != null:
		_box.visible = false
