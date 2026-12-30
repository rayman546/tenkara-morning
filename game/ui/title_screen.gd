extends Control

const KEYART_SIZE := Vector2(480.0, 270.0)
const LOGO_SIZE := Vector2(429.0, 116.0)
const LOGO_ROD_TIP := Vector2(66.0, 0.0)
const LOGO_FLY_POS := Vector2(362.0, 56.0)

## Placeholder player-facing copy for Save.last_load_note (final text is
## Topher's; the machine-readable reasons live in game/scripts/save.gd).
const SAVE_NOTE_TEXT := {
	"recovered from backup": "Recovered from backup",
	"save could not be read, starting fresh": "Saved game could not be read \u2014 starting fresh",
}
## Fixed width of the save-note label, centered under the 240 px Continue button.
const SAVE_NOTE_WIDTH := 240.0

@onready var _keyart: TextureRect = $TitleKeyArt
@onready var _logo: TextureRect = $TitleLogo
@onready var _line_overlay: Control = $TitleLogo/LogoLineOverlay
@onready var _new_btn: Button = $Buttons/NewMorningButton
@onready var _continue_btn: Button = $Buttons/ContinueButton
@onready var _quit_btn: Button = $Buttons/QuitButton

var _logo_scale: int = 2
var _sway_t: float = 0.0
var _save_note_label: Label = null


static func should_skip_title(env_val: String, args: PackedStringArray) -> bool:
	if env_val.strip_edges() == "1" or env_val.strip_edges().to_lower() == "true":
		return true
	for a in args:
		if a == "--skip-title":
			return true
	return false


func _ready() -> void:
	if _new_btn != null:
		_new_btn.pressed.connect(_start_new_game)
	if _continue_btn != null:
		var has_sv := false
		if get_tree() != null and get_tree().root.has_node("Save"):
			# read() fills last_load_note (has_save() alone does not), so the
			# placeholder below can say which recovery path was taken.
			get_tree().root.get_node("Save").call("read", 0)
			has_sv = bool(get_tree().root.get_node("Save").call("has_save", 0))
		_continue_btn.visible = has_sv
		_continue_btn.pressed.connect(_continue_game)
	if _quit_btn != null:
		_quit_btn.pressed.connect(func() -> void: get_tree().quit(0))

	if _continue_btn != null and _continue_btn.visible:
		_continue_btn.grab_focus()
	elif _new_btn != null:
		_new_btn.grab_focus()

	_show_save_note()

	if _line_overlay != null:
		_line_overlay.draw.connect(_draw_logo_line)
	resized.connect(_layout_art)
	_layout_art()

	if should_skip_title(OS.get_environment("TENKARA_SKIP_TITLE"), OS.get_cmdline_user_args()):
		call_deferred("_start_new_game")


func _layout_art() -> void:
	var vp: Vector2 = get_viewport_rect().size
	if vp.x <= 0.0 or vp.y <= 0.0:
		vp = Vector2(1280.0, 720.0)
	var bg_scale: int = maxi(1, int(ceilf(maxf(vp.x / KEYART_SIZE.x, vp.y / KEYART_SIZE.y))))
	if _keyart != null:
		var bg_sz := KEYART_SIZE * float(bg_scale)
		_keyart.size = bg_sz
		_keyart.position = ((vp - bg_sz) * 0.5).floor()
	_logo_scale = maxi(1, int(floorf(vp.x / 520.0)))
	if _logo != null:
		var lg_sz := LOGO_SIZE * float(_logo_scale)
		_logo.size = lg_sz
		_logo.position = Vector2(floorf((vp.x - lg_sz.x) * 0.5), floorf(vp.y * 0.06))
	if _line_overlay != null:
		_line_overlay.queue_redraw()
	_reposition_save_note()


func _process(delta: float) -> void:
	_sway_t += delta
	if _line_overlay != null:
		_line_overlay.queue_redraw()


