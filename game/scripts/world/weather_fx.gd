class_name WeatherFx
extends Node3D

## Weather rendering layer (docs/design/2026-12-19-weather-visuals.md): the
## pure part (params_for / blended_params / icon_path_for, all from
## data/weather_fx.json) plus a node that builds one rain and one snow
## GPUParticles3D, follows the active camera with a ~14 x 9 x 8 m falling
## volume, drives emission from the blended per-weather rates and re-applies
## the SceneLook weather tint every frame it is called.
## Outdoors only: area_base creates this node for exterior areas and skips it
## for interiors. Never touches bite/forecast/clock/save logic.

const FX_DATA_PATH := "res://data/weather_fx.json"
## Numeric keys of a params block (numbers lerp in blended_params).
const NUM_KEYS: Array[String] = ["sun_mul", "ambient_mul", "fog_density_mul", "rain_per_s", "snow_per_s"]
## Colour keys (3-number arrays, per-channel lerp in blended_params).
const COLOR_KEYS: Array[String] = ["sun_tint", "ambient_tint", "fog_tint"]
## Falling volume around the camera (metres: width, height, depth).
const VOLUME := Vector3(14.0, 9.0, 8.0)
## Render bounding box for both particle systems. The emission box spans
## emitter_y +/-4.5 m; rain falls 9-12 m/s for 1.4 s (~20 m below the box) and
## snow up to 5 s, so the default 8 m box culled the falling particles. The
## AABB below reaches from 5 m above the emitter to 24 m below it.
const PARTICLE_AABB := AABB(Vector3(-9.0, -24.0, -6.0), Vector3(18.0, 30.0, 12.0))
## Particle lifetimes (s): the design rate is rate * lifetime particles.
const RAIN_LIFETIME_S := 1.4
const SNOW_LIFETIME_S := 5.0

static var _data: Dictionary = {}
static var _data_loaded: bool = false

## Previous weather id (from Weather.weather_changed): the blend's "from" side
## while Weather.blend < 1. "" until the first change (blend is 1 then, so the
## "from" side never matters).
var _prev_id: String = ""
var _rain: GPUParticles3D = null
var _snow: GPUParticles3D = null
var _rain_design_per_s: float = 1.0
var _snow_design_per_s: float = 1.0
## Separate change gates for the particle rates and the SceneLook tint, so
## whichever runs first each frame does not starve the other's update.
var _rates_id: String = ""
var _rates_blend: float = -1.0
var _tint_id: String = ""
var _tint_blend: float = -1.0
var _tint_params: Dictionary = {}


# ------------------------------------------------------------- pure statics

