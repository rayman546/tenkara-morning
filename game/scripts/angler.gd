class_name Angler
extends CharacterBody3D

@export var base_speed: float = 3.2

var bounds: Dictionary = {}
var wade_bounds: Dictionary = {}
var is_wading: bool = false
var is_moving: bool = false
var wade_speed_mul: float = 0.75
var current_anim: String = "idle"
var facing: Vector2 = Vector2(0.0, 1.0)
var radius: float = 0.4
var colliders: Array = []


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
			var cx: float = clampf(p.x, cp.x - hx, cp.x + hx)
			var cz: float = clampf(p.z, cp.z - hz, cp.z + hz)
			var d: Vector2 = Vector2(p.x - cx, p.z - cz)
			var dl: float = d.length()
			if dl < radius:
				if dl < 0.0001:
					var ox: float = hx + radius - absf(p.x - cp.x)
					var oz: float = hz + radius - absf(p.z - cp.z)
					if ox <= oz:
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
		wade_speed_mul = float(tuning.get("wade_speed_mul", wade_speed_mul))
	setup_character("angler")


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
		_body.set_facing(facing)
	if _hat != null:
		_hat.flip_h = _body.flip_h if _body != null else false
	if _vest != null:
		_vest.flip_h = _body.flip_h if _body != null else false


func hand_position() -> Vector3:
	if _body != null and _body.has_method("hand_position"):
		return _body.hand_position()
	return global_position + Vector3(0.20, 0.96, -0.08)


func _physics_process(delta: float) -> void:
	var ix := Input.get_axis("move_left", "move_right")
	var iz := Input.get_axis("move_up", "move_down")
	if absf(ix) > 0.01 or absf(iz) > 0.01:
		is_moving = true
		var spd := base_speed
		if get_tree() != null and get_tree().root.has_node("Modifiers"):
			spd = get_tree().root.get_node("Modifiers").get_stat("move_speed", base_speed)
		if is_wading:
			spd *= wade_speed_mul
		var dir_x := ix
		var dir_z := iz
		var inv_len := 1.0 / sqrt(dir_x * dir_x + dir_z * dir_z)
		dir_x *= inv_len
		dir_z *= inv_len
		position.x += dir_x * spd * delta
		position.z += dir_z * spd * delta
		position = clamp_to_walkable(position, bounds, wade_bounds)
		if not colliders.is_empty():
			position = resolve_collisions(position, radius, colliders)
		update_wading_state()
		set_facing(Vector2(dir_x, dir_z))
		play("wade" if is_wading else "walk")
	else:
		is_moving = false
		update_wading_state()
		play("idle")
