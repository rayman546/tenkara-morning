extends RefCounted
# Fish shadow model tests: pure-logic shadow model (game/scripts/fishing/fish_shadows.gd,
# RefCounted, no scene tree). Shadows are real fish drawn from ecology: 1-3 per lane from
# lane data (default 2, never zero), seeded and reproducible, size skewed small, shadow
# length monotonic in real length, kept fish refill after 2 game hours (11 s for a lane's
# last fish), scare scatters. Red until the shadow model lands; new APIs are reached
# dynamically (load + has_method + assert) so failures are assertion lines, not parse errors.


const MODEL_PATH := "res://game/scripts/fishing/fish_shadows.gd"


func _script() -> Script:
	var scr = load(MODEL_PATH)
	return scr if scr is Script else null


func _lane(lane_id: String, z: float, shadows: int = -1) -> Dictionary:
	var lane := {"id": lane_id, "points": [[-0.5, z - 1.5], [0.0, z], [0.5, z + 1.5]], "width": 1.3}
	if shadows >= 0:
		lane["shadows"] = shadows
	return lane


func _species(sp_id: String, min_cm: float, max_cm: float) -> Dictionary:
	return {"id": sp_id, "min_cm": min_cm, "max_cm": max_cm}


func _area(lanes: Array) -> Dictionary:
	return {"id": "test_reach", "lanes": lanes}


func _fixed_picker(sp_id: String) -> Callable:
	return func(_lane_id: String) -> String: return sp_id


func _make_model(t, area: Dictionary, species_by_id: Dictionary, picker: Callable, seed_val: int):
	var scr := _script()
	t.assert_true(scr != null, "fish shadow model script must exist at %s" % MODEL_PATH)
	if scr == null:
		return null
	var m = scr.new()
	t.assert_true(m != null and m.has_method("setup") and m.has_method("shadows"),
			"shadow model must be a RefCounted-ish object with setup(area, species_by_id, picker, seed) and shadows()")
	if m == null or not m.has_method("setup") or not m.has_method("shadows"):
		return null
	m.call("setup", area, species_by_id, picker, seed_val)
	return m


func _count_by_lane(shadows: Array) -> Dictionary:
	var counts := {}
	for s in shadows:
		var lane_id := str(s["lane_id"])
		counts[lane_id] = int(counts.get(lane_id, 0)) + 1
	return counts


func _seg_dist(p: Vector2, a: Vector2, b: Vector2) -> float:
	var ab := b - a
	var t := 0.0
	if ab.length_squared() > 0.0:
		t = clampf((p - a).dot(ab) / ab.length_squared(), 0.0, 1.0)
	return p.distance_to(a + ab * t)


func _dist_to_lane(pos: Vector3, lane: Dictionary) -> float:
	var p := Vector2(pos.x, pos.z)
	var pts: Array = lane["points"]
	if pts.size() == 1:
		return p.distance_to(Vector2(pts[0][0], pts[0][1]))
	var best := 1e18
	for i in range(pts.size() - 1):
		best = minf(best, _seg_dist(p, Vector2(pts[i][0], pts[i][1]), Vector2(pts[i + 1][0], pts[i + 1][1])))
	return best


# Every lane stocks at least one shadow; the per-lane count comes from lane data
# (clamped to 1..3, default 2 when absent).
func test_counts_per_lane_and_clamped(t) -> void:
	var lanes: Array = [
		_lane("lane_zero", -3.0, 0),
		_lane("lane_two", -1.5, 2),
		_lane("lane_max", 0.0, 5),
		_lane("lane_default", 1.5, -1),
	]
	var species_by_id := {"sp_a": _species("sp_a", 8.0, 30.0)}
	var m = _make_model(t, _area(lanes), species_by_id, _fixed_picker("sp_a"), 7)
	if m == null:
		return
	var counts := _count_by_lane(m.call("shadows"))
	t.assert_true(int(counts.get("lane_zero", 0)) >= 1, "lane with shadows:0 must still stock >= 1, got %s" % str(counts))
	t.assert_eq(int(counts.get("lane_zero", -1)), 1, "shadows:0 must clamp to 1")
	t.assert_eq(int(counts.get("lane_two", -1)), 2, "shadows:2 must stock 2")
	t.assert_eq(int(counts.get("lane_max", -1)), 3, "shadows:5 must clamp to 3")
	t.assert_eq(int(counts.get("lane_default", -1)), 2, "missing lane.shadows must default to 2")
	for lane_id in counts.keys():
		t.assert_true(int(counts[lane_id]) >= 1, "lane %s must never be empty" % lane_id)


