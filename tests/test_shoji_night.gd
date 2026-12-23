extends RefCounted
# Shoji windows follow the clock (docs/design/2026-12-18-shoji-night.md,
# REVISED 09:45: the cause is interior lighting, not hm_shoji emission — the
# shoji surfaces keep their occlusion ShaderMaterial, tests/test_player_house.gd
# guards that). Failing-first pair with the clock job: SceneLook.window_glow_at
# mirrors pool_light_at over the data/daylight.json "window_glow" keyframes
# (12:00 -> 1.0, 02:00 -> 0.05, 06:00 -> 0.6, linear blend between frames,
# wraps at 24 h); the player house interior follows the clock every frame:
# lights whose id starts with "window" scale their energy by g, the interior
# ambient scales by (0.35 + 0.65 * g), and the hm_shoji wall surfaces scale
# their occlusion-twin albedo_color rgb by (0.45 + 0.55 * g). Synchronous
# only (no `await`); missing APIs surface as FAIL lines, never as script
# errors. Clock/Game state is restored after every test and every scene is
# freed on every path.

const HOUSE_SCENE := "res://game/scenes/player_house.tscn"
const AREA_ID := "player_house"
const AREA_JSON := "res://data/areas/player_house.json"
const SCENE_LOOK_SCRIPT := "res://game/scripts/world/scene_look.gd"
# The window_glow keyframes the data carries (night 0.05, day 1.0).
const GLOW_NIGHT := 0.05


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


## Game state touched by area instantiation (_ready reads Game.load_area's
## data); restored on every path, and the area look (SceneLook) goes back with
## the data (same pattern as tests/test_living_world_look.gd).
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


## The lights entries of data/areas/player_house.json as {id: pos Vector3}.
func _data_light_pos() -> Dictionary:
	var out: Dictionary = {}
	var txt := FileAccess.get_file_as_string(AREA_JSON)
	if txt == "":
		return out
	var parsed: Variant = JSON.parse_string(txt)
	if not (parsed is Dictionary):
		return out
	for raw in (parsed as Dictionary).get("lights", []):
		if not (raw is Dictionary):
			continue
		var p: Array = (raw as Dictionary).get("pos", [])
		if p.size() < 3:
			continue
		out[str((raw as Dictionary).get("id", ""))] = \
				Vector3(float(p[0]), float(p[1]), float(p[2]))
	return out


## The energy of the OmniLight3D sitting at (x, z) within 0.05, or -1.0.
func _light_energy_at(area: Node, xz: Vector3) -> float:
	var stack: Array[Node] = [area]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var li := n as OmniLight3D
		if li == null:
			continue
		var gp := li.global_position
		if absf(gp.x - xz.x) <= 0.05 and absf(gp.z - xz.z) <= 0.05:
			return li.light_energy
	return -1.0


## Every mesh surface whose SOURCE material name says shoji, with the material
## it actually renders with (the surface override first, then the mesh's own).
func _shoji_surfaces(area: Node) -> Array:
	var out: Array = []
	var stack: Array[Node] = [area]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for si in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(si)
			if src == null or not ("shoji" in src.resource_name):
				continue
			var m: Material = mi.get_surface_override_material(si)
			if m == null:
				m = mi.mesh.surface_get_material(si)
			out.append(m)
	return out


## The interior environment's ambient energy (the WorldEnvironment the interior
## builds), or -1.0.
func _ambient_energy(area: Node) -> float:
	var we := area.get_node_or_null("InteriorEnvironment") as WorldEnvironment
	if we == null or we.environment == null:
		return -1.0
	return we.environment.ambient_light_energy


