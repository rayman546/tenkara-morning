extends RefCounted
# Failing tests for the polish-1219 batch (docs/design/2026-12-19-polish-1219.md):
#   1) data/areas/stream2.json gives old_ranger a dry-bank npc_override (the
#      no-spawn fallback [1.8, 0.0, 1.2] drops him waist-deep in "lower" water).
#   2) The "radio" prop in data/areas/player_house.json faces left (-X) toward
#      the room/angler: rot_y == -90.
#   3) game/shaders/water.gdshader declares `uniform float daylight_mul` and
#      uses it on EMISSION (night glitter goes dark), and SceneLook
#      water_daylight_mul(0.0) < water_daylight_mul(12.0) with night <= 0.2 and
#      noon >= 0.9.
#   4) WeatherFx._make_rain_process() turns on particle_flag_align_y so the
#      slanted rain quads tilt along their fall vector.
# The runner is synchronous: no await. Every JSON key / shader uniform / method
# is probed dynamically (has_method / .get) so a missing piece prints FAIL,
# never SCRIPT ERROR. These tests only read JSON + shader text and call pure
# statics; nothing mutates Clock/Weather/Game state, so no save/restore is
# needed (the one node built here is freed and never enters the tree).


const STREAM2_JSON := "res://data/areas/stream2.json"
const PLAYER_HOUSE_JSON := "res://data/areas/player_house.json"
const WATER_SHADER := "res://game/shaders/water.gdshader"
const SCENE_LOOK_SCRIPT := "res://game/scripts/world/scene_look.gd"


