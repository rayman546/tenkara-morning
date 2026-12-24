extends RefCounted

# Failing tests for the Stairstep Falls cascade fix (playtest bug): the upper/
# mid/low water rects hang over the x -1.75..1.75 path (they span x -2.4..2.4)
# and nothing joins the levels. The fix narrows those three rects to x -1.8..1.8
# (the plunge pool stays), adds a "falls" array — one entry per drop joining two
# touching rects at different levels — and AreaBase builds a Node3D "Fall_<id>"
# per entry: a curved crest lip ("Crest"), the inner falling sheet ("Sheet"),
# a detached faster-scrolling outer veil ("Veil") and a two-layer plunge boil
# collar ("FoamMound" + "FoamApron") on the lower water. These tests read
# "falls" dynamically so they fail through assertion lines today, not parse
# errors.

const AREA_ID := "cascade_steps"
const AREA_JSON := "res://data/areas/%s.json" % AREA_ID
const AREA_SCENE := "res://game/scenes/%s.tscn" % AREA_ID
const NO_FALLS_SCENE := "res://game/scenes/stream2.tscn"
const CHANNEL_MIN_X := -1.8
const CHANNEL_MAX_X := 1.8
const TIGHT := 0.001 # data-exact comparisons
const BOUNDS_TOL := 0.05 # mesh bounds reach


