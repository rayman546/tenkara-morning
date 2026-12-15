extends Node3D
## Look-dev review stage for the angler v2 sprites (gshot-driven). One CharacterSprite at the origin in a small
## HD-2D diorama (same lighting/camera style as angler_preview.gd), plus a tapered bamboo rod ribbon drawn every
## frame from CharacterSprite.hand_position() so the grip and the fight guard are judgeable. The gshot scenario
## stages exact anim/view/frame poses via stage(); verdict() summarises the run for tools/crew-check.
##
## Character facts (game/assets/characters/angler/manifest.json): cell 128, ppu 64 (2.0 m tall),
## 5 views front/front34/side/back34/back, hand_r per [anim][view][frame].

const ROD_LEN_M := 1.3

# Default facing per view (CharacterSprite.set_facing table: side/front34 default is the LEFT-facing draw).
const VIEW_DEFAULT_FLIP := {"front": false, "front34": false, "side": false, "back34": false, "back": false}

var angler: CharacterSprite
var _rod_mesh: ImmediateMesh
var _camera: Camera3D
var _mesh_base: Vector3 = Vector3.ZERO   # first ribbon vertex actually added to the mesh (verdict input)
var _staged_ok: bool = true              # false if any stage() call failed
var _staged_count: int = 0               # poses successfully staged

func _ready() -> void:
	_build_world()
	angler = CharacterSprite.new()
	add_child(angler)
	angler.setup("angler")
	angler.position = Vector3.ZERO
	angler.set_facing(Vector2(0, 1))
	angler.play("idle")
	angler.set_process(false)   # stage() drives frames deterministically
	_rod_mesh = ImmediateMesh.new()
	var rod_node := MeshInstance3D.new()
	rod_node.name = "ReviewRod"
	rod_node.mesh = _rod_mesh
	var rod_mat := StandardMaterial3D.new()
	rod_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rod_mat.albedo_color = Color.WHITE
	rod_mat.vertex_color_use_as_albedo = true
	rod_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	rod_node.material_override = rod_mat
	add_child(rod_node)

## Deterministically show one exact pose. view_name: one of the 5 rendered views, optionally suffixed
## "_mirror" (mirrored = facing right for side/front34, i.e. flip_h = true). Returns false on an unknown
## view or missing frame; true once staged.
func stage(anim: String, view_name: String, frame: int) -> bool:
	var mirror := false
	var v := view_name
	if v.ends_with("_mirror"):
		mirror = true
		v = v.trim_suffix("_mirror")
	if not VIEW_DEFAULT_FLIP.has(v):
		push_error("angler_v2_review: unknown view '%s'" % view_name)
		_staged_ok = false
		return false
	if not angler.has_anim(anim):
		push_error("angler_v2_review: unknown anim '%s'" % anim)
		_staged_ok = false
		return false
	var info: Dictionary = angler.manifest["anims"][anim]
	var n: int = int(info["frames"])
	if frame < 0 or frame >= n:
		push_error("angler_v2_review: frame %d out of range for %s (0..%d)" % [frame, anim, n - 1])
		_staged_ok = false
		return false
	angler.anim = anim
	angler.finished = false
	angler.view = v
	angler.flip_h = bool(mirror)
	angler.frame_index = frame
	angler._apply()
	_staged_count += 1
	_update_rod()
	return true

## Verdict dict for the final gshot eval / tools/crew-check. review_ready reflects whether every stage() call
## succeeded; rod_attached compares the first mesh vertex actually built against a fresh hand_position().
func verdict() -> Dictionary:
	var hand: Vector3 = angler.hand_position()
	return {
		"review_ready": _staged_ok and _staged_count > 0,
		"frames": _staged_count,
		"rod_attached": _mesh_base.distance_to(hand) <= 0.02,
		"rod_base_gap_m": snappedf(_mesh_base.distance_to(hand), 0.001),
	}

func _process(_delta: float) -> void:
	_update_rod()