func _read_json(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	return parsed if parsed is Dictionary else {}


func _is_num(v: Variant) -> bool:
	return v is int or v is float


func _vec3_ok(v: Variant) -> bool:
	return v is Array and v.size() == 3 \
			and _is_num(v[0]) and _is_num(v[1]) and _is_num(v[2])


## Water-surface level of rect `w` at z (the "riffle" rects carry a linear
## level_x ramp instead of a flat "level").
func _water_level_at(w: Dictionary, z: float) -> float:
	if w.has("level") and _is_num(w["level"]):
		return float(w["level"])
	var lx: Variant = w.get("level_x", null)
	if lx is Array and lx.size() == 2 and _is_num(lx[0]) and _is_num(lx[1]):
		var z0 := float(w.get("min_z", 0.0))
		var z1 := float(w.get("max_z", z0 + 1.0))
		var u := clampf((z - z0) / (z1 - z0), 0.0, 1.0)
		return lerpf(float(lx[0]), float(lx[1]), u)
	return 0.0


func _inside_rect_xz(p: Vector3, w: Dictionary) -> bool:
	return p.x >= float(w.get("min_x", -INF)) and p.x <= float(w.get("max_x", INF)) \
			and p.z >= float(w.get("min_z", -INF)) and p.z <= float(w.get("max_z", INF))


# 1) Old Wren stands dry on the stream2 bank: an npc_overrides.old_ranger.pos
# exists, lies outside every water rect (or strictly above that rect's surface
# level), and for stream2's lower bank sits past z > 5.6 (dry ground above the
# water level 0.0) or at least raised above y > 0.05.
func test_old_wren_dry_in_stream2(t) -> void:
	var data := _read_json(STREAM2_JSON)
	t.assert_true(not data.is_empty(), "stream2.json must load for the old_ranger dry-spot test")
	if data.is_empty():
		return
	var overrides: Variant = data.get("npc_overrides", null)
	if not (overrides is Dictionary):
		t.failures.append("stream2.json needs npc_overrides.old_ranger.pos (no-spawn fallback puts him in the lower water)")
		return
	var orr: Variant = overrides.get("old_ranger", null)
	if not (orr is Dictionary):
		t.failures.append("npc_overrides must contain an old_ranger entry in stream2.json")
		return
	var posv: Variant = orr.get("pos", null)
	if not _vec3_ok(posv):
		t.failures.append("npc_overrides.old_ranger.pos must be a [x, y, z] array (got %s)" % str(posv))
		return
	var p := Vector3(posv[0], posv[1], posv[2])
	for raw in data.get("waters", []):
		if not (raw is Dictionary):
			continue
		var w := raw as Dictionary
		if _inside_rect_xz(p, w):
			var level := _water_level_at(w, p.z)
			if not p.y > level:
				t.failures.append("old_ranger pos %s sits at/below water rect '%s' surface level %.3f (must be dry)" % [str(posv), str(w.get("id", "?")), level])
	# stream2-specific: past the lower rect's bank edge (max_z 5.6) or raised
	# above it on dry ground.
	if not (p.z > 5.6 or p.y > 0.05):
		t.failures.append("old_ranger pos %s is not on the dry stream2 bank (need z > 5.6 or y > 0.05)" % str(posv))
	# r2 defect (polish-frames): Old Wren must stand clearly BESIDE the angler,
	# not directly on the spawn sightline (same x -> blocks/overlaps the shot).
	var spawnv: Variant = data.get("spawn", null)
	if _vec3_ok(spawnv):
		var dx := absf(p.x - float(spawnv[0]))
		t.assert_true(dx >= 1.5,
				"old_ranger x must sit >= 1.5 m off the spawn sightline (|%.3f - %.3f| = %.3f < 1.5)" % [p.x, float(spawnv[0]), dx])
	else:
		t.failures.append("stream2.json needs a numeric [x, y, z] spawn for the sightline test (got %s)" % str(spawnv))


# 2) The player-house radio front faces left (-X) toward the room: rot_y -90.
func test_radio_faces_left(t) -> void:
	var data := _read_json(PLAYER_HOUSE_JSON)
	t.assert_true(not data.is_empty(), "player_house.json must load for the radio-orientation test")
	if data.is_empty():
		return
	var radio: Variant = null
	for raw in data.get("props", []):
		if not (raw is Dictionary):
			continue
		var inter: Variant = raw.get("interact", null)
		if inter is Dictionary and (inter as Dictionary).get("id", "") == "radio":
			radio = raw
			break
	if radio == null:
		t.failures.append("player_house.json props must contain an interact prop with id 'radio'")
		return
	var rot_y: Variant = radio.get("rot_y", null)
	if not _is_num(rot_y):
		t.failures.append("radio prop needs a numeric rot_y (got %s)" % str(rot_y))
		return
	t.assert_eq(float(rot_y), -90.0, "radio rot_y must be -90 (front facing -X toward the room)")


# 3) Night water glitter: the shader scales EMISSION by daylight_mul, and the
# SceneLook helper it is driven from climbs from night to noon.
func test_water_shader_daylight_mul(t) -> void:
	var f := FileAccess.open(WATER_SHADER, FileAccess.READ)
	if f == null:
		t.failures.append("water.gdshader must be readable at %s" % WATER_SHADER)
		return
	var text := f.get_as_text()
	t.assert_true(text.contains("uniform float daylight_mul"),
			"water.gdshader must declare 'uniform float daylight_mul'")
	var uses_on_emission := false
	for line in text.split("\n"):
		if line.contains("EMISSION") and line.contains("daylight_mul"):
			uses_on_emission = true
			break
	t.assert_true(uses_on_emission, "water.gdshader must multiply the EMISSION terms by daylight_mul")
	var look_script := load(SCENE_LOOK_SCRIPT) as GDScript
	if look_script == null or not look_script.has_method("water_daylight_mul"):
		t.failures.append("SceneLook.water_daylight_mul(hour) must exist (the water EMISSION daylight multiplier)")
		return
	# Dynamic call: a direct SceneLook.water_daylight_mul() would be a parse error
	# (SCRIPT ERROR) until the implementation job adds the static.
	var night := float(look_script.call("water_daylight_mul", 0.0))
	var noon := float(look_script.call("water_daylight_mul", 12.0))
	t.assert_true(night < noon, "water_daylight_mul(0.0) %.3f must be < water_daylight_mul(12.0) %.3f" % [night, noon])
	t.assert_true(night <= 0.2, "midnight water must read calm and dark: water_daylight_mul(0.0) must be <= 0.2 (got %.3f)" % night)
	t.assert_true(noon >= 0.9, "midday glitter stays crisp: water_daylight_mul(12.0) must be >= 0.9 (got %.3f)" % noon)


# 4) Slanted rain streaks: the rain process material aligns quads along Y so
# they tilt with the fall vector instead of staying stiff vertical bars.
func test_rain_particles_align_y(t) -> void:
	var fx := WeatherFx.new()
	t.assert_true(fx != null and fx.has_method("_make_rain_process"),
			"WeatherFx._make_rain_process() must exist")
	if fx == null or not fx.has_method("_make_rain_process"):
		return
	var m: Variant = fx.call("_make_rain_process")
	if not (m is ParticleProcessMaterial):
		t.failures.append("_make_rain_process() must return a ParticleProcessMaterial (got %s)" % type_string(typeof(m)))
		fx.free()
		return
	t.assert_true(m.particle_flag_align_y == true,
			"_make_rain_process() must set particle_flag_align_y = true (slanted rain quads)")
	fx.free()


# 5) r2 defect (polish-frames): particle_flag_align_y + BILLBOARD_PARTICLES
# draws each quad's length along angle_min..angle_max, so the streaks stay
# stiff vertical bars unless the material itself carries the slant. The rain
# process material needs a non-zero tilt on both angle bounds (matching the
# (0.35, -1) fall direction; sign follows billboard mode, magnitude does not).
func test_rain_particles_tilted(t) -> void:
	var fx := WeatherFx.new()
	if fx == null or not fx.has_method("_make_rain_process"):
		t.failures.append("WeatherFx._make_rain_process() must exist for the rain-tilt test")
		return
	var m: Variant = fx.call("_make_rain_process")
	if not (m is ParticleProcessMaterial):
		t.failures.append("_make_rain_process() must return a ParticleProcessMaterial (got %s)" % type_string(typeof(m)))
		fx.free()
		return
	t.assert_true(absf(m.angle_min) >= 12.0,
			"rain streaks need a slanted quad angle: angle_min must be <= -12 or >= 12 degrees (got %.2f)" % m.angle_min)
	t.assert_true(absf(m.angle_max) >= 12.0,
			"rain streaks need a slanted quad angle: angle_max must be <= -12 or >= 12 degrees (got %.2f)" % m.angle_max)
	fx.free()