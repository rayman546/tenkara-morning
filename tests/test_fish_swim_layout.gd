extends Node
# Failing-test job j1-layout-tests: a SwimIcon must reserve the SAME footprint
# whether it shows a swim loop or a still, so swim fish and still fish take the
# same space in the catch panel and the notebook catalog.
#
# Contract under test (NOT yet implemented — every call is guarded/dynamic so the
# suite FAILs red and never SCRIPT ERRORs):
#   * SwimIcon.set_species(id) reserves the swim frame box (still size x 176/160 x
#     104/80, i.e. 176x104 for a 160x80 still) for BOTH swim and still species, so
#     custom_minimum_size is equal for fish_minnow_t1 (swim) and fish_ito_t4 (still),
#     before and after layout.
#   * A still is drawn centered in that box at its normal 1:1 art scale — the
#     drawn result is pinned, not the node shape: a TextureRect on the icon or a
#     descendant drawing the still with STRETCH_KEEP_CENTERED/STRETCH_SCALE
#     (native size, engine-centered), or a descendant sized exactly to the still
#     that a margin layout centers. KEEP_ASPECT_CENTERED is rejected: it scales
#     the 160x80 still up to 176x88.
#   * The HUD catch panel's combined minimum size is identical for a minnow catch
#     (swim) and an ito catch (still) — real path, like tests/test_fish_swim_anim.gd.
#   * In the notebook catalog, the cards/icons for a caught swim species and a
#     caught still species have equal height (still cards no longer sit higher).


const SWIM_ICON_PATH := "res://game/ui/swim_icon.gd"
const SWIM_SCALE := Vector2(176.0 / 160.0, 104.0 / 80.0)


# Headless test runs get no viewport sort pass, so a tiny container that lays
# every child out at its combined minimum size stands in for "after layout".
class MinSizer extends Container:
	func layout_children() -> void:
		for c in get_children():
			var ctl := c as Control
			if ctl != null:
				fit_child_in_rect(ctl, Rect2(Vector2.ZERO, ctl.get_combined_minimum_size()))


func _autoload(name: String) -> Node:
	var st := Engine.get_main_loop() as SceneTree
	if st == null or st.root == null:
		return null
	return st.root.get_node_or_null(name)


func _find_swim_icon(root: Node) -> Control:
	if root == null:
		return null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n := stack.pop_back() as Node
		for c in n.get_children():
			var cn := c as Node
			if cn == null:
				continue
			var sc := cn.get_script() as Script
			if sc != null and sc.resource_path == SWIM_ICON_PATH:
				return cn as Control
			stack.append(cn)
	return null


func _new_swim_icon() -> Control:
	if not ResourceLoader.exists(SWIM_ICON_PATH):
		return null
	var scr := load(SWIM_ICON_PATH) as Script
	if scr == null or not scr.can_instantiate():
		return null
	var raw: Object = scr.new()
	if raw != null and raw is Control:
		return raw as Control
	if raw != null:
		raw.free()
	return null


func _find_still_rect(icon: Control, still: Texture2D) -> TextureRect:
	# First TextureRect in the icon's subtree (icon itself included) that shows
	# the given still — the drawn node shape is an implementation detail.
	var stack: Array[Node] = [icon]
	while not stack.is_empty():
		var n := stack.pop_back() as Node
		if n == null:
			continue
		var tr := n as TextureRect
		if tr != null and _shows_still(tr.texture, still):
			return tr
		for c in n.get_children():
			stack.append(c)
	return null


