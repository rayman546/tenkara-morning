extends RefCounted
# F1 playtest notes — FAILING test written first from docs/design/2026-12-16-playtest-notes.md.
# Pins the API of res://game/ui/dev_notes.gd (CanvasLayer, no autoload):
#   capture(img: Image) -> void      stores the frame; panel (is_open) opens after
#   add_pin(p: Vector2) -> void      max 3 pins, image pixels
#   save_note(text, ctx, dir) -> String  id; writes <id>.png, <id>-marked.png (pins only), <id>.json
#   cancel() -> void                 writes nothing; clears any pending pins
#   var is_open: bool
#   static enabled(is_debug: bool) -> bool   (dev-only test seam)
#   static build_context() -> Dictionary     reads Game/Clock/Fishing; keys per spec "Saved per note"
# Everything is called dynamically (load + call) so this test stays red without a SCRIPT ERROR.
# Instance methods (capture/add_pin/save_note/cancel/_unhandled_input/_input) are checked on the
# instantiated node, never on the GDScript resource (instance methods are not exposed there).
#
# Input-blocking approach (documented): the panel node consumes key events in
# _unhandled_input() while is_open (via Viewport.set_input_handled), so game code never sees
# them and Input.is_action_pressed-driven movement does not happen. Asserted behaviorally: feed a
# synthetic key event to node._unhandled_input(ev), then check the viewport reports input as
# handled while open AND not handled while closed.

const SCRIPT_PATH := "res://game/ui/dev_notes.gd"
const TMP_DIR := "user://test_playtest_notes_tmp"
const ENV_NAME := "TENKARA_NOTES_DIR"

# Every top-level JSON key the spec "Saved per note" lists (minus `fight`, only present when fighting).
const SPEC_KEYS: Array[String] = [
	"note", "pins", "area_id", "scene", "position", "facing",
	"camera_position", "camera_yaw", "clock", "fishing", "fps",
	"git_commit", "worktree", "log", "status",
]
const CLOCK_KEYS: Array[String] = ["day", "hour", "season", "paused"]
const FISHING_KEYS: Array[String] = ["state", "tension", "fly", "rod", "lane"]

var _prev_notes_dir_env: String = ""
var _env_saved: bool = false


# --- helpers (never assert inside; the caller guards on null) ---

func _load_script(t) -> Variant:
	if not ResourceLoader.exists(SCRIPT_PATH):
		t.assert_true(false, "%s exists (failing test: not written yet)" % SCRIPT_PATH)
		return null
	var scr: Variant = load(SCRIPT_PATH)
	t.assert_true(scr is GDScript, "%s loads as a GDScript" % SCRIPT_PATH)
	if scr == null:
		return null
	for m: String in ["enabled", "build_context"]:
		t.assert_true(scr.has_method(m), "dev_notes defines static %s()" % m)
	return scr


func _new_node(t, scr: Variant) -> Variant:
	t.assert_true(scr != null and scr.can_instantiate(), "%s instantiates" % SCRIPT_PATH)
	if scr == null or not scr.can_instantiate():
		return null
	var node: Variant = scr.new()
	t.assert_true(node is CanvasLayer, "dev_notes node is a CanvasLayer")
	if node == null or not (node is CanvasLayer):
		return null
	for m: String in ["capture", "add_pin", "save_note", "cancel"]:
		t.assert_true(node.has_method(m), "dev_notes instance defines %s()" % m)
	return node


func _reset_dir() -> void:
	var d := DirAccess.open(TMP_DIR)
	if d != null:
		d.list_dir_begin()
		var f := d.get_next()
		while f != "":
			if not d.current_is_dir():
				d.remove(TMP_DIR + "/" + f)
			f = d.get_next()
		d.list_dir_end()
		DirAccess.remove_absolute(TMP_DIR)
	if not _env_saved:
		_prev_notes_dir_env = OS.get_environment(ENV_NAME)
		_env_saved = true
	OS.set_environment(ENV_NAME, TMP_DIR)
	DirAccess.make_dir_recursive_absolute(TMP_DIR)


func _cleanup() -> void:
	var d := DirAccess.open(TMP_DIR)
	if d != null:
		d.list_dir_begin()
		var f := d.get_next()
		while f != "":
			if not d.current_is_dir():
				d.remove(TMP_DIR + "/" + f)
			f = d.get_next()
		d.list_dir_end()
		DirAccess.remove_absolute(TMP_DIR)
	if _env_saved:
		OS.set_environment(ENV_NAME, _prev_notes_dir_env)
		_env_saved = false


