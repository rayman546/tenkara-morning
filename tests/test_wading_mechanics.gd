extends RefCounted
# Failing tests for pillar 2 wading feel:
#   - static func Angler.wade_speed_multiplier(depth: float, max_depth: float) -> float
#     (speed 1.0 at zero depth, tapering to ~0.6 at max depth, monotonic between)
#   - a `wade_depth` property on Angler plus a sprite sink: while wading, SpriteLayers
#     slides down into the water instead of walking on top of it
#   - a "WadeRipples" child (Node3D with a MeshInstance3D) that shows only while wading
#   - Sfx.step_sound_for_angler(angler) -> "step_water" while wading, "step_grass_N" on land,
#     and Sfx.AMBIENCE covering "stream2" with "amb_stream"
# Every lookup of a not-yet-existing helper/property uses has_method / get() so the tests FAIL
# cleanly instead of crashing the runner with a SCRIPT ERROR.

const SCENE_STREAM := "res://game/scenes/stream.tscn"
const SCENE_STREAM2 := "res://game/scenes/stream2.tscn"

# Existence of the static helper is checked (and asserted) once per test-run object.
var _helper_cache := {}


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _instance_area(t, path: String) -> Node3D:
	var scene := load(path) as PackedScene
	t.assert_true(scene != null, "%s must load" % path)
	if scene == null:
		return null
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % path)
	if area == null:
		return null
	_root().add_child(area)
	return area


func _get_angler(t, area: Node3D) -> Angler:
	if area == null:
		return null
	var angler := area.get_node_or_null("Angler") as Angler
	t.assert_true(angler != null, "the area scene must contain an 'Angler' node")
	return angler


func _sprite_layers(t, angler: Angler) -> Node3D:
	var sl := angler.get_node_or_null("SpriteLayers") as Node3D
	t.assert_true(sl != null, "Angler must have a SpriteLayers child")
	return sl


# Read the `wade_depth` property; null / non-numeric fails the assertion instead of crashing.
func _wade_depth(t, angler: Angler, label: String) -> float:
	var v: Variant = angler.get("wade_depth")
	if not (v is float) or not is_finite(v as float):
		t.assert_true(false, "Angler must expose a float `wade_depth` property (%s: got %s)" % [label, str(v)])
		return -1.0
	return v as float


func _has_static_helper(t) -> bool:
	var key: int = t.get_instance_id()
	if _helper_cache.has(key):
		return _helper_cache[key] as bool
	var probe := Angler.new()
	var found := false
	var script: Script = probe.get_script()
	if script != null:
		for m: Dictionary in script.get_script_method_list():
			if str(m["name"]) == "wade_speed_multiplier":
				found = true
	probe.free()
	_helper_cache[key] = found
	t.assert_true(
		found,
		"angler.gd must define static func wade_speed_multiplier(depth: float, max_depth: float) -> float"
	)
	return found


func _speed_mul(t, depth: float, max_depth: float) -> float:
	if not _has_static_helper(t):
		return -1.0
	var cls: Variant = Angler
	var out: Variant = cls.call("wade_speed_multiplier", depth, max_depth)
	if out is float and is_finite(out as float):
		return out as float
	t.assert_true(false, "wade_speed_multiplier must return a finite float (got %s)" % str(out))
	return -1.0


# 1) Speed taper: full speed on dry ground, ~60% at the max wade depth, monotonic in between.
func test_angler_wade_speed_tapers_with_depth(t) -> void:
	t.assert_near(_speed_mul(t, 0.0, 0.55), 1.0, 0.01, "dry ground: wade_speed_multiplier(0, 0.55) must be ~1.0, got")
	t.assert_near(_speed_mul(t, 0.55, 0.55), 0.6, 0.02, "max depth: wade_speed_multiplier(0.55, 0.55) must be ~0.6, got")
	var mid := _speed_mul(t, 0.275, 0.55)
	t.assert_true(
		mid > 0.65 and mid < 0.95,
		"mid depth: wade_speed_multiplier(0.275, 0.55) must be strictly between 0.65 and 0.95, got %s" % str(mid)
	)


# 2) Depth tracking + sprite sink on the old flat stream area: dry bank = no wading and the
# sprite sits at y ~0; inside wade_bounds the angler wades and SpriteLayers sinks below 0;
# stepping back onto the bank raises the sprite back to ~0.
func test_angler_wade_depth_and_sink_flat_area(t) -> void:
	var area := _instance_area(t, SCENE_STREAM)
	if area == null:
		return
	var angler := _get_angler(t, area)
	if angler == null:
		area.free()
		return
	var sl := _sprite_layers(t, angler)

	# Dry bank: the angler spawn spot in stream.json.
	angler.position = Vector3(0.0, 0.0, 1.4)
	angler.call("_update_wading")
	t.assert_true(not angler.is_wading, "dry bank (0,0,1.4): is_wading must be false, got true")
	t.assert_near(_wade_depth(t, angler, "dry bank"), 0.0, 0.001, "dry bank: wade_depth must be 0.0, got")
	if sl != null:
		t.assert_near(sl.position.y, 0.0, 0.001, "dry bank: SpriteLayers.position.y must stay ~0.0, got")

	# Inside wade_bounds (stream.json wade_bounds max_z = -0.35, min_z = -1.35): wading.
	angler.position = Vector3(0.0, 0.0, -1.1)
	angler.call("_update_wading")
	t.assert_true(angler.is_wading, "wade bounds (0,0,-1.1): is_wading must be true, got false")
	var wd := _wade_depth(t, angler, "wading")
	t.assert_true(wd > 0.05 and wd <= 0.55, "wading: wade_depth must be > 0.05 and <= 0.55, got %s" % str(wd))
	if sl != null:
		t.assert_true(
			sl.position.y < -0.05,
			"wading: SpriteLayers.position.y must sink below -0.05 (sprite in the water, not on top), got %s" % str(sl.position.y)
		)

	# Back onto the bank: the sprite must rise again.
	angler.position = Vector3(0.0, 0.0, 1.4)
	angler.call("_update_wading")
	if sl != null:
		t.assert_near(sl.position.y, 0.0, 0.001, "back on the bank: SpriteLayers.position.y must return to ~0.0, got")
	area.free()


