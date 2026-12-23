extends RefCounted
# nonfinite-2: the renderer flood "Condition \"!v.is_finite()\" is true. at
# instance_set_transform (renderer_scene_cull.cpp:1000) seen in a real reed_marsh
# session (autumn 16:00 rain, IDLE, two fish kept, after cast/fight/land + wading).
#
# Cause: a fish shadow wandered to the pier_drop lane edge at (-5.85, 0.286), which
# sits under the pier bridge deck. AreaGeo.ground_y is the deck there, so
# water_level() reads dry (NAN) -- correct for walking, but _update_shadow_visuals
# wrote Vector3(p.x, NAN + 0.01, p.z) into the shadow node's global_transform every
# frame: the renderer rejected the transform and flooded the log. The fight shadow
# (_fish_shadow.position from water_y_at) had the same unguarded consumption.
#
# This test drives the exact case headless: one visible shadow parked at that dry
# point, _update_shadow_visuals once, then every FishShadow node must keep a finite
# global transform (and the dry shadow must be hidden, not NaN-placed). RED before
# the fix (the node's transform is NaN), GREEN after.

const REED_MARSH_SCENE := "res://game/scenes/reed_marsh.tscn"
const AREA_ID := "reed_marsh"
# The shadow position from the flooded session (FishShadow_14, pier_drop lane edge,
# under the pier deck): water_level() is dry there because ground_y is the deck.
const DRY_SHADOW_POS := Vector3(-5.85, 0.0, 0.2857)


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func test_dry_pier_shadow_keeps_finite_transform(t) -> void:
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	t.assert_true(g != null and fsh != null, "Game and Fishing autoloads must exist")
	if g == null or fsh == null:
		return
	var data: Dictionary = g.call("load_area", AREA_ID)
	t.assert_true(not data.is_empty(), "reed_marsh area data must load")
	if data.is_empty():
		return
	# Precondition of the case: the spot is dry for water_level (bridge deck ground).
	var geo := AreaGeo.for_area(data)
	t.assert_true(is_nan(geo.water_level(DRY_SHADOW_POS.x, DRY_SHADOW_POS.z)),
		"precondition: water_level at the pier-edge shadow spot (%s) must read dry (NAN) under the deck" % str(DRY_SHADOW_POS))
	if not is_nan(geo.water_level(DRY_SHADOW_POS.x, DRY_SHADOW_POS.z)):
		return
	# The area scene with its shadow visuals.
	var root := (Engine.get_main_loop() as SceneTree).root
	var area := (load(REED_MARSH_SCENE) as PackedScene).instantiate() as Node3D
	t.assert_true(area != null, "reed_marsh must instantiate")
	if area == null:
		return
	root.add_child(area)
	# One visible shadow parked at the dry point.
	fsh.call("reset")
	fsh.call("ensure_shadows", data)
	var model: Variant = fsh.get("shadows")
	t.assert_true(model != null, "Fishing must own a FishShadows model for reed_marsh")
	if model == null:
		area.free()
		return
	var list: Array = model.call("shadows")
	t.assert_true(not list.is_empty(), "the shadow model must seed at least one shadow")
	if list.is_empty():
		area.free()
		return
	var s: Dictionary = list[0]
	s["pos"] = DRY_SHADOW_POS
	s["visible"] = true
	# One visual-update pass, then no node may carry a non-finite transform.
	area.call("_update_shadow_visuals", 1.0 / 60.0)
	var bad: Array = []
	for n in area.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name.begins_with("FishShadow") and not mi.global_transform.is_finite():
			bad.append(mi.name)
	t.assert_true(bad.is_empty(),
		"fish-shadow nodes must keep finite transforms at a dry spot (non-finite: %s)" % str(bad))
	# The dry shadow is hidden, not placed at NaN.
	var dry_node: MeshInstance3D = null
	for n in area.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi.name.begins_with("FishShadow"):
			dry_node = mi
			break
	if dry_node != null:
		t.assert_true(not dry_node.visible, "a shadow with no water surface must be hidden, not NaN-placed")
	area.free()