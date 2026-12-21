extends RefCounted
# Failing tests for the town-layout playtest job (2026-12-20): data/areas/town.json must place the
# open trail exits at the map edge with correct signpost models/directions, keep trail lanterns
# clear of the signposts, and wire one lantern light per trail_lantern.glb prop:
#   - exit_E sits at the east edge (x in [57.0, 59.5], z in [-3.6, -2.0], north of the E-W road)
#     using signpost.glb with its arrow tip pointing east and its board face on the camera side
#   - exit_W sits at the west edge (x in [-59.5, -57.0], z in [-3.6, -2.0]) using the mirrored
#     signpost_w.glb with its arrow tip pointing west and its board face on the camera side
#   - both GLB files exist via ResourceLoader.exists()
#   - every trail_lantern.glb prop is >= 4.0 m (XZ) from every signpost
#   - every trail_lantern.glb prop has exactly one `lights` entry within 0.8 m (XZ) whose "id"
#     starts with "lantern_" and whose y is in [1.2, 2.2]
# Signpost geometry (measured from the GLBs): signpost.glb has its arrow TIP toward local -Z and
# the board on its local +X face; signpost_w.glb is the mirror (tip toward local +Z, board still
# on local +X). Godot rotation_degrees.y = r (radians th) maps a local (lx, lz) to
# world x = lx*cos(th) + lz*sin(th), z = -lx*sin(th) + lz*cos(th). World +x is EAST, world +z is
# SOUTH (toward the camera), so the tip is local (0,-1) for signpost.glb, (0,+1) for
# signpost_w.glb, and the board-face direction is local (1,0) for both.
# JSON-only, synchronous, no await. Missing pieces produce FAIL lines, never a SCRIPT ERROR.


const AREA_JSON := "res://data/areas/town.json"
const SIGNPOST_MODEL := "res://game/assets/models/signpost.glb"
const SIGNPOST_W_MODEL := "res://game/assets/models/signpost_w.glb"
const LANTERN_MODEL := "res://game/assets/models/trail_lantern.glb"
# Edge strip the open exits must sit in (north of the E-W road).
const E_MIN_X := 57.0
const E_MAX_X := 59.5
const W_MIN_X := -59.5
const W_MAX_X := -57.0
const SIGN_MIN_Z := -3.6
const SIGN_MAX_Z := -2.0
# A trail lantern must not crowd a signpost.
const LANTERN_SIGN_CLEARANCE := 4.0
# Lantern light: within this XZ radius of the prop, id prefix, and height band.
const LIGHT_RADIUS := 0.8
const LIGHT_ID_PREFIX := "lantern_"
const LIGHT_Y_MIN := 1.2
const LIGHT_Y_MAX := 2.2


func _load_area_json() -> Dictionary:
	if not FileAccess.file_exists(AREA_JSON):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(AREA_JSON))
	if parsed is Dictionary:
		return parsed as Dictionary
	return {}


# Position of a prop/signpost/light dict as a Vector3 (Vector3.INF if unusable).
static func _pos_of(d: Dictionary) -> Vector3:
	var p: Variant = d.get("pos", null)
	if p is Array and (p as Array).size() == 3:
		var a := p as Array
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.INF


# rot_y of a dict as degrees (0.0 when missing or unusable).
static func _rot_y_deg(d: Dictionary) -> float:
	var r: Variant = d.get("rot_y", 0.0)
	if r is float or r is int:
		return float(r)
	return 0.0


# Rotate a local XZ direction by Godot rotation_degrees.y = rot_y_deg:
# world x = lx*cos(th) + lz*sin(th), z = -lx*sin(th) + lz*cos(th).
static func _rot_dir_xz(rot_y_deg: float, lx: float, lz: float) -> Vector2:
	var th := deg_to_rad(rot_y_deg)
	var c := cos(th)
	var s := sin(th)
	return Vector2(lx * c + lz * s, -lx * s + lz * c)


