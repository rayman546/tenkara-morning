extends RefCounted

# Per-area look overrides: an area json may carry a "look" dictionary that
# replaces keys of data/look.json while that area is loaded. The contract:
# SceneLook.set_area_look(overrides: Dictionary) -> void, then load_look()
# returns data/look.json with those keys replaced (others untouched);
# Game.load_area(id) calls SceneLook.set_area_look(area.get("look", {})),
# so an area without "look" clears any earlier override.
# The new API is checked before use so tests FAIL cleanly while the feature
# is missing.


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


## data/look.json parsed fresh from disk (the un-overridden baseline).
func _base_look() -> Dictionary:
	var f := FileAccess.open("res://data/look.json", FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed as Dictionary if parsed is Dictionary else {}


func test_scene_look_has_set_area_look(t) -> void:
	var s: Script = load("res://game/scripts/world/scene_look.gd") as Script
	if s == null:
		t.assert_true(false, "scene_look.gd did not load as a Script")
		return
	var found := false
	for m in s.get_script_method_list():
		if str(m.get("name", "")) == "set_area_look":
			found = true
			break
	if not found:
		t.assert_true(false, "SceneLook.set_area_look missing")
		return
	t.assert_true(true, "SceneLook.set_area_look present")


func test_set_area_look_overrides_only_given_keys(t) -> void:
	var base := _base_look()
	if base.is_empty():
		t.assert_true(false, "data/look.json did not parse")
		return
	var s: Script = load("res://game/scripts/world/scene_look.gd") as Script
	if s == null or not s.has_method("set_area_look"):
		t.assert_true(false, "SceneLook.set_area_look missing")
		return
	s.call("set_area_look", {"dof_idle_band_far_m": 99.0})
	var look := SceneLook.load_look()
	t.assert_near(float(look.get("dof_idle_band_far_m", -1.0)), 99.0, 0.0001, "override applies")
	t.assert_eq(look.get("sun_energy", null), base.get("sun_energy", null), "other keys untouched")
	s.call("set_area_look", {})
	look = SceneLook.load_look()
	t.assert_near(
		float(look.get("dof_idle_band_far_m", -1.0)),
		float(base.get("dof_idle_band_far_m", -1.0)),
		0.0001,
		"empty override clears the previous one"
	)


func test_load_area_applies_and_clears_area_look(t) -> void:
	var g := _autoload("Game")
	if g == null:
		t.assert_true(false, "Game autoload missing")
		return
	var s: Script = load("res://game/scripts/world/scene_look.gd") as Script
	if s == null or not s.has_method("set_area_look"):
		t.assert_true(false, "SceneLook.set_area_look missing")
		return
	var base := _base_look()
	# Areas without a "look" key (the retired stream/hub; pond is the surviving
	# example) must leave load_look() equal to data/look.json exactly.
	g.load_area("pond")
	t.assert_eq(SceneLook.load_look(), base, "load_area without look gives plain look.json")
	s.call("set_area_look", {"water_flow_speed": 7.0})
	g.load_area("pond")
	t.assert_eq(
		SceneLook.load_look().get("water_flow_speed", null),
		base.get("water_flow_speed", null),
		"load_area clears an earlier override"
	)
