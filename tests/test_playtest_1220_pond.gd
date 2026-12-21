extends RefCounted
# Failing test for the 2026-12-20 playtest notes on circumference_pond: the
# to_town signpost must stand at the west edge (x -13.6..-12.0) with its arrow
# pointing west and its board facing south; a trail lantern must light the pier
# stance from within 3.0 m (never closer than 1.2 m) while standing on the spit
# (ground_y >= 0.2); lanterns must stay 2.0 m clear of cattail clumps and
# 4.0 m clear of the signpost; and every trail lantern must carry exactly one
# "lantern_*" light at lantern height. Geometry (measured from the GLBs):
#   signpost.glb  -> arrow tip toward local -Z, board face on local +X.
#   signpost_w.glb -> mirrored: tip toward local +Z, board face still local +X.
# With Godot rotation_degrees.y = r (th = radians(r)): a local (lx, lz)
# becomes world x = lx*cos(th) + lz*sin(th), z = -lx*sin(th) + lz*cos(th).
# World +x is EAST, +z is SOUTH (toward the camera). Synchronous, JSON-only;
# everything is accessed dynamically so a missing key FAILs, never errors.

const AREA_JSON := "res://data/areas/circumference_pond.json"
const SIGNPOST := "res://game/assets/models/signpost.glb"
const SIGNPOST_W := "res://game/assets/models/signpost_w.glb"
const LANTERN := "res://game/assets/models/trail_lantern.glb"
const CATTAIL_SUFFIX := "t_cattail_clump.glb"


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


static func _cattail_props(data: Dictionary) -> Array:
	var out: Array = []
	for raw in data.get("props", []):
		if not (raw is Dictionary):
			continue
		var p := raw as Dictionary
		if str(p.get("model", "")).ends_with(CATTAIL_SUFFIX):
			out.append(p)
	return out


# Tip direction in world space for a signpost model (local -Z for signpost.glb,
# local +Z for signpost_w.glb); board face is always local +X.
static func _tip_local_z(model: String) -> float:
	return -1.0 if model == SIGNPOST else 1.0


static func _rotated_dir(lx: float, lz: float, th: float) -> Vector2:
	# local (lx, lz) -> world (x, z) under rotation y = th.
	var c := cos(th)
	var s := sin(th)
	return Vector2(lx * c + lz * s, -lx * s + lz * c)


# 1) The to_town signpost stands at the WEST edge of the pond, uses the mirrored
# signpost_w.glb, points its arrow west and its board south.
static func _to_town_signpost_is_west_facing(t, data: Dictionary) -> void:
	var sp := _find_to_town(data)
	t.assert_true(not sp.is_empty(), "circumference_pond must keep a signposts entry with id \"to_town\"")
	if sp.is_empty():
		return
	var pos := _vec3_of(sp.get("pos"))
	t.assert_true(pos.x >= -13.6 and pos.x <= -12.0,
			"the to_town signpost must stand at the west edge (pos.x -13.6..-12.0, town is WEST), got %.3f" % pos.x)
	var model := str(sp.get("model", ""))
	t.assert_eq(model, SIGNPOST_W,
			"the to_town signpost must use %s (got %s)" % [SIGNPOST_W, model])
	var rot := float(sp.get("rot_y", 0.0))
	var th := deg_to_rad(rot)
	var tip_world := _rotated_dir(0.0, _tip_local_z(model), th)
	var tip_dot_west := tip_world.dot(Vector2(-1.0, 0.0))
	t.assert_true(tip_dot_west >= 0.99,
			"to_town arrow tip must point west (rot_y %.2f gives tip dot %.3f, want >= 0.99)" % [rot, tip_dot_west])
	var board_world := _rotated_dir(1.0, 0.0, th)
	t.assert_true(board_world.y >= 0.99,
			"to_town board face must look south/+z (got z %.3f, want >= 0.99)" % board_world.y)