static func _props_using(data: Dictionary, model: String) -> Array:
	var out: Array = []
	for raw in data.get("props", []):
		if not (raw is Dictionary):
			continue
		var p := raw as Dictionary
		if str(p.get("model", "")) == model:
			out.append(p)
	return out


static func _signpost_by_id(data: Dictionary, id: String) -> Dictionary:
	for raw in data.get("signposts", []):
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == id:
			return raw as Dictionary
	return {}


# XZ+Y positions of every signpost with a usable pos.
static func _signpost_positions(data: Dictionary) -> Array:
	var out: Array = []
	for raw in data.get("signposts", []):
		if not (raw is Dictionary):
			continue
		var pos := _pos_of(raw as Dictionary)
		if pos != Vector3.INF:
			out.append(pos)
	return out


# 1) exit_E sits at the east edge, north of the road, with the east-pointing signpost model.
func test_exit_e_signpost_at_map_edge_facing_east(t) -> void:
	var data := _load_area_json()
	t.assert_true(not data.is_empty(), "data/areas/town.json must exist and parse")
	if data.is_empty():
		return
	var sp := _signpost_by_id(data, "exit_E")
	if sp.is_empty():
		t.assert_true(false, "town must keep signpost \"exit_E\"")
		return
	var pos := _pos_of(sp)
	if pos == Vector3.INF:
		t.assert_true(false, "signpost exit_E must have a usable pos")
		return
	t.assert_true(pos.x >= E_MIN_X and pos.x <= E_MAX_X,
			"exit_E must sit at the east map edge: pos.x in [%.1f, %.1f], got %.2f" % [E_MIN_X, E_MAX_X, pos.x])
	t.assert_true(pos.z >= SIGN_MIN_Z and pos.z <= SIGN_MAX_Z,
			"exit_E must be north of the E-W road: pos.z in [%.1f, %.1f], got %.2f" % [SIGN_MIN_Z, SIGN_MAX_Z, pos.z])
	t.assert_eq(str(sp.get("model", "")), SIGNPOST_MODEL,
			"signpost exit_E must use model %s" % SIGNPOST_MODEL)
	var rot := _rot_y_deg(sp)
	# signpost.glb: arrow tip points local -Z; it must point east (world +x).
	var tip := _rot_dir_xz(rot, 0.0, -1.0)
	t.assert_true(tip.dot(Vector2(1.0, 0.0)) >= 0.99,
			"exit_E arrow tip must point east (world +x): got (%.2f, %.2f) at rot_y %.1f" % [tip.x, tip.y, rot])
	# Board face is local +X on both signpost variants; it must face the camera (world +z).
	var face := _rot_dir_xz(rot, 1.0, 0.0)
	t.assert_true(face.y >= 0.99,
			"exit_E board face must face the camera (world +z): got (%.2f, %.2f) at rot_y %.1f" % [face.x, face.y, rot])


# 2) exit_W sits at the west edge, north of the road, with the mirrored signpost model.
func test_exit_w_signpost_at_map_edge_facing_west(t) -> void:
	var data := _load_area_json()
	if data.is_empty():
		t.assert_true(false, "data/areas/town.json must exist and parse")
		return
	var sp := _signpost_by_id(data, "exit_W")
	if sp.is_empty():
		t.assert_true(false, "town must keep signpost \"exit_W\"")
		return
	var pos := _pos_of(sp)
	if pos == Vector3.INF:
		t.assert_true(false, "signpost exit_W must have a usable pos")
		return
	t.assert_true(pos.x >= W_MIN_X and pos.x <= W_MAX_X,
			"exit_W must sit at the west map edge: pos.x in [%.1f, %.1f], got %.2f" % [W_MIN_X, W_MAX_X, pos.x])
	t.assert_true(pos.z >= SIGN_MIN_Z and pos.z <= SIGN_MAX_Z,
			"exit_W must be north of the E-W road: pos.z in [%.1f, %.1f], got %.2f" % [SIGN_MIN_Z, SIGN_MAX_Z, pos.z])
	t.assert_eq(str(sp.get("model", "")), SIGNPOST_W_MODEL,
			"signpost exit_W must use model %s" % SIGNPOST_W_MODEL)
	var rot := _rot_y_deg(sp)
	# signpost_w.glb: arrow tip points local +Z (the mirror); it must point west (world -x).
	var tip := _rot_dir_xz(rot, 0.0, 1.0)
	t.assert_true(tip.dot(Vector2(-1.0, 0.0)) >= 0.99,
			"exit_W arrow tip must point west (world -x): got (%.2f, %.2f) at rot_y %.1f" % [tip.x, tip.y, rot])
	# Board face is local +X on both signpost variants; it must face the camera (world +z).
	var face := _rot_dir_xz(rot, 1.0, 0.0)
	t.assert_true(face.y >= 0.99,
			"exit_W board face must face the camera (world +z): got (%.2f, %.2f) at rot_y %.1f" % [face.x, face.y, rot])


