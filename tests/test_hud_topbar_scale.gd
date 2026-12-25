extends RefCounted

# Failing-test job hud-scale-tests: the HUD top bar must survive small windows
# and long status strings (docs/design/2026-12-18-hud-topbar-scale.md).
#
# Contract under test (written against the FIXED behaviour, so it is RED on
# current code): at viewport sizes 1280x720, 1024x576 and 800x600, with a
# 60+ char StatusLabel string, TopLeftPanel and TopRightPanel must never
# overlap, and CoinIcon / CoinLabel must stay fully inside TopLeftPanel.
#
# Headless unit runs get no viewport sort pass (see tests/test_fish_swim_layout.gd),
# so each HBox is sorted with an explicit NOTIFICATION_SORT_CHILDREN; the
# top-level panel rects resolve from win.size synchronously.


const LONG_STATUS := "Drifting · South Riffle of the Willowbend Pool · Sakasa Kebari"
# Real hatch string from Stairstep Falls (hud-coins job): at 08:00 the panels
# grew into the coin counter; the coins must always win.
const LONG_HATCH := "Blue-Winged Olive, Golden Stonefly Nymph"
const LONG_COINS := "99999"
# hud-width fixture: four real insect names make the right panel's full content
# width (~877 px) wider than the 800 px content-scale viewport, so measuring
# against the 1600 px WINDOW mis-allocates it and it leaves the viewport.
const LONG_HATCH_WIDE := "Blue-Winged Olive, Golden Stonefly Nymph, Tan Caddis, Stream Midge"


func _root() -> SceneTree:
	return Engine.get_main_loop() as SceneTree


func _check_size(t, win: Window, size: Vector2i) -> void:
	win.size = size
	var hud_scene: PackedScene = load("res://game/ui/fishing_hud.tscn") as PackedScene
	t.assert_true(hud_scene != null, "fishing_hud.tscn must load")
	if hud_scene == null:
		return
	var hud: CanvasLayer = hud_scene.instantiate() as CanvasLayer
	_root().root.add_child(hud)
	var tl: PanelContainer = hud.get_node("TopLeftPanel") as PanelContainer
	var tr: PanelContainer = hud.get_node("TopRightPanel") as PanelContainer
	var status: Label = hud.get_node("TopLeftPanel/HBox/StatusLabel") as Label
	t.assert_true(status != null, "TopLeftPanel/HBox/StatusLabel must exist")
	if status == null:
		hud.queue_free()
		return
	status.text = LONG_STATUS
	tl.get_node("HBox").notification(Container.NOTIFICATION_SORT_CHILDREN)
	tr.get_node("HBox").notification(Container.NOTIFICATION_SORT_CHILDREN)
	var tl_rect: Rect2 = tl.get_global_rect()
	var tr_rect: Rect2 = tr.get_global_rect()
	var ctx: String = " at %dx%d" % [size.x, size.y]
	# No overlap: TopLeftPanel right edge <= TopRightPanel left edge.
	t.assert_true(tl_rect.end.x <= tr_rect.position.x,
			"TopLeftPanel (right edge %.1f) must not overlap TopRightPanel (left edge %.1f)%s"
			% [tl_rect.end.x, tr_rect.position.x, ctx])
	for node_path in ["TopLeftPanel/HBox/CoinIcon", "TopLeftPanel/HBox/CoinLabel"]:
		var ctl: Control = hud.get_node(node_path) as Control
		t.assert_true(tl_rect.encloses(ctl.get_global_rect()),
				"%s rect %s must stay fully inside TopLeftPanel rect %s%s"
				% [node_path, str(ctl.get_global_rect()), str(tl_rect), ctx])
	hud.queue_free()


func test_hud_topbar_no_overlap_at_supported_sizes(t) -> void:
	var st := _root()
	if st == null or st.root == null:
		t.assert_true(false, "SceneTree root missing")
		return
	var win: Window = st.root as Window
	var old_size: Vector2i = win.size
	t.assert_true(LONG_STATUS.length() >= 60, "test fixture must use a 60+ char status string")
	for size in [Vector2i(1280, 720), Vector2i(1024, 576), Vector2i(800, 600)]:
		_check_size(t, win, size)
	win.size = old_size


