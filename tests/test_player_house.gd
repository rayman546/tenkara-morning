extends RefCounted
# Failing tests for the m28 player_house interior (data/areas/player_house.json
# + game/scenes/player_house.tscn, built from Claude's delivered shell/furniture/
# cards in ~/Games/vibes/tenkara-reference/trellis-test/out/player_house/).
# Coordinates are GODOT metres: Blender (x, y, z) -> Godot (x, z, -y); the origin
# is the front room's SW floor corner at exterior ground, so the house grows
# toward -z (north). Runner is synchronous: no await. Everything about the not
# yet delivered data/scene is accessed dynamically so missing files produce FAIL
# lines, never SCRIPT ERROR.

const AREA_ID := "player_house"
const AREA_JSON := "res://data/areas/player_house.json"
const AREA_SCENE := "res://game/scenes/player_house.tscn"
const TOWN_SCENE := "res://game/scenes/town.tscn"

const FURNITURE_MODELS: Array[String] = [
	"ph_chabudai", "ph_creel", "ph_fern_pots", "ph_fly_tying_desk", "ph_futon",
	"ph_kamado_stove", "ph_kettle_tripod", "ph_red_box_shelf", "ph_sandals",
	"ph_tansu", "ph_wall_unit", "ph_water_bucket",
]
const CARD_MODELS: Array[String] = [
	"ph_card_cutting_board_rail", "ph_card_fish_print", "ph_card_hanging_scroll",
	"ph_card_herb_rail", "ph_card_landing_net", "ph_card_mino_rack", "ph_card_rod_rack",
]
# Light sockets (Godot x/z) from player_house_layout.json (Blender x, -y).
const LIGHT_XZ: Array = [
	[3.9, -2.9], [5.7, -3.0], [5.5, -3.3], [0.9, -7.8], [3.7, -9.6],
]


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	return _root().get_node_or_null("Game")


func _instantiate_area(t, path: String) -> Node3D:
	if not FileAccess.file_exists(path):
		t.assert_true(false, "%s must exist" % path)
		return null
	var scene := load(path) as PackedScene
	if scene == null:
		t.assert_true(false, "%s must load as a PackedScene" % path)
		return null
	var area := scene.instantiate() as Node3D
	if area == null:
		t.assert_true(false, "%s must instantiate" % path)
		return null
	_root().add_child(area)
	return area


func _free(area: Node3D) -> void:
	if area == null:
		return
	if area.get_parent() != null:
		area.get_parent().remove_child(area)
	area.free()


func _arr_near(t, arr: Variant, expected: Array, tol: float, msg: String) -> void:
	if not (typeof(arr) == TYPE_ARRAY and (arr as Array).size() == 3):
		t.assert_true(false, "%s: expected a 3-element array, got %s" % [msg, str(arr)])
		return
	var a := arr as Array
	for i in range(3):
		t.assert_near(float(a[i]), float(expected[i]), tol, "%s element %d" % [msg, i])


# A zone's xz box from a camera_zones entry: min/max as 2-element [x, z] or
# 3-element [x, y, z] arrays. Returns {minx, maxx, minz, maxz, yaw} or {}.
static func _zone_xz(z: Dictionary) -> Dictionary:
	var mn: Variant = z.get("min", null)
	var mx: Variant = z.get("max", null)
	if typeof(mn) == TYPE_ARRAY and typeof(mx) == TYPE_ARRAY:
		var a: Array = mn
		var b: Array = mx
		if a.size() < 2 or b.size() < 2:
			return {}
		return {
			"minx": float(a[0]), "maxx": float(b[0]),
			"minz": float(a[a.size() - 1]), "maxz": float(b[b.size() - 1]),
			"yaw": float(z.get("yaw_deg", 0.0)),
		}
	# center/size form (same as CameraZones._parse_zone): 2-element [x, z] or 3-element [x, y, z].
	var c: Variant = z.get("center", null)
	var s: Variant = z.get("size", null)
	if typeof(c) == TYPE_ARRAY and typeof(s) == TYPE_ARRAY:
		var cc: Array = c
		var ss: Array = s
		if cc.size() < 2 or ss.size() < 2:
			return {}
		var cx := float(cc[0])
		var cz := float(cc[cc.size() - 1])
		var ex := float(ss[0]) * 0.5
		var ez := float(ss[ss.size() - 1]) * 0.5
		return {
			"minx": cx - ex, "maxx": cx + ex,
			"minz": cz - ez, "maxz": cz + ez,
			"yaw": float(z.get("yaw_deg", 0.0)),
		}
	return {}


