extends SceneTree
# Zone sweep: ground that looks walkable but cannot be reached from spawn.
# For each outdoor area: flood-fill from spawn on a 0.25 m grid inside `bounds` using the REAL
# AreaGeo.move rule (4-neighbour steps, move() decides passability), then list connected patches
# of >= 2 m2 that are flat (slope < 20 deg), dry or wadeable, and NOT reached, with centre, area
# and the smallest height step along their border to reached ground. Also lists one-way ground:
# reached cells from which spawn can no longer be reached again (directed-edge back-flood).
# Always exits 0; one line per finding. NEVER prints heightmap file contents.

const CELL := 0.25
const AREAS := ["stream2", "circumference_pond", "town", "terraced_pool", "cascade_steps", "reed_marsh"]
const MIN_PATCH_CELLS := 32  # 2 m2 at 0.25 m cells (0.0625 m2 each)
const FLAT_SLOPE_DEG := 20.0
const EDGE_EPS := 1e-4
const TIMEOUT_S := 240.0

var _elapsed := 0.0
var _done := false


func _initialize() -> void:
	call_deferred("_run_all")


func _process(delta: float) -> bool:
	_elapsed += delta
	if not _done and _elapsed >= TIMEOUT_S:
		printerr("ZONE SWEEP TIMEOUT after %.0fs" % TIMEOUT_S)
		_done = true
		quit(0)
		return true
	return false


func _run_all() -> void:
	for area_id in AREAS:
		_sweep(area_id)
	_done = true
	quit(0)


func _sweep(area_id: String) -> void:
	var data := DataLoader.load_dict("res://data/areas/%s.json" % area_id)
	if data.is_empty():
		print("%s SKIP no area json" % area_id)
		return
	var geo := AreaGeo.for_area(data)
	if not geo.has_terrain():
		print("%s SKIP no terrain" % area_id)
		return
	var b: Dictionary = data.get("bounds", {})
	if b.is_empty():
		print("%s SKIP no bounds" % area_id)
		return
	var x0 := float(b.get("min_x", 0.0))
	var x1 := float(b.get("max_x", 0.0))
	var z0 := float(b.get("min_z", 0.0))
	var z1 := float(b.get("max_z", 0.0))
	var nx := int(round((x1 - x0) / CELL)) + 1
	var nz := int(round((z1 - z0) / CELL)) + 1
	var count := nx * nz

	# Node heights once (terrain + bridges + decks, exactly what move() sees).
	var heights := PackedFloat32Array()
	heights.resize(count)
	for iz in nz:
		for ix in nx:
			heights[iz * nx + ix] = geo.ground_y(x0 + float(ix) * CELL, z0 + float(iz) * CELL)

	# Walkable: finite ground and dry or wadeable under the real depth rule.
	var wade_max := float(geo.get("_wade_max_depth"))
	var walkable := PackedByteArray()
	walkable.resize(count)
	for i in count:
		var h: float = heights[i]
		var w := 0
		if is_finite(h):
			var ix := i % nx
			var iz := i / nx
			if geo.depth(x0 + float(ix) * CELL, z0 + float(iz) * CELL) <= wade_max:
				w = 1
		walkable[i] = w

	# Flat: every finite 4-neighbour within 20 deg of the cell's slope.
	var flat := PackedByteArray()
	flat.resize(count)
	var dy_budget := tan(deg_to_rad(FLAT_SLOPE_DEG)) * CELL
	for iz in nz:
		for ix in nx:
			var i := iz * nx + ix
			if walkable[i] == 0:
				continue
			var h: float = heights[i]
			var ok := true
			for d in 4:
				var j := _neighbour(i, d, nx, nz)
				if j < 0:
					continue
				var hn: float = heights[j]
				if not is_finite(hn):
					continue
				if absf(hn - h) > dy_budget:
					ok = false
					break
			flat[i] = 1 if ok else 0

	# Directed passability: edge cell -> neighbour via the real move() rule.
	var edges := PackedByteArray()
	edges.resize(count * 4)
	for i in count:
		if walkable[i] == 0:
			continue
		var ix := i % nx
		var iz := i / nx
		var from := Vector3(x0 + float(ix) * CELL, heights[i], z0 + float(iz) * CELL)
		for d in 4:
			var j := _neighbour(i, d, nx, nz)
			if j < 0 or walkable[j] == 0:
				continue
			var jx := j % nx
			var jz := j / nx
			var step := Vector2(float(jx - ix) * CELL, float(jz - iz) * CELL)
			var next := geo.move(from, step)
			if absf(next.x - (x0 + float(jx) * CELL)) < EDGE_EPS \
					and absf(next.z - (z0 + float(jz) * CELL)) < EDGE_EPS:
				edges[i * 4 + d] = 1

	# Forward flood from spawn over directed edges.
	var spawn_arr: Array = data.get("spawn", [0.0, 0.0, 0.0])
	var start := _snap_to_walkable(Vector2(float(spawn_arr[0]), float(spawn_arr[2])),
			x0, z0, nx, nz, walkable, heights)
	if start < 0:
		print("%s SKIP spawn has no walkable cell" % area_id)
		return
	var reached := PackedByteArray()
	reached.resize(count)
	var frontier: Array[int] = [start]
	reached[start] = 1
	while not frontier.is_empty():
		var cur: int = frontier[frontier.size() - 1]
		frontier.pop_back()
		for d in 4:
			var j := _neighbour(cur, d, nx, nz)
			if j < 0 or reached[j] != 0 or edges[cur * 4 + d] == 0:
				continue
			reached[j] = 1
			frontier.push_back(j)

	# Back-flood: cells from which spawn can be reached again (reverse directed edges).
	var back := PackedByteArray()
	back.resize(count)
	frontier = [start]
	back[start] = 1
	while not frontier.is_empty():
		var cur: int = frontier[frontier.size() - 1]
		frontier.pop_back()
		for d in 4:
			var j := _neighbour(cur, d, nx, nz)
			if j < 0 or back[j] != 0:
				continue
			# j -> cur is the edge opposite to cur -> j.
			var opp := d ^ 1  # 0:+x <-> 1:-x, 2:+z <-> 3:-z
			if edges[j * 4 + opp] == 0:
				continue
			back[j] = 1
			frontier.push_back(j)

	# One-way ground: reached cells whose spawn is unreachable again, grouped into components.
	var oneway := PackedByteArray()
	oneway.resize(count)
	var oneway_cells := 0
	for i in count:
		if reached[i] != 0 and back[i] == 0:
			oneway[i] = 1
			oneway_cells += 1
	var seen := PackedByteArray()
	seen.resize(count)
	var oneway_patches := 0
	for i in count:
		if oneway[i] == 0 or seen[i] != 0:
			continue
		var comp := _flood_component(i, oneway, seen, nx, nz)
		if comp.size() < MIN_PATCH_CELLS:
			continue  # tiny pockets are not findings
		oneway_patches += 1
		var c := _centre(comp, x0, z0, nx)
		print("%s ONEWAY centre=(%.2f, %.2f) cells=%d area=%.2f m2 (spawn unreachable back)"
				% [area_id, c.x, c.y, comp.size(), comp.size() * CELL * CELL])

	# Unreached flat patches >= 2 m2, with the smallest border step to reached ground.
	var candidate := PackedByteArray()
	candidate.resize(count)
	for i in count:
		if walkable[i] != 0 and flat[i] != 0 and reached[i] == 0:
			candidate[i] = 1
	seen = PackedByteArray()
	seen.resize(count)
	var patches := 0
	for i in count:
		if candidate[i] == 0 or seen[i] != 0:
			continue
		var comp := _flood_component(i, candidate, seen, nx, nz)
		if comp.size() < MIN_PATCH_CELLS:
			continue
		patches += 1
		var c := _centre(comp, x0, z0, nx)
		var min_step := _border_step(comp, reached, heights, x0, z0, nx, nz)
		var step_txt := "%.3f m" % min_step if is_finite(min_step) else "none"
		print("%s UNREACHED centre=(%.2f, %.2f) cells=%d area=%.2f m2 min_step_to_reached=%s"
				% [area_id, c.x, c.y, comp.size(), comp.size() * CELL * CELL, step_txt])
	print("%s summary reached=%d cells oneway_cells=%d oneway_patches=%d unreached_patches=%d"
			% [area_id, _count_bytes(reached), oneway_cells, oneway_patches, patches])


