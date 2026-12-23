extends RefCounted
# Failing tests for milestone m18-t3-town-exits (Pillar 1: area chain; Pillar 5:
# closed exits read as "not open yet", never as a lock). Cedar Town must expose
# 8 cardinal signposts; the six closed/reserved ones sit on the terrain kit
# sockets, while the two open trail exits (exit_W, exit_E) stand at the map
# edges north of the E-W road (2026-12-20 playtest layout).
# exit_W -> stream2, exit_E -> circumference_pond and exit_N -> terraced_pool
# ('Cloudstep Pool', opened 2026-12-22) are open; the remaining five closed /
# reserved exits (exit_S plus the four corners) read a friendly "not open"
# message, and closed exits keep a barrier collider that pushes the angler out
# but stays clear 1.6 m inward; stream2/circumference_pond point back at town
# (the hub is retired, the old Mirror Pond is shelved).
# GODOT axes: x right, y up, z toward the camera. Kit sockets are Blender:
# Godot (x, y, z) = Blender (x, z, -y), so a socket at (bx, by, bz) is the
# Godot point (bx, bz, -by).

const KIT_PATH := "res://game/assets/models/cedar_town_terrain.kit.json"
const TOWN_SCENE := "res://game/scenes/town.tscn"
const STREAM2_SCENE_PATH := "res://game/scenes/stream2.tscn"
const CIRCUMFERENCE_SCENE_PATH := "res://game/scenes/circumference_pond.tscn"
const TERRACE_SCENE_PATH := "res://game/scenes/terraced_pool.tscn"
const PLAZA := Vector2(0.0, 0.0) # the town well / plaza at the map centre
const CLOSED_IDS: Array[String] = ["exit_S", "reserved_NE", "reserved_SE", "reserved_SW", "reserved_NW"]
const ALL_IDS: Array[String] = [
	"exit_W", "exit_E", "exit_N", "exit_S",
	"reserved_NE", "reserved_SE", "reserved_SW", "reserved_NW",
]
# The open trail exits stand at the map edges north of the road (moved off the
# kit sockets in the 2026-12-20 town-layout playtest); the closed/reserved
# exits still sit on their kit sockets.
const EDGE_SIGNPOST_POS: Dictionary = {
	"exit_E": Vector3(57.5, 0.3, -2.8),
	"exit_W": Vector3(-57.5, 0.3, -2.8),
	"exit_N": Vector3(0.0, 0.3, -50.0),
}


func _game() -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node_or_null("Game")


func _load_area(t, area_id: String) -> Dictionary:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return {}
	var area: Dictionary = g.load_area(area_id)
	t.assert_true(not area.is_empty(), "Game.load_area('%s') must return a non-empty area" % area_id)
	return area


func _restore_stream() -> void:
	var g := _game()
	if g != null:
		g.load_area("stream2")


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


func _signpost_by_id(signposts: Array, id: String) -> Dictionary:
	for raw in signposts:
		if raw is Dictionary and str((raw as Dictionary).get("id", "")) == id:
			return raw as Dictionary
	return {}


func _arr3(a: Variant) -> Vector3:
	var arr := a as Array
	if arr == null or arr.size() < 3:
		return Vector3.ZERO
	return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))


func _kit_socket_godot(sockets: Dictionary, id: String) -> Vector3:
	# Blender (bx, by, bz) -> Godot (bx, bz, -by).
	var s := sockets.get(id, {}) as Dictionary
	var at := _arr3(s.get("at", []))
	return Vector3(at.x, at.z, -at.y)


func _hint_text(area: Node) -> String:
	var hud: Node = area.get("_hud")
	if hud == null:
		return ""
	var lbl := hud.get_node_or_null("ContextHintPanel/HBox/Label") as Label
	if lbl == null:
		return ""
	return lbl.text


