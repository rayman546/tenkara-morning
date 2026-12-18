class_name DevNotes
extends CanvasLayer
# F1 playtest notes (docs/design/2026-12-16-playtest-notes.md) — dev builds only.
# F1 captures the current frame, pauses the tree, opens a small panel (thumbnail +
# text box + Send/Cancel). Send writes <id>.png (+ -marked.png with numbered red
# pin rings when pins exist) and a .json note into the notes dir; Esc cancels and
# writes nothing. No autoload: game.gd instantiates res://game/ui/dev_notes.tscn
# only when DevNotes.enabled().

const ENV_DIR := "TENKARA_NOTES_DIR"
const MAX_PINS := 3
# Marked-copy pin markers: a bold ring readable at 1600x900 plus the pin number
# on a filled red disc next to it (2026-12-17 playtest review: tiny dots were unusable).
const RING_RADIUS := 22
const RING_THICKNESS := 4
const DISC_RADIUS := 12
const PIN_COLOR := Color(1.0, 0.1, 0.1)
const PIN_TEXT_COLOR := Color(1.0, 1.0, 1.0)

# 3x5 digit glyphs for the numbered pin markers (1..MAX_PINS).
const PIN_DIGITS: Array[String] = [
	"",
	"010" + "\n" + "010" + "\n" + "010" + "\n" + "010" + "\n" + "010",   # 1
	"111" + "\n" + "001" + "\n" + "111" + "\n" + "100" + "\n" + "111",   # 2
	"111" + "\n" + "001" + "\n" + "111" + "\n" + "001" + "\n" + "111",   # 3
]

var is_open: bool = false

var _frame: Image = null
var _pins: Array[Vector2] = []
var _panel_box: PanelContainer = null
var _thumb_wrap: Control = null
var _thumb: TextureRect = null
var _pin_label: Label = null
var _pin_markers: Array[Label] = []
var _edit: TextEdit = null
var _toast: Label = null
var _toast_timer: Timer = null


## Dev-only seam (spec: inert when OS.is_debug_build() is false).
static func enabled(is_debug: bool) -> bool:
	return is_debug


# --- statics: context / paths / git ---

## Absolute project directory with a trailing separator, from res://.
static func project_dir() -> String:
	return ProjectSettings.globalize_path("res://")


## Notes directory: env TENKARA_NOTES_DIR, else resolve_notes_dir().
static func notes_dir() -> String:
	var env := OS.get_environment(ENV_DIR)
	if env != "":
		return env
	return resolve_notes_dir(project_dir())


## Testable path resolver (no env): the first existing
## <ancestor>/tenkara-reference/playtest-notes walking up from `project`
## (trailing separators normalized); a tm-crew worktree also maps to the main
## repo's sibling (vibes/tenkara-reference/playtest-notes). When nothing exists
## yet, `create_missing` creates the main-repo-level candidate — never a
## directory inside the repo or under a tm-crew worktree parent.
static func resolve_notes_dir(project: String, create_missing: bool = true) -> String:
	var proj := project.trim_suffix("/")
	var candidates: Array[String] = []
	var p := proj.get_base_dir()
	for _i: int in range(4):
		if p == "" or p == "/":
			break
		var cand := p.path_join("tenkara-reference/playtest-notes")
		if not candidates.has(cand):
			candidates.append(cand)
		if p.get_file() == "tm-crew":
			# Worktree under tm-crew/<name>: the notes dir belongs to the main
			# repo's sibling, one level above the worktree root.
			var grand: String = p.get_base_dir()
			var cand2 := grand.path_join("tenkara-reference/playtest-notes")
			if grand != "" and grand != "/" and not candidates.has(cand2):
				candidates.append(cand2)
		p = p.get_base_dir()
	for c: String in candidates:
		if DirAccess.dir_exists_absolute(c):
			return c
	var chosen := ""
	for c: String in candidates:
		if not c.begins_with(proj) and "/tm-crew/" not in c:
			chosen = c
			break
	if chosen == "":
		chosen = candidates[0] if not candidates.is_empty() else proj
	if create_missing:
		DirAccess.make_dir_recursive_absolute(chosen)
	return chosen