func _draw_logo_line() -> void:
	var s := float(_logo_scale)
	var p0: Vector2 = LOGO_ROD_TIP * s
	var p2: Vector2 = LOGO_FLY_POS * s
	var sway_x: float = sin(_sway_t * 1.4) * 4.0 * s
	var sway_y: float = cos(_sway_t * 1.1) * 2.5 * s
	var p1: Vector2 = Vector2((p0.x + p2.x) * 0.52 + sway_x, minf(p0.y, p2.y) + 6.0 * s + sway_y)
	var pts := PackedVector2Array()
	var steps := 20
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var omt := 1.0 - u
		var pt := omt * omt * p0 + 2.0 * omt * u * p1 + u * u * p2
		pts.append(pt)
	_line_overlay.draw_polyline(pts, Color(0.16, 0.14, 0.12, 0.55), maxf(2.0, 1.5 * s), false)
	_line_overlay.draw_polyline(pts, Color(0.97, 0.95, 0.88, 0.94), maxf(1.0, 0.75 * s), false)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("move_down") or event.is_action_pressed("ui_down"):
		_focus_step(1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_up") or event.is_action_pressed("ui_up"):
		_focus_step(-1)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("cast"):
		var focused := get_viewport().gui_get_focus_owner() as Button
		if focused != null and focused.visible:
			focused.pressed.emit()
		else:
			_start_new_game()
		get_viewport().set_input_as_handled()


func _visible_buttons() -> Array[Button]:
	var out: Array[Button] = []
	for b in [_new_btn, _continue_btn, _quit_btn]:
		if b != null and b.visible:
			out.append(b)
	return out


func _focus_step(delta: int) -> void:
	var btns := _visible_buttons()
	if btns.is_empty():
		return
	var focused := get_viewport().gui_get_focus_owner() as Button
	var idx := btns.find(focused)
	if idx < 0:
		btns[0].grab_focus()
		return
	btns[(idx + delta + btns.size()) % btns.size()].grab_focus()


## Place the save note centered under the Continue button. Called from
## _layout_art() (resize) and deferred after _ready(), because the Buttons
## VBox has not laid out yet when _show_save_note() first runs.
func _reposition_save_note() -> void:
	if _save_note_label == null or not is_instance_valid(_save_note_label):
		return
	if _continue_btn == null:
		return
	var btn := _continue_btn.get_global_rect()
	var origin := get_global_rect().position
	_save_note_label.size = Vector2(SAVE_NOTE_WIDTH, 28.0)
	_save_note_label.position = Vector2(
			btn.position.x - origin.x + (btn.size.x - SAVE_NOTE_WIDTH) * 0.5,
			btn.position.y - origin.y + btn.size.y + 6.0)


## Surface Save.last_load_note (placeholder copy) under the Continue button
## when a read took a recovery path. No-op when the note is empty (normal
## load or a fresh game), when Continue is hidden, or when a note label is
## already up. Called where Continue visibility is decided (_ready) and again
## from _continue_game(), whose read() may set a fresh note.
func _show_save_note() -> void:
	if _continue_btn == null or not _continue_btn.visible:
		return
	if _save_note_label != null and is_instance_valid(_save_note_label):
		return
	var note := ""
	if get_tree() != null and get_tree().root.has_node("Save"):
		note = str(get_tree().root.get_node("Save").get("last_load_note"))
	if note == "":
		return
	var label := Label.new()
	label.name = "SaveNote"
	label.text = str(SAVE_NOTE_TEXT.get(note, note))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE # never eat clicks near the buttons
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(0.97, 0.95, 0.88, 0.9))
	add_child(label)
	_save_note_label = label
	_reposition_save_note()
	call_deferred("_reposition_save_note") # the Buttons VBox lays out after _ready()


func _continue_game() -> void:
	var target_scene := "res://game/scenes/town.tscn"
	if get_tree().root.has_node("Save") and get_tree().root.has_node("Game"):
		var data: Dictionary = get_tree().root.get_node("Save").read(0)
		_show_save_note() # the read above may have set a recovery note
		if not data.is_empty():
			get_tree().root.get_node("Game").apply_state(data)
			target_scene = get_tree().root.get_node("Game").scene_path_for_area(get_tree().root.get_node("Game").current_area_id)
	_start_new_game(target_scene)


func _start_new_game(scene_path: String = "res://game/scenes/town.tscn") -> void:
	if get_tree().root.has_node("Game"):
		get_tree().root.get_node("Game").travel_to(scene_path)
	else:
		get_tree().change_scene_to_file(scene_path)
