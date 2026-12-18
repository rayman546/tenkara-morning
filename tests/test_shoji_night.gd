extends RefCounted
# Shoji windows follow the clock (docs/design/2026-12-18-shoji-night.md),
# failing-first pair with the clock job: SceneLook.window_glow_at mirrors
# pool_light_at over the data/daylight.json "window_glow" keyframes (12:00 ->
# 1.0, 02:00 -> 0.05, 06:00 -> 0.6, linear blend between frames, wraps at
# 24 h), and the player house area's hm_shoji material emission multiplier
# tracks it: built at 12:00 it equals the glb's own base value, built at 02:00
# it is at most 0.1x that value. Synchronous only (no `await`); missing APIs
# surface as FAIL lines, never as script errors. Clock/Game state is restored
# after every test.

const HOUSE_SCENE := "res://game/scenes/player_house.tscn"
const HOUSE_GLB := "res://game/assets/models/player_house_interior.glb"
const SCENE_LOOK_SCRIPT := "res://game/scripts/world/scene_look.gd"


## window_glow_at lookup through the SceneLook script resource (has_method
## guards the missing API without a parse error; script.call() invokes the
## static function the design mandates, mirroring pool_light_at).
func _window_glow(hour: float) -> float:
	var script: Script = load(SCENE_LOOK_SCRIPT)
	return float(script.call("window_glow_at", hour))


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


func _clock() -> Node:
	return _autoload("Clock")


func _save_clock_state() -> Dictionary:
	var c := _clock()
	if c == null:
		return {}
	return {"hour": float(c.get("hour")), "day": int(c.get("day")),
			"season_index": int(c.get("season_index")), "season_id": str(c.get("season_id")),
			"paused": bool(c.get("paused"))}


func _restore_clock_state(st: Dictionary) -> void:
	var c := _clock()
	if c == null or st.is_empty():
		return
	c.set("hour", float(st.get("hour", 6.5)))
	c.set("day", int(st.get("day", 1)))
	c.set("season_index", int(st.get("season_index", 0)))
	c.set("season_id", str(st.get("season_id", "spring")))
	c.set("paused", bool(st.get("paused", false)))


## Game state touched by area instantiation (_ready calls Game.load_area);
## restored on every path, and the area look (SceneLook) goes back with the
## data (same pattern as tests/test_living_world_look.gd).
func _save_game_state() -> Dictionary:
	var g := _autoload("Game")
	if g == null:
		return {}
	return {"current_area_id": str(g.get("current_area_id")),
			"current_area_data": (g.get("current_area_data") as Dictionary).duplicate(true),
			"pending_spawn": g.get("pending_spawn")}


func _restore_game_state(st: Dictionary) -> void:
	var g := _autoload("Game")
	if g == null or st.is_empty():
		return
	g.set("current_area_id", str(st.get("current_area_id", "")))
	var d: Dictionary = st.get("current_area_data", {})
	g.set("current_area_data", d)
	g.set("pending_spawn", st.get("pending_spawn", null))
	SceneLook.set_area_look(d.get("look", {}))


func _make_area(path: String) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var area := ps.instantiate() as Node3D
	_root().add_child(area)
	return area


func _free_area(area: Node) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


## The glb's own hm_shoji emission-energy multiplier — the "base" the design
## multiplies by window_glow_at(hour). -1.0 when the glb carries no shoji
## material.
func _glb_base_emission() -> float:
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(HOUSE_GLB), state) != OK:
		return -1.0
	var scene := doc.generate_scene(state)
	if scene == null:
		return -1.0
	var base := -1.0
	var stack: Array[Node] = [scene]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m: Material = mi.mesh.surface_get_material(si)
			if m is StandardMaterial3D and "shoji" in m.resource_name:
				base = (m as StandardMaterial3D).emission_energy_multiplier
	scene.free()
	return base