func _dir_files() -> Array[String]:
	var out: Array[String] = []
	var d := DirAccess.open(TMP_DIR)
	if d == null:
		return out
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		if not d.current_is_dir():
			out.append(f)
		f = d.get_next()
	d.list_dir_end()
	return out


# Non-uniform binary pattern: lets the save test pin that capture(img) stores the
# PASSED frame (a stub writing a blank/recaptured image fails the pixel checks).
func _image(w: int = 64, h: int = 64) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y: int in range(h):
		for x: int in range(w):
			img.set_pixel(x, y, Color((x % 2) as float, (y % 2) as float, ((x + y) % 2) as float))
	return img


func _read_json(t, path: String) -> Dictionary:
	t.assert_true(FileAccess.file_exists(path), "%s exists" % path)
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	t.assert_true(parsed is Dictionary, "%s parses as a JSON object" % path)
	return parsed if parsed is Dictionary else {}


func _drop_node(node: Variant) -> void:
	if node == null:
		return
	var r := (Engine.get_main_loop() as SceneTree).root
	if node.is_inside_tree():
		r.remove_child(node)
	node.free()


# --- tests ---

func test_api_surface(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var ctx: Variant = scr.build_context()
	t.assert_true(ctx is Dictionary, "static build_context() returns a Dictionary")
	t.assert_true(scr.enabled(false) is bool and scr.enabled(true) is bool, "static enabled() returns bool")
	var node: Variant = _new_node(t, scr)
	_drop_node(node)


func test_enabled_seam(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	t.assert_eq(scr.enabled(false), false, "enabled(false) == false (feature inert in a non-debug build)")
	t.assert_eq(scr.enabled(true), true, "enabled(true) == true")


func test_build_context_keys(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var ctx: Dictionary = scr.build_context()
	for k: String in SPEC_KEYS:
		t.assert_true(ctx.has(k), "build_context has key '%s'" % k)
	if ctx.has("clock"):
		t.assert_true(ctx["clock"] is Dictionary, "build_context['clock'] is a Dictionary")
		if ctx["clock"] is Dictionary:
			for sub: String in CLOCK_KEYS:
				t.assert_true((ctx["clock"] as Dictionary).has(sub), "build_context['clock'] has sub-key '%s'" % sub)
	if ctx.has("fishing"):
		t.assert_true(ctx["fishing"] is Dictionary, "build_context['fishing'] is a Dictionary")
		if ctx["fishing"] is Dictionary:
			for sub: String in FISHING_KEYS:
				t.assert_true((ctx["fishing"] as Dictionary).has(sub), "build_context['fishing'] has sub-key '%s'" % sub)
	t.assert_true(ctx.get("git_commit") is String, "git_commit is a String (may be \"\" in tests)")


func test_save_writes_files_and_json(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var node: Variant = _new_node(t, scr)
	if node == null:
		return
	_reset_dir()
	var src := _image()
	node.capture(src)
	t.assert_eq(node.is_open, true, "is_open is true after capture()")
	var id: Variant = node.save_note("the shimmer ticks", scr.build_context(), TMP_DIR)
	t.assert_true(id is String and (id as String) != "", "save_note returns a non-empty id String")
	t.assert_eq(node.is_open, false, "is_open is false after save_note()")
	var sid: String = id
	t.assert_true(FileAccess.file_exists("%s/%s.png" % [TMP_DIR, sid]), "<id>.png written")
	t.assert_true(FileAccess.file_exists("%s/%s.json" % [TMP_DIR, sid]), "<id>.json written")
	t.assert_true(not FileAccess.file_exists("%s/%s-marked.png" % [TMP_DIR, sid]),
			"no -marked.png when there are no pins")
	var plain := Image.load_from_file("%s/%s.png" % [TMP_DIR, sid])
	if plain != null and plain.get_size() == src.get_size():
		t.assert_eq(plain.get_pixelv(Vector2(0, 0)), src.get_pixelv(Vector2(0, 0)),
				"<id>.png pixel (0,0) matches the frame passed to capture()")
		t.assert_eq(plain.get_pixelv(Vector2(1, 0)), src.get_pixelv(Vector2(1, 0)),
				"<id>.png pixel (1,0) matches the frame passed to capture()")
		t.assert_eq(plain.get_pixelv(Vector2(17, 3)), src.get_pixelv(Vector2(17, 3)),
				"<id>.png pixel (17,3) matches the frame passed to capture()")
	else:
		t.assert_true(false, "<id>.png loads and has the captured frame's size")
	var j := _read_json(t, "%s/%s.json" % [TMP_DIR, sid])
	if not j.is_empty():
		for k: String in SPEC_KEYS:
			t.assert_true(j.has(k), "note JSON has key '%s'" % k)
		t.assert_eq(j.get("status"), "new", "status == \"new\"")
		t.assert_eq(j.get("note"), "the shimmer ticks", "note text saved")
		t.assert_true(j.get("git_commit") is String, "git_commit is a String")
		t.assert_true(j.get("pins") is Array and (j.get("pins") as Array).is_empty(),
				"pins is an empty Array in the no-pin case")
		var clk: Variant = j.get("clock")
		t.assert_true(clk is Dictionary, "saved clock is a Dictionary")
		if clk is Dictionary:
			for sub: String in CLOCK_KEYS:
				t.assert_true(clk.has(sub), "clock sub-key '%s'" % sub)
		var fish: Variant = j.get("fishing")
		t.assert_true(fish is Dictionary, "saved fishing is a Dictionary")
		if fish is Dictionary:
			for sub: String in FISHING_KEYS:
				t.assert_true(fish.has(sub), "fishing sub-key '%s'" % sub)
	_drop_node(node)
	_cleanup()


func test_pins_drawn_on_marked_copy_only(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var node: Variant = _new_node(t, scr)
	if node == null:
		return
	_reset_dir()
	node.capture(_image(64, 64))
	node.add_pin(Vector2(10, 10))
	node.add_pin(Vector2(40, 50))
	var id: String = node.save_note("pins here", scr.build_context(), TMP_DIR)
	var plain_path := "%s/%s.png" % [TMP_DIR, id]
	var marked_path := "%s/%s-marked.png" % [TMP_DIR, id]
	if not (FileAccess.file_exists(plain_path) and FileAccess.file_exists(marked_path)):
		t.assert_true(false, "plain and -marked png both written when pins exist")
		_drop_node(node)
		_cleanup()
		return
	var plain := Image.load_from_file(plain_path)
	var marked := Image.load_from_file(marked_path)
	if plain == null or marked == null:
		t.assert_true(false, "both pngs load")
		_drop_node(node)
		_cleanup()
		return
	for pin: Vector2 in [Vector2(10, 10), Vector2(40, 50)]:
		var ring_px := pin + Vector2(22, 0)  # bold ring sits at RING_RADIUS from the pin
		t.assert_true(plain.get_pixelv(ring_px) != marked.get_pixelv(ring_px),
				"ring pixel %s differs between plain and -marked copy (pin %s)" % [str(ring_px), str(pin)])
	var off_pin := Vector2(4, 60)  # in-bounds, far from both pins (ring radius is 22 px)
	t.assert_eq(plain.get_pixelv(off_pin), marked.get_pixelv(off_pin),
			"pixel away from pins is identical in both copies")
	var j := _read_json(t, "%s/%s.json" % [TMP_DIR, id])
	if not j.is_empty():
		t.assert_eq((j.get("pins") as Array).size(), 2, "JSON pins holds 2 entries")
	_drop_node(node)
	_cleanup()


func test_fourth_pin_ignored(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var node: Variant = _new_node(t, scr)
	if node == null:
		return
	_reset_dir()
	node.capture(_image(64, 64))
	for p: Vector2 in [Vector2(1, 1), Vector2(2, 2), Vector2(3, 3), Vector2(4, 4)]:
		node.add_pin(p)
	var id: String = node.save_note("four pins", scr.build_context(), TMP_DIR)
	var j := _read_json(t, "%s/%s.json" % [TMP_DIR, id])
	if not j.is_empty():
		var pins: Variant = j.get("pins")
		t.assert_true(pins is Array and (pins as Array).size() == 3, "exactly 3 pins saved")
		var coords: Array = []
		if pins is Array:
			for p: Variant in pins:
				coords.append(str([p[0], p[1]]))
		for first: Vector2 in [Vector2(1, 1), Vector2(2, 2), Vector2(3, 3)]:
			t.assert_true(coords.has(str([first.x, first.y])),
					"first three pins %s are the saved ones (no eviction/replacement)" % str(first))
		t.assert_true(not coords.has(str([4, 4])), "the 4th pin (4,4) is absent from the saved pins")
	_drop_node(node)
	_cleanup()


func test_thumbnail_scales_to_fit_wrap_not_native_texture_size(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var node: Variant = _new_node(t, scr)
	if node == null:
		return
	node.capture(_image(1600, 900))  # a real 16:9 screenshot
	var wrap: Control = node.get("_thumb_wrap")
	var thumb: TextureRect = node.get("_thumb")
	if not (wrap is Control) or thumb == null:
		t.assert_true(false, "thumbnail wrap + TextureRect exist after capture()")
		_drop_node(node)
		_cleanup()
		return
	var wrap_size := Vector2(wrap.custom_minimum_size)
	wrap.size = wrap_size
	# The display fix: the TextureRect must not demand the native 1600x900 texture
	# size (EXPAND_KEEP_SIZE), or the wrap shows only its clipped top-left corner.
	t.assert_eq(thumb.expand_mode, TextureRect.EXPAND_IGNORE_SIZE,
			"thumbnail uses EXPAND_IGNORE_SIZE (never keeps native texture size)")
	var min_size := thumb.get_combined_minimum_size()
	t.assert_true(min_size.x <= wrap_size.x and min_size.y <= wrap_size.y,
			"thumbnail minimum size fits the wrap, not the 1600x900 texture (got %s)" % str(min_size))
	# Real display rect: the whole frame is fitted inside the wrap (cover its full
	# height at 16:9), so display and click mapping cannot diverge.
	var rect: Rect2 = node.call("_image_fit_rect")
	t.assert_true(rect.position.y >= 0.0 and rect.size.y <= wrap_size.y + 0.5 \
			and absf(rect.size.y - wrap_size.y) <= 0.5,
			"displayed image spans the wrap height when scaled (got %s)" % str(rect))
	t.assert_true(rect.size.x > 0.0 and rect.size.x <= wrap_size.x,
			"displayed image stays inside the wrap (got %s)" % str(rect))
	_drop_node(node)
	_cleanup()


func test_thumbnail_center_click_maps_to_image_center_and_letterbox_ignored(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var node: Variant = _new_node(t, scr)
	if node == null:
		return
	node.capture(_image(160, 90))  # 16:9 frame
	var wrap: Control = node.get("_thumb_wrap")
	if not (wrap is Control):
		t.assert_true(false, "thumbnail wrap Control exists after capture()")
		_drop_node(node)
		_cleanup()
		return
	wrap.custom_minimum_size = Vector2(200, 200)  # size below the minimum is clamped
	wrap.size = Vector2(200, 200)  # letterbox above/below (fitted height = 200 * 90/160 = 112.5)
	# Centre click maps to the image centre (80, 45) within 2 px.
	var img_p: Variant = node.call("_thumb_position_to_image", Vector2(100, 100))
	t.assert_true(img_p is Vector2 and ((img_p as Vector2) - Vector2(80, 45)).length() <= 2.0,
			"thumbnail centre maps to image centre within 2 px (got %s)" % str(img_p))
	# Letterbox click adds no pin.
	node.call("_add_pin_at_thumb", Vector2(100, 10))
	var pins: Variant = node.get("_pins")
	t.assert_true(pins is Array and (pins as Array).is_empty(), "letterbox click adds no pin")
	# A centre click adds a pin at the image centre.
	node.call("_add_pin_at_thumb", Vector2(100, 100))
	pins = node.get("_pins")
	if pins is Array and (pins as Array).size() == 1:
		t.assert_true(((pins as Array)[0] as Vector2).distance_to(Vector2(80, 45)) <= 2.0,
				"centre click pins the image centre within 2 px")
	else:
		t.assert_true(false, "centre click added exactly one pin (got %s)" % str(pins))
	_drop_node(node)
	_cleanup()


func test_marked_image_has_bold_red_ring_at_pin(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var node: Variant = _new_node(t, scr)
	if node == null:
		return
	_reset_dir()
	node.capture(_image(160, 90))
	node.add_pin(Vector2(80, 45))
	var id: String = node.save_note("ring", scr.build_context(), TMP_DIR)
	var marked := Image.load_from_file("%s/%s-marked.png" % [TMP_DIR, id])
	if marked == null:
		t.assert_true(false, "-marked.png loads")
		_drop_node(node)
		_cleanup()
		return
	var red := Color(1.0, 25.0 / 255.0, 25.0 / 255.0)  # PIN_COLOR as stored in an RGB8 png
	for off: Vector2 in [Vector2(22, 0), Vector2(-22, 0), Vector2(0, 22), Vector2(0, -22)]:
		t.assert_eq(marked.get_pixelv(Vector2(80, 45) + off), red,
				"red ring pixel at radius 22 around the pin (offset %s)" % str(off))
	t.assert_true(marked.get_pixelv(Vector2(95, 45)) != red,
			"15 px from the pin is inside the ring hole, not ring")
	_drop_node(node)
	_cleanup()


func test_cancel_writes_nothing(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var node: Variant = _new_node(t, scr)
	if node == null:
		return
	_reset_dir()
	node.capture(_image())
	node.add_pin(Vector2(12, 12))
	t.assert_eq(node.is_open, true, "panel open after capture, before cancel")
	node.cancel()
	t.assert_eq(node.is_open, false, "is_open false after cancel")
	t.assert_eq(_dir_files().size(), 0, "cancel writes no files into the notes dir")
	# cancel() must also drop pending pins: a fresh capture+save after cancel has no pins.
	node.capture(_image())
	var id: String = node.save_note("after cancel", scr.build_context(), TMP_DIR)
	var j := _read_json(t, "%s/%s.json" % [TMP_DIR, id])
	if not j.is_empty():
		t.assert_true(j.get("pins") is Array and (j.get("pins") as Array).is_empty(),
				"cancel() clears pending pins (saved pins are empty)")
	_drop_node(node)
	_cleanup()


func test_input_blocked_while_open(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var node: Variant = _new_node(t, scr)
	if node == null:
		return
	t.assert_true(node.has_method("_unhandled_input") or node.has_method("_input"),
			"dev_notes consumes input via _unhandled_input/_input")
	var r := (Engine.get_main_loop() as SceneTree).root
	r.add_child(node)
	var vp := r.get_viewport()
	var ev := InputEventKey.new()
	(ev as InputEventKey).keycode = KEY_SPACE
	(ev as InputEventKey).pressed = true
	# Closed panel: the event must NOT be consumed.
	t.assert_eq(node.is_open, false, "panel starts closed")
	# Reset the viewport handled flag: all tests share one runner frame and the futon sleep
	# test may have consumed input this frame; pushing a key event clears the flag.
	vp.push_input(InputEventKey.new())
	if node.has_method("_unhandled_input"):
		node._unhandled_input(ev)
	else:
		node._input(ev)
	t.assert_eq(vp.is_input_handled(), false,
			"while is_open is false the panel does not consume key input")
	# Open panel: the event must be consumed.
	node.capture(_image())
	t.assert_eq(node.is_open, true, "panel open after capture")
	if node.has_method("_unhandled_input"):
		node._unhandled_input(ev)
	else:
		node._input(ev)
	t.assert_true(vp.is_input_handled(),
			"while is_open the panel marks key input handled (blocks game movement)")
	# Close the panel first so an implementation that pauses the SceneTree on capture()
	# cannot leak paused state into later tests.
	node.cancel()
	_drop_node(node)


# --- git_commit_in fixtures (linked worktrees: tm-crew/_integration layout) ---
# Fixture layout under user:// mimics a linked git worktree: <proj>/.git is a
# "gitdir: ..." file pointing at <proj>/<main>.git/worktrees/<name> whose HEAD
# resolves via `commondir` back to refs stored only in the common dir. Proves
# DevNotes.git_commit_in() resolves refs in the common dir, packed-refs too,
# and detached HEAD as the hash itself (the bug: refs were only sought inside
# the worktree gitdir, so tm-crew worktrees returned "").

const GITFX_HASH := "1111111111111111111111111111111111111111"
const GITFX_HASH2 := "2222222222222222222222222222222222222222"


func _gitfx_root() -> String:
	return ProjectSettings.globalize_path("user://test_playtest_notes_gitfx")


func _gitfx_write(path: String, s: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	t_note_file(f != null)
	if f != null:
		f.store_string(s)


# Records failures from helpers (tests assert via t; helpers stay silent).
var _gitfx_helper_fails: Array[String] = []


func t_note_file(ok: bool) -> void:
	if not ok:
		_gitfx_helper_fails.append("fixture write failed")


func _gitfx_rm(p: String) -> void:
	var d := DirAccess.open(p)
	if d == null:
		return
	d.list_dir_begin()
	var f := d.get_next()
	while f != "":
		var full := p.path_join(f)
		if d.current_is_dir():
			_gitfx_rm(full)
		else:
			d.remove(full)
		f = d.get_next()
	d.list_dir_end()
	d.remove(p)


func _gitfx_cleanup() -> void:
	_gitfx_rm(_gitfx_root())


func test_git_commit_in_linked_worktree_loose_ref(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var root := _gitfx_root()
	_gitfx_rm(root)
	var wt := root.path_join("wt_loose")
	# Real linked-worktree layout: worktree gitdir lives inside the common dir.
	var gd := wt.path_join("main.git/worktrees/linked")
	_gitfx_write(gd.path_join("HEAD"), "ref: refs/heads/main\n")
	_gitfx_write(gd.path_join("commondir"), "../..\n")  # relative to the worktree gitdir
	_gitfx_write(wt.path_join("main.git/refs/heads/main"), GITFX_HASH + "\n")
	_gitfx_write(wt.path_join(".git"), "gitdir: main.git/worktrees/linked\n")  # relative gitdir file
	var got: Variant = scr.call("git_commit_in", wt)
	t.assert_eq(got, GITFX_HASH,
			"git_commit_in resolves the loose ref in the COMMON dir for a linked worktree (.git file -> gitdir -> commondir)")
	t.assert_eq(_gitfx_helper_fails.size(), 0, "git fixture files were written (no helper failures)")
	_gitfx_cleanup()


func test_git_commit_in_linked_worktree_packed_refs(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var root := _gitfx_root()
	_gitfx_rm(root)
	var wt := root.path_join("wt_packed")
	var gd := wt.path_join("main.git/worktrees/linked")
	_gitfx_write(gd.path_join("HEAD"), "ref: refs/heads/dev\n")
	_gitfx_write(gd.path_join("commondir"), "../..\n")
	_gitfx_write(wt.path_join("main.git/packed-refs"),
			"# pack-refs file\n" + GITFX_HASH2 + " refs/heads/dev\n")
	_gitfx_write(wt.path_join(".git"), "gitdir: " + gd + "\n")  # absolute gitdir file
	var got: Variant = scr.call("git_commit_in", wt)
	t.assert_eq(got, GITFX_HASH2,
			"git_commit_in falls through to packed-refs in the COMMON dir (no loose ref exists)")
	t.assert_eq(_gitfx_helper_fails.size(), 0, "git fixture files were written (no helper failures)")
	_gitfx_cleanup()


func test_git_commit_in_detached_head(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var root := _gitfx_root()
	_gitfx_rm(root)
	var wt := root.path_join("wt_detached")
	var gd := wt.path_join("wt.git")
	_gitfx_write(gd.path_join("HEAD"), GITFX_HASH2 + "\n")  # detached: the hash itself
	_gitfx_write(wt.path_join(".git"), "gitdir: " + gd + "\n")
	var got: Variant = scr.call("git_commit_in", wt)
	t.assert_eq(got, GITFX_HASH2, "git_commit_in returns the detached HEAD hash line itself")
	t.assert_eq(_gitfx_helper_fails.size(), 0, "git fixture files were written (no helper failures)")
	_gitfx_cleanup()


func test_dev_note_action_bound_to_f1(t) -> void:
	var scr: Variant = _load_script(t)
	if scr == null:
		return
	var node: Variant = _new_node(t, scr)
	if node == null:
		return
	var r := (Engine.get_main_loop() as SceneTree).root
	r.add_child(node)
	t.assert_true(InputMap.has_action("dev_note"), "input action 'dev_note' exists in InputMap")
	if InputMap.has_action("dev_note"):
		var bound_f1 := false
		for e: InputEvent in InputMap.action_get_events("dev_note"):
			if e is InputEventKey and (e as InputEventKey).keycode == KEY_F1:
				bound_f1 = true
		t.assert_true(bound_f1, "'dev_note' is bound to F1")
	_drop_node(node)