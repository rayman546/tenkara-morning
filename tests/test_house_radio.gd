extends RefCounted
# Failing tests for the G3 player-house weather radio (section 3 of
# docs/design/2026-12-19-npc-life-g3.md):
#   - data/areas/player_house.json keeps the futon interact prop AND adds a
#     radio prop with interact id "radio" (placeholder box on the
#     ph_fly_tying_desk, radius 1.9 m).
#   - The live game/scenes/player_house.tscn populates BOTH _futon_interact
#     (id "futon") and _radio_interact (id "radio") without one shadowing
#     the other.
#   - _near_radio() is true when the angler stands beside the radio prop and
#     false across the room.
#   - _radio_report_text() returns a broadcast containing both
#     "Weather today:" and "Weather tomorrow:" matching the live
#     FactSheet.weather_sentence_for over Weather.forecast(day) and
#     Weather.forecast(day + 1).
# The runner is synchronous: no await. Everything about the not-yet-written
# data/scene/methods is accessed dynamically (has_method / get) so a missing
# piece produces a FAIL line, never a SCRIPT ERROR. Clock/Weather/Game state
# touched here is saved and restored.


const AREA_ID := "player_house"
const AREA_JSON := "res://data/areas/player_house.json"
const AREA_SCENE := "res://game/scenes/player_house.tscn"
# Across-the-room spot: the tatami room corner, > 5 m from the desk radio and
# far outside any plausible radius (data radius_m is 1.9).
const FAR_SPOT := Vector3(0.9, 0.0, -9.0)


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _clock() -> Node:
	return _root().get_node_or_null("Clock")


func _weather() -> Node:
	return _root().get_node_or_null("Weather")


func _fact_sheet() -> Node:
	return _root().get_node_or_null("FactSheet")


# Snapshot of the state the tests may touch: Clock.day, Weather's forecast
# caches, and Game's current area id/data.
static func _state_snapshot(clock: Node, weather: Node, g: Node) -> Dictionary:
	var snap := {"clock_day": -1, "w_day": -1, "w_season": "", "w_cache": {},
			"area_id": "", "area_data": {}}
	if clock != null:
		snap["clock_day"] = int(clock.get("day"))
	if weather != null:
		snap["w_day"] = int(weather.get("_cache_day"))
		snap["w_season"] = str(weather.get("_cache_season"))
		var cache: Variant = weather.get("_plan_cache")
		if cache is Dictionary:
			snap["w_cache"] = (cache as Dictionary).duplicate(true)
	if g != null:
		snap["area_id"] = str(g.get("current_area_id"))
		snap["area_data"] = g.get("current_area_data")
	return snap


static func _state_restore(clock: Node, weather: Node, g: Node, snap: Dictionary) -> void:
	if clock != null:
		clock.set("day", int(snap["clock_day"]))
	if weather != null:
		weather.set("_cache_day", int(snap["w_day"]))
		weather.set("_cache_season", str(snap["w_season"]))
		weather.set("_plan_cache", (snap["w_cache"] as Dictionary).duplicate(true))
	if g != null:
		g.set("current_area_id", str(snap["area_id"]))
		g.set("current_area_data", snap["area_data"])


func _load_area_json() -> Dictionary:
	if not FileAccess.file_exists(AREA_JSON):
		return {}
	var text := FileAccess.get_file_as_string(AREA_JSON)
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