## Read the clock-driven values out of a built house: window light energies
## (by data position), the irori fire energy, the interior ambient energy, and
## per shoji surface {albedo: Color, is_shader: bool}.
func _capture(area: Node) -> Dictionary:
	var pos := _data_light_pos()
	var out: Dictionary = {"window_e": -1.0, "window_r2": -1.0, "irori_fire": -1.0, "ambient": -1.0}
	for id: String in ["window_e", "window_r2", "irori_fire"]:
		var p: Vector3 = pos.get(id, Vector3.INF)
		out[id] = _light_energy_at(area, p) if p.x < Vector3.INF.x else -1.0
	out["ambient"] = _ambient_energy(area)
	var shoji: Array = []
	for m in _shoji_surfaces(area):
		var albedo: Color = Color(0.0, 0.0, 0.0, 0.0)
		if m is ShaderMaterial:
			var v: Variant = (m as ShaderMaterial).get_shader_parameter("albedo_color")
			if v is Color:
				albedo = v
		shoji.append({"albedo": albedo, "is_shader": m is ShaderMaterial})
	out["shoji"] = shoji
	return out


## Instantiate the house with Clock.hour set to `hour`, capture, free. {} on
## failure (already asserted).
func _capture_at(t, hour: float) -> Dictionary:
	var c := _clock()
	if c == null:
		return {}
	c.set("hour", hour)
	c.set("paused", true)
	var g := _autoload("Game")
	if g != null:
		g.load_area(AREA_ID)
	var area := _make_area(HOUSE_SCENE)
	if area == null:
		t.assert_true(false, "%s must instantiate" % HOUSE_SCENE)
		return {}
	var snap := _capture(area)
	_free_area(area)
	return snap


func _make_area(path: String) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		return null
	var area := ps.instantiate() as Node3D
	if area == null:
		return null
	_root().add_child(area)
	return area


func _free_area(area: Node) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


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
			"window_glow_at(02:00) is the 0.05 night keyframe")
	t.assert_near(_window_glow(6.0), 0.6, 0.0001,
			"window_glow_at(06:00) is the 0.6 keyframe")
	t.assert_near(_window_glow(7.0), 0.8, 0.0001,
			"window_glow_at(07:00) blends linearly between the 6.0 (0.6) and 8.0 (1.0) frames")
	t.assert_near(_window_glow(19.0), 0.45 + (0.05 - 0.45) * (1.0 / 1.25), 0.0001,
			"window_glow_at(19:00) blends linearly between the 18.0 (0.45) and 19.25 (0.05) frames")
	t.assert_near(_window_glow(25.0), 0.05, 0.0001,
			"window_glow_at(25:00) wraps to 01:00 (between the 19.25 and 4.5 night frames)")


# 2. The player house interior follows the clock at build time: built at 02:00
# the window lights sit at GLOW_NIGHT x their data energy (1.4), the irori
# keeps its energy, the ambient is data-ambient * (0.35 + 0.65 * g), and the
# shoji albedo_color rgb is the hour-12 rgb * (0.45 + 0.55 * g) — with the
# material still the occlusion ShaderMaterial at both hours.
func test_02_house_interior_follows_clock_at_build(t) -> void:
	var st := _save_clock_state()
	var g_st := _save_game_state()
	var noon := _capture_at(t, 12.0)
	var night := _capture_at(t, 2.0)
	if noon.is_empty() or night.is_empty():
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	var ambient_data := 0.55
	for id: String in ["window_e", "window_r2"]:
		t.assert_near(float(noon[id]), 1.4, 0.001,
				"%s energy at 12:00 is the data energy (got %s)" % [id, str(noon[id])])
		t.assert_near(float(night[id]), GLOW_NIGHT * float(noon[id]), 0.001,
				"%s energy at 02:00 is 0.05x the hour-12 value (%s vs %s)" % [id, str(night[id]), str(noon[id])])
	t.assert_near(float(noon["irori_fire"]), float(night["irori_fire"]), 0.001,
			"the irori fire keeps its energy at both hours (%s vs %s)" % [str(noon["irori_fire"]), str(night["irori_fire"])])
	t.assert_near(float(noon["ambient"]), ambient_data, 0.001,
			"the ambient at 12:00 is the data ambient_energy (got %s)" % str(noon["ambient"]))
	t.assert_near(float(night["ambient"]), ambient_data * (0.35 + 0.65 * GLOW_NIGHT), 0.001,
			"the ambient at 02:00 is data * (0.35 + 0.65 * 0.05) (got %s)" % str(night["ambient"]))
	var n_shots: Array = noon["shoji"]
	var s_shots: Array = night["shoji"]
	t.assert_true(not n_shots.is_empty(), "the built house must expose an hm_shoji surface")
	t.assert_eq(s_shots.size(), n_shots.size(), "the night build exposes the same shoji surface count")
	for i in range(mini(n_shots.size(), s_shots.size())):
		var ns: Dictionary = n_shots[i]
		var ss: Dictionary = s_shots[i]
		t.assert_true(bool(ns["is_shader"]), "the shoji surface at 12:00 stays the occlusion ShaderMaterial")
		t.assert_true(bool(ss["is_shader"]), "the shoji surface at 02:00 stays the occlusion ShaderMaterial")
		var a: Color = ns["albedo"]
		var b: Color = ss["albedo"]
		t.assert_near(b.r, a.r * (0.45 + 0.55 * GLOW_NIGHT), 0.01, "shoji albedo r at 02:00 scales by (0.45 + 0.55 * 0.05)")
		t.assert_near(b.g, a.g * (0.45 + 0.55 * GLOW_NIGHT), 0.01, "shoji albedo g at 02:00 scales by (0.45 + 0.55 * 0.05)")
		t.assert_near(b.b, a.b * (0.45 + 0.55 * GLOW_NIGHT), 0.01, "shoji albedo b at 02:00 scales by (0.45 + 0.55 * 0.05)")
		t.assert_near(b.a, a.a, 0.0001, "the shoji albedo alpha is unchanged")
	_restore_game_state(g_st)
	_restore_clock_state(st)


