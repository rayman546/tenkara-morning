class_name SceneLook
extends RefCounted

## The shared "look" of every area: WorldEnvironment, sun, camera DOF and the
## water materials. All numbers live in data/look.json so the picture can be
## restyled in data alone (see docs/archive/art/hd2d-look-target.md). Area scenes build
## their look through this class and keep the per-area colours (bank, foliage)
## in their own script.

const LOOK_PATH := "res://data/look.json"
const DAYLIGHT_PATH := "res://data/daylight.json"
const WATER_SHADER := preload("res://game/shaders/water.gdshader")
const GROUND_SHADER := preload("res://game/shaders/ground.gdshader")
const ROCK_SHADER := preload("res://game/shaders/rock.gdshader")
const VIGNETTE_SHADER := preload("res://game/shaders/vignette.gdshader")
const GOD_RAYS_SHADER := preload("res://game/shaders/fake_god_rays.gdshader")

var _look: Dictionary = {}
var env: Environment = null
var sun: DirectionalLight3D = null
## Water-surface ShaderMaterials of this area (area_base registers every
## material it builds with water_material()); apply_daylight drives their
## "daylight_mul" parameter from the clock so midnight water stays calm
## (polish-1219, docs/design/2026-12-19-polish-1219.md).
var water_mats: Array[ShaderMaterial] = []

## Per-area patch offset (metres) added to the ground shader's patch/dirt
## noise: derived deterministically from the area scene's file path, so the
## stream / pond / hub ground never shows the same patch layout (they spawn
## the angler at the same world coordinates). Set by build_environment before
## ground_material() is called; stays ZERO if no area has been built.
static var _patch_offset: Vector2 = Vector2.ZERO

## Per-area look overrides (an area json's "look" dictionary): replaces keys of
## data/look.json inside load_look() while that area is loaded. Empty when no
## area has set one (Game.load_area calls set_area_look on every area load).
static var _area_look: Dictionary = {}

## Parsed data/daylight.json keyframes, sorted by hour (lazy, cached).
static var _daylight_frames: Array = []

## Parsed data/daylight.json "sun_path" keyframes, sorted by hour (lazy,
## cached with _daylight_frames). Each entry: {hour, mode, elev, az} where
## mode is "abs" (absolute [elevation, azimuth]), "anchor" (the area's own
## sun_rotation_deg) or "mirror" (same elevation, azimuth mirrored about
## south). Empty when the file has no sun_path.
static var _sun_path_frames: Array = []
## data/daylight.json "pool_light" keyframes (r3 #B): sorted [{hour, value}],
## the 0..1 energy multiplier for the area pool lights. Empty when missing.
static var _pool_light_frames: Array = []
## data/daylight.json "window_glow" keyframes (shoji job):
## sorted [{hour, value}], the 0..1 interior window-glow multiplier. Empty
## when missing.
static var _window_glow_frames: Array = []
## data/daylight.json "lantern_glow" keyframes (lantern-glow job):
## sorted [{hour, value}], the 0..1 dusk-to-dawn multiplier for the area
## trail lanterns. Empty when missing.
static var _lantern_glow_frames: Array = []
## data/daylight.json "moon_glow" keyframes (water-rework 5.5):
## sorted [{hour, value}], the 0..1 moonlight multiplier. Empty when missing.
static var _moon_glow_frames: Array = []
## data/daylight.json "moon_direction": normalized world direction of the
## moon reflection, DECOUPLED from sun_path. ZERO when missing/unparseable
## (moon_direction() then returns its fallback).
static var _moon_direction: Vector3 = Vector3.ZERO

const MOON_DIRECTION_FALLBACK := Vector3(-0.35, 0.42, -0.84)


func _init() -> void:
	_look = load_look()


## Base sun/ambient colours the daylight tint multiplies into: set at build
## and by apply_season() (they already carry the area overrides), so a live
## hour change re-tints on top of the same palette the season set.
var _base_sun_color := Color.WHITE
var _base_amb_color := Color.WHITE
## The game hour the current sun/ambient values were blended for (-1 = no
## daylight blend applied yet; the plain season palette stands).
var _daylight_hour: float = -1.0
## The daylight-tinted values weather multiplies FROM (captured after every
## apply_daylight / season rebuild, and lazily on the first apply_weather), so
## re-applying weather every frame multiplies the base instead of accumulating
## (docs/design/2026-12-19-weather-visuals.md: "multiplies, never accumulates").
var _wx_sun_energy: float = 1.0
var _wx_sun_color := Color.WHITE
var _wx_amb_energy: float = 0.8
var _wx_amb_color := Color.WHITE
var _wx_fog_density: float = 0.004
var _wx_fog_color := Color.WHITE
var _wx_base_valid: bool = false


## Cached look.json "god_ray_intensity" scale (-1.0 = not loaded yet): god_ray_intensity()
## runs on EVERY daylight refresh (per frame while the clock moves), so the file
## read is cached instead of re-opening + re-parsing look.json every tick
## (local-mist-and-dapple-fix review). Reset by set_area_look so a per-area
## override of the key is still honoured once per area load.
static var _god_ray_scale_cache: float = -1.0


## Store the per-area look overrides (deep copy); every load_look() call then
## replaces the matching keys of data/look.json with them.
static func set_area_look(overrides: Dictionary) -> void:
	_area_look = overrides.duplicate(true)
	_god_ray_scale_cache = -1.0


## The area currently being built (AreaBase._ready calls this right after
## Game.load_area, before any material is built). The canopy-dapple gate below
## keys off it, so dapple only reaches the outdoor proof zones.
static var _current_area_id: String = ""

static func set_current_area(id: String) -> void:
	_current_area_id = id


## Canopy dapple strength for the current area: look.json "dapple_areas"
## lists the outdoor proof zones (they run 0.14-0.20 per the 2026-12-23
## research); every other area keeps 0.0 so non-proof surfaces stay clean.
static func _dapple(look: Dictionary, key: String) -> float:
	var areas: Variant = look.get("dapple_areas", [])
	if not (areas is Array) or not (areas as Array).has(_current_area_id):
		return 0.0
	return clampf(float(look.get(key, 0.0)), 0.0, 0.5)


## Parse data/look.json (with any area overrides applied); empty Dictionary
## when it is missing or malformed.
## AgX by default (the HD-2D target); other names still supported for tests.
static func load_look() -> Dictionary:
	var f := FileAccess.open(LOOK_PATH, FileAccess.READ)
	if f == null:
		push_error("SceneLook: cannot open " + LOOK_PATH)
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		var d: Dictionary = parsed as Dictionary
		for k in _area_look:
			d[k] = _area_look[k]
		return d
	push_error("SceneLook: %s did not parse to a JSON object" % LOOK_PATH)
	return {}


