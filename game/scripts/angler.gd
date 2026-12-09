class_name Angler
extends CharacterBody3D

@export var base_speed: float = 3.2

var bounds: Dictionary = {}
var current_anim: String = "idle"
var facing: Vector2 = Vector2(0.0, 1.0)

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
	setup_character("angler")


func setup_character(char_name: String = "angler") -> void:
	if _body != null:
		_body.setup(char_name)
		_body.set_facing(facing)
		_body.play(current_anim)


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
		var spd := base_speed
		if get_tree() != null and get_tree().root.has_node("Modifiers"):
			spd = get_tree().root.get_node("Modifiers").get_stat("move_speed", base_speed)
		var dir_x := ix
		var dir_z := iz
		var inv_len := 1.0 / sqrt(dir_x * dir_x + dir_z * dir_z)
		dir_x *= inv_len
		dir_z *= inv_len
		position.x += dir_x * spd * delta
		position.z += dir_z * spd * delta
		if not bounds.is_empty():
			position.x = clampf(position.x, float(bounds.get("min_x", -7.5)), float(bounds.get("max_x", 7.5)))
			position.z = clampf(position.z, float(bounds.get("min_z", -0.4)), float(bounds.get("max_z", 4.2)))
		set_facing(Vector2(dir_x, dir_z))
		play("walk")
	else:
		play("idle")