# 3. Changing Clock.hour after the area is built updates the window lights,
# the ambient and the shoji albedo on the next frame — the per-frame clock
# path runs in interiors (no early return without a sun).
func test_03_hour_change_updates_on_next_frame(t) -> void:
	var st := _save_clock_state()
	var g_st := _save_game_state()
	var c := _clock()
	if c == null:
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	c.set("paused", true)
	var g := _autoload("Game")
	if g != null:
		g.load_area(AREA_ID)
	c.set("hour", 12.0)
	var area := _make_area(HOUSE_SCENE)
	if area == null:
		t.assert_true(false, "%s must instantiate" % HOUSE_SCENE)
		_restore_game_state(g_st)
		_restore_clock_state(st)
		return
	var before := _capture(area)
	c.set("hour", 2.0)
	area.call("_tick_world_clock", 0.0)
	var after := _capture(area)
	_free_area(area)
	for id: String in ["window_e", "window_r2"]:
		t.assert_near(float(after[id]), GLOW_NIGHT * float(before[id]), 0.001,
				"%s energy follows the clock to 02:00 (%s vs %s)" % [id, str(after[id]), str(before[id])])
	t.assert_near(float(after["irori_fire"]), float(before["irori_fire"]), 0.001,
			"the irori fire keeps its energy across the hour change")
	t.assert_near(float(after["ambient"]), float(before["ambient"]) * (0.35 + 0.65 * GLOW_NIGHT) / (0.35 + 0.65 * 1.0), 0.001,
			"the ambient follows the clock to 02:00 (got %s)" % str(after["ambient"]))
	var b_shots: Array = before["shoji"]
	var a_shots: Array = after["shoji"]
	t.assert_true(not b_shots.is_empty(), "the built house must expose an hm_shoji surface")
	t.assert_eq(a_shots.size(), b_shots.size(), "the same shoji surfaces render after the tick")
	for i in range(mini(b_shots.size(), a_shots.size())):
		var a: Color = b_shots[i]["albedo"]
		var b: Color = a_shots[i]["albedo"]
		t.assert_near(b.r, a.r * (0.45 + 0.55 * GLOW_NIGHT), 0.01, "shoji albedo r follows the clock")
		t.assert_near(b.g, a.g * (0.45 + 0.55 * GLOW_NIGHT), 0.01, "shoji albedo g follows the clock")
		t.assert_near(b.b, a.b * (0.45 + 0.55 * GLOW_NIGHT), 0.01, "shoji albedo b follows the clock")
	_restore_game_state(g_st)
	_restore_clock_state(st)