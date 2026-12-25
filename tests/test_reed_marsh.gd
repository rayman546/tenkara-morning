extends RefCounted
# Failing tests for the reed marsh zone (dressing, atmosphere, pier, islands).
# The scene + area json + baked height grid are already in the repo, but
# props/trees are empty today, so the zone is not dressed: no cattail islands,
# no cedar trees, no trail lantern, no pier. These tests fail today through
# assertion lines only — an empty props/trees list means the count asserts fail,
# the lantern/pier/cattail asserts fail, while the scene load and atmosphere
# asserts already pass.

const AREA_ID := "reed_marsh"
const AREA_JSON := "res://data/areas/reed_marsh.json"
const AREA_SCENE := "res://game/scenes/reed_marsh.tscn"
const LANTERN_MODEL := "res://game/assets/models/trail_lantern.glb"
const CEDAR_MODEL := "res://game/assets/models/cedar_tree_hd2d.glb"
const CATTAIL_MODEL := "res://game/assets/models/t_cattail_clump.glb"
const BRIDGE_MODEL := "res://game/assets/models/p_footbridge_walk.glb"
const PROPS_MIN := 100
const TREES_MIN := 30
const CATTAILS_MIN := 25
const MIST_DENSITY_MIN := 0.15
const VIGNETTE_MIN := 0.6
const VIGNETTE_MAX := 0.9
const LANTERN_LIGHT_MAX_DIST_M := 2.5
const WATER_MARGIN_M := 0.05 # ground must be at least this far above water level
const STEP_M := 0.25 # sample spacing of the pier walk
const MAX_STEP_DY := 0.35 # biggest height change between consecutive samples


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


func _pos_arr(entry: Dictionary) -> Variant:
	var pos: Variant = entry.get("pos", null)
	if pos is Array:
		return pos as Array
	return null


func _horizontal_dist_m(a: Variant, b: Variant) -> float:
	var pa := a as Array
	var pb := b as Array
	if pa == null or pb == null or pa.size() < 3 or pb.size() < 3:
		return INF
	var dx := float(pa[0]) - float(pb[0])
	var dz := float(pa[2]) - float(pb[2])
	return sqrt(dx * dx + dz * dz)


# Walk the 2D polyline in STEP_M samples; every sample must have finite
# ground and no consecutive pair may change height by more than MAX_STEP_DY.
# AreaGeo.ground_y is bridge-deck-aware: a bridge deck over water reads as the
# deck top, never as the pond bed underneath.
func _walk_polyline(t, geo: AreaGeo, points: Array[Vector2], label: String) -> void:
	t.assert_true(points.size() >= 2, "%s needs at least two points" % label)
	if points.size() < 2:
		return
	var prev := NAN
	for i in range(points.size() - 1):
		var a: Vector2 = points[i]
		var b: Vector2 = points[i + 1]
		var dist := a.distance_to(b)
		if dist <= 0.0:
			continue
		var n := maxi(1, int(ceil(dist / STEP_M)))
		for k in range(n + 1):
			var p := a.lerp(b, float(k) / float(n))
			var gy := geo.ground_y(p.x, p.y)
			t.assert_true(is_finite(gy),
				"%s hits no ground at (%.2f, %.2f)" % [label, p.x, p.y])
			if not is_finite(gy):
				prev = NAN
				continue
			if is_finite(prev):
				t.assert_true(absf(gy - prev) <= MAX_STEP_DY,
					"%s has a %.2f m step at (%.2f, %.2f): ground_y %.2f -> %.2f"
						% [label, absf(gy - prev), p.x, p.y, prev, gy])
			prev = gy


# 1) The scene instantiates, the baked height grid carries the zone, and the
# spawn stands on its own ground.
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
	t.assert_near(gy, spawn.y, 0.05,
		"spawn (%.2f, %.2f) ground must be ~%.2f (got %s)" % [spawn.x, spawn.z, spawn.y, str(gy)])


