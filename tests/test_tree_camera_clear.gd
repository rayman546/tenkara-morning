extends RefCounted
# Near trees: a tree canopy must never fill the camera. The camera rides at
# angler + (0, 5.0, 11.0) looking down, so any tree standing between a walkable
# point and the camera (in the +z screen-space cone toward the camera) hides the
# view. For every tree in the three terraced-style zones (the "trees" key plus
# any tree props), no walkable point on the south half (z >= 0) of the area
# bounds -- on a 2 m grid, with finite ground and wade-depth <= 0.55 m -- may
# have a tree in its cone: tree.z in (p.z, p.z + 12), |tree.x - p.x| < 3, and
# within 7 m horizontally of p. Trees beyond bounds.max_z + 2 are forest
# backdrop and exempt. Each zone keeps at least 40 trees.

const AREA_IDS := ["terraced_pool", "reed_marsh", "cascade_steps"]
const GRID_M := 2.0                 # walkable-point grid spacing
const CONE_REACH_M := 12.0          # tree.z in (p.z, p.z + 12)
const CONE_HALF_X_M := 3.0          # |tree.x - p.x| < 3
const TREE_REACH_M := 7.0           # within 7 m horizontally of the point
const BACKDROP_MARGIN_M := 2.0      # tree.z > bounds.max_z + 2 is backdrop
const MIN_TREES_PER_ZONE := 40
const MAX_WADE_DEPTH := 0.55


func _load_area_json(t, area_id: String) -> Dictionary:
	var path := "res://data/areas/%s.json" % area_id
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable (%s)" % [path, area_id])
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


## Every tree placement in the area: the "trees" list plus any prop whose
## model name says "tree".
func _tree_entries(area: Dictionary) -> Array:
	var out: Array = []
	var trees: Variant = area.get("trees", [])
	if trees is Array:
		out.append_array(trees as Array)
	var props: Variant = area.get("props", [])
	if props is Array:
		for raw in props as Array:
			if not (raw is Dictionary):
				continue
			var model := str((raw as Dictionary).get("model", ""))
			if model.get_file().to_lower().contains("tree"):
				out.append(raw)
	return out


## Walkable points on the south half: 2 m grid inside bounds, z >= 0, finite
## ground, water depth <= 0.55 m.
func _walkable_points(geo: AreaGeo, bounds: Dictionary) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var min_x := float(bounds.get("min_x", 0.0))
	var max_x := float(bounds.get("max_x", 0.0))
	var max_z := float(bounds.get("max_z", 0.0))
	var k_x := 0
	while min_x + GRID_M * float(k_x) <= max_x + 0.0001:
		var k_z := 0
		while GRID_M * float(k_z) <= max_z + 0.0001:
			var p := Vector2(min_x + GRID_M * float(k_x), GRID_M * float(k_z))
			if p.y >= 0.0:
				var gy := geo.ground_y(p.x, p.y)
				if is_finite(gy) and geo.depth(p.x, p.y) <= MAX_WADE_DEPTH:
					pts.append(p)
			k_z += 1
		k_x += 1
	return pts


func test_tree_camera_clear(t) -> void:
	for area_id in AREA_IDS:
		var area := _load_area_json(t, area_id)
		if area.is_empty():
			continue
		var bounds: Variant = area.get("bounds", {})
		if not (bounds is Dictionary):
			t.assert_true(false, "%s: bounds must be an object" % area_id)
			continue
		var geo := AreaGeo.for_area(area)
		var backdrop_z := float(bounds.get("max_z", 0.0)) + BACKDROP_MARGIN_M
		var trees := _tree_entries(area)
		for p in _walkable_points(geo, bounds as Dictionary):
			for i in range(trees.size()):
				var raw: Variant = trees[i]
				if not (raw is Dictionary):
					continue
				var pos: Variant = (raw as Dictionary).get("pos", null)
				if not (pos is Array) or (pos as Array).size() < 3:
					continue
				var arr := pos as Array
				var tx := float(arr[0])
				var tz := float(arr[2])
				if tz > backdrop_z:
					continue  # forest backdrop beyond the bounds: allowed
				if tz <= p.y or tz >= p.y + CONE_REACH_M:
					continue
				if absf(tx - p.x) >= CONE_HALF_X_M:
					continue
				if Vector2(tx, tz).distance_to(p) > TREE_REACH_M:
					continue
				t.assert_true(false,
					"%s: tree %d at (%s, %s) blocks the camera from walkable point (%s, %s)" % [
						area_id, i, str(tx), str(tz), str(p.x), str(p.y)])


func test_tree_count_floor(t) -> void:
	for area_id in AREA_IDS:
		var area := _load_area_json(t, area_id)
		if area.is_empty():
			continue
		var trees := _tree_entries(area)
		t.assert_true(trees.size() >= MIN_TREES_PER_ZONE,
			"%s: must keep >= %d trees (got %d)" % [area_id, MIN_TREES_PER_ZONE, trees.size()])