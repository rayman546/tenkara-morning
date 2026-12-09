class_name AreaBase
extends Node3D

@export var area_id: String = "stream"

var _angler: Angler = null
var _camera: Camera3D = null
var _cam_offset: Vector3 = Vector3(0.0, 4.2, 6.0)
var _cam_look_y: float = 0.85

var _rod_mesh: ImmediateMesh = null
var _rod_node: MeshInstance3D = null
var _line_mesh: ImmediateMesh = null
var _line_node: MeshInstance3D = null
var _fly_marker: MeshInstance3D = null
var _rise_ring: MeshInstance3D = null
var _rise_pulse: float = 0.0

var _npcs: Dictionary = {}
var _talking_npc: CharacterSprite = null

var _env: Environment = null
var _sun: DirectionalLight3D = null
var _bank_mat: StandardMaterial3D = null
var _far_bank_mat: StandardMaterial3D = null
var _leaf_mat: StandardMaterial3D = null
var _seams: Array[MeshInstance3D] = []


func _ready() -> void:
	var data := Game.load_area(area_id)
	if data.is_empty():
		push_error("AreaBase: failed to load area " + area_id)
		return
	_build_environment()
	_build_terrain(data)
	_build_props(data)
	_build_current_seams(data)
	_build_camp_chair(data)
	_spawn_angler(data)
	_spawn_npcs(data)
	_build_camera()
	_build_fishing_visuals()
	_mount_hud()
	apply_season_palette()
	if get_tree().root.has_node("Clock"):
		get_tree().root.get_node("Clock").season_changed.connect(func(_s: String) -> void: apply_season_palette())
	if get_tree().root.has_node("Fishing"):
		var f := get_tree().root.get_node("Fishing")
		f.state_changed.connect(_on_fishing_state_changed)


func _process(delta: float) -> void:
	if _angler == null or _camera == null:
		return
	var look_target: Vector3 = _angler.global_position + Vector3(0.0, _cam_look_y, 0.0)
	var desired_offset: Vector3 = _cam_offset
	if _talking_npc != null:
		look_target = (_angler.global_position + _talking_npc.global_position) * 0.5 + Vector3(0.0, _cam_look_y, 0.0)
		desired_offset = _cam_offset + Vector3(0.0, 0.4, 2.4)
	var target_pos: Vector3 = look_target - Vector3(0.0, _cam_look_y, 0.0) + desired_offset
	target_pos.y = maxf(target_pos.y, 1.8)
	_camera.global_position = _camera.global_position.lerp(target_pos, minf(1.0, delta * 8.0))
	_camera.look_at(look_target)
	_update_fishing_visuals(delta)
	_update_seams(delta)


func set_talking_npc(npc_id: String) -> void:
	_talking_npc = _npcs.get(npc_id, null) as CharacterSprite


func _on_fishing_state_changed(st: String) -> void:
	if _angler == null:
		return
	if st == "CASTING":
		_angler.set_facing(Vector2(0.0, -1.0))
		_angler.play("cast")
	elif st == "RISING":
		_rise_pulse = 0.0
	elif st == "FIGHTING":
		_angler.set_facing(Vector2(0.0, -1.0))
		_angler.play("fight")
	elif st == "NETTING":
		_angler.set_facing(Vector2(0.0, -1.0))
		_angler.play("net")
	elif st == "IDLE":
		_angler.play("idle")


func _mount_hud() -> void:
	var hud_scene: PackedScene = load("res://game/ui/fishing_hud.tscn")
	if hud_scene != null:
		add_child(hud_scene.instantiate())
	var ask_scene: PackedScene = load("res://game/ui/ask_panel.tscn")
	if ask_scene != null:
		var ask_inst := ask_scene.instantiate()
		ask_inst.name = "AskPanel"
		add_child(ask_inst)
	if area_id == "hub":
		var shop_scene: PackedScene = load("res://game/ui/shop_panel.tscn")
		if shop_scene != null:
			var shop_inst := shop_scene.instantiate()
			shop_inst.name = "ShopPanel"
			add_child(shop_inst)
	var end_scene: PackedScene = load("res://game/ui/end_screen.tscn")
	if end_scene != null:
		var end_inst := end_scene.instantiate()
		end_inst.name = "EndScreen"
		add_child(end_inst)


