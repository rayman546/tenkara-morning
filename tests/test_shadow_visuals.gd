extends RefCounted
# Failing test: fish-shadow visuals (docs/design/2026-12-22-two-view-camera-fish-shadows.md,
# build job 6). Reed Marsh gains fish_shadows: true; Fishing.ensure_shadows runs on area
# load; AreaBase draws one flat dark fish-shaped MeshInstance3D per VISIBLE shadow, named
# FishShadow_<id>, at water_y_at(x,z)+0.01, length FishShadows.shadow_length_m, facing the
# shadow's dir; wading the angler near a shadow (radius shadow_wade_radius_m 1.2, scare
# shadow_scare_s 11) darts it 0.8 m, fades it and hides it; the existing FIGHTING shadow
# sits at the fish's water level instead of a fixed y=-0.02; stream2 draws no FishShadow_*
# nodes at all. Red until the visuals build lands; new APIs are reached dynamically
# (has_method + get) so failures are assertion lines, not parse errors.


const REED_MARSH_SCENE := "res://game/scenes/reed_marsh.tscn"
const STREAM2_SCENE := "res://game/scenes/stream2.tscn"
const SETTLE_FRAMES := 60
# Design numbers (Topher's decisions): shadow length formula, wade scare.
const WADE_RADIUS_M := 1.2
const WADE_SCARE_S := 11.0


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _game() -> Node:
	return _autoload("Game")


func _fishing() -> Node:
	return _autoload("Fishing")


func _settle(area: Node3D, frames: int = SETTLE_FRAMES) -> void:
	for _i in frames:
		area._process(1.0 / 60.0)


func _spawn_area(scene_path: String) -> Node3D:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(scene_path) as PackedScene
	var area := scene.instantiate() as Node3D
	root.add_child(area)
	return area


## Fishing.shadows is the FishShadows model (null when the area is not shadowed).
func _shadow_model(f: Node) -> Variant:
	return f.get("shadows")


func _shadow_list(f: Node) -> Array:
	var m: Variant = _shadow_model(f)
	if m == null:
		return []
	var arr: Variant = m.call("shadows")
	return arr if arr is Array else []


func _shadow_of_id(list: Array, id: int) -> Dictionary:
	for v in list:
		var s := v as Dictionary
		if int(s.get("id", -1)) == id:
			return s
	return {}


## Every descendant named FishShadow_<int id>, keyed by id.
func _shadow_nodes(root: Node) -> Dictionary:
	var out := {}
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			var cname := str(c.name)
			if cname.begins_with("FishShadow_"):
				var id_str := cname.trim_prefix("FishShadow_")
				if id_str.is_valid_int():
					out[int(id_str)] = c
			stack.append(c)
	return out


## The shadow model must be built for a fish_shadows area (ensure_shadows on load).
func _ensure_ready(f: Node, g: Node, t) -> bool:
	if not f.has_method("ensure_shadows"):
		t.assert_true(false, "Fishing.ensure_shadows(area) must exist")
		return false
	if _shadow_model(f) == null:
		t.assert_true(false, "Fishing.ensure_shadows must run on area load (Fishing.shadows is null)")
		return false
	if _shadow_list(f).is_empty():
		t.assert_true(false, "reed_marsh lanes must carry shadows")
		return false
	return true


func _cleanup(f: Node, g: Node) -> void:
	if f != null:
		f.reset()
	if g != null:
		g.load_area("stream2")


# Reed Marsh turns the feature on in data; stream2 keeps it off.
func test_reed_marsh_area_data_flags_fish_shadows(t) -> void:
	var d := DataLoader.load_area("reed_marsh")
	t.assert_eq(d.get("fish_shadows", null), true, "reed_marsh must set fish_shadows: true")
	var d2 := DataLoader.load_area("stream2")
	t.assert_true(not bool(d2.get("fish_shadows", false)), "stream2 must not enable fish_shadows yet")


# Area load calls Fishing.ensure_shadows: after Game.load_area + scene spawn the
# shadow model exists without any cast.
func test_area_load_ensures_shadows(t) -> void:
	var g := _game()
	var f := _fishing()
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.call("load_area", "reed_marsh")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null:
		t.assert_true(false, "reed_marsh must instantiate")
		_cleanup(f, g)
		return
	_settle(area)
	var ok := _ensure_ready(f, g, t)
	if ok:
		t.assert_true(_shadow_list(f).size() >= 4,
				"reed_marsh lanes (2+2+3+3) must produce at least 4 shadows, got %d" % _shadow_list(f).size())
	area.free()
	_cleanup(f, g)


