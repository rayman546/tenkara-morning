extends RefCounted
# Failing tests for the pond props job: data/areas/circumference_pond.json
# must wire in the trail_lantern and signpost models:
#   - At least 2 props use "res://game/assets/models/trail_lantern.glb" with
#     "solid": true (solid trail lanterns ring the pond at night).
#   - "lights" has at least 2 entries (warm OmniLights near the lanterns).
#   - The "to_town" signpost uses "res://game/assets/models/signpost_w.glb".
#   - Both GLB paths exist on disk (ResourceLoader.exists).
# The runner is synchronous: no await. Everything about the not-yet-changed
# json is accessed dynamically so a missing piece produces a FAIL line, never
# a SCRIPT ERROR.

const AREA_JSON := "res://data/areas/circumference_pond.json"
const LANTERN_MODEL := "res://game/assets/models/trail_lantern.glb"
const SIGNPOST_MODEL := "res://game/assets/models/signpost_w.glb"

func _load_area_json() -> Dictionary:
	if not FileAccess.file_exists(AREA_JSON):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(AREA_JSON))
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


# Count of solid props using the given model.
static func _count_solid_props(data: Dictionary, model: String) -> int:
	var n := 0
	for raw in data.get("props", []):
		if not (raw is Dictionary):
			continue
		var p := raw as Dictionary
		if str(p.get("model", "")) == model and p.get("solid", false) == true:
			n += 1
	return n


# The signpost entry with the given id (empty dict if absent).
static func _signpost(data: Dictionary, id: String) -> Dictionary:
	for raw in data.get("signposts", []):
		if not (raw is Dictionary):
			continue
		var s := raw as Dictionary
		if str(s.get("id", "")) == id:
			return s
	return {}


func test_lantern_props_and_lights(t) -> void:
	var data := _load_area_json()
	t.assert_true(not data.is_empty(), "data/areas/circumference_pond.json must exist and parse")
	if data.is_empty():
		return
	var lanterns := _count_solid_props(data, LANTERN_MODEL)
	t.assert_true(lanterns >= 2,
			"pond must have >= 2 solid props using %s (found %d)" % [LANTERN_MODEL, lanterns])
	var lights: Variant = data.get("lights", null)
	var light_count := 0
	if lights is Array:
		light_count = (lights as Array).size()
	t.assert_true(light_count >= 2,
			"pond must have >= 2 lights near the lanterns (found %d)" % light_count)


func test_to_town_signpost_uses_glb(t) -> void:
	var data := _load_area_json()
	if data.is_empty():
		return
	var sp := _signpost(data, "to_town")
	t.assert_true(not sp.is_empty(), "pond must keep a signpost with id \"to_town\"")
	if sp.is_empty():
		return
	var model := str(sp.get("model", ""))
	t.assert_eq(model, SIGNPOST_MODEL,
			"the to_town signpost must use model %s (got %s)" % [SIGNPOST_MODEL, model])


func test_models_exist(t) -> void:
	t.assert_true(ResourceLoader.exists(LANTERN_MODEL), "%s must exist on disk" % LANTERN_MODEL)
	t.assert_true(ResourceLoader.exists(SIGNPOST_MODEL), "%s must exist on disk" % SIGNPOST_MODEL)