func _build_props(data: Dictionary) -> void:
	for raw in data.get("props", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var p := raw as Dictionary
		_add_box(
			str(p.get("name", "Prop")),
			_arr_vec3(p.get("pos", [0.0, 0.5, 0.0])),
			_arr_vec3(p.get("size", [1.0, 1.0, 1.0])),
			_mat(_arr_color(p.get("color", [0.5, 0.4, 0.3])), 0.9)
		)


func _spawn_npcs(data: Dictionary) -> void:
	for raw in data.get("npcs", []):
		var npc_id := str(raw)
		var path := "res://data/npc/%s.json" % npc_id
		if not FileAccess.file_exists(path):
			continue
		var npc_data := DataLoader.load_dict(path, ["id", "character_sprite"])
		var cs := CharacterSprite.new()
		cs.name = "Npc_" + npc_id
		add_child(cs)
		cs.setup(str(npc_data.get("character_sprite", npc_id)))
		cs.position = _arr_vec3(npc_data.get("spawn", [1.8, 0.0, 1.2]))
		cs.set_facing(Vector2(-1.0, 0.0))
		cs.play("idle")
		_npcs[npc_id] = cs


func _build_fishing_visuals() -> void:
	_rod_mesh = ImmediateMesh.new()
	_rod_node = MeshInstance3D.new()
	_rod_node.name = "ProceduralRod"
	_rod_node.mesh = _rod_mesh
	var rod_mat := StandardMaterial3D.new()
	rod_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rod_mat.albedo_color = Color(0.45, 0.27, 0.12)
	_rod_node.material_override = rod_mat
	add_child(_rod_node)

	_line_mesh = ImmediateMesh.new()
	_line_node = MeshInstance3D.new()
	_line_node.name = "FishingLine"
	_line_node.mesh = _line_mesh
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color(0.98, 0.95, 0.82)
	_line_node.material_override = line_mat
	add_child(_line_node)

	_fly_marker = MeshInstance3D.new()
	_fly_marker.name = "FlyMarker"
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	_fly_marker.mesh = sm
	var fly_mat := StandardMaterial3D.new()
	fly_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fly_mat.albedo_color = Color(1.0, 0.45, 0.15)
	_fly_marker.material_override = fly_mat
	_fly_marker.visible = false
	add_child(_fly_marker)

	_rise_ring = MeshInstance3D.new()
	_rise_ring.name = "RiseRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.24
	tm.outer_radius = 0.34
	_rise_ring.mesh = tm
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 1.0, 1.0)
	_rise_ring.material_override = ring_mat
	_rise_ring.visible = false
	add_child(_rise_ring)


func _update_fishing_visuals(delta: float) -> void:
	if _rod_mesh == null or _line_mesh == null or not get_tree().root.has_node("Fishing"):
		return
	var f := get_tree().root.get_node("Fishing")
	var st: String = f.get_state()
	_rod_mesh.clear_surfaces()
	_line_mesh.clear_surfaces()

	var show_line := (st == "CASTING" or st == "DRIFTING" or st == "RISING" or st == "FIGHTING")
	if _fly_marker != null:
		_fly_marker.visible = show_line
		if show_line:
			_fly_marker.position = f.drift.fly_pos + Vector3(0.0, 0.03, 0.0)

	if _rise_ring != null:
		_rise_ring.visible = (st == "RISING")
		if st == "RISING":
			_rise_pulse += delta * 2.5
			var sc := 0.8 + fmod(_rise_pulse, 1.2)
			_rise_ring.position = f.drift.fly_pos + Vector3(0.0, 0.02, 0.0)
			_rise_ring.scale = Vector3(sc, 1.0, sc)

	if show_line:
		var hand: Vector3 = _angler.hand_position()
		var fly_p: Vector3 = f.drift.fly_pos
		var to_fly: Vector3 = fly_p - hand
		var horiz := Vector3(to_fly.x, 0.0, to_fly.z)
		var fwd := horiz.normalized() if horiz.length() > 0.05 else Vector3(0.0, 0.0, -1.0)
		var tension: float = clampf(f.get_tension() if st == "FIGHTING" else 0.12, 0.0, 1.2)

		# Rod tip stays inside viewport and bends toward the fly as tension rises
		var rod_tip: Vector3 = hand + fwd * (1.25 + tension * 0.65) + Vector3(0.0, 1.45 - tension * 0.72, 0.0)
		var rod_ctrl: Vector3 = hand + fwd * 0.45 + Vector3(0.0, 1.25 - tension * 0.15, 0.0)

		_rod_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for i in range(9):
			var u: float = float(i) / 8.0
			var one_u: float = 1.0 - u
			var pt: Vector3 = one_u * one_u * hand + 2.0 * one_u * u * rod_ctrl + u * u * rod_tip
			_rod_mesh.surface_add_vertex(pt)
		_rod_mesh.surface_end()

		# Exactly ONE line from rod_tip to fly_p
		var sag: float = 0.28 * (1.0 - minf(1.0, tension * 1.1))
		var line_mid: Vector3 = (rod_tip + fly_p) * 0.5 + Vector3(0.0, -sag, 0.0)
		_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		for j in range(9):
			var v: float = float(j) / 8.0
			var one_v: float = 1.0 - v
			var lpt: Vector3 = one_v * one_v * rod_tip + 2.0 * one_v * v * line_mid + v * v * fly_p
			_line_mesh.surface_add_vertex(lpt)
		_line_mesh.surface_end()


