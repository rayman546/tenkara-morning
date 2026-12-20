extends RefCounted
# Failing test for the stream2 omnipart prop wiring (docs/design spec: trail
# lanterns, display rack, and a real signpost model in data/areas/stream2.json):
#   1. At least 2 props use "res://game/assets/models/trail_lantern.glb" with
#      "solid": true.
#   2. At least 1 prop uses "res://game/assets/models/display_rack.glb" with
#      "solid": true.
#   3. The signposts entry with id "to_town" sets
#      "model": "res://game/assets/models/signpost.glb".
#   4. All three GLB paths exist on disk (ResourceLoader.exists).
# Synchronous, JSON-only: no await, no scene work. Everything is accessed
# dynamically so a missing key produces a FAIL line, never a SCRIPT ERROR.


const AREA_JSON := "res://data/areas/stream2.json"
const LANTERN := "res://game/assets/models/trail_lantern.glb"
const RACK := "res://game/assets/models/display_rack.glb"
const SIGNPOST := "res://game/assets/models/signpost.glb"


func _load_area_json() -> Dictionary:
	if not FileAccess.file_exists(AREA_JSON):
		return {}
	var text := FileAccess.get_file_as_string(AREA_JSON)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


static func _count_props_with(data: Dictionary, model: String) -> int:
	var n := 0
	for raw in data.get("props", []):
		if not (raw is Dictionary):
			continue
		var p := raw as Dictionary
		if str(p.get("model", "")) == model and p.get("solid", false) == true:
			n += 1
	return n


func _lanterns_are_solid_and_plentiful(t) -> void:
	var data := _load_area_json()
	t.assert_true(not data.is_empty(), "data/areas/stream2.json must exist and parse")
	if data.is_empty():
		return
	var lanterns := _count_props_with(data, LANTERN)
	t.assert_true(lanterns >= 2,
			"stream2 must have >= 2 solid props using %s (got %d)" % [LANTERN, lanterns])


func _display_rack_is_solid(t) -> void:
	var data := _load_area_json()
	if data.is_empty():
		return
	var racks := _count_props_with(data, RACK)
	t.assert_true(racks >= 1,
			"stream2 must have >= 1 solid prop using %s (got %d)" % [RACK, racks])


func _to_town_signpost_uses_model(t) -> void:
	var data := _load_area_json()
	if data.is_empty():
		return
	var found := false
	for raw in data.get("signposts", []):
		if not (raw is Dictionary):
			continue
		var sp := raw as Dictionary
		if str(sp.get("id", "")) != "to_town":
			continue
		found = true
		var model := str(sp.get("model", ""))
		t.assert_eq(model, SIGNPOST,
				"the to_town signpost must set model %s (got %s)" % [SIGNPOST, model])
	t.assert_true(found, "stream2 must keep a signposts entry with id \"to_town\"")


func _all_models_exist_on_disk(t) -> void:
	t.assert_true(ResourceLoader.exists(LANTERN), "%s must exist on disk" % LANTERN)
	t.assert_true(ResourceLoader.exists(RACK), "%s must exist on disk" % RACK)
	t.assert_true(ResourceLoader.exists(SIGNPOST), "%s must exist on disk" % SIGNPOST)


func test_stream2_props_and_signpost(t) -> void:
	_lanterns_are_solid_and_plentiful(t)
	_display_rack_is_solid(t)
	_to_town_signpost_uses_model(t)
	_all_models_exist_on_disk(t)