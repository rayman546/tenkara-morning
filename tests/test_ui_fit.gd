extends Node
# FAILING tests for docs/design/2026-12-18-ui-fit.md ("Panels fit the window"):
# every modal panel (notebook, shop, pause menu, ask panel, F1 dev notes, end
# screen) must stay fully inside the viewport at 800x600, 936x1020 (the tiled
# half-screen Topher's F1 note hit) and 1600x900. Red today: the notebook and
# shop lay out fixed-width rows (180-220 px cards, fixed 1040/1080 px boxes),
# so at 936x1020 and 800x600 their rects (and the notebook's first/last tab
# buttons) run off BOTH sides of the window. The fix job wraps/scrolls content
# instead; until then these tests fail.
#
# Window sizing follows tests/test_rod_cue_px.gd / test_fight_cues.gd: cast
# SceneTree.root to Window, set win.size, read root.get_viewport().
# get_visible_rect(). Both the window size and the resulting Control layout
# apply synchronously (verified: no frame wait needed).
#
# The runner is synchronous: NO await anywhere.

const SIZES: Array[Vector2i] = [Vector2i(800, 600), Vector2i(936, 1020), Vector2i(1600, 900)]
# Height band of the TabContainer strip where the tab buttons are laid out.
const TAB_STRIP_PX: float = 48.0


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _vp_rect() -> Rect2:
	var vp := _root().get_viewport()
	return vp.get_visible_rect() if vp != null else Rect2()


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x \
			and inner.position.y >= outer.position.y \
			and inner.end.x <= outer.end.x \
			and inner.end.y <= outer.end.y


# One panel at all three window sizes: the panel rect and every close-equivalent
# button rect must lie fully inside the viewport rect; when tabs is given, the
# first and last tab buttons must be fully visible. TabContainer in this engine
# exposes no per-button rect, so the tab strip (the top TAB_STRIP_PX band of the
# tab container, where every tab button is laid out) is checked instead: if the
# strip lies inside the viewport, its first and last buttons do too.
# Prints the panel rect vs the viewport rect for each size (UI_FIT lines).
func _fit_all_sizes(t, panel_name: String, box: Control, close_buttons: Array,
		tabs: Node = null) -> void:
	var win := _root()
	var old_size: Vector2i = win.size
	for size in SIZES:
		win.size = size
		var vp := _vp_rect()
		var r := box.get_global_rect()
		print("UI_FIT %s @ %dx%d: panel rect %s vs viewport %s" % [panel_name, size.x, size.y, str(r), str(vp)])
		t.assert_true(_inside(r, vp),
				"%s panel rect %s must lie fully inside viewport %s at %dx%d" % [panel_name, str(r), str(vp), size.x, size.y])
		for btn in close_buttons:
			var b := btn as Control
			if b == null:
				t.assert_true(false, "%s: close-equivalent button is null" % panel_name)
				continue
			var br := b.get_global_rect()
			t.assert_true(br.size.x > 0.0 and br.size.y > 0.0,
					"%s: close button must have a visible size (got %s at %dx%d)" % [panel_name, str(br), size.x, size.y])
			t.assert_true(_inside(br, vp),
					"%s close button rect %s must lie fully inside viewport %s at %dx%d" % [panel_name, str(br), str(vp), size.x, size.y])
		if tabs != null:
			var n: int = tabs.call("get_tab_count")
			t.assert_true(n >= 2, "%s must have at least 2 tabs (got %d)" % [panel_name, n])
			if n < 2:
				continue
			var tr: Rect2 = tabs.get_global_rect()
			var strip := Rect2(tr.position, Vector2(tr.size.x, minf(TAB_STRIP_PX, tr.size.y)))
			var first := Rect2(strip.position, Vector2(strip.size.x / float(n), strip.size.y))
			var last := Rect2(Vector2(strip.end.x - strip.size.x / float(n), strip.position.y), Vector2(strip.size.x / float(n), strip.size.y))
			t.assert_true(_inside(strip, vp),
					"%s tab strip rect %s (carrying the first and last tab buttons) must be fully visible inside viewport %s at %dx%d" % [panel_name, str(strip), str(vp), size.x, size.y])
			t.assert_true(_inside(first, vp),
					"%s first tab button area %s must be fully visible inside viewport %s at %dx%d" % [panel_name, str(first), str(vp), size.x, size.y])
			t.assert_true(_inside(last, vp),
					"%s last tab button area %s must be fully visible inside viewport %s at %dx%d" % [panel_name, str(last), str(vp), size.x, size.y])
	win.size = old_size


func _find_button_by_text(node: Node, prefix: String) -> Control:
	for b in node.find_children("*", "Button", true, false):
		if str((b as Button).text).begins_with(prefix):
			return b as Control
	return null


