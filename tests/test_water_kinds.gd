extends RefCounted

# Water kinds (docs/art/look-notes/water-rework.md): area_base._build_waters
# reads the optional "kind" field on each waters[] body ("pond" or "stream",
# anything else defaults to "stream") and hands it to SceneLook.water_material,
# so calm pond areas no longer get the hard-coded stream preset.
#
# Checks:
#   1. reed_marsh marsh, circumference_pond pond, terraced_pool pool and
#      cascade_steps pool all carry "kind": "pond".
#   2. stream2 and cascade_steps upper/mid/low stay stream (no pond kind).
#   3. SceneLook.water_material(color, "pond") vs (color, "stream") produce
#      distinct flow_speed (0.0 vs > 0), moon_disc_cos and ssr_strength.


func _area_data(area_id: String) -> Dictionary:
	var f := FileAccess.open("res://data/areas/%s.json" % area_id, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


func _waters_of(area_id: String) -> Array:
	var d := _area_data(area_id)
	var w: Variant = d.get("waters", null)
	return w if w is Array else []


func _find_waters_by_id(t, area_id: String, wanted: String) -> Variant:
	for raw in _waters_of(area_id):
		var w := raw as Dictionary
		if w != null and str(w.get("id", "")) == wanted:
			return w
	t.assert_true(false, "%s: waters[] entry '%s' missing" % [area_id, wanted])
	return null


func test_pond_areas_carry_pond_kind(t) -> void:
	var cases := [
		["reed_marsh", "marsh"],
		["circumference_pond", "pond"],
		["terraced_pool", "pool"],
		["cascade_steps", "pool"],
	]
	for case in cases:
		var area_id: String = case[0]
		var wid: String = case[1]
		var w := _find_waters_by_id(t, area_id, wid) as Dictionary
		if w == null:
			continue
		t.assert_eq(str(w.get("kind", "")), "pond", "%s waters['%s'] must carry kind 'pond'" % [area_id, wid])


func test_stream_bodies_stay_stream(t) -> void:
	# cascade_steps upper/mid/low are falling water; stream2 is a brook.
	# None of them may claim kind "pond"; an absent kind is fine (defaults to
	# "stream" in area_base._build_waters), but an explicit "pond" is not.
	for area_id in ["cascade_steps", "stream2"]:
		for raw in _waters_of(area_id):
			var w := raw as Dictionary
			if w == null:
				continue
			# cascade_steps' pool IS a pond; only upper/mid/low must stay stream.
			if area_id == "cascade_steps" and str(w.get("id", "")) == "pool":
				continue
			t.assert_true(
				str(w.get("kind", "")) != "pond",
				"%s waters['%s'] must not be kind 'pond'" % [area_id, str(w.get("id", ""))]
			)
	# And the named cascade_steps steps are explicitly not ponds.
	for wid in ["upper", "mid", "low"]:
		var w := _find_waters_by_id(t, "cascade_steps", wid) as Dictionary
		if w == null:
			continue
		t.assert_true(
			str(w.get("kind", "")) != "pond",
			"cascade_steps waters['%s'] must not be kind 'pond'" % wid
		)


func _mat(t, kind: String) -> ShaderMaterial:
	var mat: Variant = SceneLook.water_material(Color(0.2, 0.45, 0.6), kind)
	t.assert_true(mat is ShaderMaterial, "SceneLook.water_material(color, '%s') must return a ShaderMaterial" % kind)
	return mat as ShaderMaterial


func test_pond_vs_stream_materials_differ(t) -> void:
	var pond := _mat(t, "pond")
	var stream := _mat(t, "stream")
	if pond == null or stream == null:
		return
	# flow_speed: pond is still (0.0), stream flows (> 0).
	var pond_flow := float(pond.get_shader_parameter("flow_speed"))
	var stream_flow := float(stream.get_shader_parameter("flow_speed"))
	t.assert_near(pond_flow, 0.0, 0.0001, "pond flow_speed must be 0.0")
	t.assert_true(stream_flow > 0.0, "stream flow_speed must be > 0 (got %f)" % stream_flow)
	# moon_disc_cos: pond and stream aim the moon disc at different cosines.
	var pond_cos := float(pond.get_shader_parameter("moon_disc_cos"))
	var stream_cos := float(stream.get_shader_parameter("moon_disc_cos"))
	t.assert_true(
		absf(pond_cos - stream_cos) > 0.0001,
		"pond vs stream moon_disc_cos must differ (got %f vs %f)" % [pond_cos, stream_cos]
	)
	# ssr_strength: pond and stream use their own presets.
	var pond_ssr := float(pond.get_shader_parameter("ssr_strength"))
	var stream_ssr := float(stream.get_shader_parameter("ssr_strength"))
	t.assert_true(
		absf(pond_ssr - stream_ssr) > 0.0001,
		"pond vs stream ssr_strength must differ (got %f vs %f)" % [pond_ssr, stream_ssr]
	)
