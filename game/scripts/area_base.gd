class_name AreaBase
extends Node3D

@export var area_id: String = "stream"

var _angler: Angler = null
var _camera: Camera3D = null
var _cam_offset: Vector3 = Vector3(0.0, 4.2, 6.0)
var _cam_look_y: float = 0.85

var _rod_line_mesh: ImmediateMesh = null
var _rod_line_node: MeshInstance3D = null
var _fly_marker: MeshInstance3D = null
var _rise_ring: MeshInstance3D = null
var _rise_pulse: float = 0.0


func _ready() -> void:
	var data := Game.load_area(area_id)
	if data.is_empty():
		push_error("AreaBase: failed to load area " + area_id)
		return
	_build_environment()
	_build_terrain(data)
	_spawn_angler(data)
	_spawn_npcs()
	_build_camera()
	_build_fishing_visuals()
	_mount_hud()
	if get_tree().root.has_node("Fishing"):
		var f := get_tree().root.get_node("Fishing")
		f.state_changed.connect(_on_fishing_state_changed)


func _process(delta: float) -> void:
	if _angler == null or _camera == null:
		return
	var target_pos := _angler.global_position + _cam_offset
	target_pos.y = maxf(target_pos.y, 1.8)
	_camera.global_position = _camera.global_position.lerp(target_pos, minf(1.0, delta * 8.0))
	_camera.look_at(_angler.global_position + Vector3(0.0, _cam_look_y, 0.0))
	_update_fishing_visuals(delta)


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


func _spawn_npcs() -> void:
	if area_id == "stream" and FileAccess.file_exists("res://data/npc/old_ranger.json"):
		var npc_data := DataLoader.load_dict("res://data/npc/old_ranger.json", ["id", "character_sprite"])
		var cs := CharacterSprite.new()
		cs.name = "Npc_old_ranger"
		add_child(cs)
		cs.setup(str(npc_data.get("character_sprite", "old_ranger")))
		cs.position = _arr_vec3(npc_data.get("spawn", [1.8, 0.0, 1.2]))
		cs.set_facing(Vector2(-1.0, 0.0))
		cs.play("idle")


func _build_fishing_visuals() -> void:
	_rod_line_mesh = ImmediateMesh.new()
	_rod_line_node = MeshInstance3D.new()
	_rod_line_node.name = "RodAndLine"
	_rod_line_node.mesh = _rod_line_mesh
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color(0.95, 0.92, 0.80)
	_rod_line_node.material_override = line_mat
	add_child(_rod_line_node)

	_fly_marker = MeshInstance3D.new()
	_fly_marker.name = "FlyMarker"
	var sm := SphereMesh.new()
	sm.radius = 0.07
	sm.height = 0.14
	_fly_marker.mesh = sm
	var fly_mat := StandardMaterial3D.new()
	fly_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fly_mat.albedo_color = Color(1.0, 0.45, 0.2)
	_fly_marker.material_override = fly_mat
	_fly_marker.visible = false
	add_child(_fly_marker)

	_rise_ring = MeshInstance3D.new()
	_rise_ring.name = "RiseRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.22
	tm.outer_radius = 0.30
	_rise_ring.mesh = tm
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 1.0, 1.0)
	_rise_ring.material_override = ring_mat
	_rise_ring.visible = false
	add_child(_rise_ring)


func _update_fishing_visuals(delta: float) -> void:
	if _rod_line_mesh == null or not get_tree().root.has_node("Fishing"):
		return
	var f := get_tree().root.get_node("Fishing")
	var st: String = f.get_state()
	_rod_line_mesh.clear_surfaces()

	var show_line := (st == "CASTING" or st == "DRIFTING" or st == "RISING" or st == "FIGHTING")
	if _fly_marker != null:
		_fly_marker.visible = show_line
		if show_line:
			_fly_marker.position = f.drift.fly_pos + Vector3(0.0, 0.04, 0.0)

	if _rise_ring != null:
		_rise_ring.visible = (st == "RISING")
		if st == "RISING":
			_rise_pulse += delta * 2.5
			var sc := 0.8 + fmod(_rise_pulse, 1.2)
			_rise_ring.position = f.drift.fly_pos + Vector3(0.0, 0.03, 0.0)
			_rise_ring.scale = Vector3(sc, 1.0, sc)

	if show_line:
		var hand: Vector3 = _angler.global_position + Vector3(0.18, 0.95, -0.1)
		var bend: float = clampf(f.get_tension() if st == "FIGHTING" else 0.15, 0.0, 1.2)
		var rod_tip: Vector3 = hand + Vector3(0.0, 1.9 - bend * 0.8, -1.6 - bend * 0.4)
		var fly_p: Vector3 = f.drift.fly_pos
		var mid_line: Vector3 = (rod_tip + fly_p) * 0.5 + Vector3(0.0, -0.25 * (1.0 - minf(1.0, bend)), 0.0)
		_rod_line_mesh.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
		_rod_line_mesh.surface_add_vertex(hand)
		_rod_line_mesh.surface_add_vertex((hand + rod_tip) * 0.5 + Vector3(0.0, 0.35, -0.1))
		_rod_line_mesh.surface_add_vertex(rod_tip)
		_rod_line_mesh.surface_add_vertex(mid_line)
		_rod_line_mesh.surface_add_vertex(fly_p)
		_rod_line_mesh.surface_end()


func _build_environment() -> void:
	var season := Clock.get_season_data()
	var sky_arr: Array = season.get("sky_color", [0.62, 0.78, 0.86])
	var amb_arr: Array = season.get("ambient_color", [0.72, 0.78, 0.90])
	var sun_arr: Array = season.get("sun_color", [1.0, 0.92, 0.78])
	var fog_arr: Array = season.get("fog_color", [0.75, 0.85, 0.90])

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(float(sky_arr[0]), float(sky_arr[1]), float(sky_arr[2]))
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(float(amb_arr[0]), float(amb_arr[1]), float(amb_arr[2]))
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.1
	env.fog_enabled = true
	env.fog_light_color = Color(float(fog_arr[0]), float(fog_arr[1]), float(fog_arr[2]))
	env.fog_density = float(season.get("fog_density", 0.004))

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = Color(float(sun_arr[0]), float(sun_arr[1]), float(sun_arr[2]))
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-48.0, 32.0, 0.0)
	add_child(sun)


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
		_add_box("Bank", _arr_vec3(b["pos"]), _arr_vec3(b["size"]), _mat(_arr_color(b["color"]), 0.95))
	if data.has("water"):
		var w: Dictionary = data["water"]
		_add_box("Water", _arr_vec3(w["pos"]), _arr_vec3(w["size"]), _mat(_arr_color(w["color"]), 0.18))
	if data.has("far_bank"):
		var fb: Dictionary = data["far_bank"]
		_add_box("FarBank", _arr_vec3(fb["pos"]), _arr_vec3(fb["size"]), _mat(_arr_color(fb["color"]), 0.95))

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
	var leaf_mat := _mat(Color(0.16, 0.36, 0.22), 0.9)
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
		crown.material_override = leaf_mat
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
