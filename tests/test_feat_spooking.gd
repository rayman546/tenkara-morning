extends RefCounted
# Spooking: distance-falloff wariness from run/wade/shadow sources, ~11 s
# linear recovery, penalty floor, reason text; tuning over data/spook.json.

const SP := preload("res://game/scripts/features/spooking.gd")


func test_wade_near_spooks_and_lowers_multiplier(t) -> void:
	var state := {}
	SP.apply(state, "mid_seam", "wade", 0.0, 10.0)
	var mul := SP.multiplier(state, "mid_seam", 10.0)
	# strength 0.8 at zero distance -> wariness 0.8 -> multiplier 1 - 0.5*0.8 = 0.6
	t.assert_near(mul, 0.6, 0.001, "wade at zero distance lowers bite chance")
	t.assert_true(SP.reason(state, "mid_seam", 10.0) != "", "spook must show a reason")


func test_far_source_adds_nothing(t) -> void:
	var state := {}
	# run falloff 3.0 m: at the falloff distance the contribution is zero
	SP.apply(state, "mid_seam", "run", 3.0, 10.0)
	t.assert_near(SP.multiplier(state, "mid_seam", 10.0), 1.0, 0.001, "run at falloff distance changes nothing")
	t.assert_eq(SP.reason(state, "mid_seam", 10.0), "", "no spook means no reason")


func test_multiplier_floor_and_recovery(t) -> void:
	var state := {}
	SP.apply(state, "mid_seam", "run", 0.0, 10.0)   # full strength 1.0 -> floor 0.5
	t.assert_near(SP.multiplier(state, "mid_seam", 10.0), 0.5, 0.001, "full wariness reaches the penalty floor")
	t.assert_near(SP.multiplier(state, "mid_seam", 21.0), 1.0, 0.001, "wariness fully recovers after 11 s")
	t.assert_eq(SP.reason(state, "mid_seam", 21.0), "", "recovered lane shows no reason")
	# halfway recovered at 15.5 s: wariness 0.5 -> multiplier 0.75
	t.assert_near(SP.multiplier(state, "mid_seam", 15.5), 0.75, 0.001, "linear recovery between floor and calm")


func test_repeated_sources_accumulate(t) -> void:
	var state := {}
	SP.apply(state, "mid_seam", "shadow", 0.0, 10.0)   # 0.6
	SP.apply(state, "mid_seam", "shadow", 0.0, 10.5)   # +0.6, decayed a little
	var mul := SP.multiplier(state, "mid_seam", 10.5)
	t.assert_true(mul <= 0.5 + 0.001, "two shadows push the lane to the floor")


func test_unknown_source_is_no_op(t) -> void:
	var state := {}
	SP.apply(state, "mid_seam", "helicopter", 0.0, 10.0)
	t.assert_near(SP.multiplier(state, "mid_seam", 10.0), 1.0, 0.001, "unknown source does not spook")
