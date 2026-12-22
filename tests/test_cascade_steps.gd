extends RefCounted

# Failing tests for the cascade_steps zone dressing: the terrain/waters/look
# are already in the repo, but props/trees/lights are empty today, so the zone
# is bare and the lantern is missing. These tests fail through assertion lines
# only: zone loads (test 1) passes, dressing/atmosphere/lantern/water-cascade
# checks fail until the zone is dressed.

const AREA_ID := "cascade_steps"
const AREA_JSON := "res://data/areas/%s.json" % AREA_ID
const AREA_SCENE := "res://game/scenes/%s.tscn" % AREA_ID
const TREE_MODEL := "res://game/assets/models/cedar_tree_hd2d.glb"
const LANTERN_MODEL := "res://game/assets/models/trail_lantern.glb"
const MIN_PROPS := 60
const MIN_TREES := 30
const MIST_DENSITY_MIN := 0.15
const VIGNETTE_STRENGTH_MIN := 0.6
const VIGNETTE_STRENGTH_MAX := 0.9
const LANTERN_LIGHT_MAX_DIST_M := 2.5
const WATER_MARGIN := 0.05 # ground below water level + this = under water
const WALK_STEP_M := 0.25
const MAX_STEP_DY := 0.35
const CASCADE_LEVELS := [1.65, 1.10, 0.55, 0.0]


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


func _arr3(a: Variant) -> Vector3:
	var arr := a as Array
	if arr == null or arr.size() < 3:
		return Vector3.ZERO
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func _entry_pos(entry: Dictionary) -> Vector3:
	return _arr3(entry.get("pos", null))


func _horizontal_dist_m(a: Vector3, b: Vector3) -> float:
	var dx := a.x - b.x
	var dz := a.z - b.z
	return sqrt(dx * dx + dz * dz)


func _waters(data: Dictionary) -> Array:
	var w: Variant = data.get("waters", null)
	if w is Array:
		return w as Array
	return []


func _rect_contains(rect: Dictionary, x: float, z: float) -> bool:
	var min_x := float(rect.get("min_x", 0.0))
	var max_x := float(rect.get("max_x", 0.0))
	var min_z := float(rect.get("min_z", 0.0))
	var max_z := float(rect.get("max_z", 0.0))
	return x >= min_x and x <= max_x and z >= min_z and z <= max_z


# 1) The scene instantiates, the baked height grid carries the zone, and the
# spawn stands on ground within 0.05 m of its own y.
func test_loads(t) -> void:
	var scene := load(AREA_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % AREA_SCENE)
	if scene == null:
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % AREA_SCENE)
	if area == null:
		return
	var root := (Engine.get_main_loop() as SceneTree).root
	root.add_child(area)
	t.assert_eq(str(area.get("area_id")), AREA_ID,
		"the scene root must carry area_id '%s'" % AREA_ID)
	area.free()

	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "%s must load its baked height grid" % AREA_ID)
	if not geo.has_terrain():
		return
	var spawn := _arr3(data.get("spawn", null))
	var gy := geo.ground_y(spawn.x, spawn.z)
	t.assert_true(is_finite(gy),
		"spawn (%.2f, %.2f) must have finite ground (got %s)" % [spawn.x, spawn.z, str(gy)])
	t.assert_near(gy, spawn.y, 0.05,
		"spawn (%.2f, %.2f) ground must be within 0.05 of %.2f (got %s)" % [spawn.x, spawn.z, spawn.y, str(gy)])