## Create the WorldEnvironment (named "WorldEnvironment") and DirectionalLight3D
## (named "Sun") under `parent` and keep them in vars env/sun. The seasonal
## colours come from `season`; the rest comes from data/look.json. `hour` (game
## hour, default < 0 = "no daylight blend") blends the data/daylight.json
## keyframes on top: night darkens and cools the sun/ambient, dawn warms them.
func build_environment(parent: Node, season: Dictionary, hour: float = -1.0) -> void:
	if parent == null:
		return
	_patch_offset = patch_offset_for_path(parent.get_scene_file_path())
	var sky_col: Color = _arr_color(season, "sky_color", [0.62, 0.78, 0.86])
	var amb_col: Color = season_amb_color(season)
	var fog_col: Color = season_fog_color(season)
	var sun_col: Color = season_sun_color(season)

	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = sky_col
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = amb_col
	env.ambient_light_energy = float(_look.get("ambient_energy", 0.8))
	env.tonemap_mode = _tonemap_mode(str(_look.get("tonemap", "agx")))
	env.glow_enabled = true
	env.glow_intensity = float(_look.get("glow_intensity", 0.5))
	env.glow_bloom = float(_look.get("glow_bloom", 0.1))
	# HDR luminance a pixel must reach before the glow/bloom pass picks it up:
	# high values keep the bloom on the water glints only, so lit character
	# sprites do not bloom into white haloes (look job, 2026-12-11). NOTE:
	# the 4.7.2 renderer here ignores this at runtime (measured: identical
	# frames at 1.0/2.0/8.0/50.0), so the halo fix rides on glow_bloom and
	# sprite_light_scale instead. Kept at the engine default, neutral.
	env.glow_hdr_threshold = float(_look.get("glow_hdr_threshold", 1.0))
	env.fog_enabled = true
	env.fog_light_color = fog_col
	env.fog_density = float(season.get("fog_density", 0.004))
	# Volumetric fog starts OFF: it is only needed for FogVolume (WaterMist /
	# fog pockets) to render at all (docs/archive/art/hd2d-look-target.md
	# trait 4), so build_mist() / build_fog_pocket() enable it when they
	# actually place a volume (local-mist-and-dapple-fix review). The density
	# is FORCED to 0.0 here anyway (2026-12-23 HD-2D atmosphere research):
	# uniform haze washes out the sunlit scenes, and per-area look overrides
	# must not be able to reintroduce it. Every visible fog comes from
	# localized FogVolume nodes with their own materials.
	env.volumetric_fog_enabled = false
	env.volumetric_fog_density = 0.0
	env.volumetric_fog_albedo = _arr_color(_look, "volumetric_fog_albedo", [0.85, 0.88, 0.92])
	env.volumetric_fog_emission_energy = float(_look.get("volumetric_fog_emission_energy", 0.0))

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = env
	parent.add_child(we)

	sun = DirectionalLight3D.new()
	sun.name = "Sun"
	sun.light_color = sun_col
	sun.light_energy = float(_look.get("sun_energy", 2.0))
	sun.shadow_enabled = true
	sun.rotation_degrees = _rotation_deg()
	parent.add_child(sun)

	build_vignette(parent)

	# Day/night blend on top of the season palette (skipped when no hour given).
	_base_sun_color = sun_col
	_base_amb_color = amb_col
	if hour >= 0.0:
		apply_daylight(hour)
	_capture_weather_base()
	_capture_fog_base()


## Interior environment: a WorldEnvironment with a flat background colour and
## ambient light only (data "bg_color", "ambient_color", "ambient_energy") —
## no sky, fog, weather or outdoor sun (the room's own lights do the job).
func build_interior_environment(parent: Node, data: Dictionary) -> void:
	if parent == null:
		return
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _arr_color(data, "bg_color", [0.09, 0.08, 0.07])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _arr_color(data, "ambient_color", [0.85, 0.78, 0.68])
	env.ambient_light_energy = float(data.get("ambient_energy", 0.55))

	var we := WorldEnvironment.new()
	we.name = "InteriorEnvironment"
	we.environment = env
	parent.add_child(we)

	sun = null


## Low dawn mist lying on the water (docs/archive/art/hd2d-look-target.md trait 4): one
## FogVolume named "WaterMist" with a FogMaterial, spanning the water box
## (plus look.mist_margin_m so the hard box edge hides under the banks) and
## reaching look.mist_height_m above the water surface. All tunables come from
## data/look.json: mist_density, mist_height_m, mist_color, mist_margin_m,
## mist_below_m (how far the volume dips under the surface), mist_emission_energy
## (soft self-glow so the mist reads against dark dawn water), mist_edge_fade
## and mist_height_falloff (the FogMaterial's built-in soft edges).
func build_mist(parent: Node, water_center: Vector3, water_size: Vector3) -> FogVolume:
	if parent == null:
		return null
	var margin: float = float(_look.get("mist_margin_m", 2.0))
	var below: float = float(_look.get("mist_below_m", 0.5))
	var height: float = float(_look.get("mist_height_m", 0.45))
	var surface_y: float = water_center.y + water_size.y * 0.5
	var size_y: float = height + below
	var fv := FogVolume.new()
	fv.name = "WaterMist"
	# size is the FULL extent; centre it so the top sits exactly
	# surface + mist_height_m.
	fv.size = Vector3(water_size.x + margin * 2.0, size_y, water_size.z + margin * 2.0)
	fv.position = Vector3(water_center.x, surface_y + height - size_y * 0.5, water_center.z)
	var mat := FogMaterial.new()
	# Fallback matches the tuned value in data/look.json so a missing key
	# cannot silently flip the mist to a different colour.
	var mist_col: Color = _arr_color(_look, "mist_color", [0.9, 0.87, 0.82])
	mat.albedo = mist_col
	mat.density = float(_look.get("mist_density", 0.05))
	# FogMaterial has no emission energy: fold it into the emission colour.
	mat.emission = mist_col * float(_look.get("mist_emission_energy", 0.0))
	# Built-in softness: the box edges and the top of the slab fade out.
	mat.edge_fade = float(_look.get("mist_edge_fade", 0.6))
	mat.height_falloff = float(_look.get("mist_height_falloff", 0.8))
	fv.material = mat
	parent.add_child(fv)
	# A FogVolume was actually placed: volumetric fog must be on for it to
	# render (build_environment starts it false so volume-less scenes pay
	# nothing for the pass).
	if env != null:
		env.volumetric_fog_enabled = true
	return fv


## Localized fog pocket (2026-12-23 HD-2D atmosphere research): one FogVolume
## with a gentle FogMaterial over a focal pocket (cascade plunge pool, reed
## pocket). Global volumetric fog stays at density 0.0; these pockets (plus
## WaterMist) are the only visible fog. Soft edge_fade + height_falloff hide
## the volume borders, and the low density (~0.05, look.json fog_pocket_*)
## keeps the night lanterns from banding. `center` is the water-surface
## centre, `size` the FULL extent (it may dip below the surface).
func build_fog_pocket(parent: Node, pocket_name: String, center: Vector3, size: Vector3) -> FogVolume:
	if parent == null:
		return null
	var fv := FogVolume.new()
	fv.name = pocket_name
	fv.position = center
	fv.size = size
	var mat := FogMaterial.new()
	mat.albedo = _arr_color(_look, "fog_pocket_color", [0.85, 0.88, 0.92])
	mat.density = float(_look.get("fog_pocket_density", 0.05))
	# FogMaterial has no emission energy: fold it into the emission colour.
	mat.emission = mat.albedo * float(_look.get("fog_pocket_emission_energy", 0.0))
	mat.edge_fade = float(_look.get("fog_pocket_edge_fade", 0.6))
	mat.height_falloff = float(_look.get("fog_pocket_height_falloff", 0.8))
	fv.material = mat
	parent.add_child(fv)
	# A FogVolume was actually placed: volumetric fog must be on for it to
	# render (build_environment starts it false so volume-less scenes pay
	# nothing for the pass).
	if env != null:
		env.volumetric_fog_enabled = true
	return fv


## The canopy god-ray fan material (game/shaders/fake_god_rays.gdshader,
## 2026-12-23 HD-2D atmosphere research): additive, zero-texture. area_base
## drives "intensity" from god_ray_intensity(hour) on every daylight refresh,
## so the fans read exactly 0.0 through the night. Warm pale ivory from
## look.json god_ray_color (default keeps R-B <= 42/255).
static func god_ray_material() -> ShaderMaterial:
	var look := load_look()
	var sm := ShaderMaterial.new()
	sm.shader = GOD_RAYS_SHADER
	sm.set_shader_parameter("ray_color", _arr_color(look, "god_ray_color", [1.0, 0.94, 0.84]))
	sm.set_shader_parameter("intensity", 0.0)
	return sm


## The god-ray fan intensity at `hour` (2026-12-23 HD-2D atmosphere
## research), coupled to SceneLook daylight: exactly 0.0 through the night
## window 19:30-05:00 INCLUSIVE of both endpoints (19:30 and 05:00 read 0.0,
## including 00:00), otherwise the daylight sun energy ramped off its night
## floor (0.12) up to full daylight (1.0), scaled by look.json
## "god_ray_intensity" (default 0.55). At 08:00 the fans run at full scale
## in warm pale ivory (the shader's ray_color, R-B <= 42/255).
static func god_ray_intensity(hour: float) -> float:
	var h := fposmod(hour, 24.0)
	if h >= 19.5 or h <= 5.0:
		return 0.0
	var d := daylight_blend(hour)
	var sun_energy := float(d.get("sun_energy", 0.0))
	var t := clampf((sun_energy - 0.12) / 0.88, 0.0, 1.0)
	# Cached scale: this runs every daylight refresh, so look.json is read at
	# most once per area load (set_area_look resets the cache), never per frame.
	if _god_ray_scale_cache < 0.0:
		_god_ray_scale_cache = clampf(float(load_look().get("god_ray_intensity", 0.55)), 0.0, 1.0)
	return t * _god_ray_scale_cache