# One visual node per visible shadow: named FishShadow_<id>, flat, unshaded-ish
# dark, at water_y_at(x,z)+0.01, length FishShadows.shadow_length_m, facing dir.
func test_reed_marsh_draws_one_node_per_visible_shadow(t) -> void:
	var g := _game()
	var f := _fishing()
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.call("load_area", "reed_marsh")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null:
		t.assert_true(false, "reed_marsh must instantiate")
		_cleanup(f, g)
		return
	_settle(area)
	if not _ensure_ready(f, g, t):
		area.free()
		_cleanup(f, g)
		return
	_settle(area)
	var list := _shadow_list(f)
	var area_data: Dictionary = g.get("current_area_data")
	var nodes := _shadow_nodes(area)
	var visible_count := 0
	for v in list:
		if bool((v as Dictionary).get("visible", false)):
			visible_count += 1
	t.assert_eq(nodes.size(), visible_count,
			"exactly one FishShadow_<id> node per visible shadow: %d nodes, %d visible shadows"
			% [nodes.size(), visible_count])
	for v in list:
		var s := v as Dictionary
		if not bool(s.get("visible", false)):
			continue
		var id := int(s["id"])
		t.assert_true(nodes.has(id), "visible shadow %d must have a FishShadow_%d node" % [id, id])
		if not nodes.has(id):
			continue
		var node := nodes[id] as MeshInstance3D
		t.assert_true(node != null and node.mesh != null, "FishShadow_%d must be a mesh node" % id)
		if node == null or node.mesh == null:
			continue
		t.assert_true(bool(node.visible), "FishShadow_%d must be visible" % id)
		var p: Vector3 = s["pos"]
		var wy := float(f.call("water_y_at", p.x, p.z, area_data))
		t.assert_near(float(node.global_position.y), wy + 0.01, 0.006,
				"FishShadow_%d must sit at water level + 0.01" % id)
		t.assert_true(node.global_position.distance_to(Vector3(p.x, wy + 0.01, p.z)) < 0.6,
				"FishShadow_%d must sit on its shadow position" % id)
		# World-space length along the mesh's long horizontal axis.
		var aabb: AABB = node.mesh.get_aabb()
		var bs: Vector3 = node.global_transform.basis.get_scale()
		var world_len := maxf(aabb.size.x * absf(bs.x), aabb.size.z * absf(bs.z))
		var want_len := FishShadows.shadow_length_m(float(s["length_cm"]))
		t.assert_near(world_len, want_len, 0.06,
				"FishShadow_%d length must match shadow_length_m(%s)" % [id, str(s["length_cm"])])
		# Facing: the node's long axis lines up with the shadow's dir.
		var b: Basis = node.global_transform.basis
		var dirv := Vector2(float(s["dir"].x), float(s["dir"].z))
		if dirv.length_squared() > 0.0001:
			dirv = dirv.normalized()
			var hx := Vector2(b.x.x, b.x.z)
			var hz := Vector2(b.z.x, b.z.z)
			var score := 0.0
			if hx.length_squared() > 0.0001:
				score = maxf(score, absf(hx.normalized().dot(dirv)))
			if hz.length_squared() > 0.0001:
				score = maxf(score, absf(hz.normalized().dot(dirv)))
			t.assert_true(score > 0.85, "FishShadow_%d must face its dir (alignment %.2f)" % [id, score])
	area.free()
	_cleanup(f, g)