# True when the Godot-xz point is inside the collider box (optional rot_y degrees).
static func _box_covers(c: Dictionary, x: float, z: float) -> bool:
	var cp: Vector3 = c.get("pos", Vector3.ZERO)
	var sz: Vector3 = c.get("size", Vector3.ZERO)
	var rot_y_deg: float = float(c.get("rot_y", 0.0))
	var hx: float = sz.x * 0.5
	var hz: float = sz.z * 0.5
	if absf(rot_y_deg) > 0.001:
		var ang := deg_to_rad(rot_y_deg)
		var ca := cos(ang)
		var sa := sin(ang)
		var dx := x - cp.x
		var dz := z - cp.z
		var lx: float = dx * ca - dz * sa
		var lz: float = dx * sa + dz * ca
		return absf(lx) <= hx and absf(lz) <= hz
	return absf(x - cp.x) <= hx and absf(z - cp.z) <= hz


# Collider boxes from the data's walls/blocked_boxes entries, in the same shape
# Angler.resolve_collisions reads (xz box at the entry's pos/size + optional rot_y).
static func _data_colliders(data: Dictionary) -> Array:
	var out: Array = []
	for key: String in ["walls", "blocked_boxes"]:
		for raw in data.get(key, []):
			if not (raw is Dictionary):
				continue
			var w := raw as Dictionary
			var p: Array = w.get("pos", [])
			var s: Array = w.get("size", [])
			if p.size() < 3 or s.size() < 3:
				continue
			out.append({"type": "box", "pos": Vector3(float(p[0]), 0.0, float(p[2])),
					"size": Vector3(float(s[0]), 0.0, float(s[2])),
					"rot_y": float(w.get("rot_y", 0.0))})
	return out


# 1) The area files exist.
func test_player_house_files_exist(t) -> void:
	t.assert_true(FileAccess.file_exists(AREA_JSON), "data/areas/player_house.json must exist")
	t.assert_true(FileAccess.file_exists(AREA_SCENE), "game/scenes/player_house.tscn must exist")


