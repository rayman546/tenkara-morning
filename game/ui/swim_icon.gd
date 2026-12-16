class_name SwimIcon
extends TextureRect
# Animated species icon for UI panels: shows the swim loop when the species
# has game/assets/fish/swim/<id>_swim.json, else the still from Game padded
# to the swim frame geometry (see padded_still).
# The icon ALWAYS reserves the swim frame footprint (art box x 176/160 x
# 104/80, i.e. 176x104 at 1x, 352x208 at 2x) so swim fish and still fish
# take the same space in the catch panel and the notebook catalog. Swim
# frames and padded stills both aspect-fit the reserved box, so the fish art
# keeps the icon's scale (1x notebook, 2x catch panel) either way.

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


## The still padded like a swim frame (8 px left/right, 12 px top/bottom on
## the 160x80 standard, i.e. 176x104): it then draws through the SAME
## aspect-fit path as swim frames, so a still lands at the icon's art scale
## without node scale (Containers reset a child's scale on every sort).
static func padded_still(still: Texture2D) -> Texture2D:
	if still == null:
		return null
	var sz := still.get_size()
	var pad := Vector2(roundf(sz.x * (SWIM_SCALE.x - 1.0) * 0.5), roundf(sz.y * (SWIM_SCALE.y - 1.0) * 0.5))
	var at := AtlasTexture.new()
	at.atlas = still
	at.region = Rect2(Vector2.ZERO, sz)
	at.margin = Rect2(pad, pad * 2.0)
	return at


## Show the swim loop for species_id when one exists, else its still texture.
func set_species(species_id: String) -> void:
	if _base_min_size == Vector2.ZERO:
		_base_min_size = custom_minimum_size
	_frame_idx = 0
	_timer = 0.0
	_frames = []
	_fps = 0.0
	_still = Game.get_species_texture(species_id)
	scale = Vector2.ONE
	# Reserve the swim frame box for EVERY species (swim and still alike) at
	# the icon's art scale: the configured base (catch panel 320x160, notebook
	# 160x80) when one exists, else the still's own size.
	var box := _base_min_size
	if box == Vector2.ZERO and _still != null:
		box = _still.get_size()
	if box != Vector2.ZERO:
		custom_minimum_size = box * SWIM_SCALE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var swim: Dictionary = Game.get_species_swim(species_id)
	var frames: Variant = swim.get("frames", null)
	if frames is Array and not (frames as Array).is_empty():
		_frames = frames as Array
		_fps = float(swim.get("fps", 10.0))
		if _fps <= 0.0:
			_fps = 10.0
		texture = _frames[0] as Texture2D
	else:
		texture = padded_still(_still)


func _process(delta: float) -> void:
	if _frames.is_empty() or _fps <= 0.0:
		return
	_timer += delta
	var step: float = 1.0 / _fps
	while _timer >= step:
		_timer -= step
		_frame_idx = (_frame_idx + 1) % _frames.size()
		texture = _frames[_frame_idx] as Texture2D