# Wading the angler within shadow_wade_radius_m (1.2) of a shadow scares it for
# shadow_scare_s (11): the model hides it and its visual node is gone/hidden.
func test_wading_near_shadow_hides_it(t) -> void:
	var g := _game()
	var f := _fishing()
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.call("load_area", "reed_marsh")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null:
		t.assert_true(false, "reed_marsh must instantiate")
		_cleanup(f, g)
		return
	_settle(area)
	if not _ensure_ready(f, g, t):
		area.free()
		_cleanup(f, g)
		return
	var list := _shadow_list(f)
	# Pick the visible shadow farthest from every other visible shadow, so only
	# it can fall inside the wade radius.
	var target: Dictionary = {}
	var target_dist := -1.0
	for v in list:
		var s := v as Dictionary
		if not bool(s.get("visible", false)):
			continue
		var p: Vector3 = s["pos"]
		var near_other := 1e9
		for o in list:
			var os := o as Dictionary
			if int(os["id"]) == int(s["id"]) or not bool(os.get("visible", false)):
				continue
			near_other = minf(near_other, Vector2(p.x - os["pos"].x, p.z - os["pos"].z).length())
		if near_other > target_dist:
			target_dist = near_other
			target = s
	t.assert_true(not target.is_empty(), "reed_marsh must have visible shadows to scare")
	if target.is_empty():
		area.free()
		_cleanup(f, g)
		return
	var tp: Vector3 = target["pos"]
	var angler: Node3D = area.get("_angler")
	t.assert_true(angler != null, "area must have an angler")
	if angler == null:
		area.free()
		_cleanup(f, g)
		return
	# Positions before the wade: within-radius shadows must hide, far ones stay.
	var within_before := []
	var far_before := []
	for v in list:
		var s := v as Dictionary
		var p: Vector3 = s["pos"]
		if Vector2(tp.x - p.x, tp.z - p.z).length() <= WADE_RADIUS_M:
			within_before.append(int(s["id"]))
		elif Vector2(tp.x - p.x, tp.z - p.z).length() > WADE_RADIUS_M + 0.5:
			far_before.append(int(s["id"]))
	angler.global_position = tp
	angler.set("is_moving", true)
	_settle(area, 180) # 3 s: dart + fade + hide, well inside the 11 s scare
	var after := _shadow_list(f)
	for id in within_before:
		var s := _shadow_of_id(after, id)
		t.assert_true(not bool(s.get("visible", true)),
				"wading within %.1f m must hide shadow %d" % [WADE_RADIUS_M, id])
	var nodes := _shadow_nodes(area)
	for id in within_before:
		if nodes.has(id):
			t.assert_true(not bool((nodes[id] as Node).visible),
					"scared shadow %d's visual node must hide" % id)
	for id in far_before:
		var s := _shadow_of_id(after, id)
		t.assert_true(bool(s.get("visible", false)),
				"shadows beyond the wade radius must stay visible (shadow %d)" % id)
	angler.set("is_moving", false)
	area.free()
	_cleanup(f, g)


# The FIGHTING shadow sits at the fish's water level (water_y_at), not the fixed
# y=-0.02, in every area.
func test_fighting_shadow_uses_water_level(t) -> void:
	var g := _game()
	var f := _fishing()
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.call("load_area", "reed_marsh")
	var area := _spawn_area(REED_MARSH_SCENE)
	if area == null:
		t.assert_true(false, "reed_marsh must instantiate")
		_cleanup(f, g)
		return
	_settle(area)
	f.reset()
	f.set_seed(4242)
	f.trigger_rise("fish_crucian_t1", false)
	f.advance_time(0.3)
	t.assert_true(f.strike(), "strike inside the rise window must hook (setup)")
	t.assert_eq(str(f.get_state()), "FIGHTING", "setup: state must be FIGHTING")
	if str(f.get_state()) != "FIGHTING":
		area.free()
		_cleanup(f, g)
		return
	_settle(area, 30)
	var fight_node: MeshInstance3D = area.get("_fish_shadow")
	t.assert_true(fight_node != null and fight_node.mesh != null, "FIGHTING shadow mesh must exist")
	if fight_node == null or fight_node.mesh == null:
		area.free()
		_cleanup(f, g)
		return
	t.assert_true(bool(fight_node.visible), "FIGHTING shadow must be visible")
	var fp: Vector3 = f.call("get_fish_world_pos")
	var area_data: Dictionary = g.get("current_area_data")
	var wy := float(f.call("water_y_at", fp.x, fp.z, area_data))
	var y := float(fight_node.global_position.y)
	t.assert_true(y >= wy - 0.005,
			"FIGHTING shadow must sit at the water level, not y=-0.02 (y=%.3f water=%.3f)" % [y, wy])
	t.assert_near(y, wy, 0.015, "FIGHTING shadow y must follow water_y_at")
	area.free()
	_cleanup(f, g)


# stream2 has fish_shadows off: no shadow model, no FishShadow_* nodes, ever.
func test_stream2_never_draws_fish_shadows(t) -> void:
	var g := _game()
	var f := _fishing()
	t.assert_true(g != null and f != null, "Game/Fishing autoload missing")
	if g == null or f == null:
		return
	g.call("load_area", "stream2")
	var area := _spawn_area(STREAM2_SCENE)
	if area == null:
		t.assert_true(false, "stream2 must instantiate")
		_cleanup(f, g)
		return
	_settle(area)
	t.assert_true(_shadow_model(f) == null, "stream2 must keep Fishing.shadows null")
	t.assert_eq(_shadow_nodes(area).size(), 0, "stream2 must draw no FishShadow_* nodes")
	area.free()
	_cleanup(f, g)