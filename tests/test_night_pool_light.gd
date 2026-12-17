extends RefCounted
# Failing tests for playtest round 3 B "night light reads as a spotlight"
# (docs/design/2026-12-17-playtest-r3.md, section B 'Tests', frame part excluded):
#   1) data/daylight.json carries a 'pool_light' keyframe table (0..1 multiplier
#      by hour, same wrap/interpolation as the colour keys in SceneLook.
#      daylight_blend: the two frames bracketing the hour, linear, wrapping at
#      24) that samples to 0 at 23:00 and >= 0.8 at 05:30;
#   2) live stream2: at hour 23 every PoolLight_* node has light_energy 0, at
#      05:30 it is > 0, and the energy follows the Clock hour without reloading
#      the area.
# These tests fail cleanly while daylight.json has no 'pool_light' keys, while
# the pools are built at full energy and never change with the hour (today:
# area_base._build_lights sets light_energy from the area data and nothing
# touches it afterwards). Synchronous only (no `await`): every lookup goes
# through has_method/has-node/dynamic getters so missing pieces surface as FAIL
# lines, never SCRIPT ERROR. Clock/Game state and the user:// saves are not
# written here; clock state is saved and restored.

const STREAM2_SCENE := "res://game/scenes/stream2.tscn"
const DAYLIGHT_JSON := "res://data/daylight.json"

var _clock_backup := {}


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _clock() -> Node:
	var r := _root()
	return r.get_node_or_null("Clock")


func _save_clock_state() -> void:
	var c := _clock()
	if c == null:
		return
	_clock_backup = {"hour": float(c.get("hour")), "day": int(c.get("day")),
			"season_index": int(c.get("season_index")), "season_id": str(c.get("season_id")),
			"paused": bool(c.get("paused"))}


func _restore_clock_state() -> void:
	var c := _clock()
	if c == null or _clock_backup.is_empty():
		return
	c.set("hour", float(_clock_backup.get("hour", 6.5)))
	c.set("day", int(_clock_backup.get("day", 1)))
	c.set("season_index", int(_clock_backup.get("season_index", 0)))
	c.set("season_id", str(_clock_backup.get("season_id", "spring")))
	c.set("paused", bool(_clock_backup.get("paused", false)))


## Parse data/daylight.json; {} when missing or malformed.
func _daylight_json(t) -> Dictionary:
	var f := FileAccess.open(DAYLIGHT_JSON, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % DAYLIGHT_JSON)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % DAYLIGHT_JSON)
		return {}
	return parsed as Dictionary


## The 'pool_light' keyframes of data/daylight.json as {hour: value} float
## frames. Empty (and one FAIL each) while the key is missing or malformed.
func _pool_light_frames(t, doc: Dictionary) -> Array:
	var pl: Variant = doc.get("pool_light", null)
	t.assert_true(pl is Dictionary,
		"%s must carry a 'pool_light' keyframe object (0..1 multiplier by hour, like the colour keyframes)" % DAYLIGHT_JSON)
	var out: Array = []
	if not (pl is Dictionary):
		return out
	for k in (pl as Dictionary).keys():
		var ks := str(k)
		if not ks.is_valid_float():
			continue
		var v: Variant = (pl as Dictionary)[k]
		if v is float or v is int:
			out.append({"hour": ks.to_float(), "value": float(v)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["hour"]) < float(b["hour"]))
	return out


## Sample a sorted [{hour, value}] frame list at `hour` with the SAME wrap/
## interpolation the colour keys use (SceneLook.daylight_blend, scene_look.gd):
## the two keyframes bracketing the hour, linear, the list wrapping at 24.
## Returns NAN when there are no frames.
func _sample_frames(frames: Array, hour: float) -> float:
	if frames.is_empty():
		return NAN
	var h := fposmod(hour, 24.0)
	var a: Dictionary = frames[frames.size() - 1]
	var b: Dictionary = frames[0]
	for i in frames.size():
		if float(frames[i]["hour"]) <= h:
			a = frames[i]
			b = frames[(i + 1) % frames.size()]
	var ha := float(a["hour"])
	var hb := float(b["hour"])
	if hb <= ha:
		hb += 24.0
		if h < ha:
			h += 24.0
	var tt := clampf((h - ha) / maxf(0.0001, hb - ha), 0.0, 1.0)
	return lerpf(float(a["value"]), float(b["value"]), tt)


## NaN check (this Godot build has no global isnan()).
func _is_nan(v: float) -> bool:
	return v != v


