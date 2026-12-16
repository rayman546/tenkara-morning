extends CanvasLayer

@onready var _box: PanelContainer = $PauseBox
@onready var _status_label: Label = $PauseBox/VBox/StatusLabel

var is_open: bool = false


func _ready() -> void:
	var res_btn := get_node_or_null("PauseBox/VBox/ResumeButton") as Button
	if res_btn != null:
		res_btn.pressed.connect(close)
	var save_btn := get_node_or_null("PauseBox/VBox/SaveButton") as Button
	if save_btn != null:
		save_btn.pressed.connect(_on_save)
	var relax_btn := get_node_or_null("PauseBox/VBox/RelaxedCastToggle") as CheckButton
	if relax_btn != null:
		relax_btn.toggled.connect(func(on: bool) -> void:
			if get_tree().root.has_node("Game"):
				get_tree().root.get_node("Game").assists["relaxed_cast"] = on
		)
	var steer_btn := get_node_or_null("PauseBox/VBox/MouseSteerToggle") as CheckButton
	if steer_btn != null:
		steer_btn.toggled.connect(_on_mouse_steer_toggled)
	var title_btn := get_node_or_null("PauseBox/VBox/TitleButton") as Button
	if title_btn != null:
		title_btn.pressed.connect(func() -> void:
			close()
			get_tree().root.get_node("Game").travel_to("res://game/scenes/title.tscn")
		)
	var quit_btn := get_node_or_null("PauseBox/VBox/QuitButton") as Button
	if quit_btn != null:
		quit_btn.pressed.connect(func() -> void: get_tree().quit(0))


func toggle() -> void:
	if is_open:
		close()
	else:
		open()


func open() -> void:
	is_open = true
	if _box != null:
		_box.visible = true
	if _status_label != null:
		_status_label.text = ""
	var relax_btn := get_node_or_null("PauseBox/VBox/RelaxedCastToggle") as CheckButton
	if relax_btn != null and get_tree() != null and get_tree().root.has_node("Game"):
		relax_btn.button_pressed = bool(get_tree().root.get_node("Game").assists.get("relaxed_cast", false))
	var steer_btn := get_node_or_null("PauseBox/VBox/MouseSteerToggle") as CheckButton
	if steer_btn != null and get_tree() != null and get_tree().root.has_node("Game"):
		var mode: String = str(get_tree().root.get_node("Game").tuning.get("fight_mouse_steer_mode", "relative"))
		steer_btn.set_pressed_no_signal(mode == "screen")
		steer_btn.text = steer_label(mode)
	if get_tree() != null and get_tree().root.has_node("Clock"):
		get_tree().root.get_node("Clock").paused = true


func close() -> void:
	is_open = false
	if _box != null:
		_box.visible = false
	if get_tree() != null and get_tree().root.has_node("Clock"):
		get_tree().root.get_node("Clock").paused = false


func _on_mouse_steer_toggled(on: bool) -> void:
	if get_tree() != null and get_tree().root.has_node("Game"):
		get_tree().root.get_node("Game").tuning["fight_mouse_steer_mode"] = "screen" if on else "relative"
	var steer_btn := get_node_or_null("PauseBox/VBox/MouseSteerToggle") as CheckButton
	if steer_btn != null:
		steer_btn.text = steer_label("screen" if on else "relative")


## The toggle names the mode in use (Topher 2026-12-16: a fixed "Screen" label
## read as the current mode while the switch was off).
static func steer_label(mode: String) -> String:
	return "Mouse Steering: Screen" if mode == "screen" else "Mouse Steering: Relative"


func _on_save() -> void:
	if get_tree() != null and get_tree().root.has_node("Save"):
		var save_node := get_tree().root.get_node("Save")
		var ok: bool = save_node.call("write", save_node.DEFAULT_SLOT)
		if _status_label != null:
			_status_label.text = "Progress saved!" if ok else "Save failed."