## The emission-energy multiplier the built house area carries on its shoji
## surface material (the design's "each mesh's material is made unique first"
## value, checked on the mesh surface material or its override): a
## StandardMaterial3D whose resource name says shoji. -1.0 when no such
## material is found.
func _area_shoji_emission(area: Node3D) -> float:
	var value := -1.0
	var stack: Array[Node] = [area]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var m: Material = mi.get_surface_override_material(si)
			if m == null:
				m = mi.mesh.surface_get_material(si)
			if m is StandardMaterial3D and "shoji" in m.resource_name:
				value = (m as StandardMaterial3D).emission_energy_multiplier
	return value


## Instantiate the house with Clock.hour set to `hour`, read the shoji
## emission multiplier, free the area. -1.0 on failure.
func _capture_shoji(t, hour: float) -> float:
	var c := _clock()
	if c == null:
		return -1.0
	c.set("hour", hour)
	var area := _make_area(HOUSE_SCENE)
	if area == null:
		t.assert_true(false, "%s must instantiate" % HOUSE_SCENE)
		return -1.0
	var value := _area_shoji_emission(area)
	_free_area(area)
	return value


# 1. SceneLook.window_glow_at(hour) mirrors pool_light_at over the
# data/daylight.json "window_glow" keyframes: exact keyframe values, a linear
# blend between frames, and wrapping past midnight.
func test_01_window_glow_keyframes(t) -> void:
	var script: Script = load(SCENE_LOOK_SCRIPT)
	t.assert_true(script.has_method("window_glow_at"),
			"SceneLook.window_glow_at(hour) must exist (mirrors pool_light_at)")
	if not script.has_method("window_glow_at"):
		return
	t.assert_near(_window_glow(12.0), 1.0, 0.0001,
			"window_glow_at(12:00) is 1.0 (day keeps today's look)")
	t.assert_near(_window_glow(2.0), 0.05, 0.0001,
			"window_glow_at(02:00) is 0.05 (faint moonlit paper)")
	t.assert_near(_window_glow(6.0), 0.6, 0.0001,
			"window_glow_at(06:00) is the 0.6 keyframe")
	t.assert_near(_window_glow(7.0), 0.8, 0.0001,
			"window_glow_at(07:00) blends linearly between the 6.0 (0.6) and 8.0 (1.0) frames")
	t.assert_near(_window_glow(19.0), 0.4 + (0.05 - 0.4) * (0.5 / 1.5), 0.0001,
			"window_glow_at(19:00) blends linearly between the 18.5 (0.4) and 20.0 (0.05) frames")
	t.assert_near(_window_glow(22.0), 0.05, 0.0001,
			"window_glow_at(22:00) sits on the 20.0 (0.05) frame")
	t.assert_near(_window_glow(25.0), 0.05, 0.0001,
			"window_glow_at(25:00) wraps to 01:00 (between the 20.0 and 4.5 night frames)")
	t.assert_near(_window_glow(26.0), 0.05, 0.0001,
			"window_glow_at(26:00) wraps to 02:00 (night frame)")


# 2. The player house area's shoji material follows the clock: built at 12:00
# its emission multiplier equals the glb's own base value, and built at 02:00
# it is at most 0.1x that value (window_glow 0.05 at night).
func test_02_house_shoji_follows_clock(t) -> void:
	var st := _save_clock_state()
	var g_st := _save_game_state()
	var base := _glb_base_emission()
	t.assert_true(base >= 0.0, "the house glb must carry an hm_shoji material to read the base emission from")
	var noon := _capture_shoji(t, 12.0)
	var night := _capture_shoji(t, 2.0)
	t.assert_true(noon >= 0.0, "the built house must expose an hm_shoji emission multiplier")
	t.assert_true(night >= 0.0, "the built house must expose an hm_shoji emission multiplier")
	if base >= 0.0 and noon >= 0.0:
		t.assert_near(noon, base, 0.0001,
				"at 12:00 the shoji emission multiplier equals the glb base value (%s vs %s)" % [str(noon), str(base)])
	if noon >= 0.0 and night >= 0.0:
		t.assert_true(night <= 0.1 * noon,
				"the 02:00 shoji emission multiplier is at most 0.1x the midday value (%s vs %s)" % [str(night), str(noon)])
	_restore_game_state(g_st)
	_restore_clock_state(st)