## Full-screen vignette (CanvasLayer + ColorRect "Vignette" with
## game/shaders/vignette.gdshader). Drawn on canvas layer 0, below the HUD
## (the HUD CanvasLayers use the default layer 1), ignores the mouse; the
## strength/softness numbers come from data/look.json and the aspect from
## the viewport so the falloff is circular in screen space.
func build_vignette(parent: Node) -> void:
	if parent == null:
		return
	var layer := CanvasLayer.new()
	layer.name = "VignetteLayer"
	layer.layer = 0
	var rect := ColorRect.new()
	rect.name = "Vignette"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = VIGNETTE_SHADER
	mat.set_shader_parameter("strength", float(_look.get("vignette_strength", 0.8)))
	mat.set_shader_parameter("softness", float(_look.get("vignette_softness", 0.45)))
	var vp := parent.get_viewport()
	var vs: Vector2 = vp.get_visible_rect().size if vp != null else Vector2.ZERO
	if vs.x > 0.0 and vs.y > 0.0:
		mat.set_shader_parameter("aspect", vs.x / vs.y)
	rect.material = mat
	layer.add_child(rect)
	parent.add_child(layer)


## The camera DOF attributes, from data/look.json. The two edge distances
## (`dof_near_distance` / `dof_far_distance`) seed the attributes here and
## stay live afterwards as the floors/ceilings area_base clamps the moving
## band edges to (see AreaBase._apply_dof_band).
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


## The active DOF focus band design: "split" (band from just in front of the
## nearer subject to just behind the fly) or "offset" (one even zone slid
## from the fly toward the camera). Game meta can switch this live; area_base
## reads it fresh every update.
func dof_focus_mode() -> String:
	return str(_look.get("dof_focus_mode", "split"))


## "split" mode: sharp zone runs from min(subject, fly) - dof_band_near_m to
## fly + dof_band_far_m (metres from the camera).
func dof_band_near_m() -> float:
	return float(_look.get("dof_band_near_m", 1.0))


func dof_band_far_m() -> float:
	return float(_look.get("dof_band_far_m", 1.5))


## "offset" mode: the centre of one even sharp zone is slid
## dof_focus_offset_m from the fly toward the camera; the zone is
## dof_focus_band_m metres either side of that centre.
func dof_focus_offset_m() -> float:
	return float(_look.get("dof_focus_offset_m", 2.0))


func dof_focus_band_m() -> float:
	return float(_look.get("dof_focus_band_m", 3.0))


## Metres of sharp water ahead while the angler is idle (Fishing state IDLE):
## the far edge = camera distance to the angler + this, in both modes, so the
## pond or stream ahead stays readable when not actively fishing.
func dof_idle_band_far_m() -> float:
	return float(_look.get("dof_idle_band_far_m", 8.0))


## Lower floor (metres) for the near blur edge: the near edge may never sit
## closer to the camera than this, however short the focus distance is.
func dof_near_edge_floor() -> float:
	return float(_look.get("dof_near_distance", 0.5))


## Upper ceiling (metres) for the far blur edge: the far edge may never sit
## farther than this, however long the focus distance is.
func dof_far_edge_ceiling() -> float:
	return float(_look.get("dof_far_distance", 60.0))


## Metres the Foreground strip rides in front of the camera
## (look.json `foreground_depth_m`): close enough that the near DOF band
## melts it (foreground-props job), far enough that it stays inside the
## bottom of the frame instead of clipping the lens. The rest of the
## foreground_* keys (foreground_leaf_darken, foreground_z_jitter_m) are
## read from the raw look.json dict by ForegroundProps.build().
func foreground_depth_m() -> float:
	return float(_look.get("foreground_depth_m", 6.4))


## Seconds the camera focus distance needs to glide onto a new target before
## it settles; keeps the sharp band from popping when the fly or camera moves.
func dof_focus_smooth_s() -> float:
	return float(_look.get("dof_focus_smooth_s", 0.25))


## Multiplier for how much light character sprites take (data/look.json key
## `sprite_light_scale`, default 1.0). The tone pass raised sun_energy to 6.2,
## which overexposes the shaded pixel-art sprites (character_sprite.gd applies
## it as a modulate so hats/vests/trousers stay their painted colours).
static func sprite_light_scale() -> float:
	return clampf(float(load_look().get("sprite_light_scale", 1.0)), 0.0, 1.0)


## Per-area overrides (a diorama at dawn): when the area's look (set via
## set_area_look, applied inside load_look) carries "sun_color",
## "ambient_color" or "fog_color" they replace the season's values; when
## absent the season value is used unchanged. Consulted at call time so an
## instance built before set_area_look() still picks the overrides up.
func season_sun_color(season: Dictionary) -> Color:
	return _override_color("sun_color", season, [1.0, 0.92, 0.78])

func season_amb_color(season: Dictionary) -> Color:
	return _override_color("ambient_color", season, [0.72, 0.78, 0.90])

func season_fog_color(season: Dictionary) -> Color:
	return _override_color("fog_color", season, [0.75, 0.85, 0.90])

## One override-aware colour lookup: the area override (live _area_look or a
## key already in _look) wins over the season value; the season value wins
## over the built-in fallback.
func _override_color(key: String, season: Dictionary, fallback: Array) -> Color:
	if _area_look.has(key):
		return _arr_color(_area_look, key, fallback)
	if _look.has(key):
		return _arr_color(_look, key, fallback)
	return _arr_color(season, key, fallback)


## The environment/sun colour part of the season palette (bank and foliage
## colours stay in the area script).
func apply_season(season: Dictionary) -> void:
	if env != null:
		env.background_color = _arr_color(season, "sky_color", [0.62, 0.78, 0.86])
		env.ambient_light_color = season_amb_color(season)
		env.fog_light_color = season_fog_color(season)
		env.fog_density = float(season.get("fog_density", 0.004))
	if sun != null:
		sun.light_color = season_sun_color(season)
	_base_sun_color = season_sun_color(season)
	_base_amb_color = season_amb_color(season)
	# Re-blend the live daylight tint on top of the new season palette.
	if _daylight_hour >= 0.0:
		apply_daylight(_daylight_hour)
	_capture_weather_base()
	_capture_fog_base()


## Parse data/daylight.json once into hour-sorted keyframes: each entry
## {hour, sun_color, sun_energy, amb_color, amb_energy}. Empty when the file
## is missing or malformed (the season palette then stands unblended).
static func _load_daylight_frames() -> Array:
	if not _daylight_frames.is_empty():
		return _daylight_frames
	var f := FileAccess.open(DAYLIGHT_PATH, FileAccess.READ)
	if f == null:
		return []
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not (parsed is Dictionary):
		return []
	var src: Dictionary = parsed
	var kf: Variant = parsed.get("keyframes", null)
	if kf is Dictionary:
		src = kf
	var out: Array = []
	for k in src.keys():
		var ks := str(k)
		if not ks.is_valid_float() or not (src[k] is Dictionary):
			continue
		var frame: Dictionary = src[k]
		var sunv: Variant = frame.get("sun", null)
		var ambv: Variant = frame.get("ambient", null)
		if not (sunv is Dictionary) or not (ambv is Dictionary):
			continue
		out.append({
			"hour": ks.to_float(),
			"sun_color": _key_color(sunv),
			"sun_energy": float(sunv.get("energy", 1.0)),
			"amb_color": _key_color(ambv),
			"amb_energy": float(ambv.get("energy", 1.0)),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["hour"]) < float(b["hour"]))
	_daylight_frames = out
	_sun_path_frames = _parse_sun_path(parsed)
	_pool_light_frames = _parse_pool_light(parsed, "pool_light")
	_window_glow_frames = _parse_pool_light(parsed, "window_glow")
	_lantern_glow_frames = _parse_pool_light(parsed, "lantern_glow")
	_moon_glow_frames = _parse_pool_light(parsed, "moon_glow")
	_moon_direction = _parse_moon_direction(parsed)
	return out


