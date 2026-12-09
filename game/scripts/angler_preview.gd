extends Node3D
## Look-dev scene: HD-2D lighting test with the angler and an NPC. Cycles through animations on a timer so gshot can photograph them.
const TOUR := [
	["angler", "walk", Vector2(-1, 1)], ["angler", "walk", Vector2(-1, -1)], ["angler", "walk", Vector2(1, -1)], ["angler", "walk", Vector2(1, 1)],
	["angler", "idle", Vector2(0, 1)], ["angler", "walk", Vector2(-1, 0)], ["angler", "walk", Vector2(1, 0)], ["angler", "walk", Vector2(0, -1)],
	["angler", "run", Vector2(1, 0)], ["angler", "wade", Vector2(-1, 0)], ["angler", "cast", Vector2(-1, 0)], ["angler", "hookset", Vector2(-1, 0)],
	["angler", "fight", Vector2(-1, 0)], ["angler", "net", Vector2(-1, 0)]]
@export var step_seconds: float = 1.4
var angler: CharacterSprite
var npc: CharacterSprite
var _i := 0
var _hand_dot: MeshInstance3D
var _clock := 0.0

func _ready() -> void:
	_build_world()
	angler = _spawn("angler", Vector3(-0.9, 0, 0))
	npc = _spawn("old_ranger", Vector3(1.1, 0, 0.3))
	npc.set_facing(Vector2(-1, 0)); npc.play("idle")
	_apply_step()
	_hand_dot = MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.035; sm.height = 0.07; _hand_dot.mesh = sm
	var hm := StandardMaterial3D.new(); hm.albedo_color = Color(1, 0, 0); hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; hm.no_depth_test = true; _hand_dot.material_override = hm; add_child(_hand_dot)

func _spawn(char_name: String, pos: Vector3) -> CharacterSprite:
	var c := CharacterSprite.new(); add_child(c); c.setup(char_name); c.position = pos; return c

func _process(delta: float) -> void:
	if _hand_dot: _hand_dot.global_position = angler.hand_position()   # look-dev check of manifest hand_r
	_clock += delta
	if _clock >= step_seconds:
		_clock = 0.0; _i = (_i + 1) % TOUR.size(); _apply_step()

func _apply_step() -> void:
	var s: Array = TOUR[_i]
	angler.play(s[1]); angler.set_facing(s[2]); print("ANIM ", s[1], " ", s[2])
	if _i % 2 == 0 and npc.has_anim("walk"): npc.play("walk"); npc.set_facing(Vector2(-1, 0))
	else: npc.play("idle"); npc.set_facing(Vector2(0, 1))

func _mat(col: Color, rough := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; return m

func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR; env.background_color = Color(0.62, 0.78, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.ambient_light_color = Color(0.72, 0.78, 0.9); env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true; env.glow_intensity = 0.5; env.glow_bloom = 0.1
	env.fog_enabled = true; env.fog_light_color = Color(0.75, 0.85, 0.9); env.fog_density = 0.004
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var cam := Camera3D.new(); cam.fov = 28.0; cam.position = Vector3(0, 3.0, 6.2); add_child(cam); cam.look_at(Vector3(0, 0.95, 0))
	var attr := CameraAttributesPractical.new(); attr.dof_blur_far_enabled = true; attr.dof_blur_far_distance = 9.0; attr.dof_blur_far_transition = 6.0; attr.dof_blur_amount = 0.12
	attr.dof_blur_near_enabled = true; attr.dof_blur_near_distance = 4.0; attr.dof_blur_near_transition = 2.0; cam.attributes = attr
	var sun := DirectionalLight3D.new(); sun.light_color = Color(1.0, 0.92, 0.78); sun.light_energy = 1.7; sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-48, 32, 0); add_child(sun)
	_box(Vector3(0, -0.05, 0), Vector3(18, 0.1, 14), _mat(Color(0.36, 0.5, 0.28)))              # grass
	_box(Vector3(0, -0.03, -2.6), Vector3(18, 0.1, 2.0), _mat(Color(0.25, 0.5, 0.62), 0.2))     # stream
	for p in [Vector3(-3.4, 0.25, -1.2), Vector3(2.6, 0.18, -1.9), Vector3(0.4, 0.3, -3.6)]: _ball(p, 0.3 + p.y, _mat(Color(0.5, 0.5, 0.52)))
	for x in [-4.5, -2.6, 3.2, 4.6]: _tree(Vector3(x, 0, -4.8 - absf(x) * 0.1))

func _box(pos: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = size; mi.mesh = bm; mi.material_override = m; mi.position = pos; add_child(mi)
func _ball(pos: Vector3, r: float, m: Material) -> void:
	var mi := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = r; sm.height = r * 1.4; mi.mesh = sm; mi.material_override = m; mi.position = pos; add_child(mi)
func _tree(pos: Vector3) -> void:
	var t := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.12; cm.bottom_radius = 0.16; cm.height = 1.4; t.mesh = cm; t.material_override = _mat(Color(0.36, 0.25, 0.16)); t.position = pos + Vector3(0, 0.7, 0); add_child(t)
	var c := MeshInstance3D.new(); var cone := CylinderMesh.new(); cone.top_radius = 0.0; cone.bottom_radius = 0.9; cone.height = 2.6; c.mesh = cone; c.material_override = _mat(Color(0.16, 0.36, 0.22)); c.position = pos + Vector3(0, 2.4, 0); add_child(c)
