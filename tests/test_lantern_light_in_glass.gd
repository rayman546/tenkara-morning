extends RefCounted
# Failing tests for lantern light placement. Area lights whose id starts with
# "lantern" are placed on the trail-lantern POST axis (same x/z as the prop),
# but they should sit at the lantern's GLASS centre:
#   glass_centre = prop.pos + scale * rotate_y(prop.rot_y) * (-0.268, 1.459, 0.0)
# with Godot Y-up rotation by prop.rot_y degrees:
#   dx = lx*cos(theta) + lz*sin(theta), dz = -lx*sin(theta) + lz*cos(theta), dy = ly
# scale is prop["scale"] when present, else 1.0. Every lantern light must also
# have a trail_lantern.glb prop within 2.5 m horizontally (no orphan lights).
# The checks apply ONLY to areas that contain at least one trail_lantern.glb
# prop; areas with no trail_lantern prop at all (e.g. fish_market, whose
# lantern_* lights are interior counter lamps) are skipped entirely.
# Synchronous only (no `await`); *_height.json and files that fail to parse to
# a Dictionary are skipped, so nothing here can SCRIPT ERROR on bad data.

const LANTERN_MODEL := "res://game/assets/models/trail_lantern.glb"
const GLASS_LOCAL := Vector3(-0.268, 1.459, 0.0)
const NEAR_TOL := 2.5 # max horizontal metres from light to its lantern prop
const GLASS_TOL := 0.12 # max 3D metres from light pos to glass centre


# 1) No orphan lantern lights: every light with an id starting with "lantern"
# in every area JSON must have a trail_lantern.glb prop within NEAR_TOL m.
func test_01_every_lantern_light_has_a_nearby_lantern_prop(t) -> void:
	var files := _area_files()
	t.assert_true(not files.is_empty(),
			"res://data/areas must contain area JSON files to check (found none)")
	for path in files:
		var area := _parse_area(path)
		if area.is_empty():
			continue
		if not _has_lantern_prop(area):
			continue # interior-lamp areas are skipped entirely
		var area_id := str(area.get("id", path))
		var props := _props_of(area)
		for light in _lantern_lights(area):
			var lid := str(light.get("id", "?"))
			var lpos := _vec3(light.get("pos"), Vector3.ZERO)
			var prop := _nearest_lantern_prop(props, lpos, NEAR_TOL)
			t.assert_true(not prop.is_empty(),
					"%s light '%s' at %s has no trail_lantern.glb prop within %s m (orphan lantern light)" % [
						area_id, lid, str(lpos), str(NEAR_TOL)])


# 2) Every lantern light sits at the lantern's glass centre (3D, <= GLASS_TOL).
func test_02_lantern_light_pos_at_glass_centre(t) -> void:
	for path in _area_files():
		var area := _parse_area(path)
		if area.is_empty():
			continue
		if not _has_lantern_prop(area):
			continue # interior-lamp areas are skipped entirely
		var area_id := str(area.get("id", path))
		var props := _props_of(area)
		for light in _lantern_lights(area):
			var lid := str(light.get("id", "?"))
			var lpos := _vec3(light.get("pos"), Vector3.ZERO)
			var prop := _nearest_lantern_prop(props, lpos, NEAR_TOL)
			if prop.is_empty():
				continue # orphan case is covered by test_01
			var centre := _glass_centre(prop, _vec3(prop.get("pos"), Vector3.ZERO))
			var dist := lpos.distance_to(centre)
			t.assert_true(dist <= GLASS_TOL,
					"%s light '%s' at %s must sit at the lantern glass centre %s (dist %s > %s)" % [
						area_id, lid, str(lpos), str(centre), str(dist), str(GLASS_TOL)])


func _area_files() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open("res://data/areas")
	if dir == null:
		return out
	for fname in dir.get_files():
		if not fname.ends_with(".json") or fname.ends_with("_height.json"):
			continue
		out.append("res://data/areas/" + fname)
	out.sort()
	return out


func _parse_area(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func _has_lantern_prop(area: Dictionary) -> bool:
	for p in _props_of(area):
		if p is Dictionary and str((p as Dictionary).get("model", "")) == LANTERN_MODEL:
			return true
	return false


func _props_of(area: Dictionary) -> Array:
	var props: Variant = area.get("props", [])
	return props if props is Array else []


func _lantern_lights(area: Dictionary) -> Array:
	var out: Array = []
	var lights: Variant = area.get("lights", [])
	if not (lights is Array):
		return out
	for l in lights:
		if l is Dictionary and str((l as Dictionary).get("id", "")).begins_with("lantern"):
			out.append(l)
	return out


func _nearest_lantern_prop(props: Array, pos: Vector3, max_d: float) -> Dictionary:
	var best: Dictionary = {}
	var best_d := max_d
	for p in props:
		if not (p is Dictionary):
			continue
		if str((p as Dictionary).get("model", "")) != LANTERN_MODEL:
			continue
		var pp := _vec3((p as Dictionary).get("pos"), pos)
		var d := Vector2(pos.x - pp.x, pos.z - pp.z).length()
		if d < best_d:
			best_d = d
			best = p as Dictionary
	return best


func _glass_centre(prop: Dictionary, prop_pos: Vector3) -> Vector3:
	var s := float(prop.get("scale", 1.0))
	var theta := deg_to_rad(float(prop.get("rot_y", 0.0)))
	var lx := GLASS_LOCAL.x * s
	var lz := GLASS_LOCAL.z * s
	var ly := GLASS_LOCAL.y * s
	return prop_pos + Vector3(lx * cos(theta) + lz * sin(theta), ly,
			-lx * sin(theta) + lz * cos(theta))


func _vec3(v: Variant, fallback: Vector3) -> Vector3:
	if v is Array and (v as Array).size() >= 3:
		var a := v as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return fallback