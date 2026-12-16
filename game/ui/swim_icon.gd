class_name SwimIcon
extends TextureRect
# Animated species icon for UI panels: shows the swim loop when the species
# has game/assets/fish/swim/<id>_swim.json, else the still from Game.
# The icon ALWAYS reserves the swim frame footprint (art box x 176/160 x
# 104/80, i.e. 176x104 at 1x, 352x208 at 2x) so swim fish and still fish
# take the same space in the catch panel and the notebook catalog. Stills
# draw centered at the icon's normal art scale (1x raw/notebook, 2x catch
# panel); swim frames fill the reserved box, which carries the same margins,
# so the fish keeps that art scale either way.

const SWIM_SCALE := Vector2(176.0 / 160.0, 104.0 / 80.0)

var _base_min_size: Vector2 = Vector2.ZERO
var _frames: Array = []
var _fps: float = 0.0
var _frame_idx: int = 0
var _timer: float = 0.0
var _still: Texture2D = null
# Draw scale for a still fallback (1x raw/notebook, 2x catch panel).
var _still_scale: float = 1.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE


func _notification(what: int) -> void:
	# A scaled still draws around the node pivot; keep it at the rect center
	# so the fish stays centered in the reserved box.
	if what == NOTIFICATION_RESIZED and _still_scale != 1.0:
		pivot_offset = size * 0.5


## Show the swim loop for species_id when one exists, else its still texture.
func set_species(species_id: String) -> void:
	if _base_min_size == Vector2.ZERO:
		_base_min_size = custom_minimum_size
	_frame_idx = 0
	_timer = 0.0
	_frames = []
	_fps = 0.0
	_still = Game.get_species_texture(species_id)
	_still_scale = 1.0
	scale = Vector2.ONE
	# Reserve the swim frame box for EVERY species (swim and still alike) at
	# the icon's art scale: the configured base (catch panel 320x160, notebook
	# 160x80) when one exists, else the still's own size. The box carries the
	# strip margins, so a reused icon never keeps a stale size.
	var box := _base_min_size
	if box == Vector2.ZERO and _still != null:
		box = _still.get_size()
	if box != Vector2.ZERO:
		custom_minimum_size = box * SWIM_SCALE
	var swim: Dictionary = Game.get_species_swim(species_id)
	var frames: Variant = swim.get("frames", null)
	if frames is Array and not (frames as Array).is_empty():
		_frames = frames as Array
		_fps = float(swim.get("fps", 10.0))
		if _fps <= 0.0:
			_fps = 10.0
		stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture = _frames[0] as Texture2D
	else:
		# Draw the still centered at the icon's art scale: KEEP_CENTERED draws
		# at native pixels, so scale the node for a non-1x base (2x catch panel)
		# around the rect center (see _notification).
		stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		texture = _still
		if _still != null and box != Vector2.ZERO:
			_still_scale = box.x / maxf(_still.get_size().x, 1.0)
		if _still_scale != 1.0:
			scale = Vector2(_still_scale, _still_scale)
			pivot_offset = size * 0.5


func _process(delta: float) -> void:
	if _frames.is_empty() or _fps <= 0.0:
		return
	_timer += delta
	var step: float = 1.0 / _fps
	while _timer >= step:
		_timer -= step
		_frame_idx = (_frame_idx + 1) % _frames.size()
		texture = _frames[_frame_idx] as Texture2D