# 3) Wade ripple collar on stream2: a WadeRipples node (Node3D holding a MeshInstance3D)
# hidden on dry ground, visible while wading in the shallows.
func test_angler_has_wade_ripple_collar(t) -> void:
	var area := _instance_area(t, SCENE_STREAM2)
	if area == null:
		return
	var angler := _get_angler(t, area)
	if angler == null:
		area.free()
		return

	var ripples := angler.get_node_or_null("WadeRipples") as Node3D
	t.assert_true(ripples != null, "Angler must have a child 'WadeRipples' (Node3D)")
	var has_mesh := false
	if ripples != null:
		for c in ripples.get_children():
			if c is MeshInstance3D:
				has_mesh = true
		t.assert_true(has_mesh, "WadeRipples must contain a MeshInstance3D")

	# Dry spawn from stream2.json (2.5, 0.25, 5.0): no ripples.
	angler.position = Vector3(2.5, 0.25, 5.0)
	angler.call("_update_wading")
	if ripples != null:
		t.assert_true(not ripples.visible, "dry spawn: WadeRipples.visible must be false, got true")

	# Search the shallows for a wadeable spot: 0.10 < depth < 0.45 in x 6..10, z 0.5..3.5.
	var geo: AreaGeo = angler.get("geo") as AreaGeo
	t.assert_true(geo != null, "stream2's angler must carry a non-null AreaGeo")
	if geo == null:
		area.free()
		return
	var spot := Vector3.ZERO
	var found := false
	# Stay inside the brief's box: x 6.0..10.0 (17 samples of 0.25 m), z 0.5..3.5 (13 samples).
	for xi in range(17):
		for zi in range(13):
			var p := Vector3(6.0 + 0.25 * float(xi), 0.0, 0.5 + 0.25 * float(zi))
			var d := geo.depth(p.x, p.z)
			if is_finite(d) and d > 0.10 and d < 0.45:
				spot = p
				found = true
				break
		if found:
			break
	t.assert_true(found, "stream2 must have a shallow wadeable spot (0.10 < depth < 0.45) in x 6..10, z 0.5..3.5")
	if not found:
		area.free()
		return

	angler.position = spot
	angler.call("_update_wading")
	t.assert_true(angler.is_wading, "shallows %s: is_wading must be true, got false" % str(spot))
	var sd := _wade_depth(t, angler, "shallows")
	t.assert_true(sd > 0.10, "shallows: wade_depth must be > 0.10, got %s" % str(sd))
	if ripples != null:
		t.assert_true(ripples.visible, "wading in the shallows: WadeRipples.visible must be true, got false")
	area.free()


# 4) Water footsteps: stream2 gets the stream ambience bed, and Sfx picks the water step
# sound while the angler wades and a grass step otherwise.
func test_sfx_plays_water_footsteps_when_wading(t) -> void:
	var sfx := _root().get_node_or_null("Sfx") as Node
	t.assert_true(sfx != null, "Sfx autoload must be present")
	if sfx == null:
		return
	var amb: Variant = sfx.get("AMBIENCE")
	t.assert_true(amb is Dictionary, "Sfx.AMBIENCE must be a Dictionary (got %s)" % str(amb))
	if amb is Dictionary:
		t.assert_eq(
			str((amb as Dictionary).get("stream2", "")), "amb_stream",
			"Sfx.AMBIENCE must map 'stream2' to 'amb_stream'"
		)

	var area := _instance_area(t, SCENE_STREAM)
	if area == null:
		return
	var angler := _get_angler(t, area)
	if angler == null:
		area.free()
		return
	if not sfx.has_method("step_sound_for_angler"):
		t.assert_true(false, "Sfx must define step_sound_for_angler(angler: Angler) -> String")
		area.free()
		return

	angler.is_moving = true
	angler.is_wading = true
	var wet: Variant = sfx.call("step_sound_for_angler", angler)
	t.assert_eq(str(wet), "step_water", "wading angler: step_sound_for_angler must return 'step_water', got")
	angler.is_wading = false
	var dry: Variant = sfx.call("step_sound_for_angler", angler)
	t.assert_true(
		str(dry).begins_with("step_grass_"),
		"dry angler: step_sound_for_angler must start with 'step_grass_', got %s" % str(dry)
	)
	area.free()