## Parse an hour -> 0..1 keyframe block ("pool_light": docs/design/
## 2026-12-17-playtest-r3.md B; "window_glow": docs/design/2026-12-18-shoji-
## night.md; "lantern_glow": lantern-glow job). {hour: 0..1} multiplier.
## Sorted by hour; junk entries skipped, so an empty Array when the file has
## no key.
static func _parse_pool_light(parsed: Dictionary, key: String) -> Array:
	var pl: Variant = parsed.get(key, null)
	if not (pl is Dictionary):
		return []
	var src: Dictionary = pl
	var out: Array = []
	for k in src.keys():
		var ks := str(k)
		if not ks.is_valid_float():
			continue
		var v: Variant = src[k]
		if v is float or v is int:
			out.append({"hour": ks.to_float(), "value": float(v)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["hour"]) < float(b["hour"]))
	return out


## The pool-light multiplier at `hour`: the two keyframes bracketing the hour
## (wrapping at 24) linearly interpolated — the same scheme as daylight_blend.
## Fallback 1.0 when data/daylight.json has no "pool_light" key (pools keep
## their data energy, pre-r3 behaviour).
static func pool_light_at(hour: float) -> float:
	if _pool_light_frames.is_empty():
		_load_daylight_frames()
	if _pool_light_frames.is_empty():
		return 1.0
	var frames := _pool_light_frames
	var h := fposmod(hour, 24.0)
	var a: Dictionary = frames[frames.size() - 1]
	var b: Dictionary = frames[0]
	for i in frames.size():
		if float(frames[i]["hour"]) <= h:
			a = frames[i]
			b = frames[(i + 1) % frames.size()]
	var ha := float(a["hour"])
	var hb := float(b["hour"])
	if hb <= ha:
		hb += 24.0
		if h < ha:
			h += 24.0
	var t := clampf((h - ha) / maxf(0.0001, hb - ha), 0.0, 1.0)
	return lerpf(float(a["value"]), float(b["value"]), t)


## The window-glow multiplier at `hour`: the same loader and blend scheme as
## pool_light_at over the data/daylight.json "window_glow" keyframes (shoji
## job). Fallback 1.0 when data/daylight.json has no "window_glow" key (the
## interiors keep their data energies, pre-shoji behaviour).
static func window_glow_at(hour: float) -> float:
	if _window_glow_frames.is_empty():
		_load_daylight_frames()
	if _window_glow_frames.is_empty():
		return 1.0
	var frames := _window_glow_frames
	var h := fposmod(hour, 24.0)
	var a: Dictionary = frames[frames.size() - 1]
	var b: Dictionary = frames[0]
	for i in frames.size():
		if float(frames[i]["hour"]) <= h:
			a = frames[i]
			b = frames[(i + 1) % frames.size()]
	var ha := float(a["hour"])
	var hb := float(b["hour"])
	if hb <= ha:
		hb += 24.0
		if h < ha:
			h += 24.0
	var t := clampf((h - ha) / maxf(0.0001, hb - ha), 0.0, 1.0)
	return lerpf(float(a["value"]), float(b["value"]), t)


## The lantern-glow multiplier at `hour`: the same loader and blend scheme as
## pool_light_at over the data/daylight.json "lantern_glow" keyframes
## (lantern-glow job): 0 through the day, ramping up at dusk, 1 through the
## night, ramping down at dawn. Fallback 1.0 when data/daylight.json has no
## "lantern_glow" key (the lanterns keep their data energies).
static func lantern_glow_at(hour: float) -> float:
	if _lantern_glow_frames.is_empty():
		_load_daylight_frames()
	if _lantern_glow_frames.is_empty():
		return 1.0
	var frames := _lantern_glow_frames
	var h := fposmod(hour, 24.0)
	var a: Dictionary = frames[frames.size() - 1]
	var b: Dictionary = frames[0]
	for i in frames.size():
		if float(frames[i]["hour"]) <= h:
			a = frames[i]
			b = frames[(i + 1) % frames.size()]
	var ha := float(a["hour"])
	var hb := float(b["hour"])
	if hb <= ha:
		hb += 24.0
		if h < ha:
			h += 24.0
	var t := clampf((h - ha) / maxf(0.0001, hb - ha), 0.0, 1.0)
	return lerpf(float(a["value"]), float(b["value"]), t)


## The moonlight multiplier at `hour`: the same loader and blend scheme as
## lantern_glow_at over the data/daylight.json "moon_glow" keyframes
## (docs/design/2026-12-23-water-rework-design.md 5.5): 0 through the day,
## ramping up 18.5 -> 19.5, 1 through the night 19.5 - 05.0, ramping down to
## 0 by 06.0. Fallback 0.0 when data/daylight.json has no "moon_glow" key
## (no moonlight, the water keeps its pre-water-rework look).
static func moon_glow_at(hour: float) -> float:
	if _moon_glow_frames.is_empty():
		_load_daylight_frames()
	if _moon_glow_frames.is_empty():
		return 0.0
	var frames := _moon_glow_frames
	var h := fposmod(hour, 24.0)
	var a: Dictionary = frames[frames.size() - 1]
	var b: Dictionary = frames[0]
	for i in frames.size():
		if float(frames[i]["hour"]) <= h:
			a = frames[i]
			b = frames[(i + 1) % frames.size()]
	var ha := float(a["hour"])
	var hb := float(b["hour"])
	if hb <= ha:
		hb += 24.0
		if h < ha:
			h += 24.0
	var t := clampf((h - ha) / maxf(0.0001, hb - ha), 0.0, 1.0)
	return lerpf(float(a["value"]), float(b["value"]), t)


## The fixed moon direction (normalized world vector) from
## data/daylight.json "moon_direction". DECOUPLED from sun_path
## (docs/design/2026-12-23-water-rework-design.md 5.5): never derive it from
## the sun. Fallback (-0.35, 0.42, -0.84).normalized() when missing.
static func moon_direction() -> Vector3:
	if _moon_direction == Vector3.ZERO:
		_load_daylight_frames()
	if _moon_direction == Vector3.ZERO:
		return MOON_DIRECTION_FALLBACK.normalized()
	return _moon_direction.normalized()


## Parse data/daylight.json "moon_direction": a 3-number array -> normalized
## Vector3, or Vector3.ZERO when missing/malformed (callers fall back).
static func _parse_moon_direction(parsed: Dictionary) -> Vector3:
	var md: Variant = parsed.get("moon_direction", null)
	if not (md is Array) or (md as Array).size() != 3:
		return Vector3.ZERO
	var arr := md as Array
	for c in arr:
		if not (c is float or c is int):
			return Vector3.ZERO
	var v := Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	if not v.is_finite() or v.length_squared() <= 0.0:
		return Vector3.ZERO
	return v.normalized()


## Parse the "sun_path" keyframes (docs/design/2026-12-16-sun-path.md): {hour:
## [elevation, azimuth]} or {hour: "anchor" | "anchor_mirror"}. Sorted by
## hour; junk entries skipped, so an empty Array when the file has no path.
static func _parse_sun_path(parsed: Dictionary) -> Array:
	var sp: Variant = parsed.get("sun_path", null)
	if not (sp is Dictionary):
		return []
	var src: Dictionary = sp
	var out: Array = []
	for k in src.keys():
		var ks := str(k)
		if not ks.is_valid_float():
			continue
		var v: Variant = src[k]
		var hour := ks.to_float()
		if v is String:
			var mode := str(v)
			if mode == "anchor":
				out.append({"hour": hour, "mode": "anchor", "elev": 0.0, "az": 0.0})
			elif mode == "anchor_mirror":
				out.append({"hour": hour, "mode": "mirror", "elev": 0.0, "az": 0.0})
		elif v is Array and (v as Array).size() >= 2:
			var a: Array = v
			out.append({"hour": hour, "mode": "abs", "elev": float(a[0]), "az": float(a[1])})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["hour"]) < float(b["hour"]))
	return out