# hud-coins job: with a real long hatch string (Stairstep Falls 08:00), a long
# status and a 5-digit coin count, the panels must not overlap, CoinIcon and
# CoinLabel must stay fully inside TopLeftPanel, and TopRightPanel must stay
# fully inside the window - at 1600x900, 1280x720, 1024x576 and 800x600.
# The fix must expose a synchronous relayout entry point (relayout_topbar())
# that fishing_hud.gd also calls from refresh() when its cached inputs change.
func _check_size_coins(t, win: Window, size: Vector2i) -> void:
	win.size = size + Vector2i(1, 1)
	win.size = size
	var hud_scene: PackedScene = load("res://game/ui/fishing_hud.tscn") as PackedScene
	t.assert_true(hud_scene != null, "fishing_hud.tscn must load")
	if hud_scene == null:
		return
	var hud: CanvasLayer = hud_scene.instantiate() as CanvasLayer
	_root().root.add_child(hud)
	var tl: PanelContainer = hud.get_node("TopLeftPanel") as PanelContainer
	var tr: PanelContainer = hud.get_node("TopRightPanel") as PanelContainer
	var status: Label = hud.get_node("TopLeftPanel/HBox/StatusLabel") as Label
	var world: Label = hud.get_node("TopRightPanel/HBox/WorldLabel") as Label
	var coin_label: Label = hud.get_node("TopLeftPanel/HBox/CoinLabel") as Label
	t.assert_true(status != null and world != null and coin_label != null,
			"StatusLabel/WorldLabel/CoinLabel must exist")
	if status == null or world == null or coin_label == null:
		hud.queue_free()
		return
	status.text = LONG_STATUS
	world.text = LONG_HATCH
	coin_label.text = LONG_COINS
	hud.call("relayout_topbar")
	tl.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	tr.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	var tl_rect: Rect2 = tl.get_global_rect()
	var tr_rect: Rect2 = tr.get_global_rect()
	var vp: Viewport = (win as Node).get_viewport()
	var ctx: String = " at %dx%d" % [size.x, size.y]
	t.assert_true(tl_rect.end.x <= tr_rect.position.x,
			"TopLeftPanel (right edge %.1f) must not overlap TopRightPanel (left edge %.1f)%s"
			% [tl_rect.end.x, tr_rect.position.x, ctx])
	if vp != null:
		var vp_rect: Rect2 = vp.get_visible_rect()
		t.assert_true(vp_rect.encloses(tr_rect),
				"TopRightPanel rect %s must stay fully inside the window %s%s"
				% [str(tr_rect), str(vp_rect), ctx])
	for node_path in ["TopLeftPanel/HBox/CoinIcon", "TopLeftPanel/HBox/CoinLabel"]:
		var ctl: Control = hud.get_node(node_path) as Control
		t.assert_true(tl_rect.encloses(ctl.get_global_rect()),
				"%s rect %s must stay fully inside TopLeftPanel rect %s%s"
				% [node_path, str(ctl.get_global_rect()), str(tl_rect), ctx])
	# The hatch text must actually be drawn (review 2): at 1600x900 and
	# 1280x720 the full hatch name fits beside the coins, so WorldLabel must
	# get its full text width; StatusLabel must not be collapsed to its
	# ellipsis minimum wherever there is room for it (1024 and up).
	var world_w: float = world.get_global_rect().size.x
	if size.x >= 1280:
		var full_w: float = _label_text_width(world)
		t.assert_true(world_w >= full_w - 1.0,
				"WorldLabel must show the full hatch at %dx%d (width %.1f of %.1f)%s"
				% [size.x, size.y, world_w, full_w, ctx])
	if size.x >= 1024:
		t.assert_true(status.get_global_rect().size.x >= 40.0,
				"StatusLabel must not be collapsed at %dx%d (width %.1f)%s"
				% [size.x, size.y, status.get_global_rect().size.x, ctx])
	hud.queue_free()


# Independent copy of the label text measurement (test side, not shared with
# the implementation) used by the "full hatch visible" assertions.
func _label_text_width(label: Label) -> float:
	var font: Font = label.get_theme_font("font")
	if font == null:
		return 0.0
	return font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, \
			label.get_theme_font_size("font_size")).x