## Collect every node named PoolLight_* under `area`.
func _pool_lights(node: Node, out: Array) -> void:
	for c in node.get_children():
		if c.name.begins_with("PoolLight_"):
			out.append(c)
		_pool_lights(c, out)


func _set_hour_and_refresh(area: Node, hour: float) -> void:
	var c := _clock()
	if c == null:
		return
	c.set("hour", hour)
	c.set("paused", true)  # tick the world clock without advancing the hour
	if area.has_method("_tick_world_clock"):
		area.call("_tick_world_clock", 0.0)
	elif area.has_method("_refresh_daylight"):
		area.call("_refresh_daylight", true)


# 1) data/daylight.json 'pool_light' keyframes sample to 0 at 23:00 and >= 0.8
# at 05:30 (bracketing-keyframe linear interpolation, wrapping at 24, the same
# scheme the colour keys use).
func test_01_daylight_pool_light_keyframes(t) -> void:
	var doc := _daylight_json(t)
	if doc.is_empty():
		return
	var frames := _pool_light_frames(t, doc)
	if frames.is_empty():
		return
	t.assert_true(frames.size() >= 2,
		"'pool_light' must have at least 2 keyframes to interpolate (got %d)" % frames.size())
	var v_night := _sample_frames(frames, 23.0)
	t.assert_true(not _is_nan(v_night), "'pool_light' must sample to a number at 23:00 (got %s)" % str(v_night))
	if not _is_nan(v_night):
		t.assert_true(absf(v_night) <= 0.0001,
			"'pool_light' must be 0 at 23:00 (pools off at night; got %s)" % str(v_night))
	var v_dawn := _sample_frames(frames, 5.5)
	t.assert_true(not _is_nan(v_dawn), "'pool_light' must sample to a number at 05:30 (got %s)" % str(v_dawn))
	if not _is_nan(v_dawn):
		t.assert_true(v_dawn >= 0.8,
			"'pool_light' must be >= 0.8 at 05:30 (dawn is its purpose; got %s)" % str(v_dawn))


# 2) Live stream2: at hour 23 every PoolLight_* has light_energy 0, at 05:30 > 0,
# and the value follows the Clock hour on the SAME instance without reloading.
func test_02_live_pool_lights_follow_clock(t) -> void:
	_save_clock_state()
	var r := _root()
	var c := _clock()
	t.assert_true(c != null, "Clock autoload missing")
	var ps := load(STREAM2_SCENE) as PackedScene
	t.assert_true(ps != null, "%s must load" % STREAM2_SCENE)
	if c == null or ps == null:
		_restore_clock_state()
		return
	var area := ps.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % STREAM2_SCENE)
	r.add_child(area)

	var lights: Array = []
	_pool_lights(area, lights)
	t.assert_true(lights.size() >= 1,
		"the live stream2 scene must build at least one PoolLight_* node (got %d)" % lights.size())

	# Hour 23 (full night): the pools are dark.
	_set_hour_and_refresh(area, 23.0)
	var night_ok := true
	var night_desc := ""
	for li in lights:
		var e := float((li as OmniLight3D).light_energy)
		if absf(e) > 0.0001:
			night_ok = false
			night_desc += "%s=%s " % [li.name, str(e)]
	t.assert_true(night_ok,
		"at hour 23 every PoolLight_* must have light_energy 0 (no spotlight at night)%s" % ("; off: " + night_desc if night_desc != "" else ""))

	# Hour 5:30 (dawn): the pools are back on, same nodes, no area reload.
	_set_hour_and_refresh(area, 5.5)
	var dawn_ok := true
	var dawn_desc := ""
	for li in lights:
		var e := float((li as OmniLight3D).light_energy)
		if e <= 0.0:
			dawn_ok = false
			dawn_desc += "%s=%s " % [li.name, str(e)]
	t.assert_true(dawn_ok,
		"at hour 05:30 every PoolLight_* must have light_energy > 0 (dawn pools are their purpose)%s" % ("; off: " + dawn_desc if dawn_desc != "" else ""))

	# Back to 23 on the same instance: the value updates again without reloading.
	_set_hour_and_refresh(area, 23.0)
	var back_ok := true
	for li in lights:
		if absf(float((li as OmniLight3D).light_energy)) > 0.0001:
			back_ok = false
	t.assert_true(back_ok,
		"the pool energy must follow the Clock hour on the same area instance (no reload): hour 23 again -> energy 0")

	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()
	_restore_clock_state()