func apply_season_palette() -> void:
	if not get_tree().root.has_node("Clock"):
		return
	var clk := get_tree().root.get_node("Clock")
	var d := DataLoader.load_dict("res://data/seasons.json", ["seasons"])
	var season: Dictionary = {}
	for raw in d.get("seasons", []):
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("id", "")) == clk.season_id:
			season = raw as Dictionary
			break
	if season.is_empty():
		season = clk.get_season_data()
	if _env != null:
		_env.background_color = _arr_color(season.get("sky_color", [0.62, 0.78, 0.86]))
		_env.ambient_light_color = _arr_color(season.get("ambient_color", [0.72, 0.78, 0.90]))
		_env.fog_light_color = _arr_color(season.get("fog_color", [0.75, 0.85, 0.90]))
		_env.fog_density = float(season.get("fog_density", 0.004))
	if _sun != null:
		_sun.light_color = _arr_color(season.get("sun_color", [1.0, 0.92, 0.78]))
	if _bank_mat != null and season.has("bank_color"):
		_bank_mat.albedo_color = _arr_color(season["bank_color"])
	if _far_bank_mat != null and season.has("bank_color"):
		_far_bank_mat.albedo_color = _arr_color(season["bank_color"]).darkened(0.15)
	if _leaf_mat != null and season.has("foliage_color"):
		_leaf_mat.albedo_color = _arr_color(season["foliage_color"])


func _build_current_seams(data: Dictionary) -> void:
	var water: Dictionary = data.get("water", {})
	if water.is_empty():
		return
	var seam_mat := StandardMaterial3D.new()
	seam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	seam_mat.albedo_color = Color(0.85, 0.95, 1.0, 0.55)
	seam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(6):
		var mi := MeshInstance3D.new()
		mi.name = "Seam_%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(1.1, 0.01, 0.06)
		mi.mesh = bm
		mi.material_override = seam_mat
		var z_off := -1.8 - float(i % 3) * 0.65
		mi.position = Vector3(-6.0 + float(i) * 2.4, -0.04, z_off)
		add_child(mi)
		_seams.append(mi)


func _update_seams(delta: float) -> void:
	for s in _seams:
		s.position.x += delta * 0.45
		if s.position.x > 7.5:
			s.position.x = -7.5


func _build_camp_chair(data: Dictionary) -> void:
	if not data.has("camp_chair"):
		return
	var p := _arr_vec3(data["camp_chair"])
	var wood_mat := _mat(Color(0.45, 0.30, 0.18), 0.9)
	var seat_mat := _mat(Color(0.72, 0.36, 0.22), 0.85)
	_add_box("CampChairSeat", p + Vector3(0.0, 0.32, 0.0), Vector3(0.55, 0.08, 0.50), seat_mat)
	_add_box("CampChairBack", p + Vector3(0.0, 0.62, 0.22), Vector3(0.55, 0.55, 0.08), wood_mat)


func _build_environment() -> void:
	var season := Clock.get_season_data()
	var sky_arr: Array = season.get("sky_color", [0.62, 0.78, 0.86])
	var amb_arr: Array = season.get("ambient_color", [0.72, 0.78, 0.90])
	var sun_arr: Array = season.get("sun_color", [1.0, 0.92, 0.78])
	var fog_arr: Array = season.get("fog_color", [0.75, 0.85, 0.90])

	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Color(float(sky_arr[0]), float(sky_arr[1]), float(sky_arr[2]))
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color(float(amb_arr[0]), float(amb_arr[1]), float(amb_arr[2]))
	_env.ambient_light_energy = 0.8
	_env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.1
	_env.fog_enabled = true
	_env.fog_light_color = Color(float(fog_arr[0]), float(fog_arr[1]), float(fog_arr[2]))
	_env.fog_density = float(season.get("fog_density", 0.004))

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

	_sun = DirectionalLight3D.new()
	_sun.name = "Sun"
	_sun.light_color = Color(float(sun_arr[0]), float(sun_arr[1]), float(sun_arr[2]))
	_sun.light_energy = 1.7
	_sun.shadow_enabled = true
	_sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	add_child(_sun)


