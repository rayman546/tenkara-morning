extends RefCounted
# Failing tests for the omnipart town dressing job: data/areas/town.json must
# wire the new shared models in as solid props / signpost models:
#   - at least 1 solid display_rack.glb prop within 4.0 m XZ of the rod shop
#     L4 door [21.2, 0.344, -2.33]
#   - at least 2 solid trail_lantern.glb props
#   - the open trail signposts "exit_E" uses signpost.glb and "exit_W" uses
#     the mirrored signpost_w.glb
#   - all four GLB files exist via ResourceLoader.exists()
# JSON-only, synchronous, no await. Missing pieces produce FAIL lines, never
# a SCRIPT ERROR (everything dynamic via get / type checks).


const AREA_JSON := "res://data/areas/town.json"
const RACK_MODEL := "res://game/assets/models/display_rack.glb"
const LANTERN_MODEL := "res://game/assets/models/trail_lantern.glb"
const SIGNPOST_MODEL := "res://game/assets/models/signpost.glb"
const SIGNPOST_W_MODEL := "res://game/assets/models/signpost_w.glb"
# Rod shop L4 door, and the slack around it for the rack.
const DOOR := Vector3(21.2, 0.344, -2.33)
const RACK_RANGE := 4.0


func _load_area_json() -> Dictionary:
	if not FileAccess.file_exists(AREA_JSON):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(AREA_JSON))
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


# Position of a prop/signpost dict as a Vector3 (Vector3.INF if unusable).
static func _pos_of(d: Dictionary) -> Vector3:
	var p: Variant = d.get("pos", null)
	if p is Array and (p as Array).size() == 3:
		var a := p as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.INF


static func _props_using(data: Dictionary, model: String) -> Array:
	var out: Array = []
	for raw in data.get("props", []):
		if not (raw is Dictionary):
			continue
		var p := raw as Dictionary
		if str(p.get("model", "")) == model:
			out.append(p)
	return out


# 1) A solid display_rack.glb prop stands near the rod shop L4 door.
func test_rack_near_rod_shop_door(t) -> void:
	var data := _load_area_json()
	t.assert_true(not data.is_empty(), "data/areas/town.json must exist and parse")
	if data.is_empty():
		return
	var found := false
	for p in _props_using(data, RACK_MODEL):
		if not bool(p.get("solid", false)):
			continue
		var pos := _pos_of(p)
		if pos == Vector3.INF:
			continue
		var d := pos - DOOR
		d.y = 0.0
		if d.length() <= RACK_RANGE:
			found = true
			break
	t.assert_true(found,
			"town must keep >=1 solid %s prop within %.1f m (XZ) of the rod shop door %s" % [RACK_MODEL, RACK_RANGE, str(DOOR)])


# 2) At least 2 solid trail_lantern.glb props.
func test_two_solid_trail_lanterns(t) -> void:
	var data := _load_area_json()
	if data.is_empty():
		t.assert_true(false, "data/areas/town.json must exist and parse")
		return
	var n := 0
	for p in _props_using(data, LANTERN_MODEL):
		if bool(p.get("solid", false)):
			n += 1
	t.assert_true(n >= 2, "town must keep >=2 solid %s props (got %d)" % [LANTERN_MODEL, n])


# 3) The open trail signposts use the shared signpost models: exit_E keeps
# signpost.glb (east-pointing), exit_W uses the mirrored signpost_w.glb.
func test_open_signposts_use_signpost_model(t) -> void:
	var data := _load_area_json()
	if data.is_empty():
		t.assert_true(false, "data/areas/town.json must exist and parse")
		return
	var by_id := {}
	for raw in data.get("signposts", []):
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) != "":
			by_id[str((raw as Dictionary).get("id"))] = raw as Dictionary
	var want_model := {
		"exit_E": SIGNPOST_MODEL,
		"exit_W": SIGNPOST_W_MODEL,
	}
	for id in want_model.keys():
		var sp: Variant = by_id.get(id, null)
		if not (sp is Dictionary):
			t.assert_true(false, "town must keep signpost \"%s\"" % id)
			continue
		t.assert_eq(str((sp as Dictionary).get("model", "")), want_model[id],
				"signpost %s must use model %s" % [id, want_model[id]])


# 4) All GLB paths used by the signposts and lantern props exist on disk.
func test_prop_models_exist(t) -> void:
	for path in [RACK_MODEL, LANTERN_MODEL, SIGNPOST_MODEL, SIGNPOST_W_MODEL]:
		t.assert_true(ResourceLoader.exists(path), "%s must exist on disk" % path)