func _settle_hud(hud: CanvasLayer) -> void:
	for path in ["TopLeftPanel", "TopRightPanel"]:
		(hud.get_node(path) as Node).propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)


# Review 2: the layout must follow refresh() when the hatch text, the coins or
# the window width change - not only a manual relayout_topbar() call. The real
# autoloads (Fishing/Game/Clock/Hatch) exist in the unit-test tree, so the test
# drives them: cascade_steps at 08:00 spring is the Stairstep Falls hatch that
# produced the original bug ("Blue-Winged Olive, Golden Stonefly Nymph").
func test_topbar_relayout_follows_refresh_inputs(t) -> void:
	var st := _root()
	if st == null or st.root == null:
		t.assert_true(false, "SceneTree root missing")
		return
	var win: Window = st.root as Window
	var game: Node = st.root.get_node("Game")
	var clock: Node = st.root.get_node("Clock")
	t.assert_true(game != null and clock != null, "Game/Clock autoloads must exist in tests")
	if game == null or clock == null:
		return
	var old_area: String = game.current_area_id
	var old_hour: float = clock.hour
	game.current_area_id = "cascade_steps"
	clock.hour = 8.0
	var old_size: Vector2i = win.size
	var hud: CanvasLayer = (load("res://game/ui/fishing_hud.tscn") as PackedScene).instantiate() as CanvasLayer
	st.root.add_child(hud)
	var tl: PanelContainer = hud.get_node("TopLeftPanel") as PanelContainer
	var tr: PanelContainer = hud.get_node("TopRightPanel") as PanelContainer
	var world: Label = hud.get_node("TopRightPanel/HBox/WorldLabel") as Label
	var coin_label: Label = hud.get_node("TopLeftPanel/HBox/CoinLabel") as Label
	t.assert_true(world != null and coin_label != null, "WorldLabel/CoinLabel must exist")
	if world == null or coin_label == null:
		hud.queue_free()
		game.current_area_id = old_area
		clock.hour = old_hour
		return
	win.size = Vector2i(1601, 901)
	win.size = Vector2i(1600, 900)
	hud.call("refresh")
	_settle_hud(hud)
	t.assert_true(world.text == LONG_HATCH,
			"refresh() must resolve the real Stairstep Falls hatch names, got %s" % world.text)
	var full_w: float = _label_text_width(world)
	t.assert_true(world.get_global_rect().size.x >= full_w - 1.0,
			"WorldLabel must show the full hatch at 1600x900 (width %.1f of %.1f)"
			% [world.get_global_rect().size.x, full_w])
	# Window shrink: refresh() must relayout by itself.
	win.size = Vector2i(1025, 577)
	win.size = Vector2i(1024, 576)
	hud.call("refresh")
	_settle_hud(hud)
	t.assert_true(tl.get_global_rect().end.x <= tr.get_global_rect().position.x,
			"panels must not overlap after a window-size-change relayout via refresh()")
	t.assert_true(tl.get_global_rect().encloses(coin_label.get_global_rect()),
			"CoinLabel must stay inside TopLeftPanel after a window-size-change relayout via refresh()")
	t.assert_true(world.get_global_rect().size.x >= full_w - 1.0,
			"WorldLabel must still show the full hatch at 1024x576 (width %.1f of %.1f)"
			% [world.get_global_rect().size.x, full_w])
	# Coin text change: refresh() must relayout again and keep the coins inside.
	coin_label.text = LONG_COINS
	hud.call("refresh")
	_settle_hud(hud)
	t.assert_true(tl.get_global_rect().encloses(coin_label.get_global_rect()),
			"CoinLabel must stay inside TopLeftPanel after a coin-text relayout via refresh()")
	t.assert_true(tl.get_global_rect().end.x <= tr.get_global_rect().position.x,
			"panels must not overlap after a coin-text relayout via refresh()")
	hud.queue_free()
	win.size = old_size
	game.current_area_id = old_area
	clock.hour = old_hour