# 1) The town area json exposes all 8 exit signposts, each sitting on its kit
# socket; the two open exits target the chain areas; the six closed ones read
# "not open" and never mention a lock or a key.
func test_town_exits_schema_and_kit_sockets(t) -> void:
	var area := _load_area(t, "town")
	var kit := _json_file(t, KIT_PATH)
	_restore_stream()
	if area.is_empty() or kit.is_empty():
		return
	var sockets: Variant = kit.get("sockets", {})
	t.assert_true(sockets is Dictionary, "kit json must have a 'sockets' object")
	if not (sockets is Dictionary):
		return
	var signposts: Variant = area.get("signposts")
	t.assert_true(signposts is Array and not (signposts as Array).is_empty(),
		"town.json must have a non-empty 'signposts' array (the 8 cardinal exits)")
	if not (signposts is Array):
		return
	for id in ALL_IDS:
		var sp := _signpost_by_id(signposts as Array, id)
		t.assert_true(not sp.is_empty(), "town.json must have a signpost with id '%s'" % id)
		if sp.is_empty():
			continue
		# The signpost pos must sit on the kit socket (Blender -> Godot axes),
		# except the two open trail exits, which stand at the map edges.
		var want: Vector3
		if EDGE_SIGNPOST_POS.has(id):
			want = EDGE_SIGNPOST_POS[id] as Vector3
		else:
			want = _kit_socket_godot(sockets as Dictionary, id)
		var got := _arr3(sp.get("pos", null))
		t.assert_near(got.distance_to(want), 0.0, 0.05,
			"signpost '%s' pos must be %s within 0.05 m (got %s)" % [id, str(want), str(got)])
	# The two open exits: right targets on the area chain.
	var west := _signpost_by_id(signposts as Array, "exit_W")
	if not west.is_empty():
		t.assert_eq(str(west.get("status", "")), "open", "exit_W must have status 'open'")
		t.assert_eq(str(west.get("target_area", "")), "stream2", "exit_W must target area 'stream2'")
		t.assert_eq(str(west.get("target_scene", "")), STREAM2_SCENE_PATH, "exit_W must target %s" % STREAM2_SCENE_PATH)
		t.assert_eq(str(west.get("branch", "")), "running_water", "exit_W must be branch 'running_water'")
		t.assert_eq(str(west.get("direction", "")), "W", "exit_W must have direction 'W'")
	var east := _signpost_by_id(signposts as Array, "exit_E")
	if not east.is_empty():
		t.assert_eq(str(east.get("status", "")), "open", "exit_E must have status 'open'")
		t.assert_eq(str(east.get("target_area", "")), "circumference_pond", "exit_E must target area 'circumference_pond'")
		t.assert_eq(str(east.get("target_scene", "")), CIRCUMFERENCE_SCENE_PATH, "exit_E must target %s" % CIRCUMFERENCE_SCENE_PATH)
		t.assert_eq(str(east.get("branch", "")), "still_water", "exit_E must be branch 'still_water'")
		t.assert_eq(str(east.get("direction", "")), "E", "exit_E must have direction 'E'")
	var north := _signpost_by_id(signposts as Array, "exit_N")
	if not north.is_empty():
		t.assert_eq(str(north.get("status", "")), "open", "exit_N must have status 'open'")
		t.assert_eq(str(north.get("label", "")), "Cloudstep Pool", "exit_N must be labelled 'Cloudstep Pool'")
		t.assert_eq(str(north.get("target_area", "")), "terraced_pool", "exit_N must target area 'terraced_pool'")
		t.assert_eq(str(north.get("target_scene", "")), TERRACE_SCENE_PATH, "exit_N must target %s" % TERRACE_SCENE_PATH)
		t.assert_eq(str(north.get("direction", "")), "N", "exit_N must have direction 'N'")
		t.assert_eq(str(north.get("branch", "")), "alpine", "exit_N must be branch 'alpine'")
	# The five closed exits: no target, friendly "not open" message, no lock words.
	for id in CLOSED_IDS:
		var sp := _signpost_by_id(signposts as Array, id)
		if sp.is_empty():
			continue
		t.assert_eq(str(sp.get("status", "")), "closed", "'%s' must have status 'closed'" % id)
		t.assert_eq(str(sp.get("target_area", "")), "", "'%s' must have an empty target_area" % id)
		t.assert_eq(str(sp.get("target_scene", "")), "", "'%s' must have an empty target_scene" % id)
		var msg := str(sp.get("message", ""))
		var low := msg.to_lower()
		t.assert_true(not msg.is_empty(), "'%s' must carry a non-empty 'message'" % id)
		t.assert_true(low.contains("not open"), "'%s' message must say 'not open' (got <%s>)" % [id, msg])
		t.assert_true(not low.contains("lock"), "'%s' message must not mention 'lock' (got <%s>)" % [id, msg])
		t.assert_true(not low.contains("key"), "'%s' message must not mention 'key' (got <%s>)" % [id, msg])