# 2) The zone is dressed: >= 100 props and >= 30 cedar trees.
# FAILS today: props and trees are [].
func test_dressed(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var props: Variant = data.get("props", null)
	t.assert_true(props is Array, "%s: props must be an Array (got %s)" % [AREA_ID, type_string(typeof(props))])
	if props is Array:
		t.assert_true((props as Array).size() >= PROPS_MIN,
			"%s: props must have >= %d entries to dress the marsh (got %d)" % [AREA_ID, PROPS_MIN, (props as Array).size()])
	var trees: Variant = data.get("trees", null)
	t.assert_true(trees is Array, "%s: trees must be an Array (got %s)" % [AREA_ID, type_string(typeof(trees))])
	if not (trees is Array):
		return
	t.assert_true((trees as Array).size() >= TREES_MIN,
		"%s: trees must have >= %d entries (got %d)" % [AREA_ID, TREES_MIN, (trees as Array).size()])
	for raw in trees as Array:
		if not (raw is Dictionary):
			continue
		t.assert_eq(str((raw as Dictionary).get("model", "")), CEDAR_MODEL,
			"%s: every tree must use %s" % [AREA_ID, CEDAR_MODEL])


# 3) The atmosphere block: foreground strip, mist, vignette.
func test_atmosphere(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var fg: Variant = data.get("foreground", null)
	t.assert_true(fg is Dictionary, "%s: 'foreground' must be an object" % AREA_ID)
	if not (fg is Dictionary):
		return
	var kinds: Variant = (fg as Dictionary).get("kinds", null)
	t.assert_true(kinds is Array and not (kinds as Array).is_empty(),
		"%s: foreground.kinds must be a non-empty Array (got %s)" % [AREA_ID, str(kinds)])
	var look: Variant = data.get("look", null)
	t.assert_true(look is Dictionary, "%s: 'look' must be an object" % AREA_ID)
	if not (look is Dictionary):
		return
	var mist: Variant = (look as Dictionary).get("mist_density", null)
	t.assert_true(mist is float or mist is int,
		"%s: look.mist_density must be a number (got %s)" % [AREA_ID, str(mist)])
	if mist is float or mist is int:
		t.assert_true(float(mist) >= MIST_DENSITY_MIN,
			"%s: look.mist_density must be >= %.2f (got %s)" % [AREA_ID, MIST_DENSITY_MIN, str(mist)])
	var vignette: Variant = (look as Dictionary).get("vignette_strength", null)
	t.assert_true(vignette is float or vignette is int,
		"%s: look.vignette_strength must be a number (got %s)" % [AREA_ID, str(vignette)])
	if vignette is float or vignette is int:
		t.assert_true(float(vignette) >= VIGNETTE_MIN and float(vignette) <= VIGNETTE_MAX,
			"%s: look.vignette_strength must be between %.1f and %.1f (got %s)" % [AREA_ID, VIGNETTE_MIN, VIGNETTE_MAX, str(vignette)])


# 4) A trail lantern prop with a 'lantern_*' light beside it.
# FAILS today: props and lights are [].
func test_lantern(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var props: Variant = data.get("props", null)
	t.assert_true(props is Array, "%s: props must be an Array (got %s)" % [AREA_ID, type_string(typeof(props))])
	var lantern_pos: Variant = null
	if props is Array:
		for raw in props as Array:
			if not (raw is Dictionary):
				continue
			var entry := raw as Dictionary
			if str(entry.get("model", "")) == LANTERN_MODEL:
				var pos: Variant = _pos_arr(entry)
				if pos != null:
					lantern_pos = pos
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
		var light := raw as Dictionary
		var id: Variant = light.get("id", null)
		if not (id is String) or not (id as String).begins_with("lantern_"):
			continue
		var pos: Variant = _pos_arr(light)
		if pos == null:
			continue
		nearest = minf(nearest, _horizontal_dist_m(lantern_pos, pos))
	t.assert_true(nearest <= LANTERN_LIGHT_MAX_DIST_M,
		"%s: lights must contain a 'lantern_*' light within %.1f m horizontally of the lantern prop (nearest: %s)"
			% [AREA_ID, LANTERN_LIGHT_MAX_DIST_M, str(nearest) if is_finite(nearest) else "none"])


# 5) No prop or tree stands inside a water rect where the ground is below the
# water level + 0.05 (i.e. nothing planted in open water).
func test_no_props_in_open_water(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "%s must have terrain for the water check" % AREA_ID)
	if not geo.has_terrain():
		return
	var waters: Variant = data.get("waters", null)
	if not (waters is Array):
		return
	var entries: Array = []
	for key in ["props", "trees"]:
		var list: Variant = data.get(key, null)
		if list is Array:
			entries.append([key, list as Array])
	for pair in entries:
		var key: String = pair[0]
		for raw in pair[1] as Array:
			if not (raw is Dictionary):
				continue
			var pos: Variant = _pos_arr(raw as Dictionary)
			if pos == null or pos.size() < 3:
				continue
			var x := float(pos[0])
			var z := float(pos[2])
			for w in waters as Array:
				if not (w is Dictionary):
					continue
				var rect := w as Dictionary
				if x < float(rect.get("min_x", 0.0)) or x > float(rect.get("max_x", 0.0)):
					continue
				if z < float(rect.get("min_z", 0.0)) or z > float(rect.get("max_z", 0.0)):
					continue
				var level := float(rect.get("level", 0.0))
				var gy := geo.ground_y(x, z)
				if is_finite(gy):
					t.assert_true(gy >= level + WATER_MARGIN_M,
						"%s: %s at (%.2f, %.2f) sits in water rect '%s' with ground %.2f below level %.2f + %.2f"
							% [AREA_ID, key, x, z, str(rect.get("id", "?")), gy, level, WATER_MARGIN_M])


# 6) A 'pier' bridge built from the footbridge model, and the angler can walk
# the pier route in 0.25 m steps with no step taller than 0.35 m.
# FAILS today: bridges is [], so the pier route crosses open marsh water.
func test_pier(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var bridges: Variant = data.get("bridges", null)
	t.assert_true(bridges is Array, "%s: bridges must be an Array (got %s)" % [AREA_ID, type_string(typeof(bridges))])
	if not (bridges is Array):
		return
	var pier: Dictionary = {}
	for raw in bridges as Array:
		if not (raw is Dictionary):
			continue
		var entry := raw as Dictionary
		if str(entry.get("id", "")) == "pier":
			pier = entry
			break
	t.assert_true(not pier.is_empty(), "%s: bridges must contain an entry with id 'pier'" % AREA_ID)
	if pier.is_empty():
		return
	t.assert_eq(str(pier.get("model", "")), BRIDGE_MODEL,
		"%s: the pier must use %s" % [AREA_ID, BRIDGE_MODEL])
	var geo := AreaGeo.for_area(data)
	t.assert_true(geo.has_terrain(), "%s must have terrain for the pier walk" % AREA_ID)
	if not geo.has_terrain():
		return
	var route: Array[Vector2] = [Vector2(-5.0, 4.5), Vector2(-5.0, -1.5)]
	_walk_polyline(t, geo, route, "reed_marsh pier route")


# 7) The islands: >= 25 cattail clump props. FAILS today: props is [].
func test_islands(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var props: Variant = data.get("props", null)
	t.assert_true(props is Array, "%s: props must be an Array (got %s)" % [AREA_ID, type_string(typeof(props))])
	if not (props is Array):
		return
	var cattails := 0
	for raw in props as Array:
		if raw is Dictionary and str((raw as Dictionary).get("model", "")) == CATTAIL_MODEL:
			cattails += 1
	t.assert_true(cattails >= CATTAILS_MIN,
		"%s: at least %d props must use %s to build the islands (got %d)" % [AREA_ID, CATTAILS_MIN, CATTAIL_MODEL, cattails])


# 8) heron-shade-fix: the day ambient must be high enough for the shaded NE
# hillside to read (>= 0.5) while the night ambient key keeps night dark
# (<= 0.1); ground_dark_tone stays at its inert-for-terrain 0.006.
func test_ambient_energy_keys(t) -> void:
	var data := _json_file(t, AREA_JSON)
	if data.is_empty():
		return
	var look: Variant = data.get("look", null)
	t.assert_true(look is Dictionary, "%s: 'look' must be an object" % AREA_ID)
	if not (look is Dictionary):
		return
	var ae: Variant = (look as Dictionary).get("ambient_energy", null)
	t.assert_true(ae is float or ae is int,
		"%s: look.ambient_energy must be a number (got %s)" % [AREA_ID, str(ae)])
	if ae is float or ae is int:
		t.assert_true(float(ae) >= 0.5,
			"%s: look.ambient_energy must be >= 0.5 so the shaded hillside reads (got %s)" % [AREA_ID, str(ae)])
	var an: Variant = (look as Dictionary).get("ambient_energy_night", null)
	t.assert_true(an is float or an is int,
		"%s: look.ambient_energy_night must be a number (got %s)" % [AREA_ID, str(an)])
	if an is float or an is int:
		t.assert_true(float(an) <= 0.1,
			"%s: look.ambient_energy_night must be <= 0.1 to keep night dark (got %s)" % [AREA_ID, str(an)])