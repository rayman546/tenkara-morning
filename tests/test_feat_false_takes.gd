extends RefCounted
# False takes: roll_false_take chance roll over a style dict and rng, and
# auto_strike_delay seconds or -1.0 when the angler is not assisted.

const FT := preload("res://game/scripts/features/false_takes.gd")


func _rng(seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	return rng


func test_roll_false_take_true_at_full_chance(t) -> void:
	var style := {"false_take_chance": 1.0}
	t.assert_true(FT.roll_false_take(style, _rng(4)), "full-chance style never false-takes")


func test_roll_false_take_false_at_zero_chance(t) -> void:
	var style := {"false_take_chance": 0.0}
	t.assert_true(not FT.roll_false_take(style, _rng(5)), "zero-chance style false-takes")


func test_roll_false_take_uses_style_chance(t) -> void:
	# A style chance above the rng roll must fire; below must not.
	t.assert_true(FT.roll_false_take({"false_take_chance": 1.0}, _rng(1)), "high-chance style false-takes")
	t.assert_true(not FT.roll_false_take({"false_take_chance": 0.0}, _rng(2)), "low-chance style false-takes")


func test_auto_strike_delay_minus_one_when_unassisted(t) -> void:
	t.assert_eq(FT.auto_strike_delay(false, _rng(3)), -1.0, "unassisted strike delay")


func test_auto_strike_delay_within_range_when_assisted(t) -> void:
	var delay := FT.auto_strike_delay(true, _rng(6))
	t.assert_true(delay >= 0.8 and delay <= 2.5, "assisted delay outside tuned range: " + str(delay))