## The sun's [elevation, azimuth] at `hour` (compass degrees clockwise from
## north), linearly interpolated between the data/daylight.json sun_path
## keyframes (wrapping midnight; azimuth interpolates the short way round).
## The "anchor" keyframe resolves to the given anchor rotation (x = -elevation,
## y = 180 - azimuth), "anchor_mirror" to the same elevation with azimuth
## mirrored about south (360 - az). Fallback with no path: the anchor itself.
static func sun_angles_at(hour: float, anchor_rot_deg: Vector3) -> Vector2:
	var a_el := -anchor_rot_deg.x
	var a_az := fposmod(180.0 - anchor_rot_deg.y, 360.0)
	var frames := _sun_path_frames
	if frames.is_empty():
		_load_daylight_frames()
		frames = _sun_path_frames
	if frames.is_empty():
		return Vector2(a_el, a_az)
	var h := fposmod(hour, 24.0)
	var ai: Dictionary = frames[frames.size() - 1]
	var bi: Dictionary = frames[0]
	for i in frames.size():
		if float(frames[i]["hour"]) <= h:
			ai = frames[i]
			bi = frames[(i + 1) % frames.size()]
	var ha := float(ai["hour"])
	var hb := float(bi["hour"])
	if hb <= ha:
		hb += 24.0
		if h < ha:
			h += 24.0
	var t := clampf((h - ha) / maxf(0.0001, hb - ha), 0.0, 1.0)
	var va := _resolve_sun_frame(ai, a_el, a_az)
	var vb := _resolve_sun_frame(bi, a_el, a_az)
	var el := lerpf(float(va.x), float(vb.x), t)
	# Azimuth the short way round 360.
	var daz := fposmod(float(vb.y) - float(va.y) + 540.0, 360.0) - 180.0
	var az := fposmod(float(va.y) + daz * t, 360.0)
	return Vector2(el, az)


## Resolve one sun_path frame to [elevation, azimuth] for the given anchor.
static func _resolve_sun_frame(frame: Dictionary, a_el: float, a_az: float) -> Vector2:
	match str(frame["mode"]):
		"anchor":
			return Vector2(a_el, a_az)
		"mirror":
			return Vector2(a_el, fposmod(360.0 - a_az, 360.0))
	return Vector2(float(frame["elev"]), float(frame["az"]))


## The DirectionalLight3D rotation for [elevation, azimuth]: x = -elevation,
## y = 180 - azimuth, z = 0 (Godot YXZ, light shines along local -Z; see
## docs/design/2026-12-16-sun-path.md).
static func sun_rotation_at(hour: float, anchor_rot_deg: Vector3) -> Vector3:
	var a := sun_angles_at(hour, anchor_rot_deg)
	return Vector3(-a.x, 180.0 - a.y, 0.0)


## One keyframe colour (a 3-float array under "color"; WHITE on junk).
static func _key_color(frame: Dictionary) -> Color:
	var a: Variant = frame.get("color", null)
	if a is Array and (a as Array).size() >= 3:
		var arr: Array = a
		return Color(float(arr[0]), float(arr[1]), float(arr[2]))
	return Color.WHITE


## The daylight blend at `hour`: the two keyframes bracketing the hour (the
## list wraps at 24) linearly interpolated — colours and energies alike. Empty
## Dictionary when data/daylight.json is missing.
static func daylight_blend(hour: float) -> Dictionary:
	var frames := _load_daylight_frames()
	if frames.is_empty():
		return {}
	var h := fposmod(hour, 24.0)
	var a: Dictionary = frames[frames.size() - 1]
	var b: Dictionary = frames[0]
	for i in frames.size():
		if float(frames[i]["hour"]) <= h:
			a = frames[i]
			b = frames[(i + 1) % frames.size()]
	var ha := float(a["hour"])
	var hb := float(b["hour"])
	if hb <= ha:
		hb += 24.0
		if h < ha:
			h += 24.0
	var t := clampf((h - ha) / maxf(0.0001, hb - ha), 0.0, 1.0)
	return {
		"sun_color": (a["sun_color"] as Color).lerp(b["sun_color"], t),
		"sun_energy": lerpf(float(a["sun_energy"]), float(b["sun_energy"]), t),
		"ambient_color": (a["amb_color"] as Color).lerp(b["amb_color"], t),
		"ambient_energy": lerpf(float(a["amb_energy"]), float(b["amb_energy"]), t),
	}


## The water-shader emission multiplier at `hour` (polish-1219): the daylight
## keyframe sun_energy clamped into a gentle window, so midnight (sun_energy
## <= 0.2) keeps a faint moonlit shimmer (clamped to >= 0.08) while midday
## glitter stays crisp (>= 0.9).
static func water_daylight_mul(hour: float) -> float:
	var d := daylight_blend(hour)
	return clampf(float(d.get("sun_energy", 1.0)), 0.08, 1.0)


## Blend the data/daylight.json keyframes at `hour` on top of the current
## season/override palette: the sun and ambient colours are tinted (multiplied
## into the base) and their energies scaled by the keyframe multipliers. No-op
## without an environment and sun (interiors keep their flat environment); the
## sky, fog and season colours themselves stay untouched.
func apply_daylight(hour: float) -> void:
	# Water emission follows the clock before the interior early-return:
	# midnight dims the sky reflection/glitter to a faint moonlit shimmer.
	if not water_mats.is_empty():
		var wmul := water_daylight_mul(hour)
		# Moon is DECOUPLED from daylight_mul (water-rework 5.5): moon_glow
		# follows its own daylight.json curve and moon_direction is the fixed
		# world direction, so midnight water keeps a clean moon reflection
		# even when daylight_mul sits at its ~0.08 floor.
		var mg := moon_glow_at(hour)
		var mdir := moon_direction()
		for wm in water_mats:
			if wm != null:
				wm.set_shader_parameter("daylight_mul", wmul)
				wm.set_shader_parameter("moon_glow", mg)
				wm.set_shader_parameter("moon_direction", mdir)
	if env == null or sun == null:
		return
	var d := daylight_blend(hour)
	_daylight_hour = hour
	if not d.is_empty():
		# The sun tracks the clock too (sun_path keyframes); the anchor is the
		# area's own sun_rotation_deg (look.json or override), the same one the
		# build-time fixed rotation uses.
		sun.rotation_degrees = sun_rotation_at(hour, _rotation_deg())
		sun.light_color = _base_sun_color * (d["sun_color"] as Color)
		sun.light_energy = float(_look.get("sun_energy", 2.0)) * float(d["sun_energy"])
		env.ambient_light_color = _base_amb_color * (d["ambient_color"] as Color)
		# Base ambient energy: look "ambient_energy", or — when the look carries
		# the optional per-area key "ambient_energy_night" — lerpf toward the
		# night value with moon_glow_at(hour) (0 by day, 1 at night, ramps at
		# dusk and dawn), so an area can lift its day ambient without lifting
		# its night (heron-shade-fix). No default: absent key = unchanged.
		var base_amb := float(_look.get("ambient_energy", 0.8))
		if _look.has("ambient_energy_night"):
			base_amb = lerpf(base_amb, float(_look.get("ambient_energy_night")), moon_glow_at(hour))
		env.ambient_light_energy = base_amb * float(d["ambient_energy"])
	_capture_weather_base()


## Weather tint applied AFTER apply_daylight (docs/design/2026-12-19-weather-
## visuals.md, data/weather_fx.json): multiplies the already daylight-tinted
## sun energy/colour, the ambient energy/colour and the fog density/colour by
## the params. No-op without env/sun (interiors). Because apply_daylight
## re-runs every frame and rebuilds from base values, area_base re-applies the
## weather right after it every frame; the captured base values make that a
## multiply, never an accumulation (clear params restore the exact daylight
## values however many times it runs).
func apply_weather(p: Dictionary) -> void:
	if env == null or sun == null:
		return
	if not _wx_base_valid:
		_capture_weather_base()
	sun.light_energy = _wx_sun_energy * float(p.get("sun_mul", 1.0))
	sun.light_color = _wx_sun_color * _param_color(p, "sun_tint")
	env.ambient_light_energy = _wx_amb_energy * float(p.get("ambient_mul", 1.0))
	env.ambient_light_color = _wx_amb_color * _param_color(p, "ambient_tint")
	env.fog_density = _wx_fog_density * float(p.get("fog_density_mul", 1.0))
	env.fog_light_color = _wx_fog_color * _param_color(p, "fog_tint")