## Redraw the tapered bamboo rod ribbon from the hand, every frame (even with the sprite processing paused).
func _update_rod() -> void:
	if angler == null or _rod_mesh == null:
		return
	var hand: Vector3 = angler.hand_position()
	# Real up/forward/side lean (~45 deg, clearly diagonal ON SCREEN — a pure up+away-from-camera lean
	# still reads vertical) so the whole 1.3 m ribbon stays inside the frame in every staged pose.
	var fwd: Vector3 = Vector3.ZERO
	var right: Vector3 = Vector3.RIGHT
	if _camera != null:
		fwd = -_camera.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.001 else Vector3.FORWARD
		right = _camera.global_transform.basis.x
		right.y = 0.0
		right = right.normalized() if right.length() > 0.001 else Vector3.RIGHT
	var tip: Vector3 = hand + right * 0.74 + fwd * 0.53 + Vector3.UP * 0.90
	var ctrl: Vector3 = hand.lerp(tip, 0.5) + Vector3.UP * 0.06
	_rod_mesh.clear_surfaces()
	# Darker yellow-brown: lighter vertex colours wash to near-white cream through this scene's filmic tone pass.
	_draw_ribbon(_rod_mesh, hand, ctrl, tip, 0.030, 0.010, Color(0.16, 0.09, 0.03), Color(0.30, 0.19, 0.07), 10)

## Camera-facing tapered triangle-strip ribbon (same recipe as AreaBase's rod ribbon).
func _draw_ribbon(im: ImmediateMesh, p0: Vector3, ctrl: Vector3, p1: Vector3, hw0: float, hw1: float,
		col0: Color, col1: Color, segs: int) -> void:
	var cam_pos: Vector3 = _camera.global_position if _camera != null else Vector3.ZERO
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in range(segs + 1):
		var u: float = float(i) / float(segs)
		var one_u: float = 1.0 - u
		var pt: Vector3 = one_u * one_u * p0 + 2.0 * one_u * u * ctrl + u * u * p1
		var tan: Vector3 = 2.0 * one_u * (ctrl - p0) + 2.0 * u * (p1 - ctrl)
		if tan.length_squared() < 0.0001:
			tan = p1 - p0
		var view_dir: Vector3 = cam_pos - pt
		if view_dir.length_squared() < 0.0001:
			view_dir = Vector3(0.0, 0.0, -1.0)
		var side: Vector3 = tan.cross(view_dir)
		if side.length_squared() < 0.0001:
			side = tan.cross(Vector3.UP)
		if side.length_squared() < 0.0001:
			side = Vector3.RIGHT
		side = side.normalized()
		var hw: float = lerpf(hw0, hw1, u)
		var col: Color = col0.lerp(col1, u)
		im.surface_set_color(col)
		im.surface_add_vertex(pt - side * hw)
		im.surface_set_color(col)
		im.surface_add_vertex(pt + side * hw)
		if i == 0:
			_mesh_base = pt   # centre of the first (grip) segment actually built in the mesh
	im.surface_end()

func _mat(col: Color, rough := 0.95) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m

## Same sky/environment/sun/ground-stream camera rig as angler_preview.gd (HD-2D look-dev diorama).
func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.62, 0.78, 0.86)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.72, 0.78, 0.9)
	env.ambient_light_energy = 0.8
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.75, 0.85, 0.9)
	env.fog_density = 0.004
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_camera = Camera3D.new()
	_camera.fov = 28.0
	_camera.position = Vector3(0, 3.0, 6.2)
	add_child(_camera)
	_camera.look_at(Vector3(0, 0.95, 0))
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true
	attr.dof_blur_far_distance = 9.0
	attr.dof_blur_far_transition = 6.0
	attr.dof_blur_amount = 0.12
	attr.dof_blur_near_enabled = true
	attr.dof_blur_near_distance = 4.0
	attr.dof_blur_near_transition = 2.0
	_camera.attributes = attr
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.92, 0.78)
	sun.light_energy = 1.7
	sun.shadow_enabled = true
	sun.rotation_degrees = Vector3(-48, 32, 0)
	add_child(sun)
	_box(Vector3(0, -0.05, 0), Vector3(18, 0.1, 14), _mat(Color(0.36, 0.5, 0.28)))           # grass
	_box(Vector3(0, -0.03, -2.6), Vector3(18, 0.1, 2.0), _mat(Color(0.25, 0.5, 0.62), 0.2))  # stream
	for p in [Vector3(-3.4, 0.25, -1.2), Vector3(2.6, 0.18, -1.9), Vector3(0.4, 0.3, -3.6)]:
		_ball(p, 0.3 + p.y, _mat(Color(0.5, 0.5, 0.52)))

func _box(pos: Vector3, size: Vector3, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	add_child(mi)

func _ball(pos: Vector3, r: float, m: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 1.4
	mi.mesh = sm
	mi.material_override = m
	mi.position = pos
	add_child(mi)