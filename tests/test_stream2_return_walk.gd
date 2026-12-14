extends RefCounted
# Failing tests for the stream2 walk back to town (m18 return-walk milestone).
# stream2's 'to_town' signpost must stand on ground the angler can actually
# walk to: the straight line from stream2's spawn to the signpost must stay on
# valid terrain, never above MAX_GROUND_Y, never jumping more than MAX_STEP_DY
# between 0.25 m samples, and the signpost's own height must be standable
# (this FAILS today: 'to_town' sits at y 1.10 on a ledge above the 0.55 bank).
# pond's 'to_town' must at least lie inside the area bounds, clear of the
# water box and of the wade strip (it does today; this locks it in).

const STREAM2_PATH := "res://data/areas/stream2.json"
const POND_PATH := "res://data/areas/pond.json"
const MAX_GROUND_Y := 0.55 # highest y the angler can walk on without a ledge
const MAX_STEP_DY := 0.30 # biggest height change between consecutive 0.25 m samples
const STEP_M := 0.25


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


func _signpost_by_id(signposts: Variant, id: String) -> Dictionary:
	if not (signposts is Array):
		return {}
	for raw in signposts as Array:
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == id:
			return raw as Dictionary
	return {}


func _arr3(a: Variant) -> Vector3:
	var arr := a as Array
	if arr == null or arr.size() < 3:
		return Vector3.ZERO
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func _in_xz_rect(p: Vector3, r: Dictionary) -> bool:
	if r.is_empty():
		return false
	return p.x >= float(r.get("min_x", 0.0)) and p.x <= float(r.get("max_x", 0.0)) \
		and p.z >= float(r.get("min_z", 0.0)) and p.z <= float(r.get("max_z", 0.0))


# 1) From stream2's spawn the angler must be able to walk on foot to the
# 'to_town' signpost: every 0.25 m sample of the straight line has finite
# ground, sits at y <= 0.55, and steps at most 0.30 m in height; the
# signpost's own height is standable too (y <= 0.55).
func test_stream2_to_town_reachable_on_foot(t) -> void:
	var area := _json_file(t, STREAM2_PATH)
	if area.is_empty():
		return
	var geo := AreaGeo.for_area(area)
	t.assert_true(geo.has_terrain(), "stream2 must have terrain for a walkability check")
	if not geo.has_terrain():
		return
	var sp := _signpost_by_id(area.get("signposts"), "to_town")
	t.assert_true(not sp.is_empty(), "stream2.json must have a 'to_town' signpost")
	if sp.is_empty():
		return
	var target := _arr3(sp.get("pos", null))
	t.assert_true(target.y <= MAX_GROUND_Y,
		"stream2 'to_town' must stand on ground at y <= %.2f (got y %.2f): a ledge it cannot be walked up" % [MAX_GROUND_Y, target.y])

	var from := _arr3(area.get("spawn", null))
	var start_xz := Vector2(from.x, from.z)
	var dir := Vector2(target.x, target.z) - start_xz
	var dist := dir.length()
	t.assert_true(dist > 0.0, "stream2 spawn and 'to_town' must differ")
	if dist <= 0.0:
		return
	var step_dir := dir / dist
	var steps := int(ceil(dist / STEP_M))
	var prev_y := NAN
	for i in range(1, steps + 1):
		var p := start_xz + step_dir * minf(float(i) * STEP_M, dist)
		var gy := geo.ground_y(p.x, p.y)
		t.assert_true(is_finite(gy),
			"walk from stream2 spawn to 'to_town' hits no ground at (%.2f, %.2f) (%.2f m along)" % [p.x, p.y, float(i) * STEP_M])
		if not is_finite(gy):
			prev_y = NAN
			continue
		t.assert_true(gy <= MAX_GROUND_Y,
			"walk from stream2 spawn to 'to_town' goes above y %.2f at (%.2f, %.2f): ground_y = %.2f" % [MAX_GROUND_Y, p.x, p.y, gy])
		if is_finite(prev_y):
			t.assert_true(absf(gy - prev_y) <= MAX_STEP_DY,
				"walk from stream2 spawn to 'to_town' has a %.2f m step at (%.2f, %.2f): ground_y %.2f -> %.2f"
					% [absf(gy - prev_y), p.x, p.y, prev_y, gy])
		prev_y = gy


# 2) pond's 'to_town' signpost lies inside the pond area bounds and is clear
# of the water box and of the wade strip: the walk back to town never sends
# the signpost into water.
func test_pond_to_town_reachable_on_foot(t) -> void:
	var area := _json_file(t, POND_PATH)
	if area.is_empty():
		return
	var sp := _signpost_by_id(area.get("signposts"), "to_town")
	t.assert_true(not sp.is_empty(), "pond.json must have a 'to_town' signpost")
	if sp.is_empty():
		return
	var p := _arr3(sp.get("pos", null))
	var bounds: Variant = area.get("bounds", {})
	t.assert_true(bounds is Dictionary and not (bounds as Dictionary).is_empty(),
		"pond.json must define 'bounds'")
	if not (bounds is Dictionary) or (bounds as Dictionary).is_empty():
		return
	t.assert_true(p.x >= float(bounds.get("min_x", 0.0)) and p.x <= float(bounds.get("max_x", 0.0))
		and p.z >= float(bounds.get("min_z", 0.0)) and p.z <= float(bounds.get("max_z", 0.0)),
		"pond 'to_town' (%.2f, %.2f) must lie inside pond bounds" % [p.x, p.z])
	# Clear of the water box (pond uses the old-style single "water" box:
	# pos + size centred on pos) and of the wade strip.
	var water: Variant = area.get("water", {})
	if water is Dictionary and not (water as Dictionary).is_empty():
		var w := water as Dictionary
		var pos := _arr3(w.get("pos", null))
		var size := _arr3(w.get("size", null))
		var wrect := {
			"min_x": pos.x - size.x * 0.5, "max_x": pos.x + size.x * 0.5,
			"min_z": pos.z - size.z * 0.5, "max_z": pos.z + size.z * 0.5,
		}
		t.assert_true(not _in_xz_rect(p, wrect),
			"pond 'to_town' (%.2f, %.2f) must be clear of the water box" % [p.x, p.z])
	var wade: Variant = area.get("wade_bounds", {})
	if wade is Dictionary and not (wade as Dictionary).is_empty():
		t.assert_true(not _in_xz_rect(p, wade as Dictionary),
			"pond 'to_town' (%.2f, %.2f) must be clear of wade_bounds" % [p.x, p.z])