func test_layout_icon_same_footprint_swim_vs_still(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload required")
	var icon_swim := _new_swim_icon()
	var icon_still := _new_swim_icon()
	t.assert_true(icon_swim != null, "game/ui/swim_icon.gd (SwimIcon) must exist")
	t.assert_true(icon_still != null, "game/ui/swim_icon.gd (SwimIcon) must exist")
	if icon_swim == null or icon_still == null:
		return
	for ic in [icon_swim, icon_still]:
		t.assert_true((ic as Control).has_method("set_species"), "SwimIcon must expose set_species(id)")
	if not icon_swim.has_method("set_species") or not icon_still.has_method("set_species"):
		icon_swim.free()
		icon_still.free()
		return

	icon_swim.call("set_species", "fish_minnow_t1")   # swim species
	icon_still.call("set_species", "fish_ito_t4")     # still-fallback species

	# The footprint is the swim frame box: still size x 176/160 x 104/80.
	var still: Texture2D = g.get_species_texture("fish_ito_t4")
	t.assert_true(still != null, "fish_ito_t4 still texture must load")
	if still == null:
		icon_swim.free()
		icon_still.free()
		return
	var expected: Vector2 = still.get_size() * SWIM_SCALE
	t.assert_eq(icon_still.custom_minimum_size, expected,
			"still-fallback SwimIcon must reserve the swim frame box (equal footprint)")
	t.assert_eq(icon_still.custom_minimum_size, icon_swim.custom_minimum_size,
			"swim and still species must have equal custom_minimum_size")

	# Equal size after layout: force a container pass and compare real sizes.
	var box := MinSizer.new()
	box.add_child(icon_swim)
	box.add_child(icon_still)
	(Engine.get_main_loop() as SceneTree).root.add_child(box)
	box.call("layout_children")
	t.assert_eq(icon_still.size, icon_swim.size, "swim and still icons must have equal size after layout")

	# The still is drawn centered at 1:1 art scale in the reserved box, not scaled
	# up to fill it. Node shape is NOT pinned: the icon itself need not be a
	# TextureRect. Accept a TextureRect on the icon or any descendant that draws
	# the still at native size (STRETCH_KEEP_CENTERED / STRETCH_SCALE — engine-
	# centered), or a descendant sized exactly to the still that a margin/child
	# layout centers. KEEP_ASPECT_CENTERED is the old wrong behavior (scales the
	# 160x80 still up to 176x88) and must not pass.
	var still_rect := _find_still_rect(icon_still, still)
	t.assert_true(still_rect != null, "still-fallback icon must draw its 160x80 still somewhere in its subtree")
	if still_rect != null:
		# native_centered: the engine centers the texture itself. KEEP_CENTERED always
		# draws at native size; SCALE only counts when the rect is exactly the still's
		# size (a SCALE rect stretched to 176x104 is the old scaled-up behavior).
		var native_centered: bool = false
		if still_rect.stretch_mode == TextureRect.STRETCH_KEEP_CENTERED and still_rect.texture == still:
			native_centered = true
		elif still_rect.stretch_mode == TextureRect.STRETCH_KEEP_ASPECT_CENTERED \
				and still_rect.texture != still \
				and still_rect.texture.get_size() == still.get_size() * SWIM_SCALE \
				and still_rect.size == still_rect.texture.get_size():
			# Padded still (symmetric margins, checked by _shows_still) aspect-fit
			# into a box of exactly its own size: 1:1 art scale, centered.
			native_centered = true
		elif still_rect.stretch_mode == TextureRect.STRETCH_SCALE and still_rect.size == still.get_size():
			native_centered = true
		# sized_to_still: a descendant sized exactly to the still, centered in the
		# reserved footprint by its layout. Force the layout chain and check the
		# child's center matches the icon's center within 1 px.
		var n: Node = still_rect.get_parent()
		while n != null:
			if n is Container:
				n.call("layout_children")
			n = n.get_parent()
		var footprint_center: Vector2 = icon_still.get_global_rect().get_center()
		var still_center: Vector2 = still_rect.get_global_rect().get_center()
		var sized_to_still: bool = (still_rect.size == still.get_size()
				or still_rect.get_combined_minimum_size() == still.get_size()) \
				and footprint_center.distance_to(still_center) <= 1.0
		t.assert_true(native_centered or sized_to_still,
				"still must draw at 1:1 art scale, centered in the box (KEEP_ASPECT_CENTERED scaling it up is wrong)")

	box.queue_free()
	icon_swim.free()
	icon_still.free()


func test_layout_catch_panel_min_size_equal_minnow_vs_ito(t) -> void:
	var f := _autoload("Fishing")
	var hud_scene := load("res://game/ui/fishing_hud.tscn") as PackedScene
	t.assert_true(f != null and hud_scene != null, "Fishing autoload + fishing_hud.tscn required")
	if f == null or hud_scene == null:
		return
	var hud := hud_scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var panel: Control = hud.get_node_or_null("CatchPanel") as Control
	t.assert_true(panel != null, "CatchPanel node missing in HUD")
	if panel == null:
		f.state = ""
		hud.queue_free()
		return

	var prev_state: String = f.state
	var prev_catch: Dictionary = f.current_catch.duplicate()
	f.state = "CAUGHT"

	f.current_catch = {"species_id": "fish_minnow_t1", "name": "Ugui", "tier": 1, "length_cm": 9.5}
	hud._process(0.016)
	var min_size_swim: Vector2 = panel.call("get_combined_minimum_size")

	f.current_catch = {"species_id": "fish_ito_t4", "name": "Ito", "tier": 4, "length_cm": 30.0}
	hud._process(0.016)
	var min_size_still: Vector2 = panel.call("get_combined_minimum_size")

	t.assert_eq(min_size_still, min_size_swim,
			"catch panel minimum size must be identical for a swim catch and a still catch")

	f.state = prev_state
	f.current_catch = prev_catch
	hud.queue_free()


func test_layout_notebook_catalog_heights_equal(t) -> void:
	var j := _autoload("Journal")
	var nb_scene := load("res://game/ui/notebook_panel.tscn") as PackedScene
	t.assert_true(j != null and nb_scene != null, "Journal autoload + notebook_panel.tscn required")
	if j == null or nb_scene == null:
		return
	j.call("clear")
	j.call("record", {"species_id": "fish_minnow_t1", "name": "Ugui", "tier": 1, "length_cm": 9.5}, "stream")
	j.call("record", {"species_id": "fish_ito_t4", "name": "Ito", "tier": 4, "length_cm": 30.0}, "stream")
	var nb := nb_scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(nb)
	nb.call("refresh")
	var grid: Control = nb.find_child("CatalogGrid", true, false) as Control
	t.assert_true(grid != null, "CatalogGrid node missing in NotebookPanel")
	if grid == null:
		j.call("clear")
		nb.queue_free()
		return
	var card_swim := grid.find_child("fish_minnow_t1", true, false) as Control
	var card_still := grid.find_child("fish_ito_t4", true, false) as Control
	t.assert_true(card_swim != null, "CatalogGrid missing fish_minnow_t1 card")
	t.assert_true(card_still != null, "CatalogGrid missing fish_ito_t4 card")
	if card_swim == null or card_still == null:
		j.call("clear")
		nb.queue_free()
		return

	var icon_swim := _find_swim_icon(card_swim)
	var icon_still := _find_swim_icon(card_still)
	t.assert_true(icon_swim != null, "fish_minnow_t1 entry must carry a SwimIcon")
	t.assert_true(icon_still != null, "fish_ito_t4 entry must carry a SwimIcon")
	if icon_swim != null and icon_still != null:
		t.assert_eq(icon_still.call("get_combined_minimum_size"), icon_swim.call("get_combined_minimum_size"),
				"catalog icons must reserve equal space for a still species and a swim species")
	t.assert_eq(card_still.call("get_combined_minimum_size").y, card_swim.call("get_combined_minimum_size").y,
			"catalog card heights must match so still rows do not sit higher than swim rows")
	j.call("clear")
	nb.queue_free()

# Regression (orchestrator 2026-12-16, j1 frames): the catch panel drew the
# still Ito at 1x while swim fish drew at 2x, because SwimIcon scaled the node
# and Containers reset a child's scale on every sort. A still must reach the
# icon's art scale through the same aspect-fit geometry as a swim frame: a
# 176x104 (padded) texture, node scale ONE, keep-aspect-centered stretch.
func test_layout_catch_still_survives_container_sort(t) -> void:
	var f := _autoload("Fishing")
	var hud_scene := load("res://game/ui/fishing_hud.tscn") as PackedScene
	t.assert_true(f != null and hud_scene != null, "Fishing autoload + fishing_hud.tscn required")
	if f == null or hud_scene == null:
		return
	var hud := hud_scene.instantiate()
	(Engine.get_main_loop() as SceneTree).root.add_child(hud)
	var icon := _find_swim_icon(hud.get_node_or_null("CatchPanel"))
	t.assert_true(icon != null, "SwimIcon missing in CatchPanel")
	var prev_state: String = f.state
	var prev_catch: Dictionary = f.current_catch.duplicate()
	if icon != null:
		f.state = "CAUGHT"
		f.current_catch = {"species_id": "fish_ito_t4", "name": "Ito", "tier": 4, "length_cm": 30.0}
		hud._process(0.016)
		# Force the containers above the icon to sort (they reset child scale).
		var chain: Array[Container] = []
		var p := icon.get_parent()
		while p != null and p != hud:
			if p is Container:
				chain.push_front(p as Container)
			p = p.get_parent()
		for c in chain:
			c.notification(Container.NOTIFICATION_SORT_CHILDREN)
		var tr := icon as TextureRect
		t.assert_eq(icon.scale, Vector2.ONE, "SwimIcon must not rely on node scale (containers reset it)")
		t.assert_true(tr != null and tr.texture != null, "still fallback must set a texture")
		if tr != null and tr.texture != null:
			t.assert_eq(tr.texture.get_size(), Vector2(176, 104),
					"still fallback is padded to the swim frame geometry (176x104)")
			t.assert_eq(tr.stretch_mode, TextureRect.STRETCH_KEEP_ASPECT_CENTERED,
					"still and swim frames share the aspect-fit stretch")
		var swim_icon_min: Vector2 = icon.custom_minimum_size
		t.assert_eq(swim_icon_min, Vector2(352, 208), "catch panel footprint stays 2x the 176x104 box")
	f.state = prev_state
	f.current_catch = prev_catch
	hud.queue_free()

# A still fallback may be the still itself or the still padded to the swim frame
# geometry (SwimIcon.padded_still: an AtlasTexture over the whole still with
# symmetric 8/12 px margins per 160x80) — both show exactly the still's pixels.
func _shows_still(tex: Texture2D, still: Texture2D) -> bool:
	if tex == null or still == null:
		return false
	if tex == still:
		return true
	var at := tex as AtlasTexture
	if at == null or at.atlas != still or at.region != Rect2(Vector2.ZERO, still.get_size()):
		return false
	var pad: Vector2 = still.get_size() * (Vector2(176.0 / 160.0, 104.0 / 80.0) - Vector2.ONE) * 0.5
	pad = pad.round()
	return at.margin == Rect2(pad, pad * 2.0)