# hud-width job: the top bar must be measured against the VIEWPORT's visible
# rect, not the WINDOW. tools/gshot_driver.gd forces a content size inside a
# larger window (content scale VIEWPORT + aspect IGNORE); a window wider than
# the viewport made fishing_hud.gd think it had room it did not have and the
# coins got covered again. RED on current code (window width), GREEN once
# relayout_topbar()/refresh() read get_viewport().get_visible_rect().size.x.
func _restore_win_scale(win: Window, old_size: Vector2i, old_mode: Window.ContentScaleMode,
		old_aspect: Window.ContentScaleAspect, old_content_size: Vector2i) -> void:
	win.content_scale_mode = old_mode
	win.content_scale_aspect = old_aspect
	win.content_scale_size = old_content_size
	win.size = old_size


func test_hud_topbar_uses_viewport_width_not_window(t) -> void:
	var st := _root()
	if st == null or st.root == null:
		t.assert_true(false, "SceneTree root missing")
		return
	var win: Window = st.root as Window
	var old_size: Vector2i = win.size
	var old_mode: Window.ContentScaleMode = win.content_scale_mode
	var old_aspect: Window.ContentScaleAspect = win.content_scale_aspect
	var old_content_size: Vector2i = win.content_scale_size
	win.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	win.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	win.content_scale_size = Vector2i(800, 600)
	win.size = Vector2i(1601, 901)
	win.size = Vector2i(1600, 900)
	var hud_scene: PackedScene = load("res://game/ui/fishing_hud.tscn") as PackedScene
	t.assert_true(hud_scene != null, "fishing_hud.tscn must load")
	if hud_scene == null:
		_restore_win_scale(win, old_size, old_mode, old_aspect, old_content_size)
		return
	var hud: CanvasLayer = hud_scene.instantiate() as CanvasLayer
	st.root.add_child(hud)
	var tl: PanelContainer = hud.get_node("TopLeftPanel") as PanelContainer
	var tr: PanelContainer = hud.get_node("TopRightPanel") as PanelContainer
	var status: Label = hud.get_node("TopLeftPanel/HBox/StatusLabel") as Label
	var world: Label = hud.get_node("TopRightPanel/HBox/WorldLabel") as Label
	var coin_label: Label = hud.get_node("TopLeftPanel/HBox/CoinLabel") as Label
	t.assert_true(status != null and world != null and coin_label != null,
			"StatusLabel/WorldLabel/CoinLabel must exist")
	if status == null or world == null or coin_label == null:
		_restore_win_scale(win, old_size, old_mode, old_aspect, old_content_size)
		hud.queue_free()
		return
	status.text = LONG_STATUS
	world.text = LONG_HATCH_WIDE
	coin_label.text = LONG_COINS
	hud.call("relayout_topbar")
	tl.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	tr.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	var tl_rect: Rect2 = tl.get_global_rect()
	var tr_rect: Rect2 = tr.get_global_rect()
	var vp_rect: Rect2 = (win as Node).get_viewport().get_visible_rect()
	t.assert_true(tl_rect.end.x <= tr_rect.position.x,
			("TopLeftPanel (right edge %.1f) must not overlap TopRightPanel (left edge %.1f) " +
			"when the window (1600x900) is wider than the content-scale viewport (800x600)")
			% [tl_rect.end.x, tr_rect.position.x])
	t.assert_true(tl_rect.encloses(coin_label.get_global_rect()),
			("CoinLabel rect %s must stay fully inside TopLeftPanel rect %s with a 1600x900 " +
			"window and an 800x600 viewport") % [str(coin_label.get_global_rect()), str(tl_rect)])
	t.assert_true(vp_rect.encloses(tr_rect),
			("TopRightPanel rect %s must stay fully inside the visible rect %s with a 1600x900 " +
			"window and an 800x600 viewport") % [str(tr_rect), str(vp_rect)])
	_restore_win_scale(win, old_size, old_mode, old_aspect, old_content_size)
	hud.queue_free()


func test_hud_topbar_coins_win_with_long_hatch(t) -> void:
	var st := _root()
	if st == null or st.root == null:
		t.assert_true(false, "SceneTree root missing")
		return
	var win: Window = st.root as Window
	var old_size: Vector2i = win.size
	t.assert_true(LONG_HATCH.length() >= 30, "test fixture must use a 30+ char hatch string")
	for size in [Vector2i(1600, 900), Vector2i(1280, 720), Vector2i(1024, 576), Vector2i(800, 600)]:
		_check_size_coins(t, win, size)
	win.size = old_size