## git commit hash for the worktree the game runs from ("gitdir: ..." file
## support for worktrees); "" when unavailable. Best effort.
static func git_commit() -> String:
	return git_commit_in(project_dir())


## Testable core of git_commit(): resolve the commit for a project directory
## that may be a linked worktree. Order: <project>/.git (dir, or "gitdir:"
## file) -> HEAD in that gitdir -> loose ref in the gitdir, then in the common
## dir named by `commondir` -> packed-refs in both. Detached HEAD returns the
## hash line itself.
static func git_commit_in(project: String) -> String:
	var git_dir := project.path_join(".git")
	if FileAccess.file_exists(git_dir):
		var txt := FileAccess.get_file_as_string(git_dir).strip_edges()
		if txt.begins_with("gitdir:"):
			var rel := txt.substr(8).strip_edges()
			git_dir = rel if rel.begins_with("/") else project.path_join(rel)
	if not DirAccess.dir_exists_absolute(git_dir):
		return ""
	var head := git_dir.path_join("HEAD")
	if not FileAccess.file_exists(head):
		return ""
	var txt := FileAccess.get_file_as_string(head).strip_edges()
	for line: String in txt.split("\n"):
		var l := line.strip_edges()
		if l.begins_with("ref:"):
			return _resolve_ref(git_dir, l.substr(4).strip_edges())
		return l  # detached HEAD: the line is the hash
	return ""


## Loose ref then packed-refs, searched in the worktree gitdir first and the
## common dir second (linked worktrees keep refs only in the common dir).
static func _resolve_ref(git_dir: String, ref_name: String) -> String:
	var bases: Array[String] = [git_dir]
	var common := _common_dir(git_dir)
	if common != "" and not bases.has(common):
		bases.append(common)
	for base: String in bases:
		var p := base.path_join(ref_name)
		if FileAccess.file_exists(p):
			return FileAccess.get_file_as_string(p).strip_edges()
	for base: String in bases:
		var p := base.path_join("packed-refs")
		if not FileAccess.file_exists(p):
			continue
		for line: String in FileAccess.get_file_as_string(p).split("\n"):
			var l := line.strip_edges()
			if l.begins_with("#") or l.begins_with("^"):
				continue
			var parts := l.split(" ")
			if parts.size() >= 2 and parts[1] == ref_name:
				return parts[0]
	return ""


## Directory holding shared refs/objects for a linked worktree gitdir; falls
## back to git_dir itself for a plain checkout (no `commondir` file).
static func _common_dir(git_dir: String) -> String:
	var p := git_dir.path_join("commondir")
	if not FileAccess.file_exists(p):
		return git_dir
	var rel := FileAccess.get_file_as_string(p).strip_edges()
	if rel == "":
		return git_dir
	return _normalize_path(rel if rel.begins_with("/") else git_dir.path_join(rel))


## Collapse "."/".." segments (Godot has no normalize helper for absolute
## paths, and commondir/gitdir entries are routinely like "../.."). URI
## schemes ("user://", "res://") pass through untouched — only the path
## after the "//" is normalized.
static func _normalize_path(path: String) -> String:
	var prefix := ""
	var body := path
	var sep := path.find("://")
	if sep > 0 and _is_scheme(path.substr(0, sep)):
		prefix = path.substr(0, sep + 3)  # keeps the trailing "//"
		body = path.substr(sep + 3)
	var out: Array[String] = []
	for part: String in body.split("/", false):
		if part == "" or part == ".":
			continue
		elif part == "..":
			if not out.is_empty():
				out.remove_at(out.size() - 1)
		else:
			out.append(part)
	return prefix + ("/" if body.begins_with("/") else "") + "/".join(out)


## True for bare scheme names like "user"/"res" (letters only, no digits or
## punctuation), so "user://x" keeps its scheme while odd paths do not.
static func _is_scheme(s: String) -> bool:
	for c: String in s.split("", false):
		var ch := c.unicode_at(0)
		if not ((ch >= 97 and ch <= 122) or (ch >= 65 and ch <= 90)):
			return false
	return s != ""


