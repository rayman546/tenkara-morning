class_name Angler
extends CharacterBody3D

@export var base_speed: float = 3.2

var sprint_speed_mul: float = 1.8
var is_sprinting: bool = false

var bounds: Dictionary = {}
var wade_bounds: Dictionary = {}
var is_wading: bool = false
var wade_depth: float = 0.0
var is_moving: bool = false
var current_anim: String = "idle"
var facing: Vector2 = Vector2(0.0, 1.0)
var radius: float = 0.4
var colliders: Array = []
var geo: AreaGeo = null
## Cached Fishing autoload reference (resolved once in _physics_process): the
## spook check must not re-resolve the node by string every frame.
var _fishing: Node = null
## Current camera yaw in radians (set by AreaBase); input and sprite facing are relative to it.
var camera_yaw_rad: float = 0.0
## Held-key latch: the camera yaw captured when a direction key was first pressed, so a key held
## across a camera zone threshold keeps walking in the originally intended direction.
var _move_latch_active: bool = false
var _move_latch_yaw_rad: float = 0.0

var _wade_ripples: Node3D = null
var _wade_ripple_mat: ShaderMaterial = null

## Speed taper while wading: 1.0 on dry ground down to 0.6 at `max_depth` metres of water.
static func wade_speed_multiplier(depth: float, max_depth: float = 0.55) -> float:
	return lerpf(1.0, 0.6, clampf(depth / maxf(0.01, max_depth), 0.0, 1.0))


func is_running() -> bool:
	return is_sprinting


## The one condition for the sprint boost: dry ground (no water, not flagged wading) and the
## line at rest (fishing_state "IDLE"). Used by both effective_move_speed() and _physics_process
## so `is_sprinting` can never claim a boost that did not apply.
func _sprint_boost_applies(sprinting: bool, fishing_state: String) -> bool:
	return sprinting and wade_depth <= 0.0 and not is_wading and fishing_state == "IDLE"


## Movement speed for one frame: the sprint boost applies only on dry ground (no water at the
## boots, not flagged as wading) and only while the line is at rest (fishing_state "IDLE").
## Anything else falls back to the wade-tapered base speed.
func effective_move_speed(sprinting: bool, fishing_state: String = "IDLE") -> float:
	if _sprint_boost_applies(sprinting, fishing_state):
		return base_speed * sprint_speed_mul
	return base_speed * wade_speed_multiplier(wade_depth)


## Push `pos` out of every collider (circle: {pos,radius}; box: {pos,size} on xz). Returns the corrected position.
static func resolve_collisions(pos: Vector3, radius: float, colliders: Array) -> Vector3:
	var p: Vector3 = pos
	for raw in colliders:
		var c: Dictionary = raw
		var cp: Vector3 = c["pos"]
		var ctype: String = str(c.get("type", "circle"))
		if ctype == "box":
			var sz: Vector3 = c["size"]
			var hx: float = sz.x * 0.5
			var hz: float = sz.z * 0.5
			var rot_y_deg: float = float(c.get("rot_y", 0.0))
			if absf(rot_y_deg) > 0.001:
				# Rotated box (town lots): work in the box's local XZ frame. World =
				# Basis(Vector3.UP, rad) * local, so local = inverse rotation of the
				# offset (lx = dx*cos - dz*sin, lz = dx*sin + dz*cos).
				var ang := deg_to_rad(rot_y_deg)
				var ca := cos(ang)
				var sa := sin(ang)
				var dx0: float = p.x - cp.x
				var dz0: float = p.z - cp.z
				var lx: float = dx0 * ca - dz0 * sa
				var lz: float = dx0 * sa + dz0 * ca
				var clx: float = clampf(lx, -hx, hx)
				var clz: float = clampf(lz, -hz, hz)
				var ddx: float = lx - clx
				var ddz: float = lz - clz
				var dll: float = sqrt(ddx * ddx + ddz * ddz)
				if dll < radius:
					if dll < 0.0001:
						var ox: float = hx + radius - absf(lx)
						var oz: float = hz + radius - absf(lz)
						if ox <= oz:
							lx = (hx + radius) if lx >= 0.0 else -(hx + radius)
							lz = clz
						else:
							lz = (hz + radius) if lz >= 0.0 else -(hz + radius)
							lx = clx
					else:
						lx = clx + (ddx / dll) * radius
						lz = clz + (ddz / dll) * radius
					# Back to world XZ (inverse of Basis(Vector3.UP, ang)).
					p.x = cp.x + lx * ca + lz * sa
					p.z = cp.z - lx * sa + lz * ca
			else:
				var cx: float = clampf(p.x, cp.x - hx, cp.x + hx)
				var cz: float = clampf(p.z, cp.z - hz, cp.z + hz)
				var d: Vector2 = Vector2(p.x - cx, p.z - cz)
				var dl: float = d.length()
				if dl < radius:
					if dl < 0.0001:
						var ox0: float = hx + radius - absf(p.x - cp.x)
						var oz0: float = hz + radius - absf(p.z - cp.z)
						if ox0 <= oz0:
							p.x = cp.x + (hx + radius) if p.x >= cp.x else cp.x - (hx + radius)
						else:
							p.z = cp.z + (hz + radius) if p.z >= cp.z else cp.z - (hz + radius)
					else:
						p.x = cx + (d.x / dl) * radius
						p.z = cz + (d.y / dl) * radius
		else:
			var cr: float = float(c.get("radius", 0.3))
			var d2: Vector2 = Vector2(p.x - cp.x, p.z - cp.z)
			var dl2: float = d2.length()
			var min_d: float = radius + cr
			if dl2 < min_d:
				if dl2 < 0.0001:
					p.x = cp.x + min_d
				else:
					p.x = cp.x + (d2.x / dl2) * min_d
					p.z = cp.z + (d2.y / dl2) * min_d
	return p