func _json_file(t, path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


func _waters(data: Dictionary) -> Array:
	var w: Variant = data.get("waters", null)
	if w is Array:
		return w as Array
	return []


func _find_water(waters: Array, id: String) -> Dictionary:
	for raw in waters:
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == id:
			return raw as Dictionary
	return {}


func _num(d: Dictionary, key: String) -> float:
	var v: Variant = d.get(key, null)
	if v is float or v is int:
		return float(v)
	return NAN


# Every pair of waters sharing a z edge at different levels, as
# {z, upper, lower} (upper/lower are the water dicts).
func _touching_pairs(waters: Array) -> Array:
	var out: Array = []
	for i in range(waters.size()):
		if not (waters[i] is Dictionary):
			continue
		var a := waters[i] as Dictionary
		for j in range(i + 1, waters.size()):
			if not (waters[j] is Dictionary):
				continue
			var b := waters[j] as Dictionary
			var la := _num(a, "level")
			var lb := _num(b, "level")
			if not is_finite(la) or not is_finite(lb) or is_equal_approx(la, lb):
				continue
			var shared := NAN
			if is_equal_approx(_num(a, "max_z"), _num(b, "min_z")):
				shared = _num(a, "max_z")
			elif is_equal_approx(_num(b, "max_z"), _num(a, "min_z")):
				shared = _num(b, "max_z")
			if is_finite(shared):
				var upper := a if la > lb else b
				var lower := b if la > lb else a
				out.append({"z": shared, "upper": upper, "lower": lower})
	return out


func _falls_array(t, data: Dictionary) -> Array:
	var falls: Variant = data.get("falls", null)
	t.assert_true(falls is Array,
		"%s: the fix must add a 'falls' Array (got %s)" % [AREA_ID, type_string(typeof(falls))])
	if falls is Array:
		return falls as Array
	return []


func _find_fall(falls: Array, z: float) -> Dictionary:
	for raw in falls:
		if not (raw is Dictionary):
			continue
		if is_equal_approx(_num(raw as Dictionary, "z"), z):
			return raw as Dictionary
	return {}


# 1) The upper, mid and low rects are narrowed to the x -1.8..1.8 channel;
# the plunge pool keeps its wide span. FAILS today: the three rects span
# x -2.4..2.4.
func test_channel_rects_narrowed(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var waters := _waters(data)
	for id in ["upper", "mid", "low"]:
		var w := _find_water(waters, id)
		t.assert_true(not w.is_empty(), "%s waters must still contain '%s'" % [AREA_ID, id])
		if w.is_empty():
			continue
		t.assert_near(_num(w, "min_x"), CHANNEL_MIN_X, TIGHT,
			"%s water '%s' min_x must be %.1f (the channel), got %s" % [AREA_ID, id, CHANNEL_MIN_X, str(_num(w, "min_x"))])
		t.assert_near(_num(w, "max_x"), CHANNEL_MAX_X, TIGHT,
			"%s water '%s' max_x must be %.1f (the channel), got %s" % [AREA_ID, id, CHANNEL_MAX_X, str(_num(w, "max_x"))])
	var pool := _find_water(waters, "pool")
	t.assert_true(not pool.is_empty(), "%s waters must still contain the plunge pool" % AREA_ID)
	if not pool.is_empty():
		t.assert_near(_num(pool, "min_x"), -7.5, TIGHT,
			"%s: the plunge pool must be left wide (min_x -7.5), got %s" % [AREA_ID, str(_num(pool, "min_x"))])
		t.assert_near(_num(pool, "max_x"), 7.5, TIGHT,
			"%s: the plunge pool must be left wide (max_x 7.5), got %s" % [AREA_ID, str(_num(pool, "max_x"))])


# 2) Every pair of touching rects at different levels has a "falls" entry whose
# z, top and bottom match the shared edge and the two levels. FAILS today: no
# "falls" key at all.
func test_falls_match_touching_levels(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var pairs := _touching_pairs(_waters(data))
	t.assert_true(pairs.size() == 3,
		"%s: expected 3 touching rect pairs at different levels (got %d)" % [AREA_ID, pairs.size()])
	var falls := _falls_array(t, data)
	for pair in pairs:
		var z: float = pair["z"]
		var upper: Dictionary = pair["upper"]
		var lower: Dictionary = pair["lower"]
		var fall := _find_fall(falls, z)
		t.assert_true(not fall.is_empty(),
			"%s: the drop at z %.2f (level %.2f -> %.2f) needs a 'falls' entry at that z" % [
				AREA_ID, z, _num(upper, "level"), _num(lower, "level")])
		if fall.is_empty():
			continue
		t.assert_near(_num(fall, "top"), _num(upper, "level"), TIGHT,
			"%s: the fall at z %.2f must start at the upper level %.2f, got %s" % [AREA_ID, z, _num(upper, "level"), str(_num(fall, "top"))])
		t.assert_near(_num(fall, "bottom"), _num(lower, "level"), TIGHT,
			"%s: the fall at z %.2f must end at the lower level %.2f, got %s" % [AREA_ID, z, _num(lower, "level"), str(_num(fall, "bottom"))])
		t.assert_near(_num(fall, "x0"), CHANNEL_MIN_X, TIGHT,
			"%s: the fall at z %.2f must span x0 %.1f, got %s" % [AREA_ID, z, CHANNEL_MIN_X, str(_num(fall, "x0"))])
		t.assert_near(_num(fall, "x1"), CHANNEL_MAX_X, TIGHT,
			"%s: the fall at z %.2f must span x1 %.1f, got %s" % [AREA_ID, z, CHANNEL_MAX_X, str(_num(fall, "x1"))])
	t.assert_eq(falls.size(), pairs.size(),
		"%s: one falls entry per touching pair (expected %d, got %d)" % [AREA_ID, pairs.size(), falls.size()])


func _meshes_under(node: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if node is MeshInstance3D:
		out.append(node)
	for c in node.get_children():
		out.append_array(_meshes_under(c))
	return out


func _union_aabb(meshes: Array[MeshInstance3D]) -> AABB:
	var union := AABB()
	var first := true
	for mi in meshes:
		if mi.mesh == null:
			continue
		var a := mi.global_transform * mi.mesh.get_aabb()
		if first:
			union = a
			first = false
		else:
			union = union.merge(a)
	return union


# 3) The scene builds a Fall_<id> node per falls entry whose mesh bounds reach
# from bottom to top level (within 0.05 m) across x0..x1. FAILS today: the data
# has no falls, so no Fall_ nodes exist.
func test_scene_fall_nodes(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var falls := _falls_array(t, data)
	if falls.is_empty():
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(AREA_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % AREA_SCENE)
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % AREA_SCENE)
	if area == null:
		return
	root.add_child(area)
	for raw in falls:
		if not (raw is Dictionary):
			continue
		var fall := raw as Dictionary
		var id := str(fall.get("id", ""))
		t.assert_true(id != "", "%s: every falls entry needs an 'id'" % AREA_ID)
		var node := area.get_node_or_null("Fall_" + id)
		t.assert_true(node != null,
			"%s: the scene must build a Node3D 'Fall_%s' for the falls entry at z %.2f" % [AREA_ID, id, _num(fall, "z")])
		if node == null:
			continue
		var meshes := _meshes_under(node)
		t.assert_true(not meshes.is_empty(), "Fall_%s must carry at least one mesh" % id)
		if meshes.is_empty():
			continue
		var union := _union_aabb(meshes)
		var bottom := _num(fall, "bottom")
		var top := _num(fall, "top")
		t.assert_near(union.position.y, bottom, BOUNDS_TOL,
			"Fall_%s mesh bounds must reach down to the bottom level %.2f (got %.2f)" % [id, bottom, union.position.y])
		t.assert_near(union.end.y, top, BOUNDS_TOL,
			"Fall_%s mesh bounds must reach up to the top level %.2f (got %.2f)" % [id, top, union.end.y])
		t.assert_true(union.position.x >= _num(fall, "x0") - BOUNDS_TOL and union.end.x <= _num(fall, "x1") + BOUNDS_TOL,
			"Fall_%s mesh bounds must stay within x %.2f..%.2f (got %.2f..%.2f)" % [
				id, _num(fall, "x0"), _num(fall, "x1"), union.position.x, union.end.x])
	area.free()


# 4) An area without "falls" (stream2) builds no Fall_ nodes. Passes today; it
# guards the data-driven branch of the fix.
func test_areas_without_falls_have_no_fall_nodes(t) -> void:
	var data := _json_file(t, "res://data/areas/stream2.json")
	if data.is_empty():
		return
	var falls: Variant = data.get("falls", null)
	t.assert_true(falls == null, "stream2 must have no 'falls' key (got %s)" % str(falls))
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(NO_FALLS_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % NO_FALLS_SCENE)
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	if area == null:
		return
	root.add_child(area)
	var fall_nodes := _nodes_named(area, "Fall_")
	t.assert_eq(fall_nodes.size(), 0,
		"stream2 has no falls, so the scene must have no Fall_ nodes (got %s)" % str(fall_nodes))
	area.free()


# 5) The streak texture reads as water: ~25-35% of its pixels are broken
# white streaks (share between 0.2 and 0.4) and the rest is pool-water teal
# (r < 0.35), not the old pale-blue curtain body. FAILS today: the old body
# is pale blue (r 0.50-0.68) so both checks fail.
func test_streak_texture_white_share(t) -> void:
	var tex := AreaBase._streak_texture(3.6, 1.0)
	t.assert_true(tex != null, "the streak texture must build")
	if tex == null:
		return
	var img := tex.get_image()
	var white := 0
	var body_r := 0.0
	var body_n := 0
	for y in range(img.get_height()):
		for x in range(img.get_width()):
			var p := img.get_pixel(x, y)
			if p.r > 0.6:
				white += 1
			else:
				body_r += p.r
				body_n += 1
	var total := img.get_width() * img.get_height()
	var share := float(white) / float(total)
	t.assert_true(share >= 0.2 and share <= 0.4,
		"white share of the streak texture must be between 0.2 and 0.4 (got %.3f)" % share)
	var body := body_r / maxf(float(body_n), 1.0)
	t.assert_true(body < 0.35,
		"the streak body must be pool-water teal (mean body r < 0.35, got %.3f)" % body)


func _nodes_named(node: Node, prefix: String) -> Array[String]:
	var out: Array[String] = []
	for c in node.get_children():
		if str(c.name).begins_with(prefix):
			out.append(str(c.name))
		out.append_array(_nodes_named(c, prefix))
	return out


# 6) Every Fall_<id> node carries the crest lip ("Crest"), the detached outer
# veil ("Veil") and the two-layer plunge collar ("FoamMound" + "FoamApron"),
# each with a mesh. Fails today: the old builder only made Sheet + Foam.
func test_fall_nodes_have_crest_veil_and_plunge_foam(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var falls := _falls_array(t, data)
	if falls.is_empty():
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(AREA_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % AREA_SCENE)
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % AREA_SCENE)
	if area == null:
		return
	root.add_child(area)
	for raw in falls:
		if not (raw is Dictionary):
			continue
		var fall := raw as Dictionary
		var id := str(fall.get("id", ""))
		var node := area.get_node_or_null("Fall_" + id)
		t.assert_true(node != null, "%s: the scene must build a Node3D 'Fall_%s'" % [AREA_ID, id])
		if node == null:
			continue
		for part in ["Crest", "Veil", "FoamMound", "FoamApron"]:
			var part_node := node.get_node_or_null(part)
			t.assert_true(part_node != null,
				"Fall_%s must carry a '%s' node (crest lip, outer veil, plunge mound + apron)" % [id, part])
			if part_node != null:
				t.assert_true(not _meshes_under(part_node).is_empty(),
					"Fall_%s '%s' must carry a mesh" % [id, part])
	area.free()


# 7) The fall geometry stays clear of the walkable paths: every mesh stays
# within the x0..x1 channel span (the banks either side stay walkable), the
# collar sits downstream of the drop edge and is low-profile (<= 0.3 m above
# the lower level, never a wall across the path).
func test_fall_geometry_stays_clear_of_walkable_paths(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var falls := _falls_array(t, data)
	if falls.is_empty():
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(AREA_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % AREA_SCENE)
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	if area == null:
		return
	root.add_child(area)
	for raw in falls:
		if not (raw is Dictionary):
			continue
		var fall := raw as Dictionary
		var id := str(fall.get("id", ""))
		var node := area.get_node_or_null("Fall_" + id)
		t.assert_true(node != null, "%s: the scene must build a Node3D 'Fall_%s'" % [AREA_ID, id])
		if node == null:
			continue
		var x0 := _num(fall, "x0")
		var x1 := _num(fall, "x1")
		var z := _num(fall, "z")
		var bottom := _num(fall, "bottom")
		# Everything stays within the channel span: the banks stay walkable.
		var all := _union_aabb(_meshes_under(node))
		t.assert_true(all.position.x >= x0 - BOUNDS_TOL and all.end.x <= x1 + BOUNDS_TOL,
			"Fall_%s geometry must stay within the x %.2f..%.2f channel (got %.2f..%.2f)"
				% [id, x0, x1, all.position.x, all.end.x])
		# The collar sits downstream of the drop edge and stays low-profile.
		for part_name in ["FoamMound", "FoamApron"]:
			var part_node := node.get_node_or_null(part_name)
			if part_node == null:
				continue
			var a := _union_aabb(_meshes_under(part_node))
			t.assert_true(a.position.z >= z - BOUNDS_TOL,
				"Fall_%s %s must sit downstream of the drop edge z %.2f (got z %.2f)" % [id, part_name, z, a.position.z])
			t.assert_true(a.end.y <= bottom + 0.3,
				"Fall_%s %s must stay low-profile (<= 0.3 m above the lower level %.2f, got top %.2f) so it never walls off a walkable path"
					% [id, part_name, bottom, a.end.y])
	area.free()