# 2) The town scene builds the 8 signposts, shows the travel hint near an open
# exit and the "not open" hint near a closed one, and the closed exits keep a
# barrier collider that pushes the angler out at the sign but is clear 1.6 m
# inward toward the plaza.
func test_town_scene_signposts_hints_and_barrier_colliders(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	var scene := load(TOWN_SCENE) as PackedScene
	t.assert_true(scene != null, "%s must load" % TOWN_SCENE)
	if scene == null:
		_restore_stream()
		return
	var area := scene.instantiate() as Node3D
	t.assert_true(area != null, "%s must instantiate" % TOWN_SCENE)
	if area == null:
		_restore_stream()
		return
	root.add_child(area)

	var town_signposts: Array = area.get("_signposts")
	for id in ALL_IDS:
		var post := area.get_node_or_null("SignPost_" + id)
		var sp_def := _signpost_by_id(town_signposts, id)
		if not str(sp_def.get("model", "")).is_empty():
			# GLB signpost: one Node3D with at least one MeshInstance3D inside.
			t.assert_true(post is Node3D, "town scene must have a Node3D 'SignPost_%s' (GLB signpost)" % id)
			t.assert_true(_has_mesh_descendant(post),
				"GLB 'SignPost_%s' must contain at least one MeshInstance3D" % id)
		else:
			var board := area.get_node_or_null("SignBoard_" + id)
			t.assert_true(post is MeshInstance3D, "town scene must have a MeshInstance3D 'SignPost_%s'" % id)
			t.assert_true(board is MeshInstance3D, "town scene must have a MeshInstance3D 'SignBoard_%s'" % id)

	var angler: Variant = area.get("_angler")
	t.assert_true(angler is Node3D, "town scene must spawn an angler (_angler)")
	var signposts: Array = area.get("_signposts")
	if angler is not Node3D:
		area.free()
		_restore_stream()
		return
	var an := angler as Node3D

	# Near the open west exit: the nearest signpost is exit_W and the hint says
	# "E travel to ... Cedar Brook".
	var west := _signpost_by_id(signposts, "exit_W")
	if not west.is_empty():
		var wp: Vector3 = west["world_pos"]
		an.global_position = _inward_point(Vector2(wp.x, wp.z), 1.2)
		an.global_position.y = wp.y
		area.call("_update_context_hint", 0.016)
		var nearest := area.call("_nearest_signpost", 2.0) as Dictionary
		t.assert_eq(str(nearest.get("id", "")), "exit_W", "1.2 m from the west exit the nearest signpost must be 'exit_W'")
		var hint_open := _hint_text(area)
		t.assert_true(hint_open.contains("E travel to"), "hint at exit_W must say 'E travel to' (got <%s>)" % hint_open)
		t.assert_true(hint_open.contains("Cedar Brook"), "hint at exit_W must mention 'Cedar Brook' (got <%s>)" % hint_open)

	# Near the open north exit: the hint says "E travel to Cloudstep Pool".
	var north_sp := _signpost_by_id(signposts, "exit_N")
	if not north_sp.is_empty():
		var np: Vector3 = north_sp["world_pos"]
		an.global_position = _inward_point(Vector2(np.x, np.z), 1.2)
		an.global_position.y = np.y
		area.call("_update_context_hint", 0.016)
		var nearest_n := area.call("_nearest_signpost", 2.0) as Dictionary
		t.assert_eq(str(nearest_n.get("id", "")), "exit_N", "1.2 m from the north exit the nearest signpost must be 'exit_N'")
		var hint_north := _hint_text(area)
		t.assert_true(hint_north.contains("E travel to"), "hint at exit_N must say 'E travel to' (got <%s>)" % hint_north)
		t.assert_true(hint_north.contains("Cloudstep Pool"), "hint at exit_N must mention 'Cloudstep Pool' (got <%s>)" % hint_north)

	# Near a closed exit and near a reserved corner: the hint reads "not open"
	# and never "E travel" nor "lock".
	for id in ["exit_S", "reserved_NE"]:
		var sp := _signpost_by_id(signposts, id)
		if sp.is_empty():
			continue
		var p: Vector3 = sp["world_pos"]
		an.global_position = _inward_point(Vector2(p.x, p.z), 1.2)
		an.global_position.y = p.y
		area.call("_update_context_hint", 0.016)
		var hint_closed := _hint_text(area)
		t.assert_true(hint_closed.to_lower().contains("not open"),
			"hint at '%s' must say 'not open' (got <%s>)" % [id, hint_closed])
		t.assert_true(not hint_closed.contains("E travel"),
			"hint at '%s' must not offer travel (got <%s>)" % [id, hint_closed])
		t.assert_true(not hint_closed.to_lower().contains("lock"),
			"hint at '%s' must not mention 'lock' (got <%s>)" % [id, hint_closed])

	# Barrier colliders: the 0.22 m signpost circle (reach 0.22 + radius m)
	# alone only reaches 0.62 m, so each closed id must ALSO have a real
	# barrier footprint collider (box > 0.6 m wide or circle radius > 0.3 m) at
	# the exit; at the signpost the angler is pushed > 0.3 m; a probe 0.9 m
	# inward (past the post's reach) is pushed; 1.6 m inward stays clear
	# (<= 0.02 m movement).
	var colliders: Variant = area.get("_colliders")
	t.assert_true(colliders is Array and not (colliders as Array).is_empty(),
		"town scene must build a collider list")
	if colliders is Array:
		var radius: float = float(an.get("radius"))
		for id in CLOSED_IDS:
			var sp := _signpost_by_id(signposts, id)
			if sp.is_empty():
				continue
			var p: Vector3 = sp["world_pos"]
			var sign_xz := Vector2(p.x, p.z)
			t.assert_true(_has_barrier_collider(colliders as Array, sign_xz),
				"'%s' must have a barrier footprint collider (box > 0.6 m or circle r > 0.3 m) at the exit, not just the 0.22 m signpost post"
					% id)
			var at_sign := Vector3(p.x, 0.0, p.z)
			var pushed := Angler.resolve_collisions(at_sign, radius, colliders as Array)
			t.assert_true(pushed.distance_to(at_sign) > 0.3,
				"'%s' barrier must push the angler > 0.3 m out of the signpost (moved %.3f m)"
					% [id, pushed.distance_to(at_sign)])
			var probe := _inward_point(sign_xz, 0.9)
			var probe3 := Vector3(probe.x, 0.0, probe.z)
			var probe_moved := Angler.resolve_collisions(probe3, radius, colliders as Array)
			t.assert_true(probe_moved.distance_to(probe3) > 0.02,
				"0.9 m inward of '%s' is past the signpost post's 0.62 m reach and must still be pushed by the barrier (moved %.3f m)"
					% [id, probe_moved.distance_to(probe3)])
			var inward := _inward_point(sign_xz, 1.6)
			var inward3 := Vector3(inward.x, 0.0, inward.z)
			var moved := Angler.resolve_collisions(inward3, radius, colliders as Array)
			t.assert_true(moved.distance_to(inward3) <= 0.02,
				"1.6 m inward of '%s' toward the plaza must be clear (moved %.3f m)"
					% [id, moved.distance_to(inward3)])

	area.free()
	_restore_stream()


func _has_mesh_descendant(node: Node) -> bool:
	if node == null:
		return false
	if node is MeshInstance3D:
		return true
	for child in node.get_children():
		if _has_mesh_descendant(child):
			return true
	return false


func _has_barrier_collider(colliders: Array, sign_xz: Vector2) -> bool:
	# A collider wider than the 0.22 m signpost post: box with a side > 0.6 m
	# or circle radius > 0.3 m, centred within 1.5 m of the signpost.
	for raw in colliders:
		if not (raw is Dictionary):
			continue
		var c := raw as Dictionary
		var cp: Vector3 = c.get("pos", Vector3.ZERO)
		if Vector2(cp.x, cp.z).distance_to(sign_xz) > 1.5:
			continue
		if str(c.get("type", "circle")) == "box":
			var sz: Vector3 = c.get("size", Vector3.ZERO)
			if sz.x > 0.6 or sz.z > 0.6:
				return true
		elif float(c.get("radius", 0.0)) > 0.3:
			return true
	return false


func _inward_point(xz: Vector2, dist: float) -> Vector3:
	# A point `dist` metres from (xz.x, xz.z) on the straight line toward the
	# plaza (0, 0), kept on the ground plane.
	var to_plaza: Vector2 = PLAZA - xz
	var step := to_plaza.normalized() * dist
	return Vector3(xz.x + step.x, 0.0, xz.y + step.y)


# 3) The area chain closes: stream2 and circumference_pond each have a
# signpost back to town and none pointing at the retired hub.
func test_return_signposts_point_at_town(t) -> void:
	for path in ["res://data/areas/stream2.json", "res://data/areas/circumference_pond.json"]:
		var area := _json_file(t, path)
		if area.is_empty():
			continue
		var signposts: Variant = area.get("signposts", [])
		var has_hub := false
		var has_town := false
		if signposts is Array:
			for raw in signposts as Array:
				if not (raw is Dictionary):
					continue
				var sp := raw as Dictionary
				if str(sp.get("target_area", "")) == "hub":
					has_hub = true
				if str(sp.get("id", "")) == "to_town":
					has_town = true
					t.assert_eq(str(sp.get("target_area", "")), "town",
						"%s 'to_town' signpost must target area 'town'" % path)
					t.assert_eq(str(sp.get("target_scene", "")), TOWN_SCENE,
						"%s 'to_town' signpost must target %s" % [path, TOWN_SCENE])
		t.assert_true(not has_hub, "%s must not have a signpost back to 'hub' (removed 2026-12-13, Topher)" % path)
		t.assert_true(has_town, "%s must have a signpost 'to_town' back to town" % path)

	_restore_stream()


# 4) Open exits must stand clear: no prop whose model file name contains
# 'barricade' or 'barrier' may sit within 4 m (horizontal) of any signpost
# with status 'open'. The north roadblock (fence, cart crates, notice at
# z ~ -49) came down when exit_N opened to Cloudstep Pool; the south exit's
# barrier props (z ~ +50) stay because exit_S is still closed.
func test_open_exits_have_no_road_barrier(t) -> void:
	var area := _load_area(t, "town")
	_restore_stream()
	if area.is_empty():
		return
	var props: Variant = area.get("props")
	var signposts: Variant = area.get("signposts")
	t.assert_true(props is Array, "town.json must have a 'props' array")
	t.assert_true(signposts is Array, "town.json must have a 'signposts' array")
	if not (props is Array) or not (signposts is Array):
		return
	for raw_sp in signposts as Array:
		if not (raw_sp is Dictionary):
			continue
		var sp := raw_sp as Dictionary
		if str(sp.get("status", "")) != "open":
			continue
		var sp_pos := _arr3(sp.get("pos", null))
		for raw_prop in props as Array:
			if not (raw_prop is Dictionary):
				continue
			var prop := raw_prop as Dictionary
			var model := str(prop.get("model", ""))
			var low := model.to_lower()
			if not (low.contains("barricade") or low.contains("barrier")):
				continue
			var p := _arr3(prop.get("pos", null))
			var apart := Vector2(p.x - sp_pos.x, p.z - sp_pos.z).length()
			t.assert_true(apart > 4.0,
				"open signpost '%s' must have no barricade/barrier prop within 4 m ('%s' at %s is %.2f m away)"
					% [str(sp.get("id", "")), model, str(prop.get("pos", null)), apart])