## Capture the current (daylight-tinted) sun/ambient values as the base the
## next apply_weather multiplies. Safe to re-run every frame: apply_daylight
## rebuilds these from the base palette each time. The FOG base is NOT captured
## here (apply_daylight does not rebuild fog; capturing the weather-tinted fog
## would make the next apply multiply an already-multiplied fog): only the
## places that rebuild the fog (build_environment / apply_season) call
## _capture_fog_base().
func _capture_weather_base() -> void:
	if sun == null:
		_wx_base_valid = false
		return
	_wx_sun_energy = sun.light_energy
	_wx_sun_color = sun.light_color
	_wx_base_valid = true
	if env != null:
		_wx_amb_energy = env.ambient_light_energy
		_wx_amb_color = env.ambient_light_color


## Capture the daylight fog density/colour as the weather base — only from
## build_environment and apply_season, the two places that rebuild the fog.
func _capture_fog_base() -> void:
	if env == null:
		return
	_wx_fog_density = env.fog_density
	_wx_fog_color = env.fog_light_color


## One weather-params colour (3-number array); WHITE when missing.
static func _param_color(p: Dictionary, key: String) -> Color:
	return _arr_color(p, key, [1.0, 1.0, 1.0])


## Water material for kind "stream" or "pond": a real spatial shader
## (res://game/shaders/water.gdshader) with every tunable from data/look.json.
## `color` (the area's water colour) tints the shallow end; the pond gets
## flow_speed 0 so its surface stays still; the glitter highlight is aimed at
## the same sun the scene's DirectionalLight3D uses (sun_rotation_deg).
static func water_material(color: Color, kind: String) -> ShaderMaterial:
	var look := load_look()
	var sm := ShaderMaterial.new()
	sm.shader = WATER_SHADER
	var deep: Color = _arr_color(look, "water_deep_color", [0.018, 0.075, 0.095])
	var shallow: Color = _arr_color(look, "water_shallow_color", [0.05, 0.21, 0.23])
	sm.set_shader_parameter("deep_color", deep)
	sm.set_shader_parameter("shallow_color", shallow.lerp(color, 0.2))
	sm.set_shader_parameter("sky_color", _arr_color(look, "water_sky_color", [0.62, 0.78, 0.86]))
	sm.set_shader_parameter("sun_color", _arr_color(look, "water_sun_color", [1.0, 0.92, 0.78]))
	sm.set_shader_parameter("sun_direction", _sun_direction(look))
	sm.set_shader_parameter("glitter_strength", float(look.get("water_glitter_strength", 1.2)))
	sm.set_shader_parameter("glitter_scale", float(look.get("water_glitter_scale", 42.0)))
	sm.set_shader_parameter("glitter_threshold", float(look.get("water_glitter_threshold", 0.982)))
	sm.set_shader_parameter("glitter_bands", float(look.get("water_glitter_bands", 0.8)))
	sm.set_shader_parameter("glitter_aspect", float(look.get("water_glitter_aspect", 2.5)))
	sm.set_shader_parameter("shimmer_speed", float(look.get("water_shimmer_speed", 2.2)))
	sm.set_shader_parameter("sun_glint_exponent", float(look.get("water_sun_glint_exponent", 8.0)))
	sm.set_shader_parameter("specular_amount", float(look.get("water_specular", 0.5)))
	sm.set_shader_parameter("reflect_strength", float(look.get("water_reflect_strength", 0.35)))
	sm.set_shader_parameter("fresnel_power", float(look.get("water_fresnel_power", 4.0)))
	sm.set_shader_parameter("pattern_blend", float(look.get("water_pattern_blend", 0.16)))
	sm.set_shader_parameter("pond_darken", float(look.get("water_pond_darken", 0.55)))
	sm.set_shader_parameter("pond_reflect_scale", float(look.get("water_pond_reflect_scale", 0.5)))
	sm.set_shader_parameter("sun_band_strength", float(look.get("water_sun_band_strength", 0.0)))
	sm.set_shader_parameter("sun_band_exponent", float(look.get("water_sun_band_exponent", 6.0)))
	sm.set_shader_parameter(
		"surface_roughness",
		float(look.get("water_roughness_pond" if kind == "pond" else "water_roughness_stream", 0.1))
	)
	sm.set_shader_parameter(
		"flow_speed",
		0.0 if kind == "pond" else float(look.get("water_flow_speed", 0.3))
	)
	# Wave-normal tile (water-rework 5.2/5.3): optional seamless normal map,
	# dual-scrolling. Strength 0 (or a missing tile) keeps the flat normal.
	# Streams stretch the taps downstream along +x (x_stretch < 1) with
	# stronger relief; ponds drift them gently and isotropically.
	var is_pond := kind == "pond"
	var wave_tex_path := "res://game/assets/textures/water/wave_normal.png"
	if ResourceLoader.exists(wave_tex_path):
		var wave_tex: Variant = load(wave_tex_path)
		if wave_tex is Texture2D:
			sm.set_shader_parameter("wave_normal_tex", wave_tex)
	sm.set_shader_parameter(
		"wave_normal_strength",
		float(look.get("water_wave_normal_strength_pond" if is_pond else "water_wave_normal_strength_stream", 0.0))
	)
	sm.set_shader_parameter("wave_normal_scale", float(look.get("water_wave_normal_scale", 3.0)))
	sm.set_shader_parameter("wave_normal_speed", float(look.get("water_wave_normal_speed", 1.0)))
	sm.set_shader_parameter(
		"wave_normal_x_stretch",
		1.0 if is_pond else float(look.get("water_wave_normal_x_stretch", 0.4))
	)
	# Depth gradient, shoreline foam and shallow caustics (water-rework
	# 5.1/5.3/5.4): the caustic/foam tile (G = foam collar, R = caustics) is
	# bound when present; depth_range/feather_depth/foam_width/caustic_* come
	# from data/look.json, foam_width per kind (streams get the wider broken
	# streaks).
	var cf_tex_path := "res://game/assets/textures/water/caustic_foam.png"
	if ResourceLoader.exists(cf_tex_path):
		var cf_tex: Variant = load(cf_tex_path)
		if cf_tex is Texture2D:
			sm.set_shader_parameter("caustic_foam_tex", cf_tex)
	sm.set_shader_parameter("depth_range", float(look.get("water_depth_range", 1.5)))
	sm.set_shader_parameter("feather_depth", float(look.get("water_feather_depth", 0.08)))
	sm.set_shader_parameter(
		"foam_width",
		float(look.get("water_foam_width_pond" if is_pond else "water_foam_width_stream", 0.17))
	)
	sm.set_shader_parameter("foam_scale", float(look.get("water_foam_scale", 1.6)))
	sm.set_shader_parameter("foam_strength", float(look.get("water_foam_strength", 0.9)))
	sm.set_shader_parameter("caustic_depth", float(look.get("water_caustic_depth", 0.4)))
	sm.set_shader_parameter("caustic_strength", float(look.get("water_caustic_strength", 0.55)))
	sm.set_shader_parameter("caustic_scale", float(look.get("water_caustic_scale", 1.2)))
	# Moon (water-rework 5.5): colour/disc/column tunables per kind; the
	# clock-driven moon_glow and the fixed moon_direction are pushed by
	# apply_daylight() into every registered water material.
	sm.set_shader_parameter("moon_color", _arr_color(look, "water_moon_color", [0.72, 0.84, 1.0]))
	sm.set_shader_parameter("moon_direction", moon_direction())
	sm.set_shader_parameter("moon_glow", 0.0)
	sm.set_shader_parameter(
		"moon_disc_cos",
		float(look.get("water_moon_disc_cos_pond" if is_pond else "water_moon_disc_cos_stream", 0.995))
	)
	sm.set_shader_parameter(
		"moon_disc_softness",
		float(look.get("water_moon_disc_softness_pond" if is_pond else "water_moon_disc_softness_stream", 0.004))
	)
	sm.set_shader_parameter("moon_column_strength", float(look.get("water_moon_column_strength", 0.0)))
	sm.set_shader_parameter("moon_column_exp", float(look.get("water_moon_column_exp", 24.0)))
	# Custom rippled SSR (water-rework 5.6): strength per kind (calm pond keeps
	# steadier, stronger reflections; the stream is lower/more fragmented),
	# soft darkened Octopath tint and ripple perturbation. ssr_enabled is the
	# quality toggle; fishing_view_mix starts at 0.0 (walking view) and
	# area_base pushes it live from the two-view camera blend.
	sm.set_shader_parameter("ssr_enabled", bool(look.get("water_ssr_enabled", true)))
	sm.set_shader_parameter(
		"ssr_strength",
		float(look.get("water_ssr_strength_pond" if is_pond else "water_ssr_strength_stream", 0.45))
	)
	var ssr_tint: Color = _arr_color(look, "water_ssr_tint", [0.62, 0.70, 0.76])
	sm.set_shader_parameter("ssr_tint", Vector3(ssr_tint.r, ssr_tint.g, ssr_tint.b))
	sm.set_shader_parameter("ssr_ripple_strength", float(look.get("water_ssr_ripple_strength", 0.45)))
	sm.set_shader_parameter("fishing_view_mix", 0.0)
	return sm


