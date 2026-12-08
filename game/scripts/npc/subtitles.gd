class_name Subtitles
extends PanelContainer

@onready var _label: Label = $Margin/SubtitleLabel
var _timer: float = 0.0


func show_line(text: String, seconds: float = 4.0) -> void:
	if _label != null:
		_label.text = text
	visible = (text != "")
	_timer = maxf(0.5, seconds)


func _process(delta: float) -> void:
	if visible and _timer > 0.0:
		_timer -= delta
		if _timer <= 0.0:
			visible = false


static func get_subtitle_rect(viewport_size: Vector2 = Vector2(1280.0, 720.0)) -> Rect2:
	var top_y := viewport_size.y * 0.86
	return Rect2(0.0, top_y, viewport_size.x, viewport_size.y - top_y)


static func get_water_rect(viewport_size: Vector2 = Vector2(1280.0, 720.0)) -> Rect2:
	return Rect2(0.0, viewport_size.y * 0.15, viewport_size.x, viewport_size.y * 0.36)
