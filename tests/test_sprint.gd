extends RefCounted
# Sprint tests:
#   - a "sprint" input action exists in InputMap/project.godot, bound to KEY_SHIFT
#   - data/tuning.json carries "sprint_speed_mul": 1.8
#   - Angler.effective_move_speed(sprinting, fishing_state): sprint_speed_mul x base speed on
#     dry ground in IDLE (multiplier taken from the instance, loaded via _ready from tuning)
#   - sprint blocked while wading (wade_depth > 0 or is_wading) and while fishing
#     (AIMING, CASTING, DRIFTING, FIGHTING)
# Everything is probed with has_method / get() so the tests FAIL cleanly if a helper is missing.

const TUNING_PATH := "res://data/tuning.json"


func _has_method(obj: Object, name: String) -> bool:
	var script: Script = obj.get_script()
	if script != null:
		for m: Dictionary in script.get_script_method_list():
			if str(m["name"]) == name:
				return true
	return false


func _tuning_dict(t) -> Dictionary:
	var f := FileAccess.open(TUNING_PATH, FileAccess.READ)
	t.assert_true(f != null, "data/tuning.json must be readable")
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	t.assert_true(parsed is Dictionary, "tuning.json must parse to a Dictionary")
	return parsed if parsed is Dictionary else {}


func test_sprint_input_action_exists(t) -> void:
	var in_godot := false
	var f := FileAccess.open("res://project.godot", FileAccess.READ)
	t.assert_true(f != null, "project.godot must be readable")
	if f != null:
		in_godot = f.get_as_text().contains("sprint={")
		f.close()
	t.assert_true(in_godot, "project.godot [input] must define a 'sprint' action")
	t.assert_true(InputMap.has_action("sprint"), "InputMap must have a 'sprint' action")
	if InputMap.has_action("sprint"):
		var bound_to_shift := false
		for ev: InputEvent in InputMap.action_get_events("sprint"):
			if ev is InputEventKey and (ev as InputEventKey).physical_keycode == 4194325:
				bound_to_shift = true
		t.assert_true(bound_to_shift, "'sprint' must be bound to KEY_SHIFT (physical_keycode 4194325)")


func test_tuning_has_sprint_speed_mul(t) -> void:
	var tuning := _tuning_dict(t)
	if tuning.is_empty():
		return
	t.assert_eq(tuning.get("sprint_speed_mul", null), 1.8, "tuning.json sprint_speed_mul must be 1.8")
	# The class default must match tuning too: a wrong hard-coded default cannot hide.
	var a := Angler.new()
	t.assert_near(a.sprint_speed_mul, float(tuning["sprint_speed_mul"]), 0.001, "Angler's sprint_speed_mul default must match tuning.json, got")
	a.free()


func test_effective_move_speed_exists(t) -> void:
	var a := Angler.new()
	t.assert_true(_has_method(a, "effective_move_speed"), "Angler must define effective_move_speed(sprinting: bool, fishing_state: String) -> float")
	t.assert_true(_has_method(a, "is_running"), "Angler must define is_running() -> bool")
	var v: Variant = a.get("is_sprinting")
	t.assert_true(v is bool, "Angler must expose an `is_sprinting` bool property")
	a.free()


# Dry ground, IDLE: sprinting gives base_speed * sprint_speed_mul. The multiplier comes from the
# instance (its default must equal tuning.json, checked below), and a non-default value is
# honoured, so a broken tuning load or a hard-coded 1.8 literal fails here.
func test_sprint_speed_is_multiplier_on_dry_ground_idle(t) -> void:
	var a := Angler.new()
	if not _has_method(a, "effective_move_speed"):
		a.free()
		return
	a.wade_depth = 0.0
	a.is_wading = false
	var tuning := _tuning_dict(t)
	if not tuning.is_empty():
		t.assert_near(a.sprint_speed_mul, float(tuning.get("sprint_speed_mul", -1.0)), 0.001, "Angler's sprint_speed_mul must match tuning.json, got")
	t.assert_near(a.call("effective_move_speed", true, "IDLE") as float, a.base_speed * a.sprint_speed_mul, 0.001, "sprinting on dry ground in IDLE: speed must be base_speed * sprint_speed_mul (%s * %s), got" % [str(a.base_speed), str(a.sprint_speed_mul)])
	t.assert_near(a.call("effective_move_speed", false, "IDLE") as float, a.base_speed, 0.001, "not sprinting on dry ground: speed must be base speed, got")
	# Exercise the multiplier itself: an off-tuning value must flow through unchanged.
	a.sprint_speed_mul = 2.5
	t.assert_near(a.call("effective_move_speed", true, "IDLE") as float, a.base_speed * 2.5, 0.001, "with sprint_speed_mul = 2.5 the sprint speed must be base_speed * 2.5, got")
	a.free()


# Sprint is blocked in water: wade_depth > 0.0 or is_wading falls back to the wade taper.
func test_sprint_blocked_while_wading(t) -> void:
	var a := Angler.new()
	if not _has_method(a, "effective_move_speed"):
		a.free()
		return
	a.base_speed = 3.2
	a.is_wading = false
	a.wade_depth = 0.3
	var expected := 3.2 * Angler.wade_speed_multiplier(0.3)
	t.assert_near(a.call("effective_move_speed", true, "IDLE") as float, expected, 0.001, "sprinting with wade_depth 0.3: speed must be the wade-tapered base (%s), got" % str(expected))
	a.is_wading = true
	a.wade_depth = 0.0
	t.assert_near(a.call("effective_move_speed", true, "IDLE") as float, 3.2, 0.001, "sprinting with is_wading=true: speed must be base 3.2, got")
	a.free()


# Sprint is blocked while fishing: any state other than "IDLE".
func test_sprint_blocked_while_fishing(t) -> void:
	var a := Angler.new()
	if not _has_method(a, "effective_move_speed"):
		a.free()
		return
	a.base_speed = 3.2
	a.wade_depth = 0.0
	a.is_wading = false
	for st: String in ["AIMING", "CASTING", "DRIFTING", "FIGHTING"]:
		t.assert_near(a.call("effective_move_speed", true, st) as float, 3.2, 0.001, "sprinting while %s: speed must be base 3.2, got" % st)
	a.free()