@onready var _sprite_layers: Node3D = $SpriteLayers
@onready var _body: CharacterSprite = $SpriteLayers/Body
@onready var _hat: Sprite3D = $SpriteLayers/Hat
@onready var _vest: Sprite3D = $SpriteLayers/Vest
@onready var _rod: Node3D = $SpriteLayers/Rod

const ANIM_ALIAS := {
	"strike": "hookset",
}


func _ready() -> void:
	if FileAccess.file_exists("res://data/tuning.json"):
		var tuning := DataLoader.load_tuning()
		base_speed = float(tuning.get("angler_move_speed", base_speed))
		sprint_speed_mul = float(tuning.get("sprint_speed_mul", sprint_speed_mul))
	_setup_wade_ripples()
	setup_character("angler")


## The waterline ripple collar under the boots: hidden until wading, positioned by _update_wading().
func _setup_wade_ripples() -> void:
	_wade_ripple_mat = ShaderMaterial.new()
	var shader: Shader = load("res://game/shaders/wade_ripple.gdshader")
	if shader != null:
		_wade_ripple_mat.shader = shader
	_wade_ripples = Node3D.new()
	_wade_ripples.name = "WadeRipples"
	_wade_ripples.visible = false
	var mesh := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(1.35, 1.35)
	mesh.mesh = quad
	mesh.rotation_degrees = Vector3(-90.0, 0.0, 0.0)   # quad lies flat, facing up
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.material_override = _wade_ripple_mat
	_wade_ripples.add_child(mesh)
	add_child(_wade_ripples)


## One frame of walking: with terrain it follows the heightmap via AreaGeo.move() (note: the
## water-depth limit from AreaGeo is then the wading stop — wade_bounds only clamps x/z, the
## depth rule lives inside geo.move()); otherwise the plain step + clamp_to_walkable the angler
## used before terrain existed. `dir` is used as-is (callers pass a unit vector or a zero vector).
static func walk_step(pos: Vector3, dir: Vector2, speed: float, dt: float, geo: AreaGeo, bounds: Dictionary, wade_bounds: Dictionary) -> Vector3:
	var step := dir * speed * dt
	var p := pos
	if geo != null and geo.has_walkable_surfaces():
		p = geo.move(p, step)
		var pre_clamp := p
		# Clamp only the axes bounds actually names: no silent data defaults.
		if bounds.has("min_x"):
			p.x = maxf(p.x, float(bounds["min_x"]))
		if bounds.has("max_x"):
			p.x = minf(p.x, float(bounds["max_x"]))
		if bounds.has("min_z"):
			p.z = maxf(p.z, float(bounds["min_z"]))
		if bounds.has("max_z"):
			p.z = minf(p.z, float(bounds["max_z"]))
		if p.x != pre_clamp.x or p.z != pre_clamp.z:
			# A clamp that bites moves the angler off the heightmap: re-ground y (keep the old
			# y if the clamped spot has no ground).
			var gy := geo.ground_y(p.x, p.z)
			if not is_nan(gy):
				p.y = gy
	else:
		p.x += step.x
		p.z += step.y
		p = clamp_to_walkable(p, bounds, wade_bounds)
	return p


