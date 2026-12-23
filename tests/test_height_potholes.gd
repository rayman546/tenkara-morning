extends RefCounted
# No single-cell potholes in walkable ground: every baked height grid
# (data/areas/*_height.json, tenkara-heightmap-1) must be free of cells a
# bake ray slipped through a mesh seam into. A pothole here is an invisible
# wall for the walker.
#
# Rule: for every INTERIOR cell, take its eight neighbours, drop the single
# highest and the single lowest; if the remaining six agree within TOL, the
# cell itself must be within TOL of their median. Cells with a null
# neighbour (no ground next to them) and the outer ring are skipped: a
# cliff edge or the model boundary is not a pothole.
#
# This failed on terraced_pool_height.json at x -1.375, z -1.875 (cell
# -0.5 while all eight neighbours are 0.55) until the cell was set to 0.55.

const TOL := 0.15


func _height_files() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open("res://data/areas")
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with("_height.json"):
			out.append("res://data/areas/" + fname)
		fname = dir.get_next()
	dir.list_dir_end()
	out.sort()
	return out


# Returns one message per pothole found in the grid, empty when clean.
func _pothole_messages(d: Dictionary) -> Array[String]:
	var msgs: Array[String] = []
	var rows: Variant = d.get("h", null)
	var nx := int(d.get("nx", 0))
	var nz := int(d.get("nz", 0))
	if not (rows is Array) or nx <= 2 or nz <= 2 or (rows as Array).size() != nz:
		msgs.append("bad height grid shape: nx=%d nz=%d rows=%s" % [nx, nz, str(rows)])
		return msgs
	var x0 := float(d.get("x0", 0.0))
	var z0 := float(d.get("z0", 0.0))
	var cell := float(d.get("cell", 1.0))
	for iz in range(1, nz - 1):
		var row: Variant = (rows as Array)[iz]
		if not (row is Array) or (row as Array).size() != nx:
			msgs.append("row %d has the wrong width" % iz)
			return msgs
		for ix in range(1, nx - 1):
			var v: Variant = (row as Array)[ix]
			if v == null:
				continue  # no ground here
			var nbrs: Array[float] = []
			var broken := false
			for dz in range(-1, 2):
				for dx in range(-1, 2):
					if dx == 0 and dz == 0:
						continue
					var nb: Variant = ((rows as Array)[iz + dz] as Array)[ix + dx]
					if nb == null:
						broken = true
						break
					nbrs.append(float(nb))
				if broken:
					break
			if broken:
				continue  # a null neighbour: grid edge of the model, not a pothole
			nbrs.sort()
			var mid := nbrs.slice(1, nbrs.size() - 1)  # drop single highest and single lowest
			if mid[-1] - mid[0] > TOL:
				continue  # neighbours genuinely disagree: a real slope or cliff, not a pothole
			var median: float = (float(mid[2]) + float(mid[3])) * 0.5  # median of the six
			var fv := float(v)
			if absf(fv - median) > TOL:
				msgs.append("cell (%d, %d) at x=%.3f z=%.3f is %s but its neighbour median is %.3f"
					% [ix, iz, x0 + float(ix) * cell, z0 + float(iz) * cell, str(v), median])
	return msgs


func test_no_single_cell_potholes(t) -> void:
	var files := _height_files()
	t.assert_true(not files.is_empty(), "must find at least one data/areas/*_height.json")
	for path in files:
		var f := FileAccess.open(path, FileAccess.READ)
		t.assert_true(f != null, "%s must be readable" % path)
		if f == null:
			continue
		var parsed: Variant = JSON.parse_string(f.get_as_text())
		if not (parsed is Dictionary):
			t.assert_true(false, "%s must parse to a JSON object" % path)
			continue
		var msgs := _pothole_messages(parsed as Dictionary)
		t.assert_true(msgs.is_empty(),
			"%s has single-cell potholes: %s" % [path.get_file(), "; ".join(msgs)])