## Last 30 lines of the Godot log ("") when absent.
static func tail_log() -> String:
	var path := "user://logs/godot.log"
	if not FileAccess.file_exists(path):
		return ""
	var lines := FileAccess.get_file_as_string(path).split("\n")
	if lines.size() > 30:
		lines = lines.slice(lines.size() - 30)
	return "\n".join(lines)


static func _find_camera(root: Node) -> Camera3D:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is Camera3D:
			return n as Camera3D
		for c: Node in n.get_children():
			stack.append(c)
	return null


## Snapshot of Game/Clock/Fishing/scene per the spec "Saved per note"
## (minus `fight`, which build_context adds only while fighting).
static func build_context() -> Dictionary:
	var ctx := {
		"note": "",
		"pins": [],
		"area_id": "",
		"scene": "",
		"position": [],
		"facing": [],
		"camera_position": [],
		"camera_yaw": 0.0,
		"clock": {},
		"fishing": {},
		"fps": Engine.get_frames_per_second(),
		"git_commit": git_commit(),
		"worktree": project_dir(),
		"log": tail_log(),
		"status": "new",
	}
	var ml := Engine.get_main_loop() as SceneTree
	if ml == null:
		return ctx
	var g: Node = ml.root.get_node_or_null("Game")
	if g != null:
		ctx["area_id"] = str(g.get("current_area_id"))
	if ml.current_scene != null:
		ctx["scene"] = ml.current_scene.scene_file_path
		var angler := ml.current_scene.get_node_or_null("Angler") as Node3D
		if angler != null:
			var ap: Vector3 = angler.global_position
			ctx["position"] = [ap.x, ap.y, ap.z]
			if "facing" in angler:
				var fv: Variant = angler.get("facing")
				if fv is Vector2:
					ctx["facing"] = [(fv as Vector2).x, (fv as Vector2).y]
		var cam := _find_camera(ml.current_scene)
		if cam != null:
			var cp: Vector3 = cam.global_position
			ctx["camera_position"] = [cp.x, cp.y, cp.z]
			ctx["camera_yaw"] = cam.rotation.y
	var clk: Node = ml.root.get_node_or_null("Clock")
	if clk != null:
		ctx["clock"] = {
			"day": int(clk.get("day")),
			"hour": float(clk.get("hour")),
			"season": str(clk.get("season_id")),
			"paused": bool(clk.get("paused")),
		}
	var f: Node = ml.root.get_node_or_null("Fishing")
	if f != null and g != null:
		var state := str(f.call("get_state"))
		ctx["fishing"] = {
			"state": state,
			"tension": float(f.call("get_tension")),
			"fly": str(g.active_loadout.fly_or_bait_id),
			"rod": str(g.active_loadout.rod_id),
			"lane": str(f.get("active_lane_id")),
		}
		if state == "FIGHTING":
			var fg: Variant = f.get("fight")
			if fg != null:
				ctx["fight"] = {
					"fish_id": str(fg.fish_id),
					"tier": fg.fish_tier,
					"stamina": fg.stamina,
					"line_out": fg.line_out,
				}
	return ctx


## How many saved notes still have status "new" (pause-menu counter).
## Side-effect free: reads the dir if it exists, never creates it.
static func count_new_notes(dir: String) -> int:
	var n := 0
	var d := DirAccess.open(dir)
	if d == null:
		return 0
	d.list_dir_begin()
	var fname := d.get_next()
	while fname != "":
		if not d.current_is_dir() and fname.ends_with(".json"):
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join(fname)))
			if parsed is Dictionary and str((parsed as Dictionary).get("status", "")) == "new":
				n += 1
		fname = d.get_next()
	d.list_dir_end()
	return n


# --- instance: capture / pins / save / cancel ---

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the tree is paused


## Stores the frame and opens the panel. The capture must happen BEFORE the
## panel exists (callers capture first; the panel is only shown here).
func capture(img: Image) -> void:
	_frame = img.duplicate()
	_pins.clear()
	is_open = true
	_open_panel()
	if get_tree() != null:
		get_tree().paused = true