# 2) The zone is dressed: >= 60 props and >= 30 trees, every tree using the
# cedar model. FAILS today: "props" and "trees" are [].
func test_dressed(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var props: Variant = data.get("props", null)
	t.assert_true(props is Array, "%s: props must be an Array (got %s)" % [AREA_ID, type_string(typeof(props))])
	if props is Array:
		t.assert_true((props as Array).size() >= MIN_PROPS,
			"%s must be dressed with >= %d props (got %d)" % [AREA_ID, MIN_PROPS, (props as Array).size()])
	var trees: Variant = data.get("trees", null)
	t.assert_true(trees is Array, "%s: trees must be an Array (got %s)" % [AREA_ID, type_string(typeof(trees))])
	if not (trees is Array):
		return
	t.assert_true((trees as Array).size() >= MIN_TREES,
		"%s must be dressed with >= %d trees (got %d)" % [AREA_ID, MIN_TREES, (trees as Array).size()])
	for raw in trees as Array:
		if not (raw is Dictionary):
			continue
		t.assert_eq(str((raw as Dictionary).get("model", "")), TREE_MODEL,
			"%s trees must use %s" % [AREA_ID, TREE_MODEL])


# 3) Atmosphere targets: foreground.kinds non-empty, mist >= 0.15, vignette
# between 0.6 and 0.9.
func test_atmosphere(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var fg: Variant = data.get("foreground", null)
	t.assert_true(fg is Dictionary, "%s must have a 'foreground' object" % AREA_ID)
	if fg is Dictionary:
		var kinds: Variant = (fg as Dictionary).get("kinds")
		t.assert_true(kinds is Array, "%s: foreground.kinds must be an Array (got %s)" % [AREA_ID, type_string(typeof(kinds))])
		if kinds is Array:
			t.assert_true(not (kinds as Array).is_empty(), "%s: foreground.kinds must be non-empty" % AREA_ID)
	var look: Variant = data.get("look", null)
	t.assert_true(look is Dictionary, "%s must have a 'look' object" % AREA_ID)
	if not (look is Dictionary):
		return
	var mist: Variant = (look as Dictionary).get("mist_density")
	t.assert_true(mist is float or mist is int,
		"%s: look.mist_density must be a number (got %s)" % [AREA_ID, str(mist)])
	if mist is float or mist is int:
		t.assert_true(float(mist) >= MIST_DENSITY_MIN,
			"%s: look.mist_density must be >= %.2f (got %s)" % [AREA_ID, MIST_DENSITY_MIN, str(mist)])
	var vignette: Variant = (look as Dictionary).get("vignette_strength")
	t.assert_true(vignette is float or vignette is int,
		"%s: look.vignette_strength must be a number (got %s)" % [AREA_ID, str(vignette)])
	if vignette is float or vignette is int:
		t.assert_true(float(vignette) >= VIGNETTE_STRENGTH_MIN and float(vignette) <= VIGNETTE_STRENGTH_MAX,
			"%s: look.vignette_strength must be between %.1f and %.1f (got %s)" % [AREA_ID, VIGNETTE_STRENGTH_MIN, VIGNETTE_STRENGTH_MAX, str(vignette)])


# 4) A trail lantern prop plus a 'lantern_*' light within 2.5 m of it.
# FAILS today: props and lights are [].
func test_lantern(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var lantern_pos: Variant = null
	var props: Variant = data.get("props", null)
	t.assert_true(props is Array, "%s: props must be an Array (got %s)" % [AREA_ID, type_string(typeof(props))])
	if props is Array:
		for p in props as Array:
			if p is Dictionary and str((p as Dictionary).get("model", "")) == LANTERN_MODEL:
				lantern_pos = _entry_pos(p as Dictionary)
				break
	t.assert_true(lantern_pos != null,
		"%s: props must contain an entry with model '%s'" % [AREA_ID, LANTERN_MODEL])
	var lights: Variant = data.get("lights", null)
	t.assert_true(lights is Array, "%s: lights must be an Array (got %s)" % [AREA_ID, type_string(typeof(lights))])
	if not (lights is Array) or lantern_pos == null:
		return
	var nearest := INF
	for raw in lights as Array:
		if not (raw is Dictionary):
			continue
		var l := raw as Dictionary
		var id: Variant = l.get("id")
		if not (id is String) or not (id as String).begins_with("lantern_"):
			continue
		var lp := _arr3(l.get("pos", null))
		nearest = minf(nearest, _horizontal_dist_m(lantern_pos as Vector3, lp))
	t.assert_true(nearest <= LANTERN_LIGHT_MAX_DIST_M,
		"%s: lights must contain a 'lantern_*' light within %.1f m horizontally of the lantern prop (nearest: %s)" % [AREA_ID, LANTERN_LIGHT_MAX_DIST_M, str(nearest) if is_finite(nearest) else "none"])


# 5) No prop and no tree stands inside a water rect whose bed is under the
# water surface (ground below level + 0.05).
func test_no_dressing_under_water(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "%s must have terrain for the water check" % AREA_ID)
	if not geo.has_terrain():
		return
	var waters := _waters(data)
	var entries: Array = []
	for key in ["props", "trees"]:
		var arr: Variant = data.get(key, null)
		if arr is Array:
			entries.append_array(arr as Array)
	for raw in entries:
		if not (raw is Dictionary):
			continue
		var pos := _entry_pos(raw as Dictionary)
		for raw_w in waters:
			if not (raw_w is Dictionary):
				continue
			var rect := raw_w as Dictionary
			if not _rect_contains(rect, pos.x, pos.z):
				continue
			var level := float(rect.get("level", 0.0))
			var gy := geo.ground_y(pos.x, pos.z)
			t.assert_true(gy >= level + WATER_MARGIN,
				"%s dressing at (%.2f, %.2f) sits in water '%s' (level %.2f) with ground %s below level + %.2f" % [
					AREA_ID, pos.x, pos.z, str(rect.get("id", "?")), level, str(gy), WATER_MARGIN])


# 6) Four cascade levels [1.65, 1.10, 0.55, 0.0] descending, and the pool
# (level 0.0) is wadeable from the spawn: walking north along x = 0 from the
# spawn in 0.25 m steps to z = 3.0, each step changes ground by <= 0.35 m and
# the ground drops below 0.0 somewhere between z = 4.0 and z = 2.0.
func test_cascade_levels(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var waters := _waters(data)
	t.assert_true(waters.size() == 4,
		"%s must have 4 cascade waters (got %d)" % [AREA_ID, waters.size()])
	if waters.size() != 4:
		return
	var levels: Array = []
	for raw in waters:
		if not (raw is Dictionary):
			continue
		var lv: Variant = (raw as Dictionary).get("level", null)
		t.assert_true(lv is float or lv is int,
			"%s: every water needs a numeric 'level' (got %s)" % [AREA_ID, str(lv)])
		if lv is float or lv is int:
			levels.append(float(lv))
	t.assert_true(levels.size() == 4,
		"%s: all 4 waters need a numeric 'level' (got %d)" % [AREA_ID, levels.size()])
	if levels.size() != 4:
		return
	levels.sort()
	levels.reverse()
	for i in range(4):
		t.assert_near(float(levels[i]), float(CASCADE_LEVELS[i]), 0.001,
			"%s: cascade levels sorted descending must be %s (got %s)" % [AREA_ID, str(CASCADE_LEVELS), str(levels)])

	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "%s must have terrain for the wade check" % AREA_ID)
	if not geo.has_terrain():
		return
	var spawn := _arr3(data.get("spawn", null))
	var zs: Array[float] = []
	var z := spawn.z
	while z > 3.0 + 0.001:
		zs.append(z)
		z -= WALK_STEP_M
	zs.append(3.0) # the walk always ends exactly at z = 3.0
	var prev := NAN
	var reached_subzero := false
	for zi in zs:
		var gy := geo.ground_y(0.0, zi)
		t.assert_true(is_finite(gy),
			"%s pool walk hits no ground at (0.00, %.2f)" % [AREA_ID, zi])
		if is_finite(gy):
			if is_finite(prev):
				t.assert_true(absf(gy - prev) <= MAX_STEP_DY,
					"%s pool walk has a %.2f m step at z = %.2f: ground_y %.2f -> %.2f" % [AREA_ID, absf(gy - prev), zi, prev, gy])
			if zi <= 4.0 and zi >= 2.0 and gy < 0.0:
				reached_subzero = true
			prev = gy
	t.assert_true(reached_subzero,
		"%s: walking north from the spawn the ground must drop below 0.0 between z = 4.0 and z = 2.0 (pool water level)" % AREA_ID)