## Ground material for the Bank/FarBank boxes (game/shaders/ground.gdshader):
## a world-space pixel-texel surface (palette from `color` = the season's
## bank tint, patches, sun-facing tufts); every tunable from data/look.json
## (ground_* keys) except base_color, which carries the season tint.
static func ground_material(color: Color) -> ShaderMaterial:
	var look := load_look()
	var sm := ShaderMaterial.new()
	sm.shader = GROUND_SHADER
	sm.set_shader_parameter("base_color", color)
	sm.set_shader_parameter("roughness", float(look.get("ground_roughness", 0.95)))
	sm.set_shader_parameter("texel_density", float(look.get("ground_texel_density", 32.0)))
	sm.set_shader_parameter("stroke_lean", _vec2_param(look, "ground_stroke_lean", [0.72, 0.69]))
	sm.set_shader_parameter("stroke_coverage", float(look.get("ground_stroke_coverage", 0.92)))
	sm.set_shader_parameter("patch_scale_m", float(look.get("ground_patch_scale_m", 3.5)))
	sm.set_shader_parameter("patch_amount", float(look.get("ground_patch_amount", 0.9)))
	sm.set_shader_parameter("lush_darken", float(look.get("ground_lush_darken", 0.56)))
	sm.set_shader_parameter("dry_lighten", float(look.get("ground_dry_lighten", 1.38)))
	sm.set_shader_parameter("field_bias", float(look.get("ground_field_bias", 0.07)))
	sm.set_shader_parameter("dirt_threshold", float(look.get("ground_dirt_threshold", 0.76)))
	sm.set_shader_parameter("dark_tone", float(look.get("ground_dark_tone", 0.60)))
	sm.set_shader_parameter("light_tone", float(look.get("ground_light_tone", 1.38)))
	sm.set_shader_parameter("dirt_tint", _arr_color(look, "ground_dirt_tint", [0.34, 0.25, 0.17]))
	sm.set_shader_parameter("moss_tint", _arr_color(look, "ground_moss_tint", [0.28, 0.38, 0.20]))
	sm.set_shader_parameter("highlight_amount", float(look.get("ground_highlight_amount", 0.55)))
	sm.set_shader_parameter("albedo_scale", float(look.get("ground_albedo_scale", 1.0)))
	sm.set_shader_parameter("dirt_mix", float(look.get("ground_dirt_mix", 0.62)))
	sm.set_shader_parameter("saturation", float(look.get("ground_saturation", 1.0)))
	sm.set_shader_parameter("patch_offset", _patch_offset)
	sm.set_shader_parameter("sun_direction", _sun_direction(look))
	# World-space canopy dapple (2026-12-23 research): gated to look.json
	# dapple_areas (the outdoor proof zones run 0.14-0.20); 0.0 elsewhere.
	sm.set_shader_parameter("dapple_strength", _dapple(look, "ground_dapple_strength"))
	return sm


## Deterministic per-area patch offset (metres): a djb2-style hash of the area
## scene's file path spread over an 80 m span, one independent value per axis.
## Same path -> same offset, different areas -> different ground patch layout
## even though every area spawns its angler at the same world coordinates.
static func patch_offset_for_path(path: String) -> Vector2:
	if path.is_empty():
		return Vector2.ZERO
	var h1 := 5381
	var h2 := 52711
	for i in path.length():
		var c := path.unicode_at(i)
		h1 = (h1 * 33 + c) & 0x000FFFFF
		h2 = (h2 * 131 + c) & 0x000FFFFF
	# Spans 74.2 m (x) / 78.2 m (y): chosen (2026-12-13) by evaluating the
	# shader's field noise offline over the shared spawn window for every
	# mapping: these spans put all three areas inside a mixed lush/dry phase
	# (metre-scale gradient inside the camera window, no saturated dry
	# blanket, no pure-lush flat) and >= 20 m apart so the layouts stay
	# distinct. See docs/art/look-notes/look-polish.md round 15.
	return Vector2(float(h1 % 7420) / 100.0, float(h2 % 7820) / 100.0)


## Rock material for the Boulder_/Stone_ props (game/shaders/rock.gdshader):
## lumpy vertex displacement (seeded per instance from its translation), the
## world-space texel stone look of the ground shader (facet tones, cracks,
## moss on upward faces, sunlit tops). Every tunable, including the rock
## tint (rock_base_color), comes from data/look.json (rock_* keys). One
## instance may be shared by all rocks in an area — the per-rock seed is the
## instance translation, read in the shader from MODEL_MATRIX.
static func rock_material() -> ShaderMaterial:
	var look := load_look()
	var sm := ShaderMaterial.new()
	sm.shader = ROCK_SHADER
	sm.set_shader_parameter("base_color", _arr_color(look, "rock_base_color", [0.20, 0.21, 0.195]))
	sm.set_shader_parameter("roughness", float(look.get("rock_roughness", 0.9)))
	sm.set_shader_parameter("texel_density", float(look.get("rock_texel_density", 32.0)))
	sm.set_shader_parameter("cell_scale_m", float(look.get("rock_cell_scale_m", 0.22)))
	sm.set_shader_parameter("cell_nudge", float(look.get("rock_cell_nudge", 0.05)))
	sm.set_shader_parameter("dark_tone", float(look.get("rock_dark_tone", 0.5)))
	sm.set_shader_parameter("light_tone", float(look.get("rock_light_tone", 1.15)))
	sm.set_shader_parameter("crack_amount", float(look.get("rock_crack_amount", 0.7)))
	sm.set_shader_parameter("crack_width", float(look.get("rock_crack_width", 0.17)))
	sm.set_shader_parameter("band_lit", float(look.get("rock_band_lit", 0.45)))
	sm.set_shader_parameter("band_shadow", float(look.get("rock_band_shadow", -0.15)))
	# Splash wetness (2026-12-23 research): disabled by default (splash_wetness
	# 0.0 / water_surface_y -999.0), so dry rocks are untouched until an area
	# pushes real values through look.json overrides.
	sm.set_shader_parameter("splash_wetness", float(look.get("rock_splash_wetness", 0.0)))
	sm.set_shader_parameter("splash_height_m", float(look.get("rock_splash_height_m", 0.65)))
	sm.set_shader_parameter("water_surface_y", float(look.get("rock_water_surface_y", -999.0)))
	sm.set_shader_parameter("moss_amount", float(look.get("rock_moss_amount", 0.8)))
	sm.set_shader_parameter("moss_up", float(look.get("rock_moss_up", 0.45)))
	sm.set_shader_parameter("moss_tint", _arr_color(look, "rock_moss_tint", [0.24, 0.33, 0.16]))
	sm.set_shader_parameter("albedo_scale", float(look.get("rock_albedo_scale", 1.0)))
	sm.set_shader_parameter("wet_amount", float(look.get("rock_wet_amount", 0.40)))
	sm.set_shader_parameter("top_lift", float(look.get("rock_top_lift", 0.75)))
	sm.set_shader_parameter("noise_scale", float(look.get("rock_noise_scale", 2.3)))
	sm.set_shader_parameter("noise_amount", float(look.get("rock_noise_amount", 0.13)))
	sm.set_shader_parameter("base_flat", float(look.get("rock_base_flat", -0.26)))
	sm.set_shader_parameter("base_compress", float(look.get("rock_base_compress", 0.45)))
	sm.set_shader_parameter("sun_direction", _sun_direction(look))
	# World-space canopy dapple (2026-12-23 research): gated to look.json
	# dapple_areas (the outdoor proof zones run 0.14-0.20); 0.0 elsewhere.
	sm.set_shader_parameter("dapple_strength", _dapple(look, "rock_dapple_strength"))
	return sm