func _neighbour(i: int, d: int, nx: int, nz: int) -> int:
	var ix := i % nx
	var iz := i / nx
	var nix := ix + (1 if d == 0 else -1 if d == 1 else 0)
	var niz := iz + (1 if d == 2 else -1 if d == 3 else 0)
	if nix < 0 or niz < 0 or nix >= nx or niz >= nz:
		return -1
	return niz * nx + nix


func _snap_to_walkable(p: Vector2, x0: float, z0: float, nx: int, nz: int,
		walkable: PackedByteArray, heights: PackedFloat32Array) -> int:
	# Nearest walkable cell to p (spiralling out, max ~4 m); -1 when none.
	var best_ix := clampi(int(round((p.x - x0) / CELL)), 0, nx - 1)
	var best_iz := clampi(int(round((p.y - z0) / CELL)), 0, nz - 1)
	if walkable[best_iz * nx + best_ix] != 0:
		return best_iz * nx + best_ix
	for r in range(1, 17):
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue
				var ix := best_ix + dx
				var iz := best_iz + dz
				if ix < 0 or iz < 0 or ix >= nx or iz >= nz:
					continue
				if walkable[iz * nx + ix] != 0:
					return iz * nx + ix
	return -1


func _flood_component(start: int, mask: PackedByteArray, seen: PackedByteArray,
		nx: int, nz: int) -> Array[int]:
	var out: Array[int] = [start]
	seen[start] = 1
	var frontier: Array[int] = [start]
	while not frontier.is_empty():
		var cur: int = frontier[frontier.size() - 1]
		frontier.pop_back()
		for d in 4:
			var j := _neighbour(cur, d, nx, nz)
			if j < 0 or mask[j] == 0 or seen[j] != 0:
				continue
			seen[j] = 1
			out.append(j)
			frontier.push_back(j)
	return out


func _centre(cells: Array[int], x0: float, z0: float, nx: int) -> Vector2:
	var sx := 0.0
	var sz := 0.0
	for i in cells:
		sx += x0 + float(i % nx) * CELL
		sz += z0 + float(i / nx) * CELL
	return Vector2(sx / float(cells.size()), sz / float(cells.size()))


func _border_step(cells: Array[int], reached: PackedByteArray, heights: PackedFloat32Array,
		x0: float, z0: float, nx: int, nz: int) -> float:
	# Smallest height step between a patch cell and an 8-neighbour reached cell.
	var best := NAN
	for i in cells:
		var ix := i % nx
		var iz := i / nx
		for dz in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dz == 0:
					continue
				var jx := ix + dx
				var jz := iz + dz
				if jx < 0 or jz < 0 or jx >= nx or jz >= nz:
					continue
				var j := jz * nx + jx
				if reached[j] == 0:
					continue
				var d := absf(heights[i] - heights[j])
				if is_nan(best) or d < best:
					best = d
	return best


func _count_bytes(b: PackedByteArray) -> int:
	var n := 0
	for v in b:
		n += int(v)
	return n