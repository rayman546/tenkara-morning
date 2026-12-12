extends RefCounted
# Topher's rule (2026-12-12): every water feature on every map must have bank-connected wadeable
# shallows (depth <= 0.55 m). These tests fail today on purpose (geo_wade_max_depth is still 0.45 and
# AreaGeo has no wadeable_summary yet); they go green when the wade contract lands.
#
# Semantics pinned here (production must satisfy both tests 2 and 3):
#   - a cell is WADEABLE when 0 < depth(x, z) <= geo_wade_max_depth (dry land has depth 0, so it is
#     not wadeable and must not be counted);
#   - "reachable from spawn" is bank-connected: cells with depth <= geo_wade_max_depth are walkable,
#     so BFS starts at the spawn (typically a dry bank cell) and spreads through every cell whose
#     depth <= geo_wade_max_depth, seeding the reachable wadeable cells from there;
#   - wadeable_summary(spawn) returns {"wadeable_cells": int, "reachable_wadeable_cells": int,
#     "max_wade_depth": float} where max_wade_depth is the deepest reachable wadeable cell.
#
# GODOT axes throughout: x right (downstream), y up, z toward the camera.

const AREAS_DIR := "res://data/areas"
const WADE_MAX := 0.55
const EPS := 0.001


# Synthetic area for the contract test: a 5x5 grid where the ring of cells is dry bank at y=0.5 and
# the inner 3x3 is the bed at y=-1.0 under water level 0.0, so every wet cell is 1.0 m deep
# (> 0.55 m): no wadable shallows anywhere. DATA INJECTION ONLY: the subclass fills AreaGeo's current
# grid storage (_has_terrain/_x0/_z0/_cell/_nx/_nz/_h/_waters) and adds no algorithm of its own, so
# wadeable_summary stays production's. It breaks if the grid storage layout changes.
class DeepPoolGeo extends AreaGeo:
	func _init() -> void:
		_x0 = 0.0
		_z0 = 0.0
		_cell = 1.0
		_nx = 5
		_nz = 5
		_has_terrain = true
		_h = PackedFloat32Array()
		_h.resize(_nx * _nz)
		for iz in _nz:
			for ix in _nx:
				var on_bank := ix == 0 or iz == 0 or ix == _nx - 1 or iz == _nz - 1
				_h[iz * _nx + ix] = 0.5 if on_bank else -1.0
		_waters = [
			{"id": "deep_pool", "min_x": 1.0, "max_x": 4.0, "min_z": 1.0, "max_z": 4.0, "level": 0.0},
		]


# 1) The 0.55 m wade depth is in the tuning file AND in AreaGeo's own defaults.
func test_tuning_wade_max_depth_is_055(t) -> void:
	var tuning := DataLoader.load_tuning()
	t.assert_near(float(tuning.get("geo_wade_max_depth", 0.0)), WADE_MAX, EPS,
			"tuning.json geo_wade_max_depth must be 0.55 (Topher's wade rule)")
	t.assert_near(float(AreaGeo.DEFAULT_TUNING.get("geo_wade_max_depth", 0.0)), WADE_MAX, EPS,
			"AreaGeo.DEFAULT_TUNING geo_wade_max_depth must be 0.55")


# 2) Every area file with water has bank-connected wadeable shallows at its spawn. The spawn is
# normally a dry bank cell (e.g. pond [-1, 0, 1.5]); per the header semantics, production must
# reach wadeable shallows from there through wadeable-depth cells.
func test_every_water_area_has_bank_connected_wadeable_shallows(t) -> void:
	var dir := DirAccess.open(AREAS_DIR)
	t.assert_true(dir != null, "could not open " + AREAS_DIR)
	if dir == null:
		return
	var names := []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json") and not fname.ends_with("_height.json"):
			names.append(fname)
		fname = dir.get_next()
	dir.list_dir_end()
	t.assert_true(not names.is_empty(), "no area json files found in " + AREAS_DIR)
	names.sort()
	var checked := 0
	for name in names:
		var parsed = DataLoader.load_json(AREAS_DIR + "/" + name)
		if not (parsed is Dictionary):
			t.assert_true(false, "%s: area json must parse to a Dictionary" % name)
			continue
		var area := parsed as Dictionary
		var old_water = area.get("water", {})
		var waters = area.get("waters", [])
		if (not (old_water is Dictionary) or (old_water as Dictionary).is_empty()) \
				and (not (waters is Array) or (waters as Array).is_empty()):
			continue  # no water at all (e.g. hub.json): nothing to wade
		checked += 1
		var spawn_vec := Vector3.ZERO
		var sp = area.get("spawn", [])
		if sp is Array and (sp as Array).size() == 3:
			var spc := sp as Array
			spawn_vec = Vector3(float(spc[0]), float(spc[1]), float(spc[2]))
		else:
			t.assert_true(false, "%s: water area must carry a spawn [x, y, z]" % name)
			continue
		var geo: AreaGeo = AreaGeo.for_area(area)
		t.assert_true(geo.has_method("wadeable_summary"),
				"%s: AreaGeo needs wadeable_summary(spawn) for the wade contract" % name)
		if not geo.has_method("wadeable_summary"):
			continue
		var summary = geo.call("wadeable_summary", spawn_vec)
		if not (summary is Dictionary):
			t.assert_true(false, "%s: wadeable_summary must return a Dictionary" % name)
			continue
		var s := summary as Dictionary
		t.assert_true(s.has("wadeable_cells") and s.has("reachable_wadeable_cells") and s.has("max_wade_depth"),
				"%s: wadeable_summary must carry wadeable_cells, reachable_wadeable_cells, max_wade_depth" % name)
		var reachable := int(s.get("reachable_wadeable_cells", 0))
		t.assert_true(reachable > 0,
				"%s: spawn %s must reach bank-connected wadeable shallows (0 < depth <= 0.55)" % [name, str(spawn_vec)])
		var max_depth := float(s.get("max_wade_depth", 99.0))
		t.assert_true(max_depth <= WADE_MAX + 0.001,
				"%s: reachable wading must stay at most 0.55 m deep" % name)
	t.assert_true(checked > 0, "no water areas found among %s" % str(names))


# 3) A deep-walled pool (bed 1.0 m under level 0.0) has zero wadeable shallows: the contract has
# teeth. This calls production's AreaGeo.wadeable_summary on the injected grid (no test-side copy of
# the algorithm, and no re-hard-coded depth: production reads its own geo_wade_max_depth).
func test_deep_walled_water_fails_wade_contract(t) -> void:
	var geo := DeepPoolGeo.new()
	# Sanity-check the injected geometry through production code: 1.0 m of water in the middle.
	t.assert_near(float(geo.depth(2.5, 2.5)), 1.0, EPS,
			"synthetic pool bed is 1.0 m under the water level")
	t.assert_near(float(geo.depth(0.5, 0.5)), 0.0, EPS,
			"synthetic bank is dry (no water body over it)")
	t.assert_true(geo.has_method("wadeable_summary"),
			"AreaGeo needs wadeable_summary(spawn): test 3 must exercise the production wade algorithm")
	if not geo.has_method("wadeable_summary"):
		return
	# Spawn is the dry bank corner (0, 0.5, 0). Primary check: no wadeable cell exists at all, so the
	# count is 0 no matter how BFS seeds from a dry spawn; reachable must be 0 with it.
	var summary = geo.call("wadeable_summary", Vector3(0.0, 0.5, 0.0))
	t.assert_true(summary is Dictionary,
			"wadeable_summary must return a Dictionary on the synthetic pool")
	if not (summary is Dictionary):
		return
	var s := summary as Dictionary
	t.assert_near(float(s.get("wadeable_cells", -1)), 0.0, EPS,
			"1.0 m deep water has no wadeable cells at all (depth threshold must exclude it)")
	t.assert_near(float(s.get("reachable_wadeable_cells", -1)), 0.0, EPS,
			"nothing is reachable-wadeable when the whole pool is 1.0 m deep")