func add_pin(p: Vector2) -> void:
	if _pins.size() >= MAX_PINS:
		return
	_pins.append(p)
	if _pin_label != null:
		_pin_label.text = "Pins: %d (click the image, max %d)" % [_pins.size(), MAX_PINS]
	_refresh_pin_markers()


func cancel() -> void:
	is_open = false
	_frame = null
	_pins.clear()
	_clear_pin_markers()
	if _thumb != null:
		_thumb.texture = null
	if _panel_box != null:
		_panel_box.visible = false
	if get_tree() != null:
		get_tree().paused = false


## Writes <id>.png, <id>-marked.png (pins only: numbered red rings) and
## <id>.json into dir; closes the panel and returns the note id.
func save_note(text: String, ctx: Dictionary, dir: String) -> String:
	DirAccess.make_dir_recursive_absolute(dir)
	var dt := Time.get_datetime_dict_from_system()
	var id := "%04d-%02d-%02d_%02d%02d%02d" % [dt.year, dt.month, dt.day, dt.hour, dt.minute, dt.second]
	var base := id
	var n := 1
	while FileAccess.file_exists(dir.path_join(base + ".json")) or FileAccess.file_exists(dir.path_join(base + ".png")):
		base = "%s_%d" % [id, n]
		n += 1
	if _frame != null:
		_frame.save_png(dir.path_join(base + ".png"))
	if not _pins.is_empty() and _frame != null:
		var marked := _frame.duplicate()
		for i: int in _pins.size():
			_draw_pin_marker(marked, Vector2i(_pins[i]), i + 1)
		marked.save_png(dir.path_join(base + "-marked.png"))
	var j := ctx.duplicate(true)
	j["note"] = text
	j["status"] = "new"
	var pins_arr: Array = []
	for p: Vector2 in _pins:
		pins_arr.append([p.x, p.y])
	j["pins"] = pins_arr
	var fa := FileAccess.open(dir.path_join(base + ".json"), FileAccess.WRITE)
	if fa != null:
		fa.store_string(JSON.stringify(j, "  "))
	cancel()
	if _toast != null:
		_toast.visible = true
	if _toast_timer != null:
		_toast_timer.start()
	return base


## Bold red ring (RING_RADIUS, ~RING_THICKNESS px) around center, plus the pin
## number 2x-scaled in white on a filled red disc up-right of the ring, so the
## marker stays readable on a 1600x900 frame. Only ever drawn on the marked
## copy — the plain png is untouched.
static func _draw_pin_marker(img: Image, center: Vector2i, number: int) -> void:
	var size := img.get_size()
	var outer := (RING_RADIUS + 1) * (RING_RADIUS + 1)
	var inner := (RING_RADIUS - RING_THICKNESS) * (RING_RADIUS - RING_THICKNESS)
	for dy: int in range(-RING_RADIUS - 1, RING_RADIUS + 2):
		for dx: int in range(-RING_RADIUS - 1, RING_RADIUS + 2):
			var d2 := dx * dx + dy * dy
			if d2 > outer or d2 < inner:
				continue
			var rx := center.x + dx
			var ry := center.y + dy
			if rx >= 0 and ry >= 0 and rx < size.x and ry < size.y:
				img.set_pixel(rx, ry, PIN_COLOR)
	# Filled red disc with the number (3x5 glyph, 2x scale) centered in it.
	if number < 1 or number >= PIN_DIGITS.size():
		return
	var disc := center + Vector2i(RING_RADIUS + 2 + DISC_RADIUS, -(RING_RADIUS + 2))
	var r2 := DISC_RADIUS * DISC_RADIUS
	for dy: int in range(-DISC_RADIUS, DISC_RADIUS + 1):
		for dx: int in range(-DISC_RADIUS, DISC_RADIUS + 1):
			if dx * dx + dy * dy > r2:
				continue
			var px := disc.x + dx
			var py := disc.y + dy
			if px >= 0 and py >= 0 and px < size.x and py < size.y:
				img.set_pixel(px, py, PIN_COLOR)
	var glyph := PIN_DIGITS[number].split("\n")
	for gy: int in range(glyph.size()):
		for gx: int in range(3):
			if glyph[gy][gx] != "1":
				continue
			for sy: int in range(2):
				for sx: int in range(2):
					var px := disc.x + gx * 2 - 3 + sx
					var py := disc.y + gy * 2 - 5 + sy
					if px >= 0 and py >= 0 and px < size.x and py < size.y:
						img.set_pixel(px, py, PIN_TEXT_COLOR)


