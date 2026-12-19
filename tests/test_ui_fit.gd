extends Node
# FAILING tests for docs/design/2026-12-18-ui-fit.md ("Panels fit the window"):
# every modal panel (notebook, shop, pause menu, ask panel, F1 dev notes, end
# screen) must stay fully inside the viewport at 800x600, 936x1020 (the tiled
# half-screen Topher's F1 note hit) and 1600x900. Red today: the notebook, shop
# and ask panel lay out fixed-width rows (180-220 px cards, fixed 1040/1080/1004
# px boxes), so at 936x1020 and 800x600 their rects (and the notebook's first/
# last tab buttons) run off the window; dev notes (384 px at x=430) run off at
# 800x600. The fix job wraps/scrolls content instead; until then these tests
# fail.
#
# Window sizing follows tests/test_rod_cue_px.gd / test_fight_cues.gd: cast
# SceneTree.root to Window, set win.size, read root.get_viewport().
# get_visible_rect().
#
# Layout settling (_settle) drives the ENGINE's real layout synchronously, it
# never hand-writes panel geometry (no anchor clearing, no size/position
# overrides, no pre-open size snapshots - a fix that clamps/resizes a panel in
# _ready()/open() is therefore measured as-is):
#   1. propagate NotificationTool.NOTIFICATION_SORT_CHILDREN through the panel
#      so every Container (including the TabBar) runs its real sort and reports
#      real child/tab rects;
#   2. refresh each autowrap Label's minimum-size cache with the engine's own
#      update_minimum_size() - SORT_CHILDREN does not re-measure text, and the
#      width comes from the engine's sort, not from us;
#   3. change the window size by a pixel and back so the engine re-resolves
#      anchored box sizes against the refreshed minimums (that re-resolution,
#      Control::_size_changed, is otherwise deferred to the frame-end queue).
# The panel rect is then read unmodified with get_global_rect().
#
# Tabs: Godot 4.7 exposes the real tab buttons via TabContainer.get_tab_bar() /
# TabBar.get_tab_rect(i). After _settle the TabBar has sorted, so the first/last
# button global rect is bar.get_global_rect().position + get_tab_rect(i)
# (real position + engine-measured size) - no synthetic strip, no prefix sums.
#
# The runner is synchronous (inst.call, no frames, no finally hook): each test
# restores the root window size at the very start - before any measurement - so
# however the previous test ended (normal, early return or a mid-test runtime
# error that skips its own restore), no wrong size can leak into this one - and
# again at the end for the normal path.

const SIZES: Array[Vector2i] = [Vector2i(800, 600), Vector2i(936, 1020), Vector2i(1600, 900)]

var _saved_root_size := Vector2i.ZERO


func _init() -> void:
	_saved_root_size = _root().size


func _root() -> Window:
	return (Engine.get_main_loop() as SceneTree).root


func _vp_rect() -> Rect2:
	var vp := _root().get_viewport()
	return vp.get_visible_rect() if vp != null else Rect2()


func _restore_root() -> void:
	_root().size = _saved_root_size


func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x \
			and inner.position.y >= outer.position.y \
			and inner.end.x <= outer.end.x \
			and inner.end.y <= outer.end.y


# Refresh the minimum-size cache of every autowrap Label under node using the
# engine's own update_minimum_size(). NOTIFICATION_SORT_CHILDREN lays the label
# out at its settled width but does not re-measure the text, so the cache (often
# measured at width 0/1 before the first layout) would stay stale; the width
# comes from the engine's sort, nothing is resized here.
func _refresh_autowrap_min(node: Node) -> void:
	if node is Label and (node as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
		node.call("update_minimum_size")
	for c in node.get_children():
		_refresh_autowrap_min(c)


# Drive the engine's real layout for the panel under root_node at window size
# (see header comment). Afterwards every rect under root_node is the one the
# engine settles to; nothing about the panel geometry is written by hand.
func _settle(root_node: Node, size: Vector2i) -> void:
	for _i in range(4):
		root_node.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
		_refresh_autowrap_min(root_node)
	# A window-size change makes the engine re-resolve anchored control sizes
	# synchronously (the re-resolution is deferred otherwise); nudge by a pixel
	# and back so the setter is not a no-op.
	var win := _root()
	win.size = size + Vector2i(1, 1)
	win.size = size
	root_node.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	_refresh_autowrap_min(root_node)
	root_node.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)