# Same seed and inputs produce the same shadows.
func test_same_seed_same_result(t) -> void:
	var lanes: Array = [_lane("lane_a", -1.5, 2), _lane("lane_b", 0.0, 3)]
	var species_by_id := {"sp_a": _species("sp_a", 10.0, 40.0)}
	var m1 = _make_model(t, _area(lanes), species_by_id, _fixed_picker("sp_a"), 42)
	var m2 = _make_model(t, _area(lanes), species_by_id, _fixed_picker("sp_a"), 42)
	if m1 == null or m2 == null:
		return
	t.assert_eq(str(m1.call("shadows")), str(m2.call("shadows")), "same seed must produce identical shadows")


# Size skew: length = min + (max-min)*r^2.5 skews small; the mean of many rolls sits
# near min + (max-min)/3.5 (E[r^2.5] = 1/3.5).
func test_size_skew_small_biased(t) -> void:
	var species_by_id := {"sp_a": _species("sp_a", 8.0, 30.0)}
	var m = _make_model(t, _area([_lane("lane_a", 0.0, 2)]), species_by_id, _fixed_picker("sp_a"), 99)
	if m == null:
		return
	t.assert_true(m.has_method("roll_length"), "shadow model must expose roll_length(species)")
	if not m.has_method("roll_length"):
		return
	var sp: Dictionary = species_by_id["sp_a"]
	var total := 0.0
	for i in range(4000):
		var len_cm: float = float(m.call("roll_length", sp))
		if i == 0:
			t.assert_true(len_cm >= 8.0 and len_cm <= 30.0, "roll_length must stay in [min_cm, max_cm], got %s" % str(len_cm))
		total += len_cm
	var mean := total / 4000.0
	var expected := 8.0 + 22.0 / 3.5
	t.assert_near(mean, expected, expected * 0.03, "mean of 4000 rolls must be within 3%% of min+(max-min)/3.5 = %.3f" % expected)


# shadow_length_m is static, strictly increasing, and 8 cm -> 0.192 m.
func test_shadow_length_monotonic(t) -> void:
	var scr := _script()
	t.assert_true(scr != null, "fish shadow model script must exist at %s" % MODEL_PATH)
	if scr == null:
		return
	t.assert_true(scr.has_method("shadow_length_m"), "shadow model must expose static shadow_length_m(length_cm)")
	if not scr.has_method("shadow_length_m"):
		return
	t.assert_near(float(scr.call("shadow_length_m", 8.0)), 0.192, 0.0005, "8 cm fish must draw a 0.192 m shadow")
	var prev := -1.0
	for cm in range(8, 96, 3):
		var len_m: float = float(scr.call("shadow_length_m", float(cm)))
		t.assert_true(len_m > prev, "shadow_length_m must be strictly increasing, stuck at %s" % str(cm))
		prev = len_m


# Wandering keeps fish inside their lane (never farther than width/2 from the polyline).
func test_wander_stays_inside_lane(t) -> void:
	var lane := _lane("lane_a", 0.0, 2)
	var m = _make_model(t, _area([lane]), {"sp_a": _species("sp_a", 8.0, 30.0)}, _fixed_picker("sp_a"), 5)
	if m == null:
		return
	for i in range(300):
		m.call("step", 0.2, 0.005)
		for s in m.call("shadows"):
			var d := _dist_to_lane(s["pos"], lane)
			t.assert_true(d <= 1.3 / 2.0 + 0.05,
					"fish must stay within lane width/2 of the polyline, dist %.3f at step %d" % [d, i])


# nearest() finds the closest visible fish within radius, {} when none.
func test_nearest_radius(t) -> void:
	var m = _make_model(t, _area([_lane("lane_a", 0.0, 2)]), {"sp_a": _species("sp_a", 8.0, 30.0)}, _fixed_picker("sp_a"), 11)
	if m == null:
		return
	t.assert_true(m.has_method("nearest"), "shadow model must expose nearest(pos, radius)")
	if not m.has_method("nearest"):
		return
	var shadows: Array = m.call("shadows")
	t.assert_true(shadows.size() > 0, "setup must stock shadows")
	var f0: Dictionary = shadows[0]
	var hit: Dictionary = m.call("nearest", f0["pos"], 0.5)
	t.assert_eq(int(hit.get("id", -1)), int(f0["id"]), "nearest at a fish's own position must return that fish")
	var miss: Dictionary = m.call("nearest", Vector3(500.0, 0.0, 500.0), 10.0)
	t.assert_true(miss.is_empty(), "nearest far from every fish must return {}")