# The interact dicts carried by the area data props, keyed by their "id"
# (a prop without an "id" counts as "futon", the old behaviour).
static func _interact_props(data: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	for raw in data.get("props", []):
		if not (raw is Dictionary):
			continue
		var p := raw as Dictionary
		var it: Variant = p.get("interact", null)
		if it is Dictionary:
			var id := str((it as Dictionary).get("id", "futon"))
			out[id] = it as Dictionary
	return out


func _instantiate_area(t) -> Node3D:
	if not FileAccess.file_exists(AREA_SCENE):
		t.assert_true(false, "%s must exist" % AREA_SCENE)
		return null
	var scene := load(AREA_SCENE) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load as a PackedScene" % AREA_SCENE)
		return null
	var area := scene.instantiate() as Node3D
	if area == null:
		t.assert_true(false, "%s must instantiate" % AREA_SCENE)
		return null
	_root().add_child(area)
	return area


func _free(area: Node3D) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


# 1) The area data keeps the futon interact prop AND adds a radio interact
# prop (interact.id == "radio") with a label and a radius.
func test_house_radio_data_props(t) -> void:
	var data := _load_area_json()
	t.assert_true(not data.is_empty(), "data/areas/player_house.json must exist and parse")
	if data.is_empty():
		return
	var by_id := _interact_props(data)
	t.assert_true(by_id.has("futon"),
			"player_house must keep the futon interact prop; ids found: %s" % str(by_id.keys()))
	t.assert_true(by_id.has("radio"),
			"player_house must add a radio prop with interact.id \"radio\"; ids found: %s" % str(by_id.keys()))
	if not by_id.has("radio"):
		return
	var radio: Dictionary = by_id["radio"]
	t.assert_true(str(radio.get("label", "")) != "",
			"the radio interact needs a label (got %s)" % str(radio.get("label", "")))
	t.assert_near(float(radio.get("radius_m", -1.0)), 1.9, 0.001,
			"the radio interact radius_m is 1.9")


# 2) The live scene populates BOTH interact slots without shadowing.
func test_house_radio_scene_interacts(t) -> void:
	var snap := _state_snapshot(_clock(), _weather(), _game())
	var area := _instantiate_area(t)
	if area == null:
		_state_restore(_clock(), _weather(), _game(), snap)
		return
	var futon: Variant = area.get("_futon_interact")
	var radio: Variant = area.get("_radio_interact")
	if not (futon is Dictionary):
		t.assert_true(false, "player_house.tscn must populate _futon_interact (got %s)" % str(futon))
	else:
		t.assert_eq(str((futon as Dictionary).get("id", "")), "futon",
				"_futon_interact must carry id \"futon\" (got %s)" % str((futon as Dictionary).get("id", "")))
	if not (radio is Dictionary):
		t.assert_true(false,
				"player_house.tscn must populate _radio_interact (id \"radio\"), not shadow it over _futon_interact")
	else:
		t.assert_eq(str((radio as Dictionary).get("id", "")), "radio",
				"_radio_interact must carry the radio interact")
	t.assert_true(not (futon is Dictionary and radio is Dictionary and futon == radio),
			"_futon_interact and _radio_interact must not be the same dict")
	_free(area)
	_state_restore(_clock(), _weather(), _game(), snap)


# 3) _near_radio() is true beside the radio prop, false across the room.
func test_house_radio_near(t) -> void:
	var snap := _state_snapshot(_clock(), _weather(), _game())
	var area := _instantiate_area(t)
	if area == null:
		_state_restore(_clock(), _weather(), _game(), snap)
		return
	if not area.has_method("_near_radio"):
		t.assert_true(false, "area_base must expose _near_radio()")
		_free(area)
		_state_restore(_clock(), _weather(), _game(), snap)
		return
	var pos: Variant = area.get("_radio_pos")
	if typeof(pos) != TYPE_VECTOR3 or (pos as Vector3) == Vector3.INF:
		t.assert_true(false, "area_base must store the radio prop position in _radio_pos (got %s)" % str(pos))
		_free(area)
		_state_restore(_clock(), _weather(), _game(), snap)
		return
	var angler: Node3D = area.get("_angler")
	if angler == null:
		t.assert_true(false, "player_house scene must spawn an angler for the _near_radio test")
		_free(area)
		_state_restore(_clock(), _weather(), _game(), snap)
		return
	var radio_pos := pos as Vector3
	angler.global_position = Vector3(radio_pos.x, angler.global_position.y, radio_pos.z)
	t.assert_true(area.call("_near_radio") == true,
			"_near_radio() must be true beside the radio prop at %s" % str(radio_pos))
	angler.global_position = FAR_SPOT
	t.assert_true(area.call("_near_radio") == false,
			"_near_radio() must be false across the room at %s" % str(FAR_SPOT))
	_free(area)
	_state_restore(_clock(), _weather(), _game(), snap)


# 4) _radio_report_text() carries both forecast sentences from the live
# FactSheet/Weather over Clock.day.
func test_house_radio_report_text(t) -> void:
	var snap := _state_snapshot(_clock(), _weather(), _game())
	var clock := _clock()
	var weather := _weather()
	var fs := _fact_sheet()
	if clock == null or weather == null or fs == null:
		t.assert_true(false, "Clock/Weather/FactSheet autoloads must exist")
		_state_restore(clock, weather, _game(), snap)
		return
	var area := _instantiate_area(t)
	if area == null:
		_state_restore(clock, weather, _game(), snap)
		return
	if not area.has_method("_radio_report_text"):
		t.assert_true(false, "area_base must expose _radio_report_text()")
		_free(area)
		_state_restore(clock, weather, _game(), snap)
		return
	var today := int(clock.get("day"))
	var want_today := str(fs.call("weather_sentence_for", weather.call("forecast", today) as Array, "today"))
	var want_tomorrow := str(fs.call("weather_sentence_for",
			weather.call("forecast", today + 1) as Array, "tomorrow"))
	var text := str(area.call("_radio_report_text"))
	t.assert_true(text.contains("Weather today:"),
			"the radio report must contain \"Weather today:\" (got %s)" % text)
	t.assert_true(text.contains("Weather tomorrow:"),
			"the radio report must contain \"Weather tomorrow:\" (got %s)" % text)
	t.assert_true(text.contains(want_today),
			"the radio report must carry today's live forecast sentence %s (got %s)" % [want_today, text])
	t.assert_true(text.contains(want_tomorrow),
			"the radio report must carry tomorrow's live forecast sentence %s (got %s)" % [want_tomorrow, text])
	_free(area)
	_state_restore(clock, weather, _game(), snap)