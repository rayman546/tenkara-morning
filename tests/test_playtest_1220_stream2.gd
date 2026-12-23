extends RefCounted
# Failing test for the 2026-12-20 playtest notes on stream2: the to_town
# signpost must stand at the east end of the bank (x 10.0..17.0) with its arrow pointing
# east and its board facing south, trail lanterns must keep >= 4.0 m XZ
# clearance from that signpost, and every trail lantern must carry exactly one
# "lantern_*" light at lantern height. Geometry (measured from the GLBs):
#   signpost.glb  -> arrow tip toward local -Z, board face on local +X.
#   signpost_w.glb -> mirrored: tip toward local +Z, board face still local +X.
# With Godot rotation_degrees.y = r (th = radians(r)): a local (lx, lz)
# becomes world x = lx*cos(th) + lz*sin(th), z = -lx*sin(th) + lz*cos(th).
# World +x is EAST, +z is SOUTH (toward the camera). Walkability is NOT
# re-tested here: tests/test_stream2_return_walk.gd covers it. Synchronous,
# JSON-only; everything is accessed dynamically so a missing key FAILs, never
# errors.

const AREA_JSON := "res://data/areas/stream2.json"
const SIGNPOST := "res://game/assets/models/signpost.glb"
const SIGNPOST_W := "res://game/assets/models/signpost_w.glb"
const LANTERN := "res://game/assets/models/trail_lantern.glb"


func _load_area_json() -> Dictionary:
	if not FileAccess.file_exists(AREA_JSON):
		return {}
	var text := FileAccess.get_file_as_string(AREA_JSON)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


static func _vec3_of(raw: Variant) -> Vector3:
	if raw is Array and (raw as Array).size() >= 3:
		var a := raw as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