# scare() and scare_near() hide fish until their timer ends.
func test_scare_hides_then_returns(t) -> void:
	var m = _make_model(t, _area([_lane("lane_a", 0.0, 2)]), {"sp_a": _species("sp_a", 8.0, 30.0)}, _fixed_picker("sp_a"), 11)
	if m == null:
		return
	t.assert_true(m.has_method("scare") and m.has_method("scare_near"), "shadow model must expose scare(id, s) and scare_near(pos, r, s)")
	if not (m.has_method("scare") and m.has_method("scare_near")):
		return
	var shadows: Array = m.call("shadows")
	var f0: Dictionary = shadows[0]
	m.call("scare", int(f0["id"]), 5.0)
	t.assert_eq(bool(_find_shadow(m, int(f0["id"])).get("visible", true)), false, "scared fish must be invisible")
	m.call("step", 4.0, 0.0)
	t.assert_eq(bool(_find_shadow(m, int(f0["id"])).get("visible", true)), false, "scared fish must stay invisible before its timer ends")
	m.call("step", 2.0, 0.0)
	t.assert_eq(bool(_find_shadow(m, int(f0["id"])).get("visible", true)), true, "scared fish must return after its timer ends")
	m.call("scare_near", f0["pos"], 1.5, 5.0)
	t.assert_eq(bool(_find_shadow(m, int(f0["id"])).get("visible", true)), false, "scare_near must hide fish within its radius")
	m.call("step", 6.0, 0.0)
	t.assert_eq(bool(_find_shadow(m, int(f0["id"])).get("visible", true)), true, "scare_near fish must return after its timer ends")


func _find_shadow(m, fish_id: int) -> Dictionary:
	for s in m.call("shadows"):
		if int(s["id"]) == fish_id:
			return s
	return {"visible": true}


# kept(id) removes a fish; its spot refills after 2 game hours, unless it was the lane's
# last fish, which refills after 11 s.
func test_kept_refill_timing(t) -> void:
	var m = _make_model(t, _area([_lane("lane_a", 0.0, 2)]), {"sp_a": _species("sp_a", 8.0, 30.0)}, _fixed_picker("sp_a"), 21)
	if m == null:
		return
	t.assert_true(m.has_method("kept"), "shadow model must expose kept(id)")
	if not m.has_method("kept"):
		return
	var shadows: Array = m.call("shadows")
	t.assert_eq(shadows.size(), 2, "lane must stock 2 shadows")
	m.call("kept", int(shadows[0]["id"]))
	var counts := _count_by_lane(m.call("shadows"))
	t.assert_eq(int(counts.get("lane_a", -1)), 1, "kept fish must be removed from its lane")
	m.call("step", 0.0, 1.9)
	t.assert_eq(int(_count_by_lane(m.call("shadows")).get("lane_a", -1)), 1, "kept spot must not refill before 2 game hours")
	m.call("step", 0.0, 0.2)
	t.assert_eq(int(_count_by_lane(m.call("shadows")).get("lane_a", -1)), 2, "kept spot must refill after 2 game hours")
	# Last fish: refills after 11 s, not 2 game hours.
	var m2 = _make_model(t, _area([_lane("lane_a", 0.0, 1)]), {"sp_a": _species("sp_a", 8.0, 30.0)}, _fixed_picker("sp_a"), 22)
	if m2 == null:
		return
	var lone: Array = m2.call("shadows")
	t.assert_eq(lone.size(), 1, "lane with shadows:1 must stock 1")
	m2.call("kept", int(lone[0]["id"]))
	t.assert_eq(int(_count_by_lane(m2.call("shadows")).get("lane_a", -1)), 0, "keeping a lane's last fish empties it")
	m2.call("step", 10.0, 0.05)
	t.assert_eq(int(_count_by_lane(m2.call("shadows")).get("lane_a", -1)), 0, "last-fish refill must wait 11 s")
	m2.call("step", 2.0, 0.0)
	t.assert_eq(int(_count_by_lane(m2.call("shadows")).get("lane_a", -1)), 1, "last fish must refill after 11 s")


# The picker's species is honoured for every shadow it is asked for.
func test_fixed_picker_species_honoured(t) -> void:
	var species_by_id := {"sp_a": _species("sp_a", 8.0, 30.0), "sp_b": _species("sp_b", 14.0, 30.0)}
	var m = _make_model(t, _area([_lane("lane_a", -1.0, 2), _lane("lane_b", 1.0, 2)]), species_by_id, _fixed_picker("sp_b"), 31)
	if m == null:
		return
	for s in m.call("shadows"):
		t.assert_eq(str(s["species_id"]), "sp_b", "picker species must be honoured for every shadow")


# Stock changes which species, never how many shadows.
func test_stock_never_changes_count(t) -> void:
	var species_by_id := {"sp_a": _species("sp_a", 8.0, 30.0), "sp_b": _species("sp_b", 14.0, 30.0)}
	var lanes: Array = [_lane("lane_a", -1.0, 2), _lane("lane_b", 1.0, 1)]
	var m1 = _make_model(t, _area(lanes), species_by_id, _fixed_picker("sp_a"), 77)
	var m2 = _make_model(t, _area(lanes), species_by_id, _fixed_picker("sp_b"), 77)
	if m1 == null or m2 == null:
		return
	t.assert_eq(_count_by_lane(m1.call("shadows")), _count_by_lane(m2.call("shadows")), "stock must not change shadow counts per lane")
	for s in m2.call("shadows"):
		t.assert_eq(str(s["species_id"]), "sp_b", "stock choice only changes species, not count")