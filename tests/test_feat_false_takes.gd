extends RefCounted
# False takes: roll_false_take chance roll over a style dict and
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


func test_roll_false_take_seeded_half_chance(t) -> void:
	# A 0.5 chance must agree with the first draw of a seeded rng.
	var expect: bool = _rng(7).randf() < 0.5
	t.assert_eq(FT.roll_false_take({"false_take_chance": 0.5}, _rng(7)), expect,
		"half-chance roll did not match the seeded rng draw")


func test_roll_false_take_missing_key_uses_default(t) -> void:
	# A style dict without the key falls back to the default constant.
	var expect: bool = _rng(8).randf() < FT.FALSE_TAKE_DEFAULT_CHANCE
	t.assert_eq(FT.roll_false_take({}, _rng(8)), expect,
		"missing-key fallback roll did not match the default-chance draw")


func test_auto_strike_delay_minus_one_when_unassisted(t) -> void:
	t.assert_eq(FT.auto_strike_delay(false, _rng(3)), -1.0, "unassisted strike delay")


func test_auto_strike_delay_within_range_when_assisted(t) -> void:
	# Several seeds must stay inside the min/max range and vary between them.
	var delays: Array = []
	for seed in [11, 12, 13, 14, 15, 16]:
		delays.append(FT.auto_strike_delay(true, _rng(seed)))
	var distinct := false
	var found := false
	for i in range(0, delays.size() - 1):
		if found:
			break
		for j in range(i + 1, delays.size()):
			if delays[i] != delays[j]:
				distinct = true
				found = true
				break
	for delay in delays:
		t.assert_true(delay >= FT.AUTO_STRIKE_MIN_DELAY_S and delay <= FT.AUTO_STRIKE_MAX_DELAY_S,
			"assisted delay outside tuned range: " + str(delay))
	t.assert_true(distinct, "all seeded assisted delays were identical")