# 2) The area data: interior kind, tight occlusion bubble, the doma spawn,
# bounds covering both rooms and the room-2 camera zone at yaw 90.
func test_player_house_area_data(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var snap := _area_state(g)
	var data: Dictionary = g.load_area(AREA_ID)
	t.assert_true(not data.is_empty(), "data/areas/player_house.json must load")
	if data.is_empty():
		_restore_area_state(g, snap)
		return
	t.assert_eq(str(data.get("kind", "")), "interior", "player_house must be kind interior")
	t.assert_near(float(data.get("occlusion_screen_fraction", -1.0)), 0.22, 0.0001,
			"the interior sets its own occlusion_screen_fraction 0.22")
	var sp: Variant = data.get("spawn", null)
	if not (sp is Array and (sp as Array).size() == 3):
		t.assert_true(false, "spawn must be a 3-element array, got %s" % str(sp))
		return
	t.assert_near(float((sp as Array)[0]), 0.9, 0.05, "spawn x ~ 0.9 (doma)")
	t.assert_near(float((sp as Array)[2]), -0.7, 0.05, "spawn z ~ -0.7 (doma)")
	var b: Dictionary = data.get("bounds", {})
	t.assert_true(b.has("min_x") and float(b["min_x"]) <= 0.0 + 0.01,
			"bounds must cover the front room from x 0 (got %s)" % str(b))
	t.assert_true(b.has("max_x") and float(b["max_x"]) >= 6.0 - 0.01,
			"bounds must cover the front room to x 6 (got %s)" % str(b))
	t.assert_true(b.has("min_z") and float(b["min_z"]) <= -10.55 + 0.01,
			"bounds must cover the tatami room to z -10.55 (got %s)" % str(b))
	t.assert_true(b.has("max_z") and float(b["max_z"]) >= 0.0 - 0.01,
			"bounds must cover the doma front edge z 0 (got %s)" % str(b))
	var zones: Variant = data.get("camera_zones", [])
	var found := false
	if zones is Array:
		for raw in zones as Array:
			if not (raw is Dictionary):
				continue
			var z := _zone_xz(raw as Dictionary)
			if z.is_empty():
				continue
			if absf(z["yaw"] - 90.0) < 0.01 \
					and absf(z["minx"] - 0.5) <= 0.05 and absf(z["maxx"] - 4.3) <= 0.05 \
					and absf(z["minz"] - (-10.55)) <= 0.05 and absf(z["maxz"] - (-5.3)) <= 0.05:
				found = true
	t.assert_true(found,
			"camera_zones must include the room-2 zone (x 0.5..4.3, z -10.55..-5.3, yaw 90); got %s" % str(zones))
	_restore_area_state(g, snap)


# 3) Walk heights at the Godot-mapped checks.json points (Blender (x, y, z) ->
# Godot (x, z, -y)) and a walk route from the doma spawn across the step bands
# and deck, through the 1.2 m opening, onto the tatami at (3.5, -10.2).
func test_player_house_walk_heights_and_route(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var snap := _area_state(g)
	var data: Dictionary = g.load_area(AREA_ID)
	t.assert_true(not data.is_empty(), "data/areas/player_house.json must load")
	if data.is_empty():
		_restore_area_state(g, snap)
		return
	var geo := AreaGeo.for_area(data)
	var heights: Array = [
		["doma", 0.9, -0.7, 0.0],
		["step_x", 2.25, -0.8, 0.18],
		["step_y", 1.0, -1.85, 0.18],
		["deck front", 4.0, -1.0, 0.36],
		["deck west", 1.0, -3.5, 0.36],
		["deck by desk", 5.5, -2.9, 0.36],
		["threshold", 2.4, -5.0, 0.46],
		["tatami near", 2.4, -5.9, 0.54],
		["tatami far", 3.5, -10.2, 0.54],
	]
	for h in heights:
		var hy := geo.ground_y(float(h[1]), float(h[2]))
		t.assert_near(hy, float(h[3]), 0.001, "%s ground_y at (%s, %s)" % [str(h[0]), str(h[1]), str(h[2])])
	# Walk route: doma -> step band -> deck west -> opening (x 1.8..3.0) ->
	# threshold -> tatami. Steps <= 0.2 m through AreaGeo.move.
	var waypoints: Array = [
		Vector2(1.0, -1.85), Vector2(1.0, -3.5), Vector2(2.4, -5.0),
		Vector2(2.4, -5.9), Vector2(3.5, -10.2),
	]
	var pos := Vector3(0.9, 0.0, -0.7)
	var wp := 0
	var stall := 0
	for i in range(800):
		if wp >= waypoints.size():
			break
		var target: Vector2 = waypoints[wp]
		var to := target - Vector2(pos.x, pos.z)
		if to.length() <= 0.08:
			wp += 1
			stall = 0
			continue
		var next_p := geo.move(pos, to.normalized() * 0.2)
		if next_p.distance_to(pos) > 0.0001:
			pos = next_p
			stall = 0
		else:
			stall += 1
			if stall > 15:
				break
	t.assert_near(pos.x, 3.5, 0.05, "the walk route reaches x 3.5 (stalled at %s)" % str(pos))
	t.assert_near(pos.z, -10.2, 0.05, "the walk route reaches z -10.2 (stalled at %s)" % str(pos))
	_restore_area_state(g, snap)


# 4) Blockers: a collider box covers the irori pit centre (3.9, -2.9) and the
# angler is walled in (or bound-clamped) at the tatami room's open sides.
func test_player_house_blockers(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var snap := _area_state(g)
	var data: Dictionary = g.load_area(AREA_ID)
	t.assert_true(not data.is_empty(), "data/areas/player_house.json must load")
	if data.is_empty():
		_restore_area_state(g, snap)
		return
	var colliders := _data_colliders(data)
	var bounds: Dictionary = data.get("bounds", {})
	# A box covers the irori pit centre.
	var irori_covered := false
	for c in colliders:
		if _box_covers(c, 3.9, -2.9):
			irori_covered = true
	t.assert_true(irori_covered, "a collider box must cover the irori pit centre (3.9, -2.9)")
	# The irori pit is not walkable into: driving +x along its row stops short.
	var p := Vector3(2.5, 0.0, -2.9)
	for i in range(30):
		p = Angler.walk_step(p, Vector2(1.0, 0.0), 2.0, 1.0 / 60.0, AreaGeo.for_area(data), bounds, {})
		p = Angler.resolve_collisions(p, 0.3, colliders)
	t.assert_true(p.x <= 3.05, "the irori pit stops the walk before its frame (x <= 3.05, got %.3f)" % p.x)
	# Stepping -x from (0.5, -7.0) cannot leave the tatami room's west side.
	var w := Vector3(0.5, 0.0, -7.0)
	for i in range(30):
		w = Angler.walk_step(w, Vector2(-1.0, 0.0), 2.0, 1.0 / 60.0, AreaGeo.for_area(data), bounds, {})
		w = Angler.resolve_collisions(w, 0.3, colliders)
	t.assert_true(w.x >= 0.55, "the tatami west side keeps the angler at x >= 0.55 (got %.3f)" % w.x)
	# Stepping +x from (4.3, -7.0) cannot leave the tatami room's east side.
	var e := Vector3(4.3, 0.0, -7.0)
	for i in range(30):
		e = Angler.walk_step(e, Vector2(1.0, 0.0), 2.0, 1.0 / 60.0, AreaGeo.for_area(data), bounds, {})
		e = Angler.resolve_collisions(e, 0.3, colliders)
	t.assert_true(e.x <= 4.25, "the tatami east side keeps the angler at x <= 4.25 (got %.3f)" % e.x)
	# Bounds clamp: starting just OUTSIDE the area's max_z (south of the open
	# doma front, where there is no floor at all), walking in must be clamped
	# back inside — the angler can never leave the interior. Walking north from
	# the tatami would stop at the deck height drop long before any clamp.
	t.assert_true(bounds.has("max_z"), "bounds must declare max_z (got %s)" % str(bounds))
	if bounds.has("max_z"):
		var start_z := float(bounds["max_z"]) + 0.5
		var c := Vector3(0.9, 0.0, start_z)
		for i in range(60):
			c = Angler.walk_step(c, Vector2(0.0, -1.0), 2.0, 1.0 / 60.0, AreaGeo.for_area(data), bounds, {})
			c = Angler.resolve_collisions(c, 0.3, colliders)
		t.assert_true(c.z <= float(bounds["max_z"]) + 0.001,
				"the area bounds clamp keeps the angler inside max_z (z <= %.3f, got %.3f)" % [float(bounds["max_z"]), c.z])
		t.assert_true(c.z < start_z - 0.1, "the bounds clamp actually bit (z %.3f from start %.3f)" % [c.z, start_z])
	_restore_area_state(g, snap)


# 5) The real scene: RoomShell with the contract meshes, all occlusion-wrapped,
# and no interior-box meshes rendering as direct area children.
func test_player_house_scene_shell(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var snap := _area_state(g)
	g.load_area(AREA_ID)
	var area := _instantiate_area(t, AREA_SCENE)
	if area == null:
		_restore_area_state(g, snap)
		return
	var shell := area.get_node_or_null("RoomShell")
	t.assert_true(shell is Node3D, "the area must build a RoomShell node")
	if shell == null:
		_free(area)
		_restore_area_state(g, snap)
		return
	for want: String in ["floor_all", "wall_shell", "occ_frame"]:
		var mesh := _find_mesh_named(shell, want)
		t.assert_true(mesh != null, "RoomShell must contain a MeshInstance3D named '%s'" % want)
		if mesh != null:
			var mats := _mesh_materials(mesh)
			t.assert_true(not mats.is_empty(), "'%s' must render at least one material" % want)
			var all_wrapped := true
			for m in mats:
				if not (m is ShaderMaterial):
					all_wrapped = false
			t.assert_true(all_wrapped,
					"every '%s' material must be the occlusion ShaderMaterial (got %s)" % [want, str(mats)])
	# No interior-box meshes: every direct MeshInstance3D child of the area
	# must be a Prop_ holder (walk-only decks and collider-only walls render
	# nothing of their own).
	var stray := 0
	for ch in area.get_children():
		var mi := ch as MeshInstance3D
		if mi != null and not str(ch.name).begins_with("Prop_"):
			stray += 1
	t.assert_eq(stray, 0, "direct MeshInstance3D children of the area outside Prop_* must be zero")
	_free(area)
	_restore_area_state(g, snap)


static func _find_mesh_named(node: Node, want: String) -> MeshInstance3D:
	var mi := node as MeshInstance3D
	if mi != null and mi.name == want:
		return mi
	for ch in node.get_children():
		var found := _find_mesh_named(ch, want)
		if found != null:
			return found
	return null


## Every material a mesh renders with, per surface: the surface override first
## (AreaBase._apply_occlusion_to_subtree wraps imported GLB materials via
## set_surface_override_material), then the mesh's own surface material, plus
## the node-level material_override.
static func _mesh_materials(mi: MeshInstance3D) -> Array:
	var out: Array = []
	if mi.material_override != null:
		out.append(mi.material_override)
		return out
	if mi.mesh == null:
		return out
	for si in mi.mesh.get_surface_count():
		var m: Material = mi.get_surface_override_material(si)
		if m == null:
			m = mi.mesh.surface_get_material(si)
		if m != null and not out.has(m):
			out.append(m)
	return out


# Snapshot/restore of the Game area globals so a test never leaks state into
# the tests that run after it.
static func _area_state(g: Node) -> Array:
	return [str(g.get("current_area_id")), g.get("current_area_data")]


static func _restore_area_state(g: Node, snap: Array) -> void:
	g.set("current_area_id", snap[0])
	g.set("current_area_data", snap[1])


# 6) Props/pieces: 12 furniture + 7 card models in the data, placed at the
# Blender-mapped positions with the right heights, card alpha scissor, 5 lights.
func test_player_house_props_and_lights(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var snap := _area_state(g)
	var data: Dictionary = g.load_area(AREA_ID)
	t.assert_true(not data.is_empty(), "data/areas/player_house.json must load")
	if data.is_empty():
		_restore_area_state(g, snap)
		return
	var models: Array[String] = []
	var props: Variant = data.get("props", [])
	if props is Array:
		for raw in props as Array:
			if raw is Dictionary:
				models.append(str((raw as Dictionary).get("model", "")))
	var furniture_found: Array[String] = []
	var card_found: Array[String] = []
	for m in models:
		for f in FURNITURE_MODELS:
			if m.contains(f) and not furniture_found.has(f):
				furniture_found.append(f)
		for c in CARD_MODELS:
			if m.contains(c) and not card_found.has(c):
				card_found.append(c)
	for f in FURNITURE_MODELS:
		t.assert_true(furniture_found.has(f), "props must include the furniture model '%s' (got %s)" % [f, str(models)])
	for c in CARD_MODELS:
		t.assert_true(card_found.has(c), "props must include the wall-card model '%s' (got %s)" % [c, str(models)])
	# Spot-check the placed Prop_ holders (index in the props array).
	g.load_area(AREA_ID)
	var area := _instantiate_area(t, AREA_SCENE)
	if area == null:
		_restore_area_state(g, snap)
		return
	var idx := 0
	var checked := 0
	if props is Array:
		for raw in props as Array:
			if raw is Dictionary:
				var m := str((raw as Dictionary).get("model", ""))
				var want := Vector3.INF
				if m.contains("ph_kettle_tripod"):
					want = Vector3(3.9, -0.14, -2.9)  # sits in the irori pit: snap_ground must be off
				elif m.contains("ph_chabudai"):
					want = Vector3(1.5, 0.54, -7.9)
				elif m.contains("ph_futon"):
					want = Vector3(3.3, 0.54, -8.9)
				if want.x < Vector3.INF.x:
					var holder := area.get_node_or_null("Prop_%d" % idx) as Node3D
					t.assert_true(holder != null, "the placed prop '%s' must build a Prop_%d node" % [m, idx])
					if holder != null:
						var gp := holder.global_position
						t.assert_near(gp.x, want.x, 0.05, "%s x" % m)
						t.assert_near(gp.z, want.z, 0.05, "%s z" % m)
						t.assert_near(gp.y, want.y, 0.05, "%s y" % m)
					checked += 1
			idx += 1
	t.assert_eq(checked, 3, "the kettle/chabudai/futon spot checks must all run")
	# Card meshes signal alpha scissor in their final material.
	idx = 0
	var cards_seen := 0
	if props is Array:
		for raw in props as Array:
			if raw is Dictionary and str((raw as Dictionary).get("model", "")).contains("ph_card_"):
				var holder := area.get_node_or_null("Prop_%d" % idx)
				if holder != null:
					var scissor_ok := false
					for mi in _meshes_under(holder):
						for mat in _mesh_materials(mi):
							if mat is ShaderMaterial:
								if bool((mat as ShaderMaterial).get_shader_parameter("use_alpha_scissor")):
									scissor_ok = true
							elif mat is BaseMaterial3D:
								if float((mat as BaseMaterial3D).alpha_scissor_threshold) > 0.0:
									scissor_ok = true
					t.assert_true(scissor_ok, "the card mesh '%s' must alpha-scissor (Prop_%d)" % [str((raw as Dictionary).get("model", "")), idx])
					cards_seen += 1
			idx += 1
	t.assert_true(cards_seen >= 7, "at least 7 card meshes must be placed (got %d)" % cards_seen)
	# Lights: >= 5 OmniLight3D, including the warm ones near the layout sockets.
	var lights: Array = []  # [Vector3 pos, Color light_color]
	for li in _lights_under(area):
		lights.append([li.global_position, li.light_color])
	t.assert_true(lights.size() >= 5, "the interior must have at least 5 OmniLight3D children (got %d)" % lights.size())
	for l in LIGHT_XZ:
		var near := false
		for entry in lights:
			var lp: Vector3 = entry[0]
			if absf(lp.x - float(l[0])) <= 0.5 and absf(lp.z - float(l[1])) <= 0.5:
				near = true
				var lc: Color = entry[1]
				t.assert_true(lc.r >= lc.g and lc.g >= lc.b,
						"the light near Godot (%s, %s) must be warm (r >= g >= b), got %s" % [str(l[0]), str(l[1]), str(lc)])
				break
		t.assert_true(near, "a light must sit near Godot (%s, %s); lights at %s" % [str(l[0]), str(l[1]), str(lights)])
	_free(area)
	_restore_area_state(g, snap)


static func _meshes_under(node: Node) -> Array:
	var out: Array = []
	var mi := node as MeshInstance3D
	if mi != null:
		out.append(mi)
	for ch in node.get_children():
		for m in _meshes_under(ch):
			out.append(m)
	return out


static func _lights_under(node: Node) -> Array:
	var out: Array = []
	var li := node as OmniLight3D
	if li != null:
		out.append(li)
	for ch in node.get_children():
		for l in _lights_under(ch):
			out.append(l)
	return out


# 7) Camera + doors: the pending spawn lands in the doma at yaw 0, the room-2
# zone eases the yaw to 90; the town HOUSE door targets this scene and this
# scene's exit door lands back at the town HOUSE door.
func test_player_house_camera_and_doors(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var snap := _area_state(g)
	g.load_area(AREA_ID)
	g.pending_spawn = Vector3(0.9, 0.0, -0.7)
	var area := _instantiate_area(t, AREA_SCENE)
	if area == null:
		# _spawn_angler never ran: clear the spawn and the area globals.
		g.pending_spawn = null
		_restore_area_state(g, snap)
		return
	var an := area.get_node_or_null("_angler") as Node3D
	t.assert_true(an != null, "player_house must spawn an angler")
	if an != null:
		t.assert_near(an.global_position.x, 0.9, 0.01, "pending_spawn lands x 0.9")
		t.assert_near(an.global_position.z, -0.7, 0.01, "pending_spawn lands z -0.7")
	t.assert_near(float(area.call("get_camera_yaw_deg")), 0.0, 0.01, "the doma spawn keeps yaw 0")
	var cz := area.get("_camera_zones") as CameraZones
	t.assert_true(cz != null, "player_house builds CameraZones")
	if cz != null:
		var yaw := cz.update(Vector3(2.4, 0.54, -7.0), 1.0)
		t.assert_near(yaw, 90.0, 0.01, "the tatami room eases the yaw to 90")
	# The exit door inside the house targets town.tscn at the HOUSE door.
	if an != null:
		an.global_position = Vector3(1.0, 0.0, -0.2)
	var exit := area.call("_nearest_door", 2.0) as Dictionary
	t.assert_eq(str(exit.get("target_scene", "")), TOWN_SCENE, "the interior exit door must target town.tscn")
	_arr_near(t, exit.get("target_spawn", null), [-35.56, 0.32, -1.5], 0.6, "exit target_spawn near the HOUSE door")
	_free(area)
	# The town HOUSE lot / Door_HOUSE door targets this scene and spawn.
	g.load_area("town")
	var town := _instantiate_area(t, TOWN_SCENE)
	if town == null:
		_restore_area_state(g, snap)
		return
	var house_lot_found := false
	var town_data: Dictionary = g.load_area("town")
	for raw in town_data.get("lots", []):
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == "HOUSE":
			var lot := raw as Dictionary
			house_lot_found = true
			t.assert_eq(str(lot.get("interior_scene", "")), AREA_SCENE,
					"the town HOUSE lot must point interior_scene at player_house.tscn")
			_arr_near(t, lot.get("interior_spawn", null), [0.9, 0.0, -0.7], 0.01, "HOUSE interior_spawn")
			t.assert_true(str(lot.get("interior_label", "")) != "Test House",
					"the HOUSE interior_label must no longer be the fixture's 'Test House'")
	t.assert_true(house_lot_found, "town must still have the HOUSE lot")
	var door_marker := town.get_node_or_null("Door_HOUSE") as Node3D
	var an2 := town.get("_angler") as Node3D
	t.assert_true(door_marker != null and an2 != null, "town must build Door_HOUSE and an angler")
	if door_marker != null and an2 != null:
		an2.global_position = door_marker.global_position
		var door := town.call("_nearest_door", 2.0) as Dictionary
		t.assert_eq(str(door.get("target_scene", "")), AREA_SCENE,
				"Door_HOUSE must now target the player_house scene")
	_free(town)
	g.pending_spawn = null
	_restore_area_state(g, snap)