## Rock-family shader material for terrain model surfaces (area_base
## _apply_terrain_materials): built exactly like rock_material(), but every
## "rock_*" key is first read as "<kind>_*" (falling back to the "rock_*"
## value), so a kind can override any rock parameter on its own. The vertex
## lumps and base cut are always forced off (noise_amount 0.0, base_flat
## -1000.0) because a terrain mesh is NOT a unit sphere: displacement there
## would tear holes and seams. Kinds in use: "cliff" (the glTF material
## "rock"), "gravel", "bed". The old boulders keep rock_material() and the
## untouched rock_* keys.
static func terrain_rock_material(kind: String) -> ShaderMaterial:
	var look := load_look()
	var sm := ShaderMaterial.new()
	sm.shader = ROCK_SHADER
	sm.set_shader_parameter("base_color", _kind_arr_color(look, kind, "base_color", [0.20, 0.21, 0.195]))
	sm.set_shader_parameter("roughness", _kind_f(look, kind, "roughness", 0.9))
	sm.set_shader_parameter("texel_density", _kind_f(look, kind, "texel_density", 32.0))
	sm.set_shader_parameter("cell_scale_m", _kind_f(look, kind, "cell_scale_m", 0.22))
	sm.set_shader_parameter("cell_nudge", _kind_f(look, kind, "cell_nudge", 0.05))
	sm.set_shader_parameter("dark_tone", _kind_f(look, kind, "dark_tone", 0.5))
	sm.set_shader_parameter("light_tone", _kind_f(look, kind, "light_tone", 1.15))
	sm.set_shader_parameter("crack_amount", _kind_f(look, kind, "crack_amount", 0.7))
	sm.set_shader_parameter("crack_width", _kind_f(look, kind, "crack_width", 0.17))
	sm.set_shader_parameter("band_lit", _kind_f(look, kind, "band_lit", 0.45))
	sm.set_shader_parameter("band_shadow", _kind_f(look, kind, "band_shadow", -0.15))
	sm.set_shader_parameter("moss_amount", _kind_f(look, kind, "moss_amount", 0.8))
	sm.set_shader_parameter("moss_up", _kind_f(look, kind, "moss_up", 0.35))
	sm.set_shader_parameter("moss_tint", _kind_arr_color(look, kind, "moss_tint", [0.24, 0.33, 0.16]))
	sm.set_shader_parameter("albedo_scale", _kind_f(look, kind, "albedo_scale", 1.0))
	sm.set_shader_parameter("wet_amount", _kind_f(look, kind, "wet_amount", 0.40))
	sm.set_shader_parameter("top_lift", _kind_f(look, kind, "top_lift", 0.75))
	sm.set_shader_parameter("noise_scale", _kind_f(look, kind, "noise_scale", 2.3))
	# Forced off (terrain meshes are not unit spheres).
	sm.set_shader_parameter("noise_amount", 0.0)
	sm.set_shader_parameter("base_flat", -1000.0)
	sm.set_shader_parameter("base_compress", _kind_f(look, kind, "base_compress", 0.45))
	# Terrain is never a unit sphere: per-cell tone from the real mesh normal,
	# plus the horizontal-strata stretch (defaults 1.0/0.0 = the old pattern).
	sm.set_shader_parameter("use_mesh_normal", true)
	sm.set_shader_parameter("strata_stretch", _kind_f(look, kind, "strata_stretch", 1.0))
	sm.set_shader_parameter("strata_y", _kind_f(look, kind, "strata_y", 0.0))
	# Splash wetness (same keys as rock_material(), overridable per kind).
	sm.set_shader_parameter("splash_wetness", _kind_f(look, kind, "splash_wetness", 0.0))
	sm.set_shader_parameter("splash_height_m", _kind_f(look, kind, "splash_height_m", 0.65))
	sm.set_shader_parameter("water_surface_y", _kind_f(look, kind, "water_surface_y", -999.0))
	sm.set_shader_parameter("sun_direction", _sun_direction(look))
	sm.set_shader_parameter("dapple_strength", _dapple(look, "rock_dapple_strength"))
	return sm


## One rock-family parameter for kind: "<kind>_<suffix>" if present, else the
## "rock_<suffix>" value, else the fallback. Never touches the rock_* keys
## themselves (they drive the old boulders).
static func _kind_f(look: Dictionary, kind: String, suffix: String, fallback: float) -> float:
	var v: Variant = look.get(kind + "_" + suffix, null)
	if v == null:
		v = look.get("rock_" + suffix, fallback)
	return float(v)


## Same for a colour parameter (three-number array).
static func _kind_arr_color(look: Dictionary, kind: String, suffix: String, fallback: Array) -> Color:
	var a: Variant = look.get(kind + "_" + suffix, null)
	if a == null:
		a = look.get("rock_" + suffix, fallback)
	if a is Array and (a as Array).size() >= 3:
		return Color(float((a as Array)[0]), float((a as Array)[1]), float((a as Array)[2]))
	return Color(float(fallback[0]), float(fallback[1]), float(fallback[2]))


## Direction from the water toward the sun: the DirectionalLight3D shines
## along its local -Z, so the sun sits along the rotated +Z of the Euler
## rotation in look.json (same value the scene's "Sun" node uses).
static func _sun_direction(look: Dictionary) -> Vector3:
	var rot := _sun_rotation_deg(look)
	var basis := Basis.from_euler(Vector3(deg_to_rad(rot.x), deg_to_rad(rot.y), deg_to_rad(rot.z)))
	return (basis * Vector3(0.0, 0.0, 1.0)).normalized()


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
		"filmic":
			return Environment.TONE_MAPPER_FILMIC
		_:
			push_warning("SceneLook: unknown tonemap '%s' in look.json, using agx" % name)
			return Environment.TONE_MAPPER_AGX


func _rotation_deg() -> Vector3:
	return _sun_rotation_deg(_look)


static func _sun_rotation_deg(look: Dictionary) -> Vector3:
	var raw: Variant = look.get("sun_rotation_deg", [-48.0, 32.0, 0.0])
	if raw is Array and (raw as Array).size() == 3:
		var a: Array = raw
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	if raw is Dictionary:
		var d: Dictionary = raw
		return Vector3(float(d.get("x", -48.0)), float(d.get("y", 32.0)), float(d.get("z", 0.0)))
	return Vector3(-48.0, 32.0, 0.0)


## A 2D direction from look.json as a Vector2 ([x, z]); falls back on junk.
static func _vec2_param(source: Dictionary, key: String, fallback: Array) -> Vector2:
	var a: Array = source.get(key, fallback) as Array
	if a.size() >= 2:
		return Vector2(float(a[0]), float(a[1]))
	return Vector2(float(fallback[0]), float(fallback[1]))


static func _arr_color(source: Dictionary, key: String, fallback: Array) -> Color:
	var a: Array = source.get(key, fallback) as Array
	if a.size() >= 3:
		return Color(float(a[0]), float(a[1]), float(a[2]))
	return Color(float(fallback[0]), float(fallback[1]), float(fallback[2]))