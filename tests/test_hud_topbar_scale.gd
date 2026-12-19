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