func _mat(col: Color, rough: float = 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _arr_vec3(a: Array) -> Vector3:
	return Vector3(float(a[0]), float(a[1]), float(a[2]))


func _arr_color(a: Array) -> Color:
	return Color(float(a[0]), float(a[1]), float(a[2]))


func _add_box(node_name: String, pos: Vector3, size: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	add_child(mi)


func _build_terrain(data: Dictionary) -> void:
	if data.has("bank"):
		var b: Dictionary = data["bank"]
		_bank_mat = _mat(_arr_color(b["color"]), 0.95)
		_add_box("Bank", _arr_vec3(b["pos"]), _arr_vec3(b["size"]), _bank_mat)
	if data.has("water") and not (data["water"] as Dictionary).is_empty():
		var w: Dictionary = data["water"]
		_add_box("Water", _arr_vec3(w["pos"]), _arr_vec3(w["size"]), _mat(_arr_color(w["color"]), 0.18))
	if data.has("far_bank"):
		var fb: Dictionary = data["far_bank"]
		_far_bank_mat = _mat(_arr_color(fb["color"]), 0.95)
		_add_box("FarBank", _arr_vec3(fb["pos"]), _arr_vec3(fb["size"]), _far_bank_mat)

	var rock_mat := _mat(Color(0.50, 0.50, 0.52), 0.9)
	for i in range((data.get("boulders", []) as Array).size()):
		var bd: Dictionary = data["boulders"][i]
		var r := float(bd.get("radius", 0.4))
		var mi := MeshInstance3D.new()
		mi.name = "Boulder_%d" % i
		var sm := SphereMesh.new()
		sm.radius = r
		sm.height = r * 1.4
		mi.mesh = sm
		mi.material_override = rock_mat
		mi.position = _arr_vec3(bd["pos"])
		add_child(mi)

	var trunk_mat := _mat(Color(0.36, 0.25, 0.16), 0.95)
	_leaf_mat = _mat(Color(0.16, 0.36, 0.22), 0.9)
	for i in range((data.get("trees", []) as Array).size()):
		var td: Dictionary = data["trees"][i]
		var s := float(td.get("scale", 1.0))
		var p := _arr_vec3(td["pos"])
		var trunk := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.12 * s
		cm.bottom_radius = 0.16 * s
		cm.height = 1.4 * s
		trunk.mesh = cm
		trunk.material_override = trunk_mat
		trunk.position = p + Vector3(0.0, 0.7 * s, 0.0)
		add_child(trunk)

		var crown := MeshInstance3D.new()
		var cone := CylinderMesh.new()
		cone.top_radius = 0.0
		cone.bottom_radius = 0.9 * s
		cone.height = 2.6 * s
		crown.mesh = cone
		crown.material_override = _leaf_mat
		crown.position = p + Vector3(0.0, 2.4 * s, 0.0)
		add_child(crown)


func _spawn_angler(data: Dictionary) -> void:
	var scene: PackedScene = load("res://game/scenes/angler.tscn")
	_angler = scene.instantiate() as Angler
	_angler.name = "Angler"
	_angler.position = _arr_vec3(data.get("spawn", [0.0, 0.0, 1.4]))
	_angler.bounds = data.get("bounds", {})
	add_child(_angler)


func _build_camera() -> void:
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.fov = 28.0
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true
	attr.dof_blur_far_distance = 10.0
	attr.dof_blur_far_transition = 6.0
	attr.dof_blur_amount = 0.12
	attr.dof_blur_near_enabled = true
	attr.dof_blur_near_distance = 4.0
	attr.dof_blur_near_transition = 2.0
	_camera.attributes = attr
	add_child(_camera)
	_camera.global_position = _angler.global_position + _cam_offset
	_camera.look_at(_angler.global_position + Vector3(0.0, _cam_look_y, 0.0))
