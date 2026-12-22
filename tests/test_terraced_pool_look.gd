extends RefCounted

# Terraced pool look target (docs/design brief "terraced pool foreground,
# atmosphere, lantern"): the area carries a blurred foreground prop strip,
# a thicker mist, a stronger vignette and glow, a low morning sun, and a
# trail lantern among the props with a matching 'lantern_*' light beside it.
# These tests fail while data/areas/terraced_pool.json has no foreground
# block, a mist/vignette/glow below target, or no lantern prop + light.

const AREA_ID := "terraced_pool"
const LANTERN_MODEL := "res://game/assets/models/trail_lantern.glb"
const SPACING_MIN_M := 0.8
const SPACING_MAX_M := 1.6
const MIST_DENSITY_MIN := 0.15
const VIGNETTE_STRENGTH_MIN := 0.75
const GLOW_INTENSITY_MIN := 0.6
const LANTERN_LIGHT_MAX_DIST_M := 2.5


func _load_json_dict(t, path: String, what: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable (%s)" % [path, what])
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object (%s)" % [path, what])
	if not (parsed is Dictionary):
		return {}
	return parsed as Dictionary


func _area_json(t) -> Dictionary:
	return _load_json_dict(t, "res://data/areas/%s.json" % AREA_ID, AREA_ID + " area")


## Horizontal (x/z plane) distance between two [x, y, z] positions in metres.
func _horizontal_dist_m(a: Array, b: Array) -> float:
	if a.size() < 3 or b.size() < 3:
		return INF
	var dx := float(a[0]) - float(b[0])
	var dz := float(a[2]) - float(b[2])
	return sqrt(dx * dx + dz * dz)


func test_terraced_pool_has_foreground(t) -> void:
	var area := _area_json(t)
	if area.is_empty():
		return
	var fg: Variant = area.get("foreground")
	t.assert_true(fg is Dictionary, "data/areas/%s.json must have a 'foreground' object" % AREA_ID)
	if not (fg is Dictionary):
		return
	var kinds: Variant = (fg as Dictionary).get("kinds")
	t.assert_true(kinds is Array, "%s: foreground.kinds must be an Array (got %s)" % [AREA_ID, type_string(typeof(kinds))])
	if kinds is Array:
		t.assert_true(not (kinds as Array).is_empty(), "%s: foreground.kinds must be non-empty" % AREA_ID)
	var spacing: Variant = (fg as Dictionary).get("spacing_m")
	t.assert_true(spacing is float or spacing is int,
		"%s: foreground.spacing_m must be a number (got %s)" % [AREA_ID, str(spacing)])
	if spacing is float or spacing is int:
		var s := float(spacing)
		t.assert_true(s >= SPACING_MIN_M and s <= SPACING_MAX_M,
			"%s: foreground.spacing_m must be between %.1f and %.1f m (got %s)" % [AREA_ID, SPACING_MIN_M, SPACING_MAX_M, str(s)])


func test_terraced_pool_look_targets(t) -> void:
	var area := _area_json(t)
	if area.is_empty():
		return
	var look: Variant = area.get("look")
	t.assert_true(look is Dictionary, "data/areas/%s.json must have a 'look' object" % AREA_ID)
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
		t.assert_true(float(vignette) >= VIGNETTE_STRENGTH_MIN,
			"%s: look.vignette_strength must be >= %.2f (got %s)" % [AREA_ID, VIGNETTE_STRENGTH_MIN, str(vignette)])
	var glow: Variant = (look as Dictionary).get("glow_intensity")
	t.assert_true(glow is float or glow is int,
		"%s: look.glow_intensity must be a number (got %s)" % [AREA_ID, str(glow)])
	if glow is float or glow is int:
		t.assert_true(float(glow) >= GLOW_INTENSITY_MIN,
			"%s: look.glow_intensity must be >= %.1f (got %s)" % [AREA_ID, GLOW_INTENSITY_MIN, str(glow)])


func test_terraced_pool_sun_rotation(t) -> void:
	var area := _area_json(t)
	if area.is_empty():
		return
	var look: Variant = area.get("look")
	if not (look is Dictionary):
		return
	var rot: Variant = (look as Dictionary).get("sun_rotation_deg")
	t.assert_true(rot is Array, "%s: look.sun_rotation_deg must be an Array (got %s)" % [AREA_ID, type_string(typeof(rot))])
	if not (rot is Array):
		return
	var arr := rot as Array
	t.assert_true(arr.size() == 3, "%s: look.sun_rotation_deg must have 3 entries (got %d)" % [AREA_ID, arr.size()])
	if arr.size() != 3:
		return
	for i in range(3):
		t.assert_true(arr[i] is float or arr[i] is int,
			"%s: look.sun_rotation_deg[%d] must be a number (got %s)" % [AREA_ID, i, type_string(typeof(arr[i]))])
	t.assert_near(float(arr[0]), -30.0, 0.001, "%s: look.sun_rotation_deg[0] must be -30" % AREA_ID)
	t.assert_near(float(arr[1]), 28.0, 0.001, "%s: look.sun_rotation_deg[1] must be 28" % AREA_ID)
	t.assert_near(float(arr[2]), 0.0, 0.001, "%s: look.sun_rotation_deg[2] must be 0" % AREA_ID)


func test_terraced_pool_has_lantern_prop_and_light(t) -> void:
	var area := _area_json(t)
	if area.is_empty():
		return
	var lantern_pos: Variant = null
	var props: Variant = area.get("props")
	t.assert_true(props is Array, "%s: props must be an Array (got %s)" % [AREA_ID, type_string(typeof(props))])
	if props is Array:
		for p in (props as Array):
			if p is Dictionary and (p as Dictionary).get("model") == LANTERN_MODEL:
				var pos: Variant = (p as Dictionary).get("pos")
				if pos is Array:
					lantern_pos = pos as Array
					break
	t.assert_true(lantern_pos != null,
		"%s: props must contain an entry with model '%s'" % [AREA_ID, LANTERN_MODEL])
	var lights: Variant = area.get("lights")
	t.assert_true(lights is Array, "%s: lights must be an Array (got %s)" % [AREA_ID, type_string(typeof(lights))])
	if not (lights is Array) or lantern_pos == null:
		return
	var nearest := INF
	for l in (lights as Array):
		if not (l is Dictionary):
			continue
		var id: Variant = (l as Dictionary).get("id")
		if not (id is String) or not (id as String).begins_with("lantern_"):
			continue
		var pos: Variant = (l as Dictionary).get("pos")
		if not (pos is Array):
			continue
		nearest = minf(nearest, _horizontal_dist_m(lantern_pos as Array, pos as Array))
	t.assert_true(nearest <= LANTERN_LIGHT_MAX_DIST_M,
		"%s: lights must contain a 'lantern_*' light within %.1f m horizontally of the lantern prop (nearest: %s)" % [AREA_ID, LANTERN_LIGHT_MAX_DIST_M, str(nearest) if is_finite(nearest) else "none"])