# --- UI (built in code so tests can instantiate the script without the scene) ---

func _open_panel() -> void:
	_ensure_ui()
	if _toast != null:
		_toast.visible = false
	if _thumb != null and _frame != null:
		_thumb.texture = ImageTexture.create_from_image(_frame)
	if _edit != null:
		_edit.text = ""
	if _pin_label != null:
		_pin_label.text = "Pins: 0 (click the image, max %d)" % MAX_PINS
	if _panel_box != null:
		_panel_box.visible = true
	_clear_pin_markers()
	_refresh_pin_markers()
	if _edit != null:
		# Dictation/typing must land in the note box right away; the panel may
		# not be in the tree yet when capture() runs in tests, hence deferred.
		if _edit.is_inside_tree():
			_edit.grab_focus()
		else:
			_edit.call_deferred("grab_focus")


## Maps a position local to the thumbnail wrap to image pixels through the
## fitted (STRETCH_KEEP_ASPECT_CENTERED) rect; Vector2(-1, -1) marks a click in
## the letterbox (outside the fitted image), which must add no pin.
func _thumb_position_to_image(p: Vector2) -> Vector2:
	if _frame == null or _thumb_wrap == null:
		return Vector2(-1.0, -1.0)
	var rect := _image_fit_rect()
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return Vector2(-1.0, -1.0)
	var local := p - rect.position
	if local.x < 0.0 or local.y < 0.0 or local.x >= rect.size.x or local.y >= rect.size.y:
		return Vector2(-1.0, -1.0)
	var frame := Vector2(_frame.get_size())
	return local * (frame / rect.size)


## Adds a pin from a thumbnail-local position; letterbox clicks are ignored.
func _add_pin_at_thumb(p: Vector2) -> void:
	var img_p := _thumb_position_to_image(p)
	if img_p.x < 0.0 or img_p.y < 0.0:
		return
	add_pin(img_p)


## Fitted image rect inside the thumbnail (STRETCH_KEEP_ASPECT_CENTERED),
## so click -> image-pixel coordinates match what was clicked.
func _image_fit_rect() -> Rect2:
	var wrap := Vector2(_thumb_wrap.size)
	var frame := Vector2(_frame.get_size())
	var s := minf(wrap.x / frame.x, wrap.y / frame.y)
	var fitted := frame * s
	return Rect2((wrap - fitted) * 0.5, fitted)


func _image_to_thumb(p: Vector2) -> Vector2:
	var rect := _image_fit_rect()
	var frame := Vector2(_frame.get_size())
	return rect.position + p * (rect.size / frame)


func _clear_pin_markers() -> void:
	for m: Label in _pin_markers:
		if is_instance_valid(m):
			m.queue_free()
	_pin_markers.clear()


func _refresh_pin_markers() -> void:
	_clear_pin_markers()
	if _thumb_wrap == null or _frame == null:
		return
	var rect := _image_fit_rect()
	var frame := Vector2(_frame.get_size())
	for i: int in _pins.size():
		var m := Label.new()
		m.text = str(i + 1)
		m.add_theme_color_override("font_color", PIN_COLOR)
		m.position = _image_to_thumb(_pins[i]) + Vector2(3, -10)
		_thumb_wrap.add_child(m)
		_pin_markers.append(m)


## Keeps the original x=430 spot whenever the panel fits; only shifts left
## when 430 + width would run off the window (docs/design/2026-12-18-ui-fit.md,
## "no look change at 1600x900").
func _refit_panel() -> void:
	if _panel_box == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vs := vp.get_visible_rect().size
	var w := minf(384.0, maxf(240.0, vs.x - 24.0))
	_panel_box.custom_minimum_size = Vector2(minf(w, 380.0), 0.0)
	var x := 430.0
	if 430.0 + w > vs.x - 12.0:
		x = maxf(12.0, vs.x - w - 12.0)
	_panel_box.position = Vector2(x, 120.0)