# 2) A trail lantern lights the angler's pier stance from within 3.0 m (never
# closer than 1.2 m, it must not block the stance) and stands on the spit, not
# in the water: ground_y >= 0.2 at the lantern's footprint.
static func _lantern_lights_the_pier_stance(t, data: Dictionary) -> void:
	var note: Variant = data.get("sockets_note", {})
	var stance_raw: Variant = note.get("stance_pier", null) if note is Dictionary else null
	t.assert_true(stance_raw is Array,
			"circumference_pond must define sockets_note.stance_pier for the pier stance")
	if not (stance_raw is Array):
		return
	var stance := _vec3_of(stance_raw)
	var lanterns := _lantern_props(data)
	t.assert_true(not lanterns.is_empty(), "circumference_pond must have at least one trail_lantern prop")
	if lanterns.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	var near_count := 0
	var ok := false
	for raw in lanterns:
		var p := raw as Dictionary
		var p_pos := _vec3_of(p.get("pos"))
		var d := _xzM(p_pos, stance)
		if d > 3.0:
			continue
		near_count += 1
		if d < 1.2:
			t.assert_true(false,
					"trail_lantern at %s sits %.3f m from the pier stance: closer than 1.2 m, it would block it"
					% [str(p.get("pos")), d])
			continue
		var gy := geo.ground_y(p_pos.x, p_pos.z)
		t.assert_true(is_finite(gy) and gy >= 0.2,
				"trail_lantern at %s must stand on the spit (ground_y >= 0.2, got %s): not in the water"
				% [str(p.get("pos")), str(gy)])
		if is_finite(gy) and gy >= 0.2:
			ok = true
	t.assert_true(near_count >= 1,
			"a trail_lantern must be within 3.0 m of the pier stance %s (found %d)" % [str(stance), near_count])
	if near_count >= 1 and not ok:
		t.assert_true(false,
				"the lantern near the pier stance must light it from the spit (ground_y >= 0.2)")


# 3) No trail_lantern sits within 2.0 m (XZ) of a cattail clump.
static func _lanterns_keep_clear_of_cattails(t, data: Dictionary) -> void:
	var cattails := _cattail_props(data)
	for raw in _lantern_props(data):
		var p := raw as Dictionary
		var p_pos := _vec3_of(p.get("pos"))
		for craw in cattails:
			var c := craw as Dictionary
			var d := _xzM(p_pos, _vec3_of(c.get("pos")))
			t.assert_true(d >= 2.0,
					"trail_lantern at %s is %.3f m from a %s at %s: must be >= 2.0 m"
					% [str(p.get("pos")), d, CATTAIL_SUFFIX, str(c.get("pos"))])


# 4) Every trail_lantern is at least 4.0 m (XZ) from the to_town signpost.
static func _lanterns_keep_clear_of_signpost(t, data: Dictionary) -> void:
	var sp := _find_to_town(data)
	if sp.is_empty():
		return
	var sp_pos := _vec3_of(sp.get("pos"))
	for raw in _lantern_props(data):
		var p := raw as Dictionary
		var d := _xzM(_vec3_of(p.get("pos")), sp_pos)
		t.assert_true(d >= 4.0,
				"trail_lantern at %s must be >= 4.0 m from the to_town signpost (got %.3f m)"
				% [str(p.get("pos")), d])


# 5) Every trail_lantern carries exactly one "lantern_*" light within 0.8 m XZ
# at lantern height (y 1.2..2.2).
static func _lantern_props_have_their_own_light(t, data: Dictionary) -> void:
	var lights: Variant = data.get("lights", [])
	if not (lights is Array):
		t.assert_true(false, "circumference_pond must define a \"lights\" array")
		return
	for raw in _lantern_props(data):
		var p := raw as Dictionary
		var p_pos := _vec3_of(p.get("pos"))
		var matching := 0
		for lraw in lights as Array:
			if not (lraw is Dictionary):
				continue
			var l := lraw as Dictionary
			var id := str(l.get("id", ""))
			if not id.begins_with("lantern_"):
				continue
			var l_pos := _vec3_of(l.get("pos"))
			if l_pos.y < 1.2 or l_pos.y > 2.2:
				continue
			if _xzM(l_pos, p_pos) > 0.8:
				continue
			matching += 1
		t.assert_eq(matching, 1,
				"trail_lantern at %s must have exactly one lantern_* light within 0.8 m and y 1.2..2.2 (got %d)"
				% [str(p.get("pos")), matching])


func test_pond_playtest_1220_signpost_and_lanterns(t) -> void:
	var data := _load_area_json()
	t.assert_true(not data.is_empty(), "data/areas/circumference_pond.json must exist and parse")
	if data.is_empty():
		return
	_to_town_signpost_is_west_facing(t, data)
	_lantern_lights_the_pier_stance(t, data)
	_lanterns_keep_clear_of_cattails(t, data)
	_lanterns_keep_clear_of_signpost(t, data)
	_lantern_props_have_their_own_light(t, data)