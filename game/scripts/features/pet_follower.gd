extends RefCounted
# Pet follower (skeleton): static spawn() puts one small coloured marker with the
# active pet's name behind the angler and keeps it trailing. Static on purpose —
# no autoload, no class_name, callers preload this script. The trailing tick is a
# child Timer (no per-frame work in the area's own _process). Placeholder colours.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const Pets := preload("res://game/scripts/features/pets.gd")

const _TRAIL_S := 0.1         # seconds between trailing ticks
const _MARKER_PX := 8         # marker canvas size (px)
## Placeholder marker colour per pet kind (data/pets.json "kind").
const _KIND_COLORS := {"dog": Color(0.85, 0.55, 0.25), "cat": Color(0.55, 0.55, 0.6),
	"wild": Color(0.45, 0.7, 0.55)}
const _DEFAULT_COLOR := Color(0.75, 0.6, 0.45)
## metres behind the angler along -Z (the camera side).
const _TRAIL_OFFSET := Vector3(0.0, 0.1, 0.9)


## Spawn the follower for the active pet: a small coloured marker with the pet's
## name trailing the angler. Returns null when no pet is active or the nodes are
## missing (never throws).
static func spawn(area_node: Node, angler_node: Node) -> Node3D:
	if area_node == null or angler_node == null:
		return null
	var state: Dictionary = FeatureStore.section("pets")
	var active := str(state.get("active_pet", ""))
	if active == "":
		return null
	var row: Dictionary = Pets.row_of(active)
	var name := _display_name(state, active)
	var marker := Node3D.new()
	marker.name = "PetFollower"
	area_node.add_child(marker)
	var color: Color = _KIND_COLORS.get(str(row.get("kind", "")), _DEFAULT_COLOR)
	var sprite := Sprite3D.new()
	sprite.name = "Marker"
	var img := Image.create(_MARKER_PX, _MARKER_PX, false, Image.Format.FORMAT_RGBA8)
	img.fill(color)
	sprite.texture = ImageTexture.create_from_image(img)
	sprite.pixel_size = 0.01
	sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	marker.add_child(sprite)
	var label := Label3D.new()
	label.name = "NameLabel"
	label.text = name
	label.pixel_size = 0.004
	label.position = Vector3(0.0, 0.35, 0.0)
	label.modulate = Color(0.96, 0.93, 0.85)
	marker.add_child(label)
	marker.global_position = angler_node.global_position + _TRAIL_OFFSET
	var timer := Timer.new()
	timer.name = "Trail"
	timer.wait_time = _TRAIL_S
	timer.autostart = true
	var captured_marker := marker
	var captured_angler := angler_node
	timer.timeout.connect(func() -> void: step(captured_marker, captured_angler.global_position, _TRAIL_S))
	marker.add_child(timer)
	return marker


## Pull the marker toward its trailing spot behind the target (lerp; delta is the
## tick length, so a long delta snaps and a short one drifts).
static func step(marker: Node3D, target_pos: Vector3, delta: float) -> void:
	if marker == null:
		return
	var want: Vector3 = target_pos + _TRAIL_OFFSET
	var k: float = clampf(maxf(delta, 0.0) * 6.0, 0.0, 1.0)
	marker.global_position = marker.global_position.lerp(want, k)


## Refresh the follower in the current area after the active pet or its name
## changes: drop the old marker and respawn it behind the area's angler. Static
## and safe when the area has no angler or no active pet (marker removed).
static func refresh(area_node: Node) -> void:
	if area_node == null:
		return
	var old := area_node.get_node_or_null("PetFollower")
	if old != null:
		old.free()
	var angler := area_node.get_node_or_null("Angler")
	if angler == null:
		return
	spawn(area_node, angler)


## Display name: the caller's override when set, else the data/pets.json name.
static func _display_name(state: Dictionary, pet_id: String) -> String:
	var names: Variant = state.get("pet_names", {})
	if typeof(names) == TYPE_DICTIONARY and (names as Dictionary).has(pet_id):
		var over := str((names as Dictionary)[pet_id])
		if over != "":
			return over
	var row: Dictionary = Pets.row_of(pet_id)
	return str(row.get("name", pet_id))
