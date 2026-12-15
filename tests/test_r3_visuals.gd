extends RefCounted

# R3 visuals: hi-vis ribbon line material, tapered ribbon rod, boat-wake
# ripples (DragWake) and nose-down rod tip under drag tension
# (docs/archive/FISHING-REWORK.md). Drives the real Fishing code path and the real
# stream.tscn node so tests FAIL cleanly while the feature is missing.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _make_area(t) -> Node:
	var g := _autoload("Game")
	var f := _autoload("Fishing")
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return null
	g.load_area("stream2")
	f.reset()
	f.set_seed(4)
	var scene := load("res://game/scenes/stream2.tscn") as PackedScene
	t.assert_true(scene != null, "stream2.tscn must load")
	if scene == null:
		return null
	var area: Node = scene.instantiate()
	t.assert_true(area != null, "stream2.tscn must instantiate")
	if area == null:
		return null
	(Engine.get_main_loop() as SceneTree).root.add_child(area)
	t.assert_true(area is Node3D, "stream root must be a Node3D")
	return area


func _cleanup(area: Node, f: Node) -> void:
	if area != null:
		area.queue_free()
	if f != null:
		f.natural_bites_enabled = true
		f.reset()


func _drift(t, f: Node, target: Vector3) -> bool:
	t.assert_true(f.has_method("set_rod_tip_height"), "Fishing.set_rod_tip_height(height) must exist")
	t.assert_true(f.has_method("cast_to"), "Fishing.cast_to(target) must exist")
	if not (f.has_method("set_rod_tip_height") and f.has_method("cast_to")):
		return false
	f.natural_bites_enabled = false
	f.cast_to(target)
	f.advance_time(0.4)
	t.assert_eq(f.get_state(), "DRIFTING", "fly drifts after cast lands")
	return f.get_state() == "DRIFTING"


func test_stream_has_drag_wake_and_ribbon_materials(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null:
		_cleanup(area, f)
		return
	var wake := area.get_node_or_null("DragWake") as MeshInstance3D
	t.assert_true(wake != null, "stream must have a DragWake MeshInstance3D node")
	var line := area.get_node_or_null("FishingLine") as MeshInstance3D
	var rod := area.get_node_or_null("ProceduralRod") as MeshInstance3D
	t.assert_true(line != null, "stream must have a FishingLine MeshInstance3D node")
	t.assert_true(rod != null, "stream must have a ProceduralRod MeshInstance3D node")
	if line != null:
		var lmat := line.material_override as BaseMaterial3D
		t.assert_true(lmat != null, "FishingLine needs a material_override")
		if lmat != null:
			t.assert_true(bool(lmat.vertex_color_use_as_albedo), "FishingLine material must use vertex colors as albedo (hi-vis ribbon)")
			t.assert_eq(int(lmat.cull_mode), int(BaseMaterial3D.CULL_DISABLED), "FishingLine material must be double-sided (ribbon)")
	if rod != null:
		var rmat := rod.material_override as BaseMaterial3D
		t.assert_true(rmat != null, "ProceduralRod needs a material_override")
		if rmat != null:
			t.assert_eq(int(rmat.cull_mode), int(BaseMaterial3D.CULL_DISABLED), "ProceduralRod material must be double-sided (tapered ribbon)")
	_cleanup(area, f)


func test_clean_drift_zero_ripples_vs_dragged_wake_and_ribbons(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null:
		_cleanup(area, f)
		return
	if not _drift(t, f, Vector3(-4.8, -0.04, -2.0)):
		_cleanup(area, f)
		return
	var wake := area.get_node_or_null("DragWake") as MeshInstance3D
	t.assert_true(wake != null, "stream must have a DragWake MeshInstance3D node")
	if wake == null:
		_cleanup(area, f)
		return
	# Clean dead drift at a tip inside the sweet-spot band: no boat-wake ripples.
	f.set_rod_tip_height(0.70)
	for _i in range(5):
		f.advance_time(0.2)
	area.call("_update_fishing_visuals", 0.016)
	t.assert_true(
		(not bool(wake.visible)) or wake.mesh.get_surface_count() == 0,
		"clean drift must produce no wake ripples (DragWake hidden or empty), got visible=%s surfaces=%s" % [str(wake.visible), str(wake.mesh.get_surface_count())]
	)
	# The line and rod still draw as triangle-strip ribbons during drift.
	for nm in ["FishingLine", "ProceduralRod"]:
		var mi := area.get_node_or_null(nm) as MeshInstance3D
		t.assert_true(mi != null and mi.mesh is ImmediateMesh, nm + " must draw with an ImmediateMesh")
		if mi != null and mi.mesh is ImmediateMesh:
			t.assert_true((mi.mesh as ImmediateMesh).get_surface_count() > 0, nm + " mesh must have surfaces during drift")
			t.assert_eq(int((mi.mesh as ImmediateMesh).surface_get_primitive_type(0)), int(Mesh.PRIMITIVE_TRIANGLE_STRIP), nm + " ribbon must be a triangle strip")
	# Low tip: drag builds, boat-wake ripples appear.
	f.set_rod_tip_height(0.05)
	for _i in range(15):
		f.advance_time(0.2)
	area.call("_update_fishing_visuals", 0.016)
	t.assert_true(bool(wake.visible), "dragged drift must show the DragWake node")
	t.assert_true(wake.mesh.get_surface_count() > 0, "dragged drift must build wake ripple geometry, got %s surfaces" % str(wake.mesh.get_surface_count()))
	_cleanup(area, f)


func test_dragged_drift_noses_rod_tip_down(t) -> void:
	var f := _autoload("Fishing")
	var area := _make_area(t)
	if area == null:
		_cleanup(area, f)
		return
	if not _drift(t, f, Vector3(-4.8, -0.04, -2.0)):
		_cleanup(area, f)
		return
	t.assert_true(area.has_method("get_rod_tip_world_pos"), "area must expose get_rod_tip_world_pos()")
	if not area.has_method("get_rod_tip_world_pos"):
		_cleanup(area, f)
		return
	var d: RefCounted = f.drift
	t.assert_true("drag_tension" in d, "FishingDrift.drag_tension must exist")
	if not ("drag_tension" in d):
		_cleanup(area, f)
		return
	f.set_rod_tip_height(0.60)
	d.set("drag_tension", 0.0)
	area.call("_update_fishing_visuals", 0.016)
	var tip_clean: Vector3 = area.call("get_rod_tip_world_pos")
	d.set("drag_tension", 0.85)
	area.call("_update_fishing_visuals", 0.016)
	var tip_drag: Vector3 = area.call("get_rod_tip_world_pos")
	t.assert_true(
		tip_drag.y < tip_clean.y - 0.05,
		"drag tension must nose the rod tip down: clean y=%s vs dragged y=%s" % [str(tip_clean.y), str(tip_drag.y)]
	)
	_cleanup(area, f)