func test_notebook_panel_fits_window(t) -> void:
	var nb_scene := load("res://game/ui/notebook_panel.tscn") as PackedScene
	t.assert_true(nb_scene != null, "notebook_panel.tscn must load")
	if nb_scene == null:
		return
	var nb := nb_scene.instantiate()
	_root().add_child(nb)
	nb.call("open")  # Gear tab (index 0) is the default
	var box := nb.get_node_or_null("NotebookBox") as Control
	t.assert_true(box != null, "NotebookBox missing")
	var close_btn := nb.get_node_or_null("NotebookBox/VBox/Header/CloseButton") as Control
	t.assert_true(close_btn != null, "notebook CloseButton missing")
	var tabs := nb.get_node_or_null("NotebookBox/VBox/Tabs") as Node
	t.assert_true(tabs != null, "notebook Tabs missing")
	if box != null and close_btn != null and tabs != null:
		_fit_all_sizes(t, "notebook", box, [close_btn], tabs)
	nb.call("close")
	nb.queue_free()


func test_shop_panel_fits_window(t) -> void:
	var shop_scene := load("res://game/ui/shop_panel.tscn") as PackedScene
	t.assert_true(shop_scene != null, "shop_panel.tscn must load")
	if shop_scene == null:
		return
	var shop := shop_scene.instantiate()
	_root().add_child(shop)
	shop.call("open")
	var box := shop.get_node_or_null("ShopBox") as Control
	t.assert_true(box != null, "ShopBox missing")
	var close_btn := shop.get_node_or_null("ShopBox/VBox/Header/CloseButton") as Control
	t.assert_true(close_btn != null, "shop CloseButton missing")
	if box != null and close_btn != null:
		_fit_all_sizes(t, "shop", box, [close_btn])
	shop.call("close")
	shop.queue_free()


func test_pause_menu_fits_window(t) -> void:
	var pause_scene := load("res://game/ui/pause_menu.tscn") as PackedScene
	t.assert_true(pause_scene != null, "pause_menu.tscn must load")
	if pause_scene == null:
		return
	var pause := pause_scene.instantiate()
	_root().add_child(pause)
	pause.call("open")
	var box := pause.get_node_or_null("PauseBox") as Control
	t.assert_true(box != null, "PauseBox missing")
	var resume_btn := pause.get_node_or_null("PauseBox/VBox/ResumeButton") as Control
	t.assert_true(resume_btn != null, "pause ResumeButton (close path) missing")
	if box != null and resume_btn != null:
		_fit_all_sizes(t, "pause_menu", box, [resume_btn])
	pause.call("close")
	pause.queue_free()


func test_ask_panel_fits_window(t) -> void:
	var ask_scene := load("res://game/ui/ask_panel.tscn") as PackedScene
	t.assert_true(ask_scene != null, "ask_panel.tscn must load")
	if ask_scene == null:
		return
	var ask := ask_scene.instantiate()
	_root().add_child(ask)
	ask.call("open_for", "shopkeeper")
	var box := ask.get_node_or_null("AskBox") as Control
	t.assert_true(box != null, "AskBox missing")
	var ask_btn := ask.get_node_or_null("AskBox/VBox/InputRow/AskButton") as Control
	t.assert_true(ask_btn != null, "ask AskButton missing")
	if box != null and ask_btn != null:
		_fit_all_sizes(t, "ask_panel", box, [ask_btn])
	ask.call("close")
	ask.queue_free()


func test_dev_notes_panel_fits_window(t) -> void:
	var notes_scene := load("res://game/ui/dev_notes.tscn") as PackedScene
	t.assert_true(notes_scene != null, "dev_notes.tscn must load")
	if notes_scene == null:
		return
	var notes := notes_scene.instantiate()
	_root().add_child(notes)
	# capture() stores a frame and opens the panel built in code (it also pauses
	# the tree; cancel() below restores it on every path).
	var frame := Image.create(320, 180, false, Image.FORMAT_RGBA8)
	notes.call("capture", frame)
	var boxes := notes.find_children("*", "PanelContainer", true, false)
	t.assert_true(boxes.size() >= 1, "dev notes must build its PanelContainer box")
	var box := boxes[0] as Control if boxes.size() >= 1 else null
	var cancel_btn := _find_button_by_text(notes, "Cancel")
	t.assert_true(cancel_btn != null, "dev notes Cancel button missing")
	if box != null and cancel_btn != null:
		_fit_all_sizes(t, "dev_notes", box, [cancel_btn])
	notes.call("cancel")
	notes.queue_free()


func test_end_screen_fits_window(t) -> void:
	var end_scene := load("res://game/ui/end_screen.tscn") as PackedScene
	t.assert_true(end_scene != null, "end_screen.tscn must load")
	if end_scene == null:
		return
	var end := end_scene.instantiate()
	_root().add_child(end)
	end.call("open_with", {"name": "Golden Pond Koi", "length_cm": 55.0})
	var box := end.get_node_or_null("EndBox") as Control
	t.assert_true(box != null, "EndBox missing")
	var cont_btn := end.get_node_or_null("EndBox/VBox/ContinueButton") as Control
	t.assert_true(cont_btn != null, "end ContinueButton missing")
	if box != null and cont_btn != null:
		_fit_all_sizes(t, "end_screen", box, [cont_btn])
	end.queue_free()