class_name SceneLook
extends RefCounted

## The shared "look" of every area: WorldEnvironment, sun, camera DOF and the
## water materials. All numbers live in data/look.json so the picture can be
## restyled in data alone (see docs/art/hd2d-look-target.md). Area scenes build
## their look through this class and keep the per-area colours (bank, foliage)
## in their own script.

const LOOK_PATH := "res://data/look.json"

var _look: Dictionary = {}
var env: Environment = null
var sun: DirectionalLight3D = null


func _init() -> void:
	_look = load_look()


## Parse data/look.json; empty Dictionary when it is missing or malformed.
static func load_look() -> Dictionary:
	var f := FileAccess.open(LOOK_PATH, FileAccess.READ)
	if f == null:
		push_error("SceneLook: cannot open " + LOOK_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		return parsed as Dictionary
	push_error("SceneLook: %s did not parse to a JSON object" % LOOK_PATH)
	return {}


## Create the WorldEnvironment (named "WorldEnvironment") and DirectionalLight3D
## (named "Sun") under `parent` and keep them in vars env/sun. The seasonal
## colours come from `season`; the rest comes from data/look.json.
func build_environment(parent: Node, season: Dictionary) -> void:
	if parent == null:
		return
	var sky_col: Color = _arr_color(season, "sky_color", [0.62, 0.78, 0.86])
	var amb_col: Color = _arr_color(season, "ambient_color", [0.72, 0.78, 0.90])
	var fog_col: Color = _arr_color(season, "fog_color", [0.75, 0.85, 0.90])
	var sun_col: Color = _arr_color(season, "sun_color", [1.0, 0.92, 0.78])

	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = sky_col
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = amb_col
	env.ambient_light_energy = float(_look.get("ambient_energy", 0.8))
	env.tonemap_mode = _tonemap_mode(str(_look.get("tonemap", "filmic")))
	env.glow_enabled = true
	env.glow_intensity = float(_look.get("glow_intensity", 0.5))
	env.glow_bloom = float(_look.get("glow_bloom", 0.1))
	env.fog_enabled = true
	env.fog_light_color = fog_col
	env.fog_density = float(season.get("fog_density", 0.004))

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	parent.add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = sun_col
	sun.light_energy = float(_look.get("sun_energy", 1.7))
	sun.shadow_enabled = true
	sun.rotation_degrees = _rotation_deg()
	parent.add_child(sun)


## The camera DOF attributes, from data/look.json.
func make_camera_attributes() -> CameraAttributesPractical:
	var attr := CameraAttributesPractical.new()
	attr.dof_blur_far_enabled = true
	attr.dof_blur_far_distance = float(_look.get("dof_far_distance", 22.0))
	attr.dof_blur_far_transition = float(_look.get("dof_far_transition", 6.0))
	attr.dof_blur_amount = float(_look.get("dof_amount", 0.12))
	attr.dof_blur_near_enabled = true
	attr.dof_blur_near_distance = float(_look.get("dof_near_distance", 4.0))
	attr.dof_blur_near_transition = float(_look.get("dof_near_transition", 2.0))
	return attr


## The environment/sun colour part of the season palette (bank and foliage
## colours stay in the area script).
func apply_season(season: Dictionary) -> void:
	if env != null:
		env.background_color = _arr_color(season, "sky_color", [0.62, 0.78, 0.86])
		env.ambient_light_color = _arr_color(season, "ambient_color", [0.72, 0.78, 0.90])
		env.fog_light_color = _arr_color(season, "fog_color", [0.75, 0.85, 0.90])
		env.fog_density = float(season.get("fog_density", 0.004))
	if sun != null:
		sun.light_color = _arr_color(season, "sun_color", [1.0, 0.92, 0.78])


## Water material for kind "stream" or "pond"; roughness from data/look.json.
static func water_material(color: Color, kind: String) -> StandardMaterial3D:
	var look := load_look()
	var rough: float = float(look.get(
		"water_roughness_pond" if kind == "pond" else "water_roughness_stream",
		0.16 if kind == "pond" else 0.18
	))
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	return m


func _tonemap_mode(name: String) -> Environment.ToneMapper:
	match name:
		"linear":
			return Environment.TONE_MAPPER_LINEAR
		"reinhard", "reinhardt":
			return Environment.TONE_MAPPER_REINHARDT
		"aces":
			return Environment.TONE_MAPPER_ACES
		"agx":
			return Environment.TONE_MAPPER_AGX
		"filmic", _:
			return Environment.TONE_MAPPER_FILMIC


func _rotation_deg() -> Vector3:
	var raw: Variant = _look.get("sun_rotation_deg", [-48.0, 32.0, 0.0])
	if raw is Array and (raw as Array).size() == 3:
		var a: Array = raw
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if raw is Dictionary:
		var d: Dictionary = raw
		return Vector3(float(d.get("x", -48.0)), float(d.get("y", 32.0)), float(d.get("z", 0.0)))
	return Vector3(-48.0, 32.0, 0.0)


static func _arr_color(source: Dictionary, key: String, fallback: Array) -> Color:
	var a: Array = source.get(key, fallback) as Array
	if a.size() >= 3:
		return Color(float(a[0]), float(a[1]), float(a[2]))
	return Color(float(fallback[0]), float(fallback[1]), float(fallback[2]))