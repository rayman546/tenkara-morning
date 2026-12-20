extends RefCounted
# Failing tests for the G3 player-house radio mesh swap (section 3 of
# docs/design/2026-12-19-npc-life-g3.md):
#   - data/areas/player_house.json: the prop with interact.id == "radio"
#     uses model "res://game/assets/models/ph_radio_b.glb" (the GLB replaced
#     the placeholder color box) while keeping its label and radius_m 1.9,
#     and the GLB file exists on disk.
#   - The live game/scenes/player_house.tscn instantiates with a real
#     (non-BoxMesh) MeshInstance3D within 0.5 m (XZ) of _radio_pos, proving
#     the placeholder box is gone in the running scene.
# The runner is synchronous: no await. Everything about the not-yet-changed
# data/scene is accessed dynamically (has_method / get) so a missing piece
# produces a FAIL line, never a SCRIPT ERROR. Clock/Weather/Game state
# touched here is saved and restored (same pattern as tests/test_house_radio.gd).


const AREA_JSON := "res://data/areas/player_house.json"
const AREA_SCENE := "res://game/scenes/player_house.tscn"
const RADIO_MODEL := "res://game/assets/models/ph_radio_b.glb"
# XZ slack for "a mesh sits at the radio prop" (the prop is small: 0.36 m).
const XZ_SLACK := 0.5


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _clock() -> Node:
	return _root().get_node_or_null("Clock")


func _weather() -> Node:
	return _root().get_node_or_null("Weather")


# Snapshot/restore of the state the tests may touch (see test_house_radio.gd).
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


# The prop dict whose interact.id == "radio" (empty dict if absent).
static func _radio_prop(data: Dictionary) -> Dictionary:
	for raw in data.get("props", []):
		if not (raw is Dictionary):
			continue
		var p := raw as Dictionary
		var it: Variant = p.get("interact", null)
		if it is Dictionary and str((it as Dictionary).get("id", "")) == "radio":
			return p
	return {}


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


# 1) The radio prop in the area data is the ph_radio_b.glb model, not a
# placeholder color box, and keeps its label + radius.
func test_radio_prop_uses_model_glb(t) -> void:
	var data := _load_area_json()
	t.assert_true(not data.is_empty(), "data/areas/player_house.json must exist and parse")
	if data.is_empty():
		return
	var prop := _radio_prop(data)
	t.assert_true(not prop.is_empty(),
			"player_house must keep a prop with interact.id \"radio\"")
	if prop.is_empty():
		return
	var model := str(prop.get("model", ""))
	t.assert_eq(model, RADIO_MODEL,
			"the radio prop must use model %s, not a placeholder (got %s)" % [RADIO_MODEL, model])
	t.assert_true(not prop.has("color"),
			"the radio prop must drop the placeholder \"color\" key (got %s)" % str(prop.get("color", null)))
	var it: Variant = prop.get("interact", null)
	if it is Dictionary:
		t.assert_true(str((it as Dictionary).get("label", "")) != "",
				"the radio interact must keep its label")
		t.assert_near(float((it as Dictionary).get("radius_m", -1.0)), 1.9, 0.001,
				"the radio interact radius_m stays 1.9")
	else:
		t.assert_true(false, "the radio prop must keep its interact dict (got %s)" % str(it))
	t.assert_true(ResourceLoader.exists(RADIO_MODEL),
			"%s must exist on disk" % RADIO_MODEL)


# 2) The live scene puts a real (non-BoxMesh) mesh within 0.5 m XZ of the
# radio position — the GLB replaced the placeholder box.
func test_radio_model_loads_in_scene(t) -> void:
	var snap := _state_snapshot(_clock(), _weather(), _game())
	var area := _instantiate_area(t)
	if area == null:
		_state_restore(_clock(), _weather(), _game(), snap)
		return
	var radio: Variant = area.get("_radio_interact")
	if not (radio is Dictionary) or str((radio as Dictionary).get("id", "")) != "radio":
		t.assert_true(false,
				"player_house.tscn must populate _radio_interact with id \"radio\" (got %s)" % str(radio))
	var pos: Variant = area.get("_radio_pos")
	if typeof(pos) != TYPE_VECTOR3 or (pos as Vector3) == Vector3.INF:
		t.assert_true(false, "_radio_pos must be a real Vector3 (got %s)" % str(pos))
		_free(area)
		_state_restore(_clock(), _weather(), _game(), snap)
		return
	var radio_pos := pos as Vector3
	var found_real_mesh := false
	for n in area.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if mi.mesh is BoxMesh:
			continue
		var d := mi.global_position
		d.x -= radio_pos.x
		d.z -= radio_pos.z
		d.y = 0.0
		if d.length() <= XZ_SLACK:
			found_real_mesh = true
			break
	t.assert_true(found_real_mesh,
			"a non-BoxMesh MeshInstance3D must sit within %.1f m (XZ) of _radio_pos %s — the GLB must replace the placeholder box" % [XZ_SLACK, str(radio_pos)])
	_free(area)
	_state_restore(_clock(), _weather(), _game(), snap)