# 3) Both signpost GLB paths exist on disk.
func test_signpost_glb_files_exist(t) -> void:
	for path in [SIGNPOST_MODEL, SIGNPOST_W_MODEL]:
		t.assert_true(ResourceLoader.exists(path), "%s must exist on disk" % path)


# 4) Every trail_lantern.glb prop stands clear of every signpost.
func test_trail_lanterns_clear_of_signposts(t) -> void:
	var data := _load_area_json()
	if data.is_empty():
		t.assert_true(false, "data/areas/town.json must exist and parse")
		return
	var lanterns := _props_using(data, LANTERN_MODEL)
	var posts := _signpost_positions(data)
	t.assert_true(not lanterns.is_empty(), "town must keep trail_lantern.glb props")
	t.assert_true(not posts.is_empty(), "town must keep signposts with a usable pos")
	for p in lanterns:
		var lp := _pos_of(p)
		if lp == Vector3.INF:
			t.assert_true(false, "every trail_lantern.glb prop needs a usable pos")
			continue
		for sp_pos in posts:
			var d: Vector3 = lp - (sp_pos as Vector3)
			d.y = 0.0
			t.assert_true(d.length() >= LANTERN_SIGN_CLEARANCE,
					"trail_lantern at (%.2f, %.2f) must be >= %.1f m (XZ) from every signpost (got %.2f)" % [lp.x, lp.z, LANTERN_SIGN_CLEARANCE, d.length()])


# 5) Every trail_lantern.glb prop has exactly one lantern light within 0.8 m.
func test_each_trail_lantern_has_one_lantern_light(t) -> void:
	var data := _load_area_json()
	if data.is_empty():
		t.assert_true(false, "data/areas/town.json must exist and parse")
		return
	var lanterns := _props_using(data, LANTERN_MODEL)
	t.assert_true(not lanterns.is_empty(), "town must keep trail_lantern.glb props")
	for p in lanterns:
		var lp := _pos_of(p)
		if lp == Vector3.INF:
			t.assert_true(false, "every trail_lantern.glb prop needs a usable pos")
			continue
		var matches := 0
		for raw in data.get("lights", []):
			if not (raw is Dictionary):
				continue
			var l := raw as Dictionary
			if not str(l.get("id", "")).begins_with(LIGHT_ID_PREFIX):
				continue
			var lpos := _pos_of(l)
			if lpos == Vector3.INF:
				continue
			var d := lpos - lp
			d.y = 0.0
			if d.length() > LIGHT_RADIUS:
				continue
			if lpos.y < LIGHT_Y_MIN or lpos.y > LIGHT_Y_MAX:
				continue
			matches += 1
		t.assert_eq(matches, 1,
				"trail_lantern at (%.2f, %.2f) must have exactly one lights entry within %.1f m (XZ) with id starting \"%s\" and y in [%.1f, %.1f] (got %d)" % [
					lp.x, lp.z, LIGHT_RADIUS, LIGHT_ID_PREFIX, LIGHT_Y_MIN, LIGHT_Y_MAX, matches])