# One panel at all three window sizes: the panel rect and every close-equivalent
# button rect must lie fully inside the viewport rect; when tabs is given, the
# first and last real tab button (TabBar.get_tab_rect) must be fully visible.
# Prints the panel rect vs the viewport rect for each size (UI_FIT lines).
func _fit_all_sizes(t, panel_name: String, root_node: Node, box: Control,
		close_buttons: Array, tabs: Node = null) -> void:
	var win := _root()
	for size in SIZES:
		win.size = size
		_settle(root_node, size)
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
			var bar: TabBar = tabs.call("get_tab_bar")
			t.assert_true(bar != null, "%s tab container must expose a TabBar" % panel_name)
			if bar == null:
				continue
			var n := bar.get_tab_count()
			t.assert_true(n >= 2, "%s must have at least 2 tabs (got %d)" % [panel_name, n])
			if n < 2:
				continue
			# The TabBar has sorted during _settle, so get_tab_rect(i) carries the
			# real local position; the bar's global rect gives the offset.
			var bar_pos := bar.get_global_rect().position
			for idx in [0, n - 1]:
				var tr := bar.get_tab_rect(idx)
				var gr := Rect2(bar_pos + tr.position, tr.size)
				print("UI_FIT %s @ %dx%d: tab %d rect %s" % [panel_name, size.x, size.y, idx, str(gr)])
				t.assert_true(tr.size.x > 0.0 and tr.size.y > 0.0,
						"%s tab %d must have a visible size (got %s at %dx%d)" % [panel_name, idx, str(tr), size.x, size.y])
				t.assert_true(_inside(gr, vp),
						"%s tab %d button rect %s must be fully visible inside viewport %s at %dx%d" % [panel_name, idx, str(gr), str(vp), size.x, size.y])
	_restore_root()


func _find_button_by_text(node: Node, prefix: String) -> Control:
	for b in node.find_children("*", "Button", true, false):
		if str((b as Button).text).begins_with(prefix):
			return b as Control
	return null


func test_notebook_panel_fits_window(t) -> void:
	_restore_root()
	var nb_scene := load("res://game/ui/notebook_panel.tscn") as PackedScene
	t.assert_true(nb_scene != null, "notebook_panel.tscn must load")
	if nb_scene == null:
		_restore_root()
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
		_fit_all_sizes(t, "notebook", nb, box, [close_btn], tabs)
	nb.call("close")
	nb.queue_free()
	_restore_root()


func test_shop_panel_fits_window(t) -> void:
	_restore_root()
	var shop_scene := load("res://game/ui/shop_panel.tscn") as PackedScene
	t.assert_true(shop_scene != null, "shop_panel.tscn must load")
	if shop_scene == null:
		_restore_root()
		return
	var shop := shop_scene.instantiate()
	_root().add_child(shop)
	shop.call("open")
	var box := shop.get_node_or_null("ShopBox") as Control
	t.assert_true(box != null, "ShopBox missing")
	var close_btn := shop.get_node_or_null("ShopBox/VBox/Header/CloseButton") as Control
	t.assert_true(close_btn != null, "shop CloseButton missing")
	if box != null and close_btn != null:
		_fit_all_sizes(t, "shop", shop, box, [close_btn])
	shop.call("close")
	shop.queue_free()
	_restore_root()


func test_pause_menu_fits_window(t) -> void:
	_restore_root()
	var pause_scene := load("res://game/ui/pause_menu.tscn") as PackedScene
	t.assert_true(pause_scene != null, "pause_menu.tscn must load")
	if pause_scene == null:
		_restore_root()
		return
	var pause := pause_scene.instantiate()
	_root().add_child(pause)
	pause.call("open")
	var box := pause.get_node_or_null("PauseBox") as Control
	t.assert_true(box != null, "PauseBox missing")
	var resume_btn := pause.get_node_or_null("PauseBox/VBox/ResumeButton") as Control
	t.assert_true(resume_btn != null, "pause ResumeButton (close path) missing")
	if box != null and resume_btn != null:
		_fit_all_sizes(t, "pause_menu", pause, box, [resume_btn])
	pause.call("close")
	pause.queue_free()
	_restore_root()