## Parsed data/weather_fx.json (cached); empty Dictionary when missing.
static func _fx_data() -> Dictionary:
	if _data_loaded:
		return _data
	_data_loaded = true
	var f := FileAccess.open(FX_DATA_PATH, FileAccess.READ)
	if f == null:
		push_error("WeatherFx: cannot open " + FX_DATA_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		_data = parsed as Dictionary
	return _data


## The weather entry for `id` merged over the "default" block (missing keys
## fall back to default; an unknown id behaves like "clear").
static func params_for(id: String) -> Dictionary:
	var data := _fx_data()
	var default: Dictionary = data.get("default", {})
	var weathers: Dictionary = data.get("weathers", {})
	var key := id if weathers.has(id) else "clear"
	var out: Dictionary = default.duplicate(true)
	var entry: Variant = weathers.get(key, null)
	if entry is Dictionary:
		for k in (entry as Dictionary):
			out[k] = (entry as Dictionary)[k]
	return out


## The params eased between two weathers: numbers and colour channels lerp,
## `blend` clamped 0..1 (0 == from, 1 == to).
static func blended_params(from_id: String, to_id: String, blend: float) -> Dictionary:
	var t := clampf(blend, 0.0, 1.0)
	var a := params_for(from_id)
	var b := params_for(to_id)
	var out: Dictionary = {}
	for k in NUM_KEYS:
		out[k] = lerpf(float(a.get(k, 0.0)), float(b.get(k, 0.0)), t)
	for k in COLOR_KEYS:
		out[k] = [
			lerpf(_color_channel(a.get(k, null), 0), _color_channel(b.get(k, null), 0), t),
			lerpf(_color_channel(a.get(k, null), 1), _color_channel(b.get(k, null), 1), t),
			lerpf(_color_channel(a.get(k, null), 2), _color_channel(b.get(k, null), 2), t),
		]
	return out


## One channel of a colour value (3-number array or Color); 1.0 on junk.
static func _color_channel(v: Variant, i: int) -> float:
	if v is Color:
		var c: Color = v
		return [c.r, c.g, c.b][i]
	if v is Array and (v as Array).size() >= 3:
		return float((v as Array)[i])
	return 1.0


## The HUD icon path for `id` (unknown ids fall back to the clear icon).
static func icon_path_for(id: String) -> String:
	var icons: Dictionary = _fx_data().get("icons", {})
	var key := id if icons.has(id) else "clear"
	var p: Variant = icons.get(key, "")
	return str(p)


# ------------------------------------------------------------------- the node

func _ready() -> void:
	_build_particles()
	var weather := _weather()
	if weather != null:
		weather.weather_changed.connect(_on_weather_changed)


## The Weather autoload (null in a bare scene or a headless unit run).
func _weather() -> Node:
	if get_tree() == null:
		return null
	return get_tree().root.get_node_or_null("Weather")


func _on_weather_changed(old_id: String, _new_id: String) -> void:
	_prev_id = old_id


func _process(_delta: float) -> void:
	_follow_camera()
	var weather := _weather()
	if weather == null:
		return
	var id := str(weather.current_id())
	var blend := float(weather.blend)
	if id != _rates_id or not is_equal_approx(blend, _rates_blend):
		_rates_id = id
		_rates_blend = blend
		_apply_rates(blended_params(_prev_id, id, blend))


## The blended params of the current weather transition (clear when Weather is
## not in the tree, e.g. a headless run).
func current_params() -> Dictionary:
	var weather := _weather()
	if weather == null:
		return params_for("clear")
	return blended_params(_prev_id, str(weather.current_id()), float(weather.blend))


## Called by area_base every frame next to apply_daylight. apply_daylight resets
## sun/ambient to the daylight base on every hour tick, so the weather tint must
## be re-applied EVERY frame (the id/blend change gate would let clear sky wipe
## the tint back). SceneLook.apply_weather is idempotent (multiplies from the
## captured base); blended_params is cached per id/blend to avoid recomputing.
func apply(look: SceneLook) -> void:
	if look == null:
		return
	var weather := _weather()
	if weather == null:
		return
	var id := str(weather.current_id())
	var blend := float(weather.blend)
	if id != _tint_id or not is_equal_approx(blend, _tint_blend):
		_tint_id = id
		_tint_blend = blend
		_tint_params = blended_params(_prev_id, id, blend)
	look.apply_weather(_tint_params)


## The falling volume rides above and ahead of the active camera: particles at
## the lens render as huge blurry blobs (2026-12-19 frame review).
func _follow_camera() -> void:
	if get_viewport() == null:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var fwd := -cam.global_transform.basis.z
	global_position = cam.global_position + Vector3(0.0, 2.5, 0.0) + fwd * 8.0


# ---------------------------------------------------------------- particles

func _build_particles() -> void:
	# Design emission rates per second; the particle amount is rate * lifetime
	# (rain 300/s x 1.4 s = 420; snow 140/s x 5 s = 700 in flight — roughly the
	# original 100/s density, raised a little because the 6 cm flake covers ~9x
	# less screen area than the old 20 cm bubble; wx-particle-size fix-up).
	_rain_design_per_s = maxf(1.0, float(params_for("rain").get("rain_per_s", 300.0)))
	_snow_design_per_s = maxf(1.0, float(params_for("snow").get("snow_per_s", 30.0)))
	# Streak/flake sizes: fine weather particles (wx-particle-size review):
	# rain a 2.5 cm x 58 cm thin streak, snow a 6 cm flake. The previous 6 cm x
	# 1.05 m streaks read as white slabs and the 20 cm flakes as screen-covering
	# bubbles (2026-12-19 frame review); ~0.02 m was already sub-pixel, so 0.03
	# m is the floor before streaks vanish. polish-1219 narrowed the streak to
	# 2.5 cm x 58 cm and softened its alpha to ~0.48 so the slanted streaks stay
	# readable without the white-slab feel. polish-r2 slims it further to
	# 1.8 cm x 50 cm so the tilted streaks clear the weather-frame-check speck
	# cap under overcast + 2.4pp.
	_rain = _make_particles("Rain", RAIN_LIFETIME_S, _rain_design_per_s, _make_rain_material(), _make_rain_process(), Vector2(0.018, 0.50))
	_snow = _make_particles("Snow", SNOW_LIFETIME_S, _snow_design_per_s, _make_snow_material(), _make_snow_process(), Vector2(0.06, 0.06))
	add_child(_rain)
	add_child(_snow)


func _make_particles(
	node_name: String,
	lifetime_s: float,
	per_s: float,
	material: StandardMaterial3D,
	process: ParticleProcessMaterial,
	streak_size: Vector2
) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.name = node_name
	p.amount = int(per_s * lifetime_s)
	p.lifetime = lifetime_s
	p.process_material = process
	# NOTE: never set p.transparency (GeometryInstance3D) here. TRANSPARENCY_ALPHA
	# is the enum value 1.0, i.e. a fully transparent instance — that line hid
	# both systems entirely (wx-render-impl review, 2026-12-19). The material's
	# own transparency is the right knob.
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Start inert: Godot defaults emitting=true / amount_ratio=1.0, so a node
	# before its first _process tick (or with no Weather autoload) would emit
	# full rain/snow under a clear sky until _apply_rates first runs.
	p.emitting = false
	p.amount_ratio = 0.0
	# Godot 4: GPUParticles3D has no `mesh` property; the particle mesh is the
	# single draw pass (draw_pass_1) and draw_passes must opt in.
	var mesh := _make_streak_mesh(streak_size, material)
	p.draw_pass_1 = mesh
	p.draw_passes = 1
	# World-space falling volume + an explicit AABB covering the whole fall:
	# the default bounding culls particles below the emitter's 9 m box.
	p.local_coords = false
	p.visibility_aabb = PARTICLE_AABB
	return p


## Particle quad: rain is a thin stretched billboard streak; snow a small
## round flake. The caller passes the size explicitly (no float-equality
## dispatch on lifetime).
func _make_streak_mesh(streak_size: Vector2, material: StandardMaterial3D) -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = streak_size
	quad.material = material
	return quad


## Unshaded ALPHA-blended material so particles read at game resolution on a
## bright scene (additive washed out: 2026-12 frame review) and never go black
## at night.
func _unshaded_material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_MIX
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat


func _make_rain_material() -> StandardMaterial3D:
	# polish-r2: alpha 0.40 (from 0.48) keeps the slanted streaks readable while
	# staying under the frame-check's overcast speck cap.
	return _unshaded_material(Color(0.78, 0.86, 1.0, 0.40))


func _make_snow_material() -> StandardMaterial3D:
	# Cool light grey, not pure white: a field of white flakes adds ~15% to the
	# frame mean and cancels the tint (2026-12-19 tuning); grey keeps the speck
	# contrast (local difference, not absolute brightness) and the tint drop.
	var mat := _unshaded_material(Color(0.72, 0.74, 0.8, 0.85))
	# Round flake, not a plain square: radial alpha with a solid core (a fully
	# soft flake blurs below the frame-check's speck threshold, 2026-12-19).
	# Built as a plain ImageTexture: a radial GradientTexture2D rendered as
	# rotating square ring outlines in the stream2_fog frame (2026-12-19).
	var img := Image.create(32, 32, false, Image.FORMAT_RGBA8)
	for y in 32:
		for x in 32:
			var d: float = Vector2(float(x) - 15.5, float(y) - 15.5).length() / 16.0
			img.set_pixel(x, y, Color(1.0, 1.0, 1.0, clampf((1.02 - d) / 0.12, 0.0, 1.0)))
	mat.albedo_texture = ImageTexture.create_from_image(img)
	return mat


## Rain: fast fall with a slight slant (wind + gravity), emitted through the
## falling volume box.
func _make_rain_process() -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = VOLUME * 0.5
	# Clearly slanted fall (wx-particle-size review): x 0.35 reads as diagonal
	# fine streaks where 0.12 stayed near-vertical on screen.
	m.direction = Vector3(0.35, -1.0, 0.0).normalized()
	# Tilt the streak quads along the fall vector (polish-1219): without
	# particle_flag_align_y the slanted direction still drew stiff vertical bars.
	m.particle_flag_align_y = true
	# polish-r2: BILLBOARD_PARTICLES draws the quad's length along the particle
	# angle, so align_y alone still left vertical bars. Bake in the slant from
	# the fall direction (+0.35, -1.0): atan2(0.35, 1.0) ~ 19.3 degrees.
	m.angle_min = -19.0
	m.angle_max = -19.0
	m.spread = 4.0
	m.initial_velocity_min = 9.0
	m.initial_velocity_max = 12.0
	m.gravity = Vector3(0.6, -4.0, 0.0)
	m.scale_min = 0.8
	m.scale_max = 1.1
	return m


## Snow: slow fall with sideways drift (turbulence + angular velocity).
func _make_snow_process() -> ParticleProcessMaterial:
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	# Tighter than the rain volume in x/z: a 5 s flake spends most of its life
	# away from the camera column, and only the in-view fraction is ever seen
	# (and counted by the frame check).
	m.emission_box_extents = Vector3(5.0, 4.5, 3.0)
	m.direction = Vector3(0.0, -1.0, 0.0)
	m.spread = 30.0
	m.initial_velocity_min = 0.4
	m.initial_velocity_max = 0.9
	m.gravity = Vector3(0.0, -0.35, 0.0)
	m.angular_velocity_min = -30.0
	m.angular_velocity_max = 30.0
	# Lateral drift: turbulence wanders the falling flakes off the fall line.
	m.turbulence_enabled = true
	m.turbulence_noise_strength = 0.8
	m.turbulence_noise_scale = 1.5
	m.turbulence_influence_min = 0.1
	m.turbulence_influence_max = 0.5
	m.scale_min = 0.7
	m.scale_max = 1.1
	return m


func _apply_rates(p: Dictionary) -> void:
	if _rain == null or _snow == null:
		return
	var rain_rate := float(p.get("rain_per_s", 0.0))
	var snow_rate := float(p.get("snow_per_s", 0.0))
	_rain.emitting = rain_rate > 0.0
	_rain.amount_ratio = clampf(rain_rate / _rain_design_per_s, 0.0, 1.0)
	_snow.emitting = snow_rate > 0.0
	_snow.amount_ratio = clampf(snow_rate / _snow_design_per_s, 0.0, 1.0)