static func clamp_to_walkable(pos: Vector3, dry_bounds: Dictionary, shallow_bounds: Dictionary) -> Vector3:
	var p := pos
	if dry_bounds.is_empty():
		return p
	var dry_min_z := float(dry_bounds.get("min_z", -0.35))
	var dry_max_z := float(dry_bounds.get("max_z", 4.2))
	if not shallow_bounds.is_empty() and p.z < dry_min_z:
		var w_min_x := float(shallow_bounds.get("min_x", dry_bounds.get("min_x", -7.5)))
		var w_max_x := float(shallow_bounds.get("max_x", dry_bounds.get("max_x", 7.5)))
		var w_min_z := float(shallow_bounds.get("min_z", dry_min_z))
		var w_max_z := float(shallow_bounds.get("max_z", dry_min_z))
		p.x = clampf(p.x, w_min_x, w_max_x)
		p.z = clampf(p.z, w_min_z, maxf(w_max_z, dry_min_z))
		return p
	p.x = clampf(p.x, float(dry_bounds.get("min_x", -7.5)), float(dry_bounds.get("max_x", 7.5)))
	p.z = clampf(p.z, dry_min_z, dry_max_z)
	return p


func _update_wading() -> void:
	var has_terrain := geo != null and geo.has_terrain()
	if has_terrain:
		# Terrain areas also re-ground y here: it runs every frame (idle and moving alike), so
		# a collision push or a spawn on a stale y cannot leave the angler floating or sunk.
		var gy := geo.ground_y(position.x, position.z)
		if not is_nan(gy):
			position.y = gy
		wade_depth = clampf(geo.depth(position.x, position.z), 0.0, 0.55)
		is_wading = wade_depth > 0.05
		# ground_y already puts the boots under the water level: no extra sprite sink.
		if _sprite_layers != null:
			_sprite_layers.position.y = 0.0
	else:
		# Flat areas: ramp the depth across wade_bounds and sink SpriteLayers so the
		# boots visibly submerge below the water plane while position.y stays 0.
		wade_depth = 0.0
		if not wade_bounds.is_empty() and position.z < float(wade_bounds.get("max_z", -0.35)):
			var max_z := float(wade_bounds.get("max_z", -0.35))
			var min_z := float(wade_bounds.get("min_z", -1.35))
			var t := clampf((max_z - position.z) / maxf(0.2, max_z - min_z), 0.0, 1.0)
			wade_depth = lerpf(0.06, 0.38, t)
		is_wading = wade_depth > 0.05
		if _sprite_layers != null:
			_sprite_layers.position.y = -wade_depth
	if _wade_ripples != null:
		_wade_ripples.visible = is_wading
		if is_wading:
			if has_terrain:
				# Right on the water surface (the ground is `wade_depth` below it).
				_wade_ripples.position = Vector3(0.0, wade_depth + 0.02, 0.0)
			else:
				_wade_ripples.position = Vector3(0.0, -0.02, 0.0)
	if _wade_ripple_mat != null:
		_wade_ripple_mat.set_shader_parameter("move_boost", 1.0 if is_moving else 0.0)


func update_wading_state() -> void:
	if wade_bounds.is_empty():
		is_wading = false
		return
	var edge_z := float(wade_bounds.get("max_z", -0.35)) - 0.15
	is_wading = position.z < edge_z


func setup_character(char_name: String = "angler") -> void:
	if _body != null:
		_body.setup(char_name)
		_body.set_facing(facing)
		_body.play(current_anim)
		if _hat != null:
			_hat.pixel_size = _body.pixel_size
			_hat.offset = _body.offset
		if _vest != null:
			_vest.pixel_size = _body.pixel_size
			_vest.offset = _body.offset


## Screen-space raw input -> world-space direction, latched to the camera yaw at the moment the
## key was pressed (held continuously through a zone transition without a mid-step U-turn).
func resolve_move_dir(raw_input: Vector2, current_yaw_rad: float) -> Vector2:
	if raw_input.length_squared() < 0.0001:
		_move_latch_active = false
		return Vector2.ZERO
	if not _move_latch_active:
		_move_latch_active = true
		_move_latch_yaw_rad = current_yaw_rad
	return CameraZones.screen_input_to_world(raw_input.normalized(), _move_latch_yaw_rad)


func play(anim: String) -> void:
	var mapped: String = ANIM_ALIAS.get(anim, anim)
	if mapped != current_anim:
		current_anim = mapped
	if _body != null:
		_body.play(mapped)


func set_facing(dir: Vector2) -> void:
	if dir.length_squared() < 0.0001:
		return
	facing = dir.normalized()
	if _body != null:
		_body.set_facing(CameraZones.world_to_screen(facing, camera_yaw_rad))
	if _hat != null:
		_hat.flip_h = _body.flip_h if _body != null else false
	if _vest != null:
		_vest.flip_h = _body.flip_h if _body != null else false


## Re-apply the screen-space sprite facing for the current camera yaw (AreaBase calls this when
## the camera yaw updates so a stationary angler turns to the right view).
func refresh_facing_for_camera() -> void:
	if _body != null and facing.length_squared() >= 0.0001:
		_body.set_facing(CameraZones.world_to_screen(facing, camera_yaw_rad))
		if _hat != null:
			_hat.flip_h = _body.flip_h
		if _vest != null:
			_vest.flip_h = _body.flip_h


## Arrival facing after a seamless walk-off travel (smooth-transitions job):
## face `dir` — the exit's outward direction — on the first visible frame,
## sprite and trim included, instead of the (0, 1) spawn default that made the
## angler stare back at the exit he came through. Zero-length dirs are ignored
## (set_facing() would drop them anyway).
func arrive_facing(dir: Vector2) -> void:
	if dir.length_squared() < 0.0001:
		return
	facing = dir.normalized()
	refresh_facing_for_camera()


func hand_position() -> Vector3:
	if _body != null and _body.has_method("hand_position"):
		return _body.hand_position()
	return global_position + Vector3(0.20, 0.96, -0.08)


func _physics_process(delta: float) -> void:
	var ix := Input.get_axis("move_left", "move_right")
	var iz := Input.get_axis("move_up", "move_down")
	var world_dir := resolve_move_dir(Vector2(ix, iz), camera_yaw_rad)
	if _fishing == null or not is_instance_valid(_fishing):
		_fishing = get_tree().root.get_node_or_null("Fishing") if get_tree() != null else null
	# R7 shadow: the angler's own shadow on a lane spooks it while the sun is
	# out — the gate and falloff live in Fishing, so every frame just asks.
	if _fishing != null:
		_fishing.spook_shadow(position)
	if absf(ix) > 0.01 or absf(iz) > 0.01:
		is_moving = true
		var sprint_pressed := Input.is_action_pressed("sprint")
		# The live fishing state gates the boost: walking during CASTING / DRIFTING / FIGHTING
		# must not sprint (area_base only disables physics during AIMING).
		var fishing_state := "IDLE"
		if _fishing != null:
			fishing_state = str(_fishing.get_state())
		is_sprinting = _sprint_boost_applies(sprint_pressed, fishing_state)
		var spd := effective_move_speed(is_sprinting, fishing_state)
		if get_tree() != null and get_tree().root.has_node("Modifiers"):
			spd = get_tree().root.get_node("Modifiers").get_stat("move_speed", spd)
		position = walk_step(position, world_dir, spd, delta, geo, bounds, wade_bounds)
		if not colliders.is_empty():
			position = resolve_collisions(position, radius, colliders)
		_update_wading()
		# R7 spooking: running/wading near a lane lowers its bite chance for ~11 s
		# (motion branch only: never called while standing still). A plain walk —
		# neither sprinting nor wading — cannot spook, so it never pays the call.
		if _fishing != null and (is_sprinting or is_wading):
			_fishing.spook_from_motion(position, is_sprinting, is_wading)
		set_facing(world_dir)
		if is_wading:
			play("wade")
		elif is_sprinting:
			play("run")
		else:
			play("walk")
	else:
		is_moving = false
		is_sprinting = false
		if absf(ix) <= 0.01 and absf(iz) <= 0.01:
			_move_latch_active = false
		_update_wading()
		play("idle")