func test_ask_panel_fits_window(t) -> void:
	_restore_root()
	var ask_scene := load("res://game/ui/ask_panel.tscn") as PackedScene
	t.assert_true(ask_scene != null, "ask_panel.tscn must load")
	if ask_scene == null:
		_restore_root()
		return
	var ask := ask_scene.instantiate()
	_root().add_child(ask)
	ask.call("open_for", "shopkeeper")
	var box := ask.get_node_or_null("AskBox") as Control
	t.assert_true(box != null, "AskBox missing")
	var ask_btn := ask.get_node_or_null("AskBox/VBox/InputRow/AskButton") as Control
	t.assert_true(ask_btn != null, "ask AskButton missing")
	if box != null and ask_btn != null:
		_fit_all_sizes(t, "ask_panel", ask, box, [ask_btn])
	ask.call("close")
	ask.queue_free()
	_restore_root()


func test_dev_notes_panel_fits_window(t) -> void:
	_restore_root()
	var notes_scene := load("res://game/ui/dev_notes.tscn") as PackedScene
	t.assert_true(notes_scene != null, "dev_notes.tscn must load")
	if notes_scene == null:
		_restore_root()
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
		_fit_all_sizes(t, "dev_notes", notes, box, [cancel_btn])
	notes.call("cancel")
	notes.queue_free()
	_restore_root()


func test_flow_containers_keep_original_row_separation(t) -> void:
	_restore_root()
	# Review fix-up (docs/design/2026-12-18-ui-fit.md): the wrapped rows are
	# HFlowContainers, which space with h_separation/v_separation ("separation"
	# reads 0 on a FlowContainer). Each flow must carry the ORIGINAL row's
	# separation: notebook GearIcons/HatchIcons 18 px, ask Chips 6 px.
	var nb_scene := load("res://game/ui/notebook_panel.tscn") as PackedScene
	t.assert_true(nb_scene != null, "notebook_panel.tscn must load")
	if nb_scene != null:
		var nb := nb_scene.instantiate()
		_root().add_child(nb)
		nb.call("open")
		# The tab pages gain a TabScroll wrapper, so locate the flows by name.
		var gear := nb.find_child("GearIcons", true, false) as HFlowContainer
		t.assert_true(gear != null, "notebook GearIcons must be an HFlowContainer")
		if gear != null:
			t.assert_true(gear.get_theme_constant("h_separation") == 18,
					"notebook GearIcons flow h_separation must equal the original row separation (18), got %d" % gear.get_theme_constant("h_separation"))
		var hatch := nb.find_child("HatchIcons", true, false) as HFlowContainer
		t.assert_true(hatch != null, "notebook HatchIcons must be an HFlowContainer")
		if hatch != null:
			t.assert_true(hatch.get_theme_constant("h_separation") == 18,
					"notebook HatchIcons flow h_separation must equal the original row separation (18), got %d" % hatch.get_theme_constant("h_separation"))
		nb.call("close")
		nb.queue_free()
	var ask_scene := load("res://game/ui/ask_panel.tscn") as PackedScene
	t.assert_true(ask_scene != null, "ask_panel.tscn must load")
	if ask_scene != null:
		var ask := ask_scene.instantiate()
		_root().add_child(ask)
		ask.call("open_for", "shopkeeper")
		var chips := ask.get_node_or_null("AskBox/VBox/Chips") as HFlowContainer
		t.assert_true(chips != null, "ask Chips must be an HFlowContainer")
		if chips != null:
			t.assert_true(chips.get_theme_constant("h_separation") == 6,
					"ask Chips flow h_separation must equal the original row separation (6), got %d" % chips.get_theme_constant("h_separation"))
		ask.call("close")
		ask.queue_free()
	_restore_root()


func test_end_screen_fits_window(t) -> void:
	_restore_root()
	var end_scene := load("res://game/ui/end_screen.tscn") as PackedScene
	t.assert_true(end_scene != null, "end_screen.tscn must load")
	if end_scene == null:
		_restore_root()
		return
	var end := end_scene.instantiate()
	_root().add_child(end)
	end.call("open_with", {"name": "Golden Pond Koi", "length_cm": 55.0})
	var box := end.get_node_or_null("EndBox") as Control
	t.assert_true(box != null, "EndBox missing")
	var cont_btn := end.get_node_or_null("EndBox/VBox/ContinueButton") as Control
	t.assert_true(cont_btn != null, "end ContinueButton missing")
	if box != null and cont_btn != null:
		_fit_all_sizes(t, "end_screen", end, box, [cont_btn])
	end.queue_free()
	_restore_root()
