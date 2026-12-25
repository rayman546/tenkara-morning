extends RefCounted
# Spot names for the three new zones: docs/design/2026-12-25-zone-ecology.md "Fishing spot
# names" gives each zone its own display names; the lane ids stay the pond's because
# preferred_lanes and the lane tests use them. The names used to be copies of the pond's,
# so every zone showed "Riffle Run" and friends.

const ZONES: Array[String] = ["reed_marsh", "cascade_steps", "terraced_pool"]
# lane id -> name per zone, exactly as the design table.
const NAMES: Dictionary = {
	"reed_marsh": {
		"riffle_run": "Inlet Run",
		"marsh_edge": "Reed Wall",
		"island_drop": "Cattail Drop",
		"willow_deep": "Old Deep",
		"pier_drop": "Pier Shade",
		"idle_shallows": "Sunning Flats",
	},
	"cascade_steps": {
		"riffle_run": "Plunge Line",
		"marsh_edge": "First Step",
		"island_drop": "Top Step",
		"willow_deep": "Falls Pool",
		"pier_drop": "Second Step",
		"idle_shallows": "Tailout",
	},
	"terraced_pool": {
		"riffle_run": "Snowmelt Run",
		"marsh_edge": "West Ledge",
		"island_drop": "Bridge Drop",
		"willow_deep": "Cloud Deep",
		"pier_drop": "South Shelf",
		"idle_shallows": "East Shallows",
	},
}


func _load_area(z: String) -> Dictionary:
	var f := FileAccess.open("res://data/areas/%s.json" % z, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func _lane_names(z: String) -> Dictionary:
	# lane id -> name as found in the data file.
	var out: Dictionary = {}
	var lanes: Variant = _load_area(z).get("lanes", [])
	if lanes is Array:
		for raw in lanes:
			if raw is Dictionary:
				out[str((raw as Dictionary).get("id", ""))] = str((raw as Dictionary).get("name", ""))
	return out


func test_all_18_names_match_the_design_table(t) -> void:
	for z in ZONES:
		var found: Dictionary = _lane_names(z)
		for lane_id in (NAMES[z] as Dictionary):
			t.assert_true(found.has(lane_id), "%s lane %s must exist" % [z, lane_id])
			t.assert_eq(found.get(lane_id, ""), (NAMES[z] as Dictionary)[lane_id],
				"%s lane %s must use the zone-ecology table name" % [z, lane_id])


func test_no_name_shared_between_zones_or_pond(t) -> void:
	var seen: Dictionary = {}
	var old_pond: Dictionary = _lane_names("circumference_pond")
	for z in ZONES:
		for lane_id in _lane_names(z):
			var n: String = _lane_names(z)[lane_id]
			var prev: Variant = seen.get(n, "")
			t.assert_eq(prev, "", "spot name <%s> of %s lane %s is shared with another zone or the pond" % [n, z, lane_id])
			seen[n] = z
	for lane_id in old_pond:
		var n: String = old_pond[lane_id]
		t.assert_true(not seen.has(n), "circumference_pond keeps <%s>, so no new zone may reuse it" % n)


func test_lane_display_name_returns_new_names(t) -> void:
	var g: Node = (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Game")
	if g == null:
		t.assert_true(false, "Game autoload must exist")
		return
	var saved: Variant = g.get("current_area_data")
	for z in ZONES:
		var lane_ids: Array = (NAMES[z] as Dictionary).keys()
		var lane_id: String = str(lane_ids[0])
		g.set("current_area_data", _load_area(z))
		t.assert_eq(g.call("lane_display_name", lane_id), (NAMES[z] as Dictionary)[lane_id],
			"Game.lane_display_name must return the new %s name for lane %s" % [z, lane_id])
	g.set("current_area_data", saved)