func _ensure_ui() -> void:
	if _panel_box != null:
		return
	_panel_box = PanelContainer.new()
	add_child(_panel_box)
	if get_viewport() != null:
		get_viewport().size_changed.connect(_refit_panel)
	_refit_panel()
	var vb := VBoxContainer.new()
	_panel_box.add_child(vb)
	var title := Label.new()
	title.text = "Playtest note (dev)"
	vb.add_child(title)
	_thumb_wrap = Control.new()
	_thumb_wrap.custom_minimum_size = Vector2(356, 200)
	_thumb_wrap.clip_contents = true
	_thumb_wrap.gui_input.connect(_on_thumb_input)
	vb.add_child(_thumb_wrap)
	_thumb = TextureRect.new()
	_thumb.set_anchors_preset(Control.PRESET_FULL_RECT)
	_thumb.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	# Without EXPAND_IGNORE_SIZE the TextureRect forces the native texture size
	# (the default EXPAND_KEEP_SIZE), so the wrap clips the top-left corner of a
	# 1600x900 frame instead of showing the whole frame scaled to fit.
	_thumb.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_thumb_wrap.add_child(_thumb)
	_pin_label = Label.new()
	vb.add_child(_pin_label)
	_edit = TextEdit.new()
	_edit.custom_minimum_size = Vector2(0, 90)
	vb.add_child(_edit)
	var hb := HBoxContainer.new()
	vb.add_child(hb)
	var send_btn := Button.new()
	send_btn.text = "Send (Ctrl+Enter)"
	send_btn.pressed.connect(_on_send)
	hb.add_child(send_btn)
	var cancel_btn := Button.new()
	cancel_btn.text = "Cancel (Esc)"
	cancel_btn.pressed.connect(_on_cancel)
	hb.add_child(cancel_btn)
	_toast = Label.new()
	_toast.text = "Note saved"
	_toast.visible = false
	_toast.position = Vector2(20, 660)
	add_child(_toast)
	_toast_timer = Timer.new()
	_toast_timer.one_shot = true
	_toast_timer.wait_time = 1.5
	_toast_timer.timeout.connect(func() -> void:
		if _toast != null:
			_toast.visible = false)
	add_child(_toast_timer)


func _on_thumb_input(event: InputEvent) -> void:
	if not is_open or _frame == null or _thumb_wrap == null:
		return
	if event is InputEventMouseButton and (event as InputEventMouseButton).pressed \
			and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		_add_pin_at_thumb(_thumb_wrap.get_local_mouse_position())


func _on_send() -> void:
	var text := _edit.text if _edit != null else ""
	save_note(text, build_context(), notes_dir())


func _on_cancel() -> void:
	cancel()


## _input runs BEFORE the focused TextEdit: Esc cancels and Ctrl+Enter sends
## even while dictation/typing has focus (a focused TextEdit would swallow
## them at the _unhandled_input stage).
func _input(event: InputEvent) -> void:
	if not is_open or not (event is InputEventKey) or not (event as InputEventKey).pressed \
			or (event as InputEventKey).echo:
		return
	var key := event as InputEventKey
	if key.keycode == KEY_ESCAPE:
		_on_cancel()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()
	elif key.keycode == KEY_ENTER and key.ctrl_pressed:
		_on_send()
		if get_viewport() != null:
			get_viewport().set_input_as_handled()


## While closed, F1 grabs the previously presented frame directly via
## Viewport.get_texture().get_image() — capture is immediate; there is no
## RenderingServer.frame_post_draw path in this code. While open the panel
## eats every key so no game input fires.
func _unhandled_input(event: InputEvent) -> void:
	if not is_open:
		if event.is_action_pressed("dev_note"):
			_begin_capture()
		return
	if get_viewport() != null:
		get_viewport().set_input_as_handled()


func _begin_capture() -> void:
	if get_viewport() == null:
		return
	var img := get_viewport().get_texture().get_image()
	if img == null:
		return
	capture(img)