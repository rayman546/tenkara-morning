extends RefCounted
# Failing tests for pillar 3 (a diorama at dawn): the stream2 cedar line must
# not read as a fencepost row. The treeline needs varied scales (a real grove
# has tall and short trees, not one clone at one size) and clustered spacing
# (some tight pairs where the trees lean together, some breathing gaps where
# the eye can rest), while every scale stays inside the [0.75, 1.30] band from
# test_area_trees.gd.

const STREAM2_PATH := "res://data/areas/stream2.json"


func _json_file(t, path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		t.assert_true(false, "%s must parse to a JSON object" % path)
		return {}
	return parsed as Dictionary


func _trees(t) -> Array:
	var data := _json_file(t, STREAM2_PATH)
	if data.is_empty():
		return []
	var trees: Variant = data.get("trees", null)
	t.assert_true(trees is Array and not (trees as Array).is_empty(), "%s must have a non-empty 'trees' list" % STREAM2_PATH)
	if not (trees is Array):
		return []
	var out: Array = []
	for raw in trees as Array:
		if raw is Dictionary:
			out.append(raw as Dictionary)
	return out


# 1) The cedars vary in scale: at least 6 trees, and the spread from the
# smallest to the largest is wide enough to read as a grove (>= 0.35), while
# every scale stays in the [0.75, 1.30] band test_area_trees.gd enforces.
func test_stream2_trees_vary_in_scale(t) -> void:
	var trees := _trees(t)
	if trees.is_empty():
		return
	var scales: Array = []
	for d in trees:
		scales.append(float(d.get("scale", 1.0)))
	t.assert_true(
		scales.size() >= 6,
		"stream2 must have at least 6 trees to vary (got %d)" % scales.size()
	)
	var min_s := scales.min() as float
	var max_s := scales.max() as float
	t.assert_true(
		(max_s - min_s) >= 0.35,
		"stream2 tree scales must span at least 0.35 for a varied grove (min %s, max %s, spread %s)" % [str(min_s), str(max_s), str(max_s - min_s)]
	)
	for s in scales:
		t.assert_true(
			s >= 0.75 and s <= 1.30,
			"every stream2 tree scale must stay in [0.75, 1.30] (got %s)" % str(s)
		)


# 2) The cedars on the first tier cluster: sorted x positions have at least
# one tight pair (gap <= 2.5 m, trees leaning together) AND at least one
# breathing gap (gap >= 5.5 m, room for the eye), so the treeline reads as
# natural groves instead of an evenly spaced fencepost row. (The brief's
# 3.0/4.8 numbers would pass today's fencepost row at gaps 2.75..5.0; the
# thresholds are tightened so the row fails and a real grove still passes.)
func test_stream2_trees_form_clusters(t) -> void:
	var trees := _trees(t)
	if trees.is_empty():
		return
	var xs: Array = []
	for d in trees:
		var pos: Variant = d.get("pos", null)
		if not (pos is Array and (pos as Array).size() == 3):
			continue
		var z := float((pos as Array)[2])
		if z >= -8.4 and z <= -6.0:
			xs.append(float((pos as Array)[0]))
	xs.sort()
	t.assert_true(
		xs.size() >= 3,
		"stream2 must have at least 3 trees on the first tier (z -8.4..-6.0) to cluster (got %d)" % xs.size()
	)
	if xs.size() < 2:
		return
	var min_gap := INF
	var max_gap := -INF
	for i in range(1, xs.size()):
		var gap: float = xs[i] - xs[i - 1]
		min_gap = minf(min_gap, gap)
		max_gap = maxf(max_gap, gap)
	t.assert_true(
		min_gap <= 2.5,
		"stream2 first-tier trees must form at least one tight pair (gap <= 2.5 m) so the grove clusters (smallest gap %s)" % str(min_gap)
	)
	t.assert_true(
		max_gap >= 5.5,
		"stream2 first-tier trees must leave at least one breathing gap (gap >= 5.5 m) so the treeline is not a fencepost row (largest gap %s)" % str(max_gap)
	)
