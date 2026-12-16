class_name SwimIcon
extends TextureRect
# Animated species icon for UI panels: shows the swim loop when the species
# has game/assets/fish/swim/<id>_swim.json, else the still from Game. Frames
# keep the still's art scale: swim strips are 176x104 with margins around a
# 160x80 fish, so the rect grows by 176/160 x 104/80 and the fish stays the
# same on-screen size as the still.

const SWIM_SCALE := Vector2(176.0 / 160.0, 104.0 / 80.0)

var _base_min_size: Vector2 = Vector2.ZERO
var _frames: Array = []
var _fps: float = 0.0
var _frame_idx: int = 0
var _timer: float = 0.0
var _still: Texture2D = null


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED


## Show the swim loop for species_id when one exists, else its still texture.
func set_species(species_id: String) -> void:
	if _base_min_size == Vector2.ZERO:
		_base_min_size = custom_minimum_size
	_frame_idx = 0
	_timer = 0.0
	_frames = []
	_fps = 0.0
	_still = null
	_still = Game.get_species_texture(species_id)
	var swim: Dictionary = Game.get_species_swim(species_id)
	var frames: Variant = swim.get("frames", null)
	if frames is Array and not (frames as Array).is_empty():
		_frames = frames as Array
		_fps = float(swim.get("fps", 10.0))
		if _fps <= 0.0:
			_fps = 10.0
		texture = _frames[0] as Texture2D
		# Swim strips carry margins: grow the configured base rect (320x160 in
		# the catch panel, 160x80 in the notebook) so the fish keeps its art
		# scale. A raw/new icon with no configured size falls back to the still.
		var base: Vector2 = _base_min_size
		if base == Vector2.ZERO and _still != null:
			base = _still.get_size()
		custom_minimum_size = base * SWIM_SCALE
	else:
		texture = _still
		# Reused icons must not keep a stale swim size after swimming away.
		custom_minimum_size = _base_min_size


func _process(delta: float) -> void:
	if _frames.is_empty() or _fps <= 0.0:
		return
	_timer += delta
	var step: float = 1.0 / _fps
	while _timer >= step:
		_timer -= step
		_frame_idx = (_frame_idx + 1) % _frames.size()
		texture = _frames[_frame_idx] as Texture2D