static func _xzM(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()


static func _find_to_town(data: Dictionary) -> Dictionary:
	for raw in data.get("signposts", []):
		if not (raw is Dictionary):
			continue
		var sp := raw as Dictionary
		if str(sp.get("id", "")) == "to_town":
			return sp
	return {}


static func _lantern_props(data: Dictionary) -> Array:
	var out: Array = []
	for raw in data.get("props", []):
		if not (raw is Dictionary):
			continue
		var p := raw as Dictionary
		if str(p.get("model", "")) == LANTERN:
			out.append(p)
	return out


# Tip direction in world space for a signpost model (local -Z for signpost.glb,
# local +Z for signpost_w.glb); board face is always local +X.
static func _tip_world_dir(model: String) -> Vector2:
	var local_z := -1.0 if model == SIGNPOST else 1.0
	return Vector2(0.0, local_z)  # (lx, lz) of the tip in local space


static func _rotated_dir(lx: float, lz: float, th: float) -> Vector2:
	# local (lx, lz) -> world (x, z) under rotation y = th.
	var c := cos(th)
	var s := sin(th)
	return Vector2(lx * c + lz * s, -lx * s + lz * c)


func _to_town_signpost_is_east_facing(t) -> void:
	var data := _load_area_json()
	t.assert_true(not data.is_empty(), "data/areas/stream2.json must exist and parse")
	if data.is_empty():
		return
	var sp := _find_to_town(data)
	t.assert_true(not sp.is_empty(), "stream2 must keep a signposts entry with id \"to_town\"")
	if sp.is_empty():
		return
	var pos := _vec3_of(sp.get("pos"))
	t.assert_true(pos.x >= 10.0 and pos.x <= 17.0,
			"the to_town signpost must stand at the east end of the bank (pos.x 10.0..17.0), got %.3f" % pos.x)
	var model := str(sp.get("model", ""))
	t.assert_eq(model, SIGNPOST,
			"the to_town signpost must use %s (got %s)" % [SIGNPOST, model])
	var rot := float(sp.get("rot_y", 0.0))
	var th := deg_to_rad(rot)
	var tip_local := _tip_world_dir(model)
	var tip_world := _rotated_dir(tip_local.x, tip_local.y, th)
	var tip_dot_east := tip_world.dot(Vector2(1.0, 0.0))
	t.assert_true(tip_dot_east >= 0.99,
			"to_town arrow tip must point east (rot_y %.2f gives tip dot %.3f, want >= 0.99)" % [rot, tip_dot_east])
	var board_world := _rotated_dir(1.0, 0.0, th)
	t.assert_true(board_world.y >= 0.99,
			"to_town board face must look south/+z (got z %.3f, want >= 0.99)" % board_world.y)


func _lanterns_keep_clear_of_signpost(t) -> void:
	var data := _load_area_json()
	if data.is_empty():
		return
	var sp := _find_to_town(data)
	var lanterns := _lantern_props(data)
	t.assert_true(not lanterns.is_empty(), "stream2 must have at least one trail_lantern prop")
	if sp.is_empty():
		t.assert_true(false, "cannot check lantern clearance without a to_town signpost")
		return
	var sp_pos := _vec3_of(sp.get("pos"))
	for raw in lanterns:
		var p := raw as Dictionary
		var dist := _xzM(_vec3_of(p.get("pos")), sp_pos)
		t.assert_true(dist >= 4.0,
				"trail_lantern at %s must be >= 4.0 m from the to_town signpost (got %.3f m)"
				% [str(p.get("pos")), dist])


func _lantern_props_have_their_own_light(t) -> void:
	var data := _load_area_json()
	if data.is_empty():
		return
	var lanterns := _lantern_props(data)
	var lights: Array = data.get("lights", [])
	for raw in lanterns:
		var p := raw as Dictionary
		var p_pos := _vec3_of(p.get("pos"))
		var matching := 0
		for lraw in lights:
			if not (lraw is Dictionary):
				continue
			var l := lraw as Dictionary
			var id := str(l.get("id", ""))
			if not id.begins_with("lantern_"):
				continue
			var l_pos := _vec3_of(l.get("pos"))
			# Light window is RELATIVE to each prop's own y: lantern lights sit at the
			# glass centre (prop y + 1.459 m, see tests/test_lantern_light_in_glass.gd),
			# so the absolute y 1.2..2.2 band would miss low/high props.
			if l_pos.y < p_pos.y + 1.2 or l_pos.y > p_pos.y + 1.8:
				continue
			if _xzM(l_pos, p_pos) > 1.0:
				continue
			matching += 1
		t.assert_eq(matching, 1,
				"trail_lantern at %s must have exactly one lantern_* light within 1.0 m horizontally and y in (prop.y+1.2)..(prop.y+1.8) (got %d)"
				% [str(p.get("pos")), matching])


# 2026-12-21 frame review: the to_town signpost stood in the river. The
# signpost pos must be at the east end of the bank (x 10.0..17.0) AND dry land: for every rect in
# `waters` the point must NOT lie inside the rect grown by 1.0 m on all
# sides (min_x-1 <= x <= max_x+1 and min_z-1 <= z <= max_z+1).
func test_stream2_to_town_signpost_stands_on_dry_land(t) -> void:
	var data := _load_area_json()
	t.assert_true(not data.is_empty(), "data/areas/stream2.json must exist and parse")
	if data.is_empty():
		return
	var sp := _find_to_town(data)
	t.assert_true(not sp.is_empty(), "stream2 must keep a signposts entry with id \"to_town\"")
	if sp.is_empty():
		return
	var pos := _vec3_of(sp.get("pos"))
	t.assert_true(pos.x >= 10.0,
			"the to_town signpost must stand at the east end of the bank (pos.x >= 10.0), got %.3f" % pos.x)
	var waters: Array = data.get("waters", [])
	t.assert_true(not waters.is_empty(), "stream2 must define waters rects to check dry land")
	if waters.is_empty():
		return
	for raw in waters:
		if not (raw is Dictionary):
			continue
		var rect := raw as Dictionary
		var rect_id := str(rect.get("id", "?"))
		var min_x := float(rect.get("min_x", 0.0))
		var max_x := float(rect.get("max_x", 0.0))
		var min_z := float(rect.get("min_z", 0.0))
		var max_z := float(rect.get("max_z", 0.0))
		var grown_x := pos.x >= min_x - 1.0 and pos.x <= max_x + 1.0
		var grown_z := pos.z >= min_z - 1.0 and pos.z <= max_z + 1.0
		var inside_grown := grown_x and grown_z
		t.assert_true(not inside_grown,
				"the to_town signpost at (%.2f, %.2f) must stand on dry land: not inside waters rect '%s' (%.2f..%.2f x %.2f..%.2f) grown by 1.0 m (x in grown rect: %s, z in grown rect: %s)"
				% [pos.x, pos.z, rect_id, min_x, max_x, min_z, max_z, str(grown_x), str(grown_z)])


func test_stream2_to_town_signpost_lanterns(t) -> void:
	_to_town_signpost_is_east_facing(t)
	_lanterns_keep_clear_of_signpost(t)
	_lantern_props_have_their_own_light(t)