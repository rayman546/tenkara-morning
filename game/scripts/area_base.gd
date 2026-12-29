class_name AreaBase
extends Node3D

# Rod + line v2 (docs/design/2026-12-16-rod-line-v2.md): pure-maths helpers +
# tunables in data/rod_line.json. Gameplay never reads the sprung tip.
const _RodVisualScript := preload("res://game/scripts/fishing/rod_visual.gd")
const _LineChainScript := preload("res://game/scripts/fishing/line_chain.gd")
const _FightCuesScript := preload("res://game/scripts/fishing/fight_cues.gd")
const _WeatherFxScript := preload("res://game/scripts/world/weather_fx.gd")
const _BusinessesScript := preload("res://game/scripts/features/businesses.gd")
const _FeatureStoreScript := preload("res://game/scripts/features/feature_store.gd")
const _BugCatchingScript := preload("res://game/scripts/features/bug_catching.gd")
const _RockFlippingScript := preload("res://game/scripts/features/rock_flipping.gd")
const _ROD_LINE_CFG_PATH := "res://data/rod_line.json"
## Two-view swing duration (design: "blend about 0.7 s, smoothstep").
const _VIEW_BLEND_S := 0.7
## Scared fish-shadow dart time ("darts 0.8 m and fades before hiding").
const _SHADOW_DART_S := 0.35
## Walk-off edge guard (docs/design/2026-12-21 seamless edge research): the
## 3-state machine that turns walking off an exit box into a TransitionManager
## fade. DISARMED_ON_SPAWN until the angler is clear of every exit box, ARMED
## once outside box + buffer, TRANSITIONING once a fade fired (never fires twice).
enum EdgeGuardState { DISARMED_ON_SPAWN, ARMED, TRANSITIONING }
## Arming buffer (metres): the guard arms only once the angler is farther than
## this from EVERY exit trigger box (open and closed alike).
const EDGE_BUFFER_M := 1.5
## Preload range (metres): open exits within this distance of the angler get
## TransitionManager.preload_scene() (its own cap: MAX_IN_FLIGHT = 2).
const EDGE_PRELOAD_RANGE_M := 8.0
## Outward-motion threshold: the movement direction dotted with the exit's
## outward_dir must be strictly greater than this to trigger a walk-off.
const EDGE_OUTWARD_DOT_MIN := 0.2
## Water-adjacent scout range (metres) beyond a water footprint box: the
## wire-insect E action fires only within this distance of a water box.
const WATER_SCOUT_RANGE_M := 1.5


## Camera-facing ribbon mesh. This engine build does NOT bind
## ImmediateMesh.surface_get_primitive_type() to GDScript (verified at
## runtime: "Nonexistent function 'surface_get_primitive_type' in base
## 'ImmediateMesh'"), so this subclass records the primitive type in
## begin_strip() and exposes it under that name. Safe from staleness: the
## rod and line meshes only ever begin surfaces through begin_strip().
class RibbonMesh extends ImmediateMesh:
	var _prim_type: int = Mesh.PRIMITIVE_TRIANGLES

	func begin_strip() -> void:
		_prim_type = Mesh.PRIMITIVE_TRIANGLE_STRIP
		surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)

	func surface_get_primitive_type(_surface_index: int) -> Mesh.PrimitiveType:
		return _prim_type

@export var area_id: String = "stream2"

var _angler: Angler = null
## Walk-off edge guard state: starts DISARMED_ON_SPAWN, arms once the angler
## is outside every exit box + EDGE_BUFFER_M, TRANSITIONING once a fade fired.
var _edge_guard_state: int = EdgeGuardState.DISARMED_ON_SPAWN
## Exit trigger boxes from the area data ("exits"): {id, min_x, max_x, min_z,
## max_z, outward_dir, target_scene, target_spawn, open}.
var _exits: Array[Dictionary] = []
var _camera: Camera3D = null
var _cam_offset: Vector3 = Vector3(0.0, 4.2, 6.0)
var _cam_look_y: float = 0.85
## Two-view camera (docs/design/2026-12-22-two-view-camera-fish-shadows.md):
## area data "camera.fishing" = {pitch_deg, distance_m, fov}. Empty = today's
## single walk view everywhere (stream2 and every area without the key).
var _cam_fishing: Dictionary = {}
## Walk-view fov (tuning cam_fov), captured at build time as the blend base.
var _cam_base_fov: float = 32.0
## Linear 0..1 progress toward the fishing view; view_blend() smoothsteps it.
var _view_blend_raw: float = 0.0
## set_view_override(): "" (automatic), "walk", "fishing", "mid" (snap + hold).
var _view_override: String = ""
## Engaged while the Fishing state is out of IDLE; while IDLE it holds only
## until the angler moves (or the aim is cancelled — see _on_fishing_state_changed).
var _view_engaged: bool = false
## Angler position at engagement: moving away from it while IDLE releases.
var _view_move_anchor: Vector3 = Vector3.ZERO
## Set by set_view_override(): the next frame places the camera exactly on the
## blended target instead of gliding ("snaps immediately, holds").
var _view_snap: bool = false

var _rod_mesh: ImmediateMesh = null
var _rod_node: MeshInstance3D = null
var _line_mesh: ImmediateMesh = null
var _line_node: MeshInstance3D = null
var _drag_wake_mesh: ImmediateMesh = null
var _drag_wake_node: MeshInstance3D = null
var _last_rod_tip_world: Vector3 = Vector3.ZERO
## Drawn-tip spring (visual only; get_rod_tip_world_pos() stays unsprung).
var _rod_spring: RefCounted = _RodVisualScript.new()
var _rod_spring_was_fighting: bool = false
## r3 fix-up (SPEC A step 1, corrected): during FIGHTING the butt's NEUTRAL
## azimuth is the horizontal direction to the fly captured ONCE when the state
## enters FIGHTING (the hookset), not the live fly direction; steering rotates
## from it. Cleared after the fight ends. Zero = not fighting / not captured.
var _fight_butt_neutral: Vector3 = Vector3.ZERO
var _line_chain: RefCounted = null
var _rod_line_cfg: Dictionary = {}
## Per-rod flex (data/items.json "flex", the bending fraction: 5:5 -> 0.5,
## 7:3 -> 0.3) the drawn rod uses; < 0 = the rod carries none, fall back to
## rod_line.json "action". Visual only, no gameplay stat reads it (r3 #A).
var _rod_flex: float = -1.0
## rod_line.json with the equipped rod's flex injected, cached per rod id so the
## draw path never allocates a Dictionary per frame.
var _rod_draw_cfg: Dictionary = {}
var _rod_draw_cfg_id: String = ""
var _rod_draw_cfg_flex: float = INF
var _sasoi_bob: float = 0.0
var _mouse_prev_y: float = 360.0
var _fly_marker: MeshInstance3D = null
var _rise_ring: MeshInstance3D = null
var _rise_pulse: float = 0.0
var _reach_ring_mesh: ImmediateMesh = null
var _reach_ring_node: MeshInstance3D = null
var _aim_reticle: Node3D = null
var _aim_reticle_mat: StandardMaterial3D = null
var _accuracy_circle_mesh: ImmediateMesh = null
var _accuracy_circle_node: MeshInstance3D = null
var _beat_arc_mesh: ImmediateMesh = null
var _beat_arc_node: MeshInstance3D = null
var _beat_marker: MeshInstance3D = null
var _beat_marker_mat: StandardMaterial3D = null
var _fish_shadow: MeshInstance3D = null
## Fish-shadow visuals (docs/design/2026-12-22-two-view-camera-fish-shadows.md,
## build job 6): one flat dark fish mesh per visible shadow, keyed by shadow id;
## a scared shadow darts 0.8 m and fades before its node hides.
var _shadow_nodes: Dictionary = {}
var _shadow_mats: Dictionary = {}
var _shadow_darts: Dictionary = {}
var _shadow_wiggle_t: float = 0.0
var _fish_shadow_mesh: ArrayMesh = null
var _surge_ring: MeshInstance3D = null
var _surge_pulse: float = 0.0
var _lock_wait_release: bool = false
var _cast_was_pressed: bool = false
var _last_device: String = "keyboard"
var _mouse_screen_pos: Vector2 = Vector2(640.0, 360.0)
## Mouse fight steering (A/B): the relative-mode swing accumulator and whether
## the mouse is currently captured for a fight (see data/tuning.json
## "fight_mouse_steer_mode": "relative" | "screen").
var _fight_mouse_rod: float = 0.0
var _fight_mouse_captured: bool = false
var _aim_desired: Vector3 = Vector3(0.0, -0.04, -2.5)
var _area_data_cache: Dictionary = {}
var _tip_hint_zone: String = "good"
## Wire-insect E action: true = the next scout swings the bug net first,
## false = flips a rock first; every successful find alternates it, so net
## and rock actions alternate by what is available.
var _insect_scout_next_net: bool = true

var _npcs: Dictionary = {}
## Cache of NPC id -> shop_role from data/npc/<id>.json, read once per id
## (the context hint asks for it every frame).
var _npc_shop_roles: Dictionary = {}
var _colliders: Array = []
var _talking_npc: CharacterSprite = null
var _signposts: Array[Dictionary] = []
var _lanes: Array = []
## Doors into interiors: "doors" entries plus lots with a non-empty "interior"
## block (E near a door travels into its interior scene).
var _doors: Array[Dictionary] = []
## Home stations (area data "stations": [{id, label, pos, panel}]): E near a
## visible station opens its panel scene through the business-panel contract
## (open(id)/close()/is_open(), reusing the _biz_panels slot), so the modal
## count and the pause-close path cover stations for free. A station whose
## panel resource does not exist is HIDDEN (dropped at build time, never
## hinted, never interacted with).
var _stations: Array[Dictionary] = []
## Optional pet-follower feature script: when it exists, its static
## spawn(area_node, angler_node) runs right after the angler spawns.
const _PET_FOLLOWER_SCRIPT := "res://game/scripts/features/pet_follower.gd"

var _hud: CanvasLayer = null
var _ask_panel: CanvasLayer = null
var _shop_panel: CanvasLayer = null
## Instantiated non-"shop" business panels (business id -> Node). Contract:
## open(id) / close() / is_open(); _any_modal_open counts an open one and the
## pause key closes them before anything else.
var _biz_panels: Dictionary = {}
## Lazily-created Businesses data helper (no autoload, no class_name).
var _biz_data: RefCounted = null
var _notebook_panel: CanvasLayer = null
var _pause_menu: CanvasLayer = null

var _look := SceneLook.new()
var _dof_dist_smooth: float = -1.0
var _dof_subject_smooth: float = -1.0
var _dof_idle_blend: float = -1.0
var _env: Environment = null
var _sun: DirectionalLight3D = null
## Living-world: guard so the 2 AM auto-sleep fires once per area instance, and
## the game hour of the last applied day/night look blend (-1 = never applied).
var _sleep_applied: bool = false
var _last_daylight_hour: float = -1.0
## Futon sleep (r3-C, playtest 2026-12-17): the area prop carrying an
## "interact" block is the sleep target; data-driven, never hard-coded.
var _futon_interact: Dictionary = {}
var _futon_pos: Vector3 = Vector3.INF
## Desk radio (G3 section 3, docs/design/2026-12-19-npc-life-g3.md): the
## area prop with interact "id": "radio"; E reads the weather report as a
## subtitle. Data-driven, never hard-coded.
var _radio_interact: Dictionary = {}
var _radio_pos: Vector3 = Vector3.INF
var _bank_mat: ShaderMaterial = null
var _far_bank_mat: ShaderMaterial = null
var _leaf_mat: Material = null
# Occlusion-bubble shader wrappers, keyed by the original Material (m16-t5).
var _occlusion_mat_cache: Dictionary = {}
# Near-cam-fade clones of the wrappers above, keyed by the shared wrapper
# (only "near_cam_fade": true props get one, so shared draw calls survive).
var _occlusion_fade_mat_cache: Dictionary = {}
# Shade-blob materials, keyed by shade_alpha (one shared blob shader).
var _shade_blob_mat_cache: Dictionary = {}
# Headless-testable mirror of the occlusion globals (m16-t5).
var _occlusion_active: bool = false
var _occlusion_player_pos: Vector3 = Vector3.ZERO
## Last fishing-view blend the occlusion-bubble margin was faded for (-1 = never):
## the bubble's dithered cutout reads as a see-through band across bridges/piers/
## ground cover from the overhead camera, so its depth margin grows with
## view_blend() (see _update_occlusion_view_fade); the walk view keeps it exact.
var _occlusion_view_faded_blend: float = -1.0
## Interior ambient energy from the area data (the pre-clock value the
## interior clock path scales by (0.35 + 0.65 * g)); <= 0 = no interior.
var _interior_ambient_base: float = 0.0
## The hm_shoji wall surfaces (shoji job): per entry {material: the
## per-surface occlusion ShaderMaterial twin, albedo: its build-time
## albedo_color}, scaled rgb by (0.45 + 0.55 * window_glow_at(hour)) every
## clock refresh (docs/design/2026-12-18-shoji-night.md).
var _shoji_surfaces: Array[Dictionary] = []
var _foreground: ForegroundProps = null
var _seams: Array[MeshInstance3D] = []
## Camp chair spot + optional idle-fishing lane id ("camp_chair" / "idle_lane"
## in the area json); E near the chair toggles Idle.start()/Idle.stop().
var _camp_chair_pos: Vector3 = Vector3.ZERO
var _idle_lane_id: String = ""
var _camp_chair_placed: bool = false
## Per-area occlusion bubble screen fraction (data "occlusion_screen_fraction");
## <= 0 means "not set", and _wrap_occlusion_material falls back to the tuning key.
var _occlusion_screen_fraction: float = -1.0
## Per-area camera yaw zones (data "camera_zones" / "camera_default_yaw_deg").
var _camera_zones: CameraZones = null
## Weather visuals (docs/design/2026-12-19-weather-visuals.md): exterior areas
## only; null for interiors (weather is outdoors).
var _weather_fx: Node3D = null
## Smooth transitions (playtest 2026-12: choppy Heron Reach -> Circumference
## Pond walk-off): false until this area's first _process tick has run. The
## TransitionManager keeps the screen black until it flips, so the destination's
## heavy first frame (~146 ms measured) stays hidden instead of popping through
## a lifting fade. Read via duck typing ("transition_ready" in scene).
var transition_ready: bool = false
## Walk-off arrival facing (see arrival_facing_from_exit): set by the edge
## guard on the trigger frame, consumed and cleared by _spawn_angler().
static var _pending_arrival_facing: Vector2 = Vector2.ZERO
## Canopy god-ray fan materials + their per-quad base factors (2026-12-23
## HD-2D atmosphere research): _refresh_daylight drives "intensity" from
## SceneLook.god_ray_intensity(hour), so the fans read exactly 0.0 at night.
var _god_ray_mats: Array[ShaderMaterial] = []
var _god_ray_base: Array[float] = []


func _enter_tree() -> void:
	# Reset the smoothed DOF distances and the idle-band blend so the first
	# update_dof_focus() after (re-)entering the tree applies exactly (no glide
	# from a stale value).
	_dof_dist_smooth = -1.0
	_dof_subject_smooth = -1.0
	_dof_idle_blend = -1.0
	# Living-world: a fresh area instance may auto-sleep once, and re-applies the
	# daylight blend from the current hour on its first tick.
	_sleep_applied = false
	_last_daylight_hour = -1.0
	# Two-view camera: a fresh instance starts on the walk view, never engaged.
	_view_blend_raw = 0.0
	_view_override = ""
	_view_engaged = false
	# Smooth transitions: the TransitionManager holds the black until this flips
	# (first _process tick of this instance), so the destination's _ready + first
	# frame never peek through a lifting fade.
	transition_ready = false


## The occlusion bubble reads the player position from global shader params
## (project.godot [shader_globals]); clear the flag when the area leaves the tree.
func _exit_tree() -> void:
	RenderingServer.global_shader_parameter_set("occlusion_active", 0.0)
	_occlusion_active = false
	_release_fight_mouse_capture()
	# The ice bed rebuilds on day rollover: drop the Clock connection so a
	# freed area never rebuilds its (already freed) card sprites.
	if _ice_bed_node != null and get_tree() != null and get_tree().root.has_node("Clock"):
		var clk := get_tree().root.get_node("Clock") as Node
		if clk.is_connected("day_changed", _on_clock_day_changed):
			clk.disconnect("day_changed", _on_clock_day_changed)
		_ice_bed_node = null


func _ready() -> void:
	var data := Game.load_area(area_id)
	SceneLook.set_current_area(area_id)
	if data.is_empty():
		push_error("AreaBase: failed to load area " + area_id)
		return
	_occlusion_screen_fraction = float(data.get("occlusion_screen_fraction", -1.0))
	var interior := _is_interior(data)
	if interior:
		# Interiors: own flat environment and room geometry — no terrain, pond,
		# mist, seams, foreground or fishing visuals.
		_look = SceneLook.new()
		_build_interior_environment(data)
		_build_interior_geometry(data)
	else:
		_build_environment()
		_build_terrain(data)
		_build_edge_aprons(data)
		_build_pond_details(data)
		_build_water_mist(data)
		_build_fog_pockets(data)
		_build_god_rays(data)
		_build_weather_fx()
	_build_props(data)
	_build_ice_bed(data)
	_futon_interact = _find_interact_prop(data)
	_build_bridges(data)
	_build_lots(data)
	_build_lights(data)
	_build_signposts(data)
	_build_doors(data)
	_load_exits(data)
	_build_stations(data)
	if not interior:
		_build_current_seams(data)
	_build_camp_chair(data)
	_build_colliders(data)
	_spawn_angler(data)
	_update_occlusion_uniform()
	_spawn_npcs(data)
	if _angler != null:
		_angler.colliders = _colliders
	_build_camera(data)
	if not interior:
		_build_foreground(data)
		_build_fishing_visuals()
	_area_data_cache = data
	_mount_hud(data)
	_ensure_fight_cues()
	_lanes = data.get("lanes", [])
	if interior:
		# Shoji job: interiors follow the clock from the first frame — apply the
		# window-glow blend now (the per-frame path takes over after).
		_refresh_daylight(true)
	apply_season_palette()
	if get_tree().root.has_node("Clock"):
		get_tree().root.get_node("Clock").season_changed.connect(func(_s: String) -> void: apply_season_palette())
	if get_tree().root.has_node("Fishing"):
		var f := get_tree().root.get_node("Fishing")
		f.state_changed.connect(_on_fishing_state_changed)
		# Rod tip spring kicks (3a): hookset whip + surge kick; reset when not fighting.
		f.hooked.connect(_on_rod_spring_hooked)
		f.surge_started.connect(_on_rod_spring_surge)
		# Fish shadows: build the shadow model on area load (no-op where the
		# area data lacks "fish_shadows": true).
		if f.has_method("ensure_shadows"):
			f.call("ensure_shadows", data)


func _input(event: InputEvent) -> void:
	var prev_device := _last_device
	if event is InputEventMouseMotion or event is InputEventMouseButton:
		_last_device = "mouse"
		if event is InputEventMouse:
			_mouse_screen_pos = (event as InputEventMouse).position
	elif event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if event is InputEventJoypadMotion:
			if absf((event as InputEventJoypadMotion).axis_value) > 0.25:
				_last_device = "gamepad"
		else:
			_last_device = "gamepad"
	elif event is InputEventKey and (event as InputEventKey).pressed:
		_last_device = "keyboard"
	# Relative-mode fight steering: on the first motion after another device
	# steered the rod, seed the accumulator from the current rod angle (no jump);
	# every motion then integrates its pixel delta into it.
	if event is InputEventMouseMotion and _fight_mouse_mode() == "relative":
		var fm_f: Node = get_tree().root.get_node_or_null("Fishing") if get_tree().root != null else null
		if fm_f != null and str(fm_f.get_state()) == "FIGHTING":
			if prev_device != "mouse" and fm_f.has_method("get_rod_angle"):
				_fight_mouse_rod = float(fm_f.get_rod_angle())
			_fight_mouse_rod = fight_mouse_relative_step(_fight_mouse_rod, (event as InputEventMouseMotion).relative.x, _fight_mouse_sens())


func _process(delta: float) -> void:
	_tick_world_clock(delta)
	_update_edge_guard()
	if _angler == null or _camera == null:
		return
	# Smooth transitions: this tick is the area's first full update — release the
	# TransitionManager's black now (see transition_ready).
	if not transition_ready:
		transition_ready = true
	_update_occlusion_uniform()
	# Camera yaw zones: the yaw rotates the camera offset below and drives the
	# angler's input/sprite facing (camera_yaw_rad) this frame.
	var yaw_rad := 0.0
	if _camera_zones != null:
		yaw_rad = deg_to_rad(_camera_zones.update(_angler.global_position, delta))
		_angler.camera_yaw_rad = yaw_rad
		_angler.refresh_facing_for_camera()
	_process_aim_and_cast(delta)
	_mouse_prev_y = _mouse_screen_pos.y
	var look_target: Vector3 = _angler.global_position + Vector3(0.0, _cam_look_y, 0.0)
	var desired_offset: Vector3 = _cam_offset
	var f := get_tree().root.get_node("Fishing") if get_tree().root.has_node("Fishing") else null
	var f_state: String = str(f.get_state()) if f != null else ""
	# Fight mouse capture must not outlive the fight's mouse-only context: an
	# open modal releases it regardless of device/mode, and keyboard/gamepad
	# input switching away from the mouse releases it too (the mouse-motion
	# path re-syncs the accumulator and _process re-captures on the next
	# mouse event once mouse control resumes).
	if f_state == "FIGHTING":
		if _any_modal_open() or _last_device != "mouse":
			_release_fight_mouse_capture()
		elif _fight_mouse_mode() == "relative" and not _fight_mouse_captured:
			_capture_fight_mouse()
	if not _cam_fishing.is_empty() and f != null:
		_update_two_view_state(f, f_state, delta)
	if _talking_npc != null:
		look_target = (_angler.global_position + _talking_npc.global_position) * 0.5 + Vector3(0.0, _cam_look_y, 0.0)
		desired_offset = _cam_offset + Vector3(0.0, 0.4, 2.4)
	elif f != null and f_state == "AIMING":
		var aim_y := float(Game.tuning.get("aim_cam_offset_y", 0.8))
		var aim_z := float(Game.tuning.get("aim_cam_offset_z", 1.5))
		desired_offset = _cam_offset + Vector3(0.0, aim_y, aim_z)
		look_target = look_target.lerp(f.get_aim_pos() + Vector3(0.0, 0.25, 0.0), 0.25)
	elif f != null and f_state == "FIGHTING":
		var fish_p: Vector3 = f.get_fish_world_pos()
		look_target = _angler.global_position.lerp(fish_p, 0.45) + Vector3(0.0, _cam_look_y * 0.7, 0.0)
		desired_offset = _cam_offset + Vector3(0.0, 0.5, 1.2)
	# Only the offset rotates with the camera yaw (distance, height and
	# look_target stay as they are).
	if yaw_rad != 0.0:
		desired_offset = desired_offset.rotated(Vector3.UP, yaw_rad)
	var target_pos: Vector3 = look_target - Vector3(0.0, _cam_look_y, 0.0) + desired_offset
	# Camera floor is relative to the angler: the camera never sinks below
	# angler y + 1.8 (was an absolute 1.8, wrong on raised ground).
	target_pos.y = maxf(target_pos.y, _angler.global_position.y + 1.8)
	# Two-view camera: blend position, look target and fov onto the overhead
	# fishing view (camera.fishing in the area data); absent = today's view.
	var view_s: float = 0.0
	if not _cam_fishing.is_empty():
		view_s = _view_smoothstep(_view_blend_raw)
		# Fishing-view water damping (water-rework 5.6): push fishing_view_mix
		# (0.0 walking .. 1.0 overhead fishing view, clamped 0..1) into every
		# registered water material so SSR strength and peak foam brightness
		# scale down for crisp fish shadows. No fishing/camera logic changes.
		var fvm := clampf(view_s, 0.0, 1.0)
		for wm in _look.water_mats:
			if wm != null:
				wm.set_shader_parameter("fishing_view_mix", fvm)
		var fish_pitch_deg := float(_cam_fishing.get("pitch_deg", 50.0))
		var fish_dist := float(_cam_fishing.get("distance_m", 12.0))
		var fish_fov := float(_cam_fishing.get("fov", _cam_base_fov))
		var fish_offset := Vector3(
			0.0,
			fish_dist * sin(deg_to_rad(fish_pitch_deg)),
			fish_dist * cos(deg_to_rad(fish_pitch_deg)))
		if yaw_rad != 0.0:
			fish_offset = fish_offset.rotated(Vector3.UP, yaw_rad)
		# Look target: midpoint of angler and aim point (the fish while fighting).
		var fish_aim: Vector3 = Vector3.ZERO
		if f != null:
			fish_aim = f.get_fish_world_pos() if f_state == "FIGHTING" else f.get_aim_pos()
		var fish_look: Vector3 = _angler.global_position.lerp(fish_aim, 0.5)
		if view_s > 0.0:
			target_pos = target_pos.lerp(fish_look + fish_offset, view_s)
			look_target = look_target.lerp(fish_look, view_s)
		_camera.fov = lerpf(_cam_base_fov, fish_fov, view_s)
		# Overhead sprite correction: the angler sprite stretches for the current
		# blended pitch every frame ("fishing_sprite_mode" tuning, default "stretch").
		var body := _angler.get_node_or_null("SpriteLayers/Body") as CharacterSprite
		if body != null and body.has_method("set_view_pitch"):
			body.set_view_pitch(
				lerpf(CharacterSprite.WALK_PITCH_DEG, fish_pitch_deg, view_s),
				str(Game.tuning.get("fishing_sprite_mode", "stretch")),
				rad_to_deg(yaw_rad))
	# The occlusion bubble fades out with the fishing-view blend (see the function).
	_update_occlusion_view_fade(view_s)
	var pos_lerp := minf(1.0, delta * 8.0)
	if _view_snap:
		pos_lerp = 1.0
		_view_snap = false
	_camera.global_position = _camera.global_position.lerp(target_pos, pos_lerp)
	_camera.look_at(look_target)
	var dof_idle: bool = f_state != "AIMING" and f_state != "DRIFTING" and f_state != "RISING" and f_state != "FIGHTING"
	update_dof_focus(_dof_focus_point(f_state), _angler.global_position, delta, dof_idle, view_s)
	_update_fishing_visuals(delta)
	_update_shadow_visuals(delta)
	_update_seams(delta)
	_update_context_hint(delta)
	# The foreground strip rides in front of the camera (after the camera has
	# moved this frame): its z tracks Camera3D z - look.foreground_depth_m so
	# the children keep their world x and slide past the angler when he walks.
	if _foreground != null and _camera != null:
		_foreground.global_position.z = _camera.global_position.z - _look.foreground_depth_m()
		# The strip fades out in the fishing view (past blend 0.5): up there it
		# would sit between the overhead camera and the water it must not cover.
		_foreground.visible = _view_smoothstep(_view_blend_raw) <= 0.5


## Living-world clock: once per frame while playing (not paused, no modal open)
## the area ticks the Clock, checks the sleep-hour auto-sleep, and refreshes
## the day/night look when the game hour has drifted a full bucket.
func _tick_world_clock(delta: float) -> void:
	if get_tree() == null or not get_tree().root.has_node("Clock"):
		return
	var clk := get_tree().root.get_node("Clock") as Node
	if not bool(clk.get("paused")) and not _any_modal_open():
		clk.call("advance", delta)
		_check_auto_sleep(clk)
	_refresh_daylight()


## Crossing into [sleep_hour, wake_hour) sends the angler home: sleep applied
## (wake hour from the bed hour), state pointed at the player house, autosaved,
## then the house scene. Once per area instance; also wakes when the player is
## already inside the house (the fresh instance still travels + spawns).
func _check_auto_sleep(clk: Node) -> void:
	if _sleep_applied:
		return
	var hour := float(clk.get("hour"))
	var sleep_hour := float(Game.tuning.get("sleep_hour", 2.0))
	var wake_hour := float(Game.tuning.get("wake_hour", 5.0))
	if hour < sleep_hour or hour >= wake_hour:
		return
	_sleep_applied = true
	Game.current_area_id = "player_house"
	Game.pending_spawn = Vector3(0.9, 0.0, -0.7)
	# Non-walk-off travel: drop any stale walk-off arrival facing.
	_pending_arrival_facing = Vector2.ZERO
	_apply_sleep(clk)
	Game.travel_to("res://game/scenes/player_house.tscn")


## The shared sleep routine both paths use: apply Clock.apply_sleep for the
## current hour (before/after midnight + wake hour live in Clock) and autosave
## exactly once to slot 0. Callers set any state the save must carry (the 2 AM
## path points Game at the player house first) and handle travel themselves:
## the 2 AM path travels after, the futon path is already home.
func _apply_sleep(clk: Node) -> void:
	clk.call("apply_sleep", float(clk.get("hour")))
	Game.autosave()


## Futon sleep (r3-C, playtest note 163847): E on the futon between 18:00 and
## 05:00 reuses the 2 AM auto-sleep path (Clock.apply_sleep + autosave) without
## the home trip — the angler is already in the house — then fades the room out
## and back in so the wake reads as morning, not a clock jump.
func _sleep_in_futon() -> void:
	if get_tree() == null or not get_tree().root.has_node("Clock"):
		return
	_apply_sleep(get_tree().root.get_node("Clock") as Node)
	_futon_wake_fade()


## Short fade-to-black and back (section C: "a short fade or the existing wake
## message"): the overlay rides the HUD layer, is bound to its own tween (so
## freeing the area mid-fade kills it), and never blocks the mouse.
func _futon_wake_fade() -> void:
	if _hud == null:
		return
	var fade := ColorRect.new()
	fade.color = Color(0.0, 0.0, 0.0, 0.0)
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(fade)
	var tw := fade.create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.3)
	tw.tween_interval(0.4)
	tw.tween_property(fade, "color:a", 0.0, 0.5)
	tw.tween_callback(fade.queue_free)


## Scan the area props for "interact" blocks and route each to its slot by
## the interact dict's "id": "radio" -> _radio_interact/_radio_pos (G3),
## everything else -> _futon_interact/_futon_pos (an omitted "id" stays "futon",
## the pre-G3 behaviour). Returns the futon interact dict, or {} when the area
## has none; the radio slots stay empty when there is no radio prop.
func _find_interact_prop(data: Dictionary) -> Dictionary:
	var futon: Dictionary = {}
	_radio_interact = {}
	_radio_pos = Vector3.INF
	for raw in data.get("props", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var p := raw as Dictionary
		var it: Variant = p.get("interact", null)
		if not (it is Dictionary):
			continue
		var id := str((it as Dictionary).get("id", "futon"))
		var pos: Variant = p.get("pos", null)
		var prop_pos: Vector3 = _arr_vec3(pos as Array) if typeof(pos) == TYPE_ARRAY and (pos as Array).size() == 3 else Vector3.INF
		if id == "radio":
			_radio_interact = it as Dictionary
			_radio_pos = prop_pos
		else:
			_futon_interact = it as Dictionary
			_futon_pos = prop_pos
			futon = it as Dictionary
	return futon


## Inside the futon's interact radius (data "radius_m", default 1.8 m).
func _near_futon() -> bool:
	if _futon_interact.is_empty() or _futon_pos == Vector3.INF or _angler == null:
		return false
	var radius := float(_futon_interact.get("radius_m", 1.8))
	var d := Vector2(
		_angler.global_position.x - _futon_pos.x,
		_angler.global_position.z - _futon_pos.z)
	return d.length() <= radius


## Inside the radio's interact radius (data "radius_m", default 1.9 m).
func _near_radio() -> bool:
	if _radio_interact.is_empty() or _radio_pos == Vector3.INF or _angler == null:
		return false
	var radius := float(_radio_interact.get("radius_m", 1.9))
	var d := Vector2(
		_angler.global_position.x - _radio_pos.x,
		_angler.global_position.z - _radio_pos.z)
	return d.length() <= radius


## The morning weather broadcast the radio reads: today's and tomorrow's
## forecasts through FactSheet.weather_sentence_for over the live Weather
## (G3 section 3). Subtitle-only for now; no TTS call yet.
func _radio_report_text() -> String:
	var root := get_tree().root if get_tree() != null else null
	if root == null or not root.has_node("Weather") or not root.has_node("FactSheet"):
		return ""
	var today := 0
	if root.has_node("Clock"):
		today = int(root.get_node("Clock").get("day"))
	var weather_node := root.get_node("Weather")
	var fact_sheet := root.get_node("FactSheet")
	var want_today := str(fact_sheet.call("weather_sentence_for", weather_node.call("forecast", today) as Array, "today"))
	var want_tomorrow := str(fact_sheet.call("weather_sentence_for", weather_node.call("forecast", today + 1) as Array, "tomorrow"))
	return "Morning Weather Report — %s %s" % [want_today, want_tomorrow]


## Show the weather report through the subtitle layer (Subtitles.show_line
## via the AskPanel's subtitle node; its default is 4 s, the two-sentence
## report gets 6 s). No TTS call yet (G3: subtitles only).
func _broadcast_weather_report() -> void:
	if _ask_panel == null or not _ask_panel.has_method("show_subtitle"):
		return
	_ask_panel.call("show_subtitle", _radio_report_text(), 6.0)


## True when the angler stands within WATER_SCOUT_RANGE_M of any water
## footprint in the area data, data-driven, never hard-coded: the "waters"
## array of boxes, a single "water" footprint box ({pos, size} in metres, the
## one-water areas like pond), or the "pond_lobes" ellipses (checked as their
## bounding boxes) — so every fishable area with water bounds works, not just
## multi-water maps.
func _near_water() -> bool:
	if _angler == null:
		return false
	var p := _angler.global_position
	var waters: Variant = _area_data_cache.get("waters", null)
	if waters is Array:
		for raw in waters as Array:
			if not (raw is Dictionary):
				continue
			var w := raw as Dictionary
			if _in_water_rect(p, float(w.get("min_x", 0.0)), float(w.get("max_x", 0.0)), float(w.get("min_z", 0.0)), float(w.get("max_z", 0.0))):
				return true
	var single: Variant = _area_data_cache.get("water", null)
	if single is Dictionary and not (single as Dictionary).is_empty():
		var box := single as Dictionary
		var pos: Variant = box.get("pos", null)
		var size: Variant = box.get("size", null)
		if pos is Array and size is Array and (pos as Array).size() >= 2 and (size as Array).size() >= 2:
			var pa := pos as Array
			var sa := size as Array
			var cx := float(pa[0])
			var cz := float(pa[2])
			if _in_water_rect(p, cx - float(sa[0]) * 0.5, cx + float(sa[0]) * 0.5, cz - float(sa[2]) * 0.5, cz + float(sa[2]) * 0.5):
				return true
	var lobes: Variant = _area_data_cache.get("pond_lobes", null)
	if lobes is Array:
		for raw in lobes as Array:
			if not (raw is Dictionary):
				continue
			var lobe := raw as Dictionary
			var lpos: Variant = lobe.get("pos", null)
			if lpos is Array and (lpos as Array).size() >= 2:
				var lp := lpos as Array
				var lx := float(lp[0])
				var lz := float(lp[2])
				if _in_water_rect(p, lx - float(lobe.get("rx", 0.0)), lx + float(lobe.get("rx", 0.0)), lz - float(lobe.get("rz", 0.0)), lz + float(lobe.get("rz", 0.0))):
					return true
	return false


## True when p lies within WATER_SCOUT_RANGE_M of the axis-aligned footprint
## box [min_x..max_x] x [min_z..max_z] (metres, area-local like the angler).
func _in_water_rect(p: Vector3, min_x: float, max_x: float, min_z: float, max_z: float) -> bool:
	return p.x >= min_x - WATER_SCOUT_RANGE_M and p.x <= max_x + WATER_SCOUT_RANGE_M \
			and p.z >= min_z - WATER_SCOUT_RANGE_M and p.z <= max_z + WATER_SCOUT_RANGE_M


## Wire-insect E action (skeleton, placeholder prose): the last resort of the
## interact chain — in a fishable area (area data "lanes"), when nothing else
## offered an E action, the angler is near water and the Fishing state is
## IDLE (not fishing), swing the bug net or flip a rock and record the find
## in FeatureStore.section("insects"): the helpers bump state["insects"], so
## passing the live section directly as the state puts the counts under
## section("insects")["insects"] (no temporary wrapper; Game.save rides it).
## The action that actually fired sets the next preference to the OTHER one
## (a net fallback to rock still alternates), and the HUD says what was found
## through the subtitle layer. Returns true when the press was consumed.
func _try_wire_insects() -> bool:
	if _lanes.is_empty() or not _near_water():
		return false
	var f: Node = get_tree().root.get_node("Fishing") if get_tree().root.has_node("Fishing") else null
	if f != null and str(f.get_state()) != "IDLE":
		return false
	var season := "spring"
	var hour := 12.0
	if get_tree().root.has_node("Clock"):
		var clk := get_tree().root.get_node("Clock") as Node
		season = str(clk.get("season_id"))
		hour = float(clk.get("hour"))
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	# Layout (kept deliberately): the live section itself is the state handed to
	# bug_catching / rock_flipping / fly_tying, so the helpers' state["insects"]
	# bumps land at section("insects")["insects"][id] — no temporary wrapper,
	# and Game.save() rides the section as-is.
	var store: Dictionary = _FeatureStoreScript.section("insects")
	var found := ""
	var found_via_net := false
	if _insect_scout_next_net:
		found = _BugCatchingScript.catch_flying(store, area_id, season, hour, rng)
		found_via_net = found != ""
		if not found_via_net:
			found = _RockFlippingScript.flip(store, area_id, season, rng)
	else:
		found = _RockFlippingScript.flip(store, area_id, season, rng)
		if found == "":
			found = _BugCatchingScript.catch_flying(store, area_id, season, hour, rng)
			found_via_net = found != ""
	if found != "":
		_insect_scout_next_net = not found_via_net
		_wire_insect_message("You found a %s." % found)
	else:
		_wire_insect_message("Nothing there but water.")
	return true


## One-shot HUD line for a wire-insect find: the subtitle layer (the same
## channel the radio report rides), falling back to the context hint.
func _wire_insect_message(text: String) -> void:
	if _ask_panel != null and _ask_panel.has_method("show_subtitle"):
		_ask_panel.call("show_subtitle", text, 4.0)
	elif _hud != null and _hud.has_method("set_context_hint"):
		_hud.call("set_context_hint", text)


## Inside the sleep window [sleep_from_hour, sleep_to_hour), wrapping past
## midnight by default (18:00 through 05:00, 05:00 excluded).
func _futon_sleep_window() -> bool:
	var from_hour := float(_futon_interact.get("sleep_from_hour", 18.0))
	var to_hour := float(_futon_interact.get("sleep_to_hour", 5.0))
	var hour := 12.0
	if get_tree() != null and get_tree().root.has_node("Clock"):
		hour = float(get_tree().root.get_node("Clock").get("hour"))
	if to_hour > from_hour:
		return hour >= from_hour and hour < to_hour
	return hour >= from_hour or hour < to_hour


## Re-apply the day/night daylight blend when the game hour has drifted a full
## bucket (~0.15 game hour) since the last application, or on demand (force:
## after a season change resets the palette). Interiors have no sun: they run
## the interior clock path instead (window lights, ambient, shoji albedos —
## shoji job, docs/design/2026-12-18-shoji-night.md); the flat season look of
## the interior environment itself stays untouched.
func _refresh_daylight(force: bool = false) -> void:
	if get_tree() == null or not get_tree().root.has_node("Clock"):
		return
	var hour := float(get_tree().root.get_node("Clock").get("hour"))
	if _sun == null:
		if not force and is_equal_approx(hour, _last_daylight_hour):
			return
		_last_daylight_hour = hour
		_apply_interior_daylight(hour)
		return
	if _env == null:
		return
	# Every frame (Topher 2026-12-16): the sun path moves the light, and the old
	# 0.15 h throttle (~6 real seconds) made shadows tick. apply_daylight is a
	# cached keyframe lookup plus a few property sets.
	if not force and is_equal_approx(hour, _last_daylight_hour):
		# The weather tint rides EVERY frame, not just the hour ticks: with the
		# clock paused (or a weather change mid-hour) the hour gate below would
		# starve the tint. SceneLook.apply_weather is idempotent (it multiplies
		# from the captured daylight base), so re-applying without a fresh
		# apply_daylight is safe.
		if _weather_fx != null:
			_weather_fx.call("apply", _look)
		return
	_last_daylight_hour = hour
	_look.apply_daylight(hour)
	# Right behind the daylight reset: apply_daylight rebuilds sun/ambient from
	# the captured base, so the tint must be re-applied after it every frame.
	if _weather_fx != null:
		_weather_fx.call("apply", _look)
	# Falls-colour: the sheet emission follows the same daylight keyframe as the
	# water shader, so the teal survives warm sunlight and dims to night.
	if not _fall_mats.is_empty():
		var wmul := SceneLook.water_daylight_mul(hour)
		for fm in _fall_mats:
			if fm != null:
				fm.set_shader_parameter("daylight_mul", wmul)
	_apply_pool_lights(hour)
	_update_god_rays(hour)


## Canopy god-ray fans (2026-12-23 HD-2D atmosphere research): 3 crossed
## additive fan quads (game/shaders/fake_god_rays.gdshader) descending across
## the focal pool of every area listed in look.json "god_ray_areas" (the pool
## comes from the area's water data: "pool"/"marsh", else the largest water
## box). Intensity is pushed by _update_god_rays() on every daylight refresh
## (0.0 at night).
func _build_god_rays(data: Dictionary) -> void:
	var areas: Variant = SceneLook.load_look().get("god_ray_areas", [])
	if not (areas is Array) or not (areas as Array).has(area_id):
		return
	var focal := _focal_water(data)
	if focal.is_empty():
		return
	var cx := (float(focal.get("min_x", 0.0)) + float(focal.get("max_x", 0.0))) * 0.5
	var cz := (float(focal.get("min_z", 0.0)) + float(focal.get("max_z", 0.0))) * 0.5
	var level := float(focal.get("level", 0.0))
	var span_x := float(focal.get("max_x", 0.0)) - float(focal.get("min_x", 0.0))
	var span_z := float(focal.get("max_z", 0.0)) - float(focal.get("min_z", 0.0))
	var hour := 8.0
	if get_tree() != null and get_tree().root.has_node("Clock"):
		hour = float(get_tree().root.get_node("Clock").get("hour"))
	var base := SceneLook.god_ray_intensity(hour)
	var fan_h := 5.0
	var fan_w := clampf(minf(span_x, span_z) * 0.75, 3.0, 12.0)
	var holder := Node3D.new()
	holder.name = "GodRays"
	add_child(holder)
	var factors: Array[float] = [1.0, 0.8, 0.65]
	for i in 3:
		var pm := PlaneMesh.new()
		pm.size = Vector2(fan_w, fan_h)
		var mi := MeshInstance3D.new()
		mi.name = "GodRay_%d" % i
		mi.mesh = pm
		var mat := SceneLook.god_ray_material()
		mi.material_override = mat
		# Near-vertical fans leaning 20 degrees off vertical, crossed 60 deg
		# apart around the pool centre; the shafts descend with the quad.
		mi.rotation_degrees = Vector3(-70.0, 60.0 * float(i), 0.0)
		mi.position = Vector3(cx, level + fan_h * 0.42, cz)
		holder.add_child(mi)
		_god_ray_mats.append(mat)
		_god_ray_base.append(factors[i])
		_mat_set_god_ray_intensity(mat, base * factors[i])


## Localized fog pockets (2026-12-23 HD-2D atmosphere research): one gentle
## FogVolume over the focal pocket of every area in look.json "fog_pocket_
## areas" (cascade plunge pool, reed marsh pocket). Global volumetric fog
## stays at density 0.0; these pockets are the only visible fog.
func _build_fog_pockets(data: Dictionary) -> void:
	var areas: Variant = SceneLook.load_look().get("fog_pocket_areas", [])
	if not (areas is Array) or not (areas as Array).has(area_id):
		return
	var focal := _focal_water(data)
	if focal.is_empty():
		return
	var cx := (float(focal.get("min_x", 0.0)) + float(focal.get("max_x", 0.0))) * 0.5
	var cz := (float(focal.get("min_z", 0.0)) + float(focal.get("max_z", 0.0))) * 0.5
	var level := float(focal.get("level", 0.0))
	var height := float(SceneLook.load_look().get("fog_pocket_height_m", 0.55))
	# The footprint shrinks 1 m inside the water box and the volume dips 0.3 m
	# below the surface, so the FogMaterial's soft edge fade hides the borders.
	_look.build_fog_pocket(
		self, "FogPocket_" + str(focal.get("id", "focal")),
		Vector3(cx, level + height * 0.5 - 0.15, cz),
		Vector3(
			maxf(float(focal.get("max_x", 0.0)) - float(focal.get("min_x", 0.0)) - 2.0, 1.0),
			height + 0.3,
			maxf(float(focal.get("max_z", 0.0)) - float(focal.get("min_z", 0.0)) - 2.0, 1.0)))


## The focal water of an area: the "pool"/"marsh" water when present, else
## the largest water footprint (god-ray fans + fog pockets hang over it).
func _focal_water(data: Dictionary) -> Dictionary:
	var waters: Variant = data.get("waters", null)
	if not (waters is Array):
		return {}
	var best: Dictionary = {}
	var best_area := -1.0
	for raw in waters as Array:
		if not (raw is Dictionary):
			continue
		var w := raw as Dictionary
		var wid := str(w.get("id", ""))
		if wid == "pool" or wid == "marsh":
			return w
		var a := (float(w.get("max_x", 0.0)) - float(w.get("min_x", 0.0))) \
				* (float(w.get("max_z", 0.0)) - float(w.get("min_z", 0.0)))
		if a > best_area:
			best_area = a
			best = w
	return best


## One god-ray fan material's intensity (shared by build + daylight refresh).
func _mat_set_god_ray_intensity(mat: ShaderMaterial, value: float) -> void:
	if mat != null:
		mat.set_shader_parameter("intensity", value)


## Push the current daylight god-ray intensity into every fan material.
func _update_god_rays(hour: float) -> void:
	if _god_ray_mats.is_empty():
		return
	var base := SceneLook.god_ray_intensity(hour)
	for i in _god_ray_mats.size():
		_mat_set_god_ray_intensity(_god_ray_mats[i], base * _god_ray_base[i])


func _process_aim_and_cast(delta: float) -> void:
	if _any_modal_open() or _lanes.is_empty():
		return
	var f := get_tree().root.get_node("Fishing") if get_tree().root.has_node("Fishing") else null
	if f == null:
		return
	var st: String = f.get_state()
	var cast_pressed: bool = Input.is_action_pressed("cast")
	var cast_just_pressed: bool = cast_pressed and not _cast_was_pressed
	var cast_just_released: bool = not cast_pressed and _cast_was_pressed
	_cast_was_pressed = cast_pressed

	if st != "FIGHTING":
		f.rod_angle_input = 0.0

	if st == "IDLE":
		if not _angler.is_moving:
			var ax := Input.get_axis("aim_left", "aim_right")
			var az := Input.get_axis("aim_up", "aim_down")
			if absf(ax) > 0.01 or absf(az) > 0.01:
				var spd := float(Game.tuning.get("aim_reticle_speed_mps", 4.2))
				# Screen-space keys (x right, y down) become world x/z for the camera yaw.
				var aim_in := CameraZones.screen_input_to_world(Vector2(ax, az), _angler.camera_yaw_rad)
				_aim_desired += Vector3(aim_in.x, 0.0, aim_in.y) * spd * delta
			_aim_desired = f.preview_aim(_angler.global_position, _aim_desired)
		if cast_just_pressed:
			f.lock_aim(_angler.global_position, _aim_desired)
			_lock_wait_release = true
			return
	elif st == "RISING":
		if cast_just_pressed:
			f.strike()
			return
	elif st == "AIMING":
		if Input.is_action_just_pressed("cancel_cast"):
			_lock_wait_release = false
			f.cancel_aim()
			return
		if _lock_wait_release:
			if not cast_pressed:
				_lock_wait_release = false
			return
		if f.is_relaxed_cast():
			if cast_just_pressed:
				f.start_swing()
			elif cast_just_released and bool(f.get_cast_phase().get("swinging", false)):
				f.release_swing(_angler.global_position)
			return
		if cast_just_pressed:
			f.start_swing()
		elif cast_just_released and bool(f.get_cast_phase().get("swinging", false)):
			f.release_swing(_angler.global_position)
	elif st == "DRIFTING":
		# Rod-tip height control (R3): keep the tip high for a clean dead drift.
		# Keyboard: aim_up lifts the tip (rate scales with delta).
		var tip_key_rate: float = float(Game.tuning.get("rod_tip_key_rate", 0.5))
		var tip_mouse_per_px: float = float(Game.tuning.get("rod_tip_mouse_per_px", 0.001))
		var tip_axis := Input.get_axis("aim_down", "aim_up")
		if absf(tip_axis) > 0.01:
			f.rod_tip_height = clampf(float(f.rod_tip_height) + tip_axis * delta * tip_key_rate, 0.0, 1.0)
		# Mouse: pixel delta applied directly (frame-rate independent), mouse up lifts.
		if _last_device == "mouse":
			var md_y: float = _mouse_screen_pos.y - _mouse_prev_y
			if absf(md_y) > 0.1:
				f.rod_tip_height = clampf(float(f.rod_tip_height) - md_y * tip_mouse_per_px, 0.0, 1.0)
		if Input.is_action_just_pressed("cancel_cast"):
			f.cancel_aim()
	elif st == "FIGHTING":
		var ax := Input.get_axis("aim_left", "aim_right")
		if absf(ax) > 0.05:
			f.rod_angle_input = clampf(ax, -1.0, 1.0)
		elif _last_device == "mouse":
			if _fight_mouse_mode() == "relative":
				f.rod_angle_input = _fight_mouse_rod
			else:
				var vp_w: float = get_viewport().get_visible_rect().size.x if get_viewport() != null else 1280.0
				if vp_w <= 0.0:
					vp_w = 1280.0
				f.rod_angle_input = fight_mouse_screen_angle(_mouse_screen_pos.x, vp_w)
		else:
			f.rod_angle_input = 0.0


## Fight mouse steering mode: "relative" (captured swing) or "screen"
## (absolute mouse position); defaults to "relative".
func _fight_mouse_mode() -> String:
	return str(Game.tuning.get("fight_mouse_steer_mode", "relative"))


## Pixels of mouse travel that sweep the relative-mode rod from edge to edge.
func _fight_mouse_sens() -> float:
	return float(Game.tuning.get("fight_mouse_sensitivity_px_per_full", 220.0))


## Screen-absolute steering: map the mouse x across the viewport onto [-1, 1]
## (centre -> 0, edges -> ±1, outside clamps).
static func fight_mouse_screen_angle(mouse_x: float, viewport_width: float) -> float:
	return clampf((mouse_x - viewport_width * 0.5) / maxf(1.0, viewport_width * 0.5), -1.0, 1.0)


## Relative (captured) steering: integrate one mouse delta into [-1, 1].
## Clamping at the edge discards the excess => a reverse responds at once.
static func fight_mouse_relative_step(current: float, delta_x: float, sensitivity_px: float) -> float:
	return clampf(current + delta_x / maxf(1.0, sensitivity_px), -1.0, 1.0)


## Capture the mouse for a relative-mode fight. No-op in headless runs (the
## editor/CI has no cursor to capture) so mouse_mode stays VISIBLE.
func _capture_fight_mouse() -> void:
	if _fight_mouse_captured:
		return
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	_fight_mouse_captured = true


func _release_fight_mouse_capture() -> void:
	if not _fight_mouse_captured:
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_fight_mouse_captured = false


func _any_modal_open() -> bool:
	if _pause_menu != null and _pause_menu.get("is_open") == true:
		return true
	if _notebook_panel != null and _notebook_panel.get("is_open") == true:
		return true
	if _shop_panel != null:
		var sb := _shop_panel.get_node_or_null("ShopBox") as Control
		if sb != null and sb.visible:
			return true
	if _ask_panel != null:
		var ab := _ask_panel.get_node_or_null("AskBox") as Control
		if ab != null and ab.visible:
			return true
	for biz_id in _biz_panels:
		var bp: Node = _biz_panels[biz_id]
		if bp != null and is_instance_valid(bp) and bp.has_method("is_open") and bool(bp.call("is_open")):
			return true
	return false


## Close the OPEN custom business panels; true only when at least one was
## open (the pause key consumes the press only then — a cached-but-closed
## panel must never swallow a pause).
func _close_biz_panels() -> bool:
	var any_closed := false
	for biz_id in _biz_panels:
		var bp: Node = _biz_panels[biz_id]
		if bp == null or not is_instance_valid(bp) or not bp.has_method("is_open"):
			continue
		if not bool(bp.call("is_open")):
			continue
		if bp.has_method("close"):
			bp.call("close")
		any_closed = true
	return any_closed


## Open a business record: panel "shop" (or empty) rides the shared shop
## panel in business mode (title + sells filter); any other panel is a
## res:// scene instanced once per business, which must implement
## open(id) / close() / is_open() (the modal contract, see _any_modal_open).
func _open_business(biz: Dictionary) -> void:
	var biz_id := str(biz.get("id", ""))
	var panel := str(biz.get("panel", "shop"))
	if panel == "" or panel == "shop":
		if _shop_panel != null:
			_shop_panel.call("open_business", biz_id)
		return
	var scene := load(panel) as PackedScene
	if scene == null:
		push_warning("AreaBase: business panel scene missing: " + panel)
		return
	var inst: Node = _biz_panels.get(biz_id) as Node
	if inst == null or not is_instance_valid(inst):
		inst = scene.instantiate()
		inst.name = "BusinessPanel_" + biz_id
		add_child(inst)
		_biz_panels[biz_id] = inst
	if inst.has_method("open"):
		inst.call("open", biz_id)
	else:
		push_warning("AreaBase: business panel scene '%s' violates the open(id)/close()/is_open() contract" % panel)


## The B/shop key handler: toggle the shop panel. The nearest NPC's
## shop_role wins (a multi-NPC town has a tackle shop AND a fish market);
## with no shop NPC in range the area's own shop mode ("shop_area") is the
## clean fallback. The role is a business id: open that business (shared shop
## panel with its title and sells filter, or its own panel scene); roles
## without a business record keep the legacy open_mode path.
func _shop_action() -> void:
	if _shop_panel == null:
		return
	var sb := _shop_panel.get_node_or_null("ShopBox") as Control
	if sb != null and sb.visible:
		_shop_panel.call("close")
		return
	var near_id := _nearest_npc(3.0)
	var mode := _npc_shop_role(near_id) if near_id != "" else ""
	if mode == "" and _is_shop_area():
		mode = _area_shop_mode()
	if mode != "":
		var biz: Dictionary = _businesses().for_id(mode)
		if biz.is_empty():
			_shop_panel.call("open_mode", mode)
		else:
			_open_business(biz)
	else:
		_shop_panel.call("open")


func _nearest_signpost(max_dist: float = 2.0) -> Dictionary:
	if _angler == null:
		return {}
	var best: Dictionary = {}
	var best_d := max_dist
	for sp in _signposts:
		var p: Vector3 = sp["world_pos"]
		var d := _angler.global_position.distance_to(p)
		if d < best_d:
			best_d = d
			best = sp
	return best


func _nearest_npc(max_dist: float = 2.5) -> String:
	if _angler == null:
		return ""
	var best_id := ""
	var best_d := max_dist
	for nid in _npcs.keys():
		var cs := _npcs[nid] as Node3D
		if cs == null:
			continue
		var d := _angler.global_position.distance_to(cs.global_position)
		if d < best_d:
			best_d = d
			best_id = str(nid)
	return best_id


func _action_label(kind: String) -> String:
	if kind == "cast":
		return "LMB" if _last_device == "mouse" else ("RT/A" if _last_device == "gamepad" else "SPACE")
	if kind == "cancel":
		return "B" if _last_device == "gamepad" else "X"
	if kind == "steer":
		return "mouse" if _last_device == "mouse" else ("Right Stick" if _last_device == "gamepad" else "Left/Right Arrows")
	if kind == "sasoi":
		return "RMB" if _last_device == "mouse" else ("RB" if _last_device == "gamepad" else "Q")
	return ""


## The shop_role of an NPC from its data json ("" when the NPC has no shop).
## Cached per NPC id: _update_context_hint asks this every frame.
func _npc_shop_role(npc_id: String) -> String:
	if _npc_shop_roles.has(npc_id):
		return str(_npc_shop_roles[npc_id])
	var path := "res://data/npc/%s.json" % npc_id
	var role := ""
	if FileAccess.file_exists(path):
		role = str(DataLoader.load_dict(path, []).get("shop_role", ""))
	_npc_shop_roles[npc_id] = role
	return role


## True when the area data sets "shop_area": true — the data-driven check
## every shop gate and hint reads (no area ids hard-coded).
func _is_shop_area() -> bool:
	return bool(_area_data_cache.get("shop_area", false))


## The area's shop mode: the shop_role of the first NPC in the area data that
## runs a shop ("fish_market" = sell-only), or "" for the full trading post.
func _area_shop_mode() -> String:
	for raw in _area_data_cache.get("npcs", []):
		var role := _npc_shop_role(str(raw))
		if role != "":
			return role
	return ""


## The B-shortcut context text for a shop role: sell fish at the fish market,
## buy tackle at the tackle shop, plain "B shop" for a full trading post.
func _shop_action_text(role: String) -> String:
	match role:
		"fish_market":
			return "B sell fish"
		"tackle":
			return "B buy tackle"
		"":
			return "B shop"
	return "B shop"


func _update_context_hint(_delta: float) -> void:
	if _angler != null:
		var f_chk := get_tree().root.get_node("Fishing") if get_tree().root.has_node("Fishing") else null
		var is_aim: bool = f_chk != null and str(f_chk.get_state()) == "AIMING"
		_angler.set_physics_process(not _any_modal_open() and not is_aim)
	if _hud == null or not _hud.has_method("set_context_hint"):
		return
	if _any_modal_open():
		_hud.call("set_context_hint", "")
		return
	var f := get_tree().root.get_node("Fishing") if get_tree().root.has_node("Fishing") else null
	if f != null:
		var st: String = f.get_state()
		if st != "DRIFTING":
			_tip_hint_zone = "good"
		if st == "AIMING":
			if f.is_relaxed_cast():
				_hud.call("set_context_hint", "Relaxed Cast: hold/release %s · %s unlock" % [_action_label("cast"), _action_label("cancel")])
			elif bool(f.get_cast_phase().get("swinging", false)):
				_hud.call("set_context_hint", "Release on green! · %s cancel" % _action_label("cancel"))
			else:
				var hold_txt := "Click & hold" if _last_device == "mouse" else ("Hold " + _action_label("cast"))
				_hud.call("set_context_hint", "%s to swing, release on green · %s unlock" % [hold_txt, _action_label("cancel")])
			return
		elif st == "RISING":
			_hud.call("set_context_hint", "%s strike!" % _action_label("cast"))
			return
		elif st == "FIGHTING":
			if f.is_fish_surging():
				_hud.call("set_context_hint", "SURGE! Ease rod to center!")
			else:
				_hud.call("set_context_hint", "Pull opposite with %s (ease on surge)" % _action_label("steer"))
			return
		elif st == "CAUGHT":
			_hud.call("set_context_hint", "K keep · R release")
			return
		elif st == "DRIFTING":
			var band_low: float = float(Game.tuning.get("drag_tip_band_low", 0.55))
			var band_high: float = float(Game.tuning.get("drag_tip_band_high", 0.85))
			var tip: float = clampf(float(f.get_rod_tip_height()), 0.0, 1.0)
			var margin: float = 0.02
			var zone: String = _tip_hint_zone
			if zone == "low":
				if tip >= band_low + margin:
					zone = "high" if tip >= band_high + margin else "good"
			elif zone == "high":
				if tip <= band_high - margin:
					zone = "low" if tip <= band_low - margin else "good"
			else:
				if tip <= band_low - margin:
					zone = "low"
				elif tip >= band_high + margin:
					zone = "high"
			_tip_hint_zone = zone
			var hint: String
			match zone:
				"low":
					hint = "Tip too low: line dragging · %s sasoi · %s lift" % [_action_label("sasoi"), _action_label("cancel")]
				"high":
					hint = "Tip too high: fly skating · %s sasoi · %s lift" % [_action_label("sasoi"), _action_label("cancel")]
				_:
					hint = "Tip just right: dead drift · %s sasoi · %s lift" % [_action_label("sasoi"), _action_label("cancel")]
			_hud.call("set_context_hint", hint)
			return
		elif st == "CASTING":
			_hud.call("set_context_hint", "Watching drift... (%s lift)" % _action_label("cancel"))
			return
	# Station hints ride the SAME priority as the E path (_unhandled_input
	# checks stations first): at a station spot the HUD must name the station,
	# never a futon/radio hint the E press would shadow.
	var st_hint := _nearest_station(2.0)
	if not st_hint.is_empty():
		_hud.call("set_context_hint", "E %s" % str(st_hint.get("label", "use")))
		return
	if _near_camp_chair():
		var idle := _idle_node()
		var sitting: bool = idle != null and bool(idle.get("active"))
		_hud.call("set_context_hint", "E stand up (idle fishing)" if sitting else "E sit & idle fish")
		return
	if _near_futon():
		var sleep_label := str(_futon_interact.get("label", "Sleep until morning"))
		var tired_label := str(_futon_interact.get("not_tired_text", "Not tired yet"))
		_hud.call("set_context_hint", "E %s" % (sleep_label if _futon_sleep_window() else tired_label))
		return
	if _near_radio():
		_hud.call("set_context_hint", "E %s" % str(_radio_interact.get("label", "Listen to weather report")))
		return
	var sp := _nearest_signpost(2.0)
	if not sp.is_empty():
		if str(sp.get("status", "open")) == "closed":
			_hud.call("set_context_hint", str(sp.get("message", str(sp.get("label", "Trail")) + " — not open yet")))
		else:
			_hud.call("set_context_hint", "E travel to %s" % str(sp.get("label", "area")))
		return
	var door := _nearest_door()
	if not door.is_empty():
		_hud.call("set_context_hint", "E %s %s" % [str(door.get("verb", "enter")), str(door.get("label", "the room"))])
		return
	var nid := _nearest_npc(2.5)
	if nid != "":
		var hint := "E talk"
		var near_role := _npc_shop_role(nid)
		if near_role != "":
			var biz_title := str(_businesses().for_id(near_role).get("title", ""))
			if biz_title != "":
				hint = "E talk · B %s" % biz_title
			else:
				hint = "E talk · %s" % _shop_action_text(near_role)
		elif _is_shop_area():
			hint = "E talk · B shop"
		_hud.call("set_context_hint", hint)
		return
	if not _lanes.is_empty():
		var lock_txt := "Click to lock aim" if _last_device == "mouse" else ("Press %s to lock aim" % _action_label("cast"))
		_hud.call("set_context_hint", "%s · Shift sprint · H check hatch · Tab notebook · Esc menu" % lock_txt)
	else:
		var shop_hint := _shop_action_text(_area_shop_mode()) if _area_shop_mode() != "" else "B shop"
		_hud.call("set_context_hint", "%s · Shift sprint · Tab notebook · Esc menu" % shop_hint)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("notebook"):
		if _notebook_panel != null:
			_notebook_panel.call("toggle")
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("pause"):
		if _close_biz_panels():
			# An open custom business panel is a modal: pause closes it first.
			get_viewport().set_input_as_handled()
			return
		if _ask_panel != null and (_ask_panel.get_node_or_null("AskBox") as Control).visible:
			_ask_panel.call("close")
			set_talking_npc("")
		elif _shop_panel != null and (_shop_panel.get_node_or_null("ShopBox") as Control).visible:
			_shop_panel.call("close")
		elif _notebook_panel != null and _notebook_panel.get("is_open") == true:
			_notebook_panel.call("close")
		elif _pause_menu != null:
			_pause_menu.call("toggle")
		get_viewport().set_input_as_handled()
		return
	if _any_modal_open():
		return
	if event.is_action_pressed("shop") and _shop_panel != null:
		_shop_action()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		var st_near := _nearest_station(2.0)
		if not st_near.is_empty():
			_open_station(st_near)
			get_viewport().set_input_as_handled()
			return
		if _near_futon():
			if _futon_sleep_window():
				_sleep_in_futon()
			get_viewport().set_input_as_handled()
			return
		if _near_radio():
			_broadcast_weather_report()
			get_viewport().set_input_as_handled()
			return
		if _near_camp_chair():
			var idle := _idle_node()
			if idle != null:
				if bool(idle.get("active")):
					idle.call("stop")
				else:
					idle.call("start", area_id, _idle_lane_id, "keep")
				get_viewport().set_input_as_handled()
			return
		var sp := _nearest_signpost(2.0)
		if not sp.is_empty():
			# Closed exits never travel (Pillar 5: "not open yet", not a lock).
			if str(sp.get("status", "open")) != "closed":
				if sp.has("target_spawn") and typeof(sp["target_spawn"]) == TYPE_ARRAY \
						and (sp["target_spawn"] as Array).size() == 3:
					Game.pending_spawn = _arr_vec3(sp["target_spawn"])
				# Non-walk-off travel: drop any stale walk-off arrival facing so
				# it cannot leak onto the signpost arrival.
				_pending_arrival_facing = Vector2.ZERO
				# Seamless edge: the E-at-signpost fallback rides the attached
				# TransitionManager fade when one exists, else the legacy fade.
				Game.travel_to_seamless(str(sp.get("target_scene", "res://game/scenes/town.tscn")))
				get_viewport().set_input_as_handled()
			return
		var door := _nearest_door()
		if not door.is_empty():
			var ts: Variant = door.get("target_spawn", null)
			if typeof(ts) == TYPE_ARRAY and (ts as Array).size() == 3:
				Game.pending_spawn = _arr_vec3(ts as Array)
			# Non-walk-off travel: drop any stale walk-off arrival facing.
			_pending_arrival_facing = Vector2.ZERO
			Game.travel_to(str(door.get("target_scene", "")))
			get_viewport().set_input_as_handled()
			return
		var nid := _nearest_npc(2.8)
		if nid != "":
			Game.open_ask_panel(nid)
			get_viewport().set_input_as_handled()
			return
		if _is_shop_area() and _shop_panel != null:
			var mode := _area_shop_mode()
			if mode != "":
				var biz: Dictionary = _businesses().for_id(mode)
				if biz.is_empty():
					_shop_panel.call("open_mode", mode)
				else:
					_open_business(biz)
			else:
				_shop_panel.call("open")
			get_viewport().set_input_as_handled()
			return
		if _try_wire_insects():
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed("hatch_check") and not _lanes.is_empty():
		if get_tree().root.has_node("Hatch"):
			get_tree().root.get_node("Hatch").inspect(area_id, "flip_rock")
		get_viewport().set_input_as_handled()
		return

	var f := get_tree().root.get_node("Fishing") if get_tree().root.has_node("Fishing") else null
	if f == null:
		return
	var st: String = f.get_state()
	if event.is_action_pressed("keep_fish") and st == "CAUGHT":
		f.resolve_catch(true)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("release_fish") and st == "CAUGHT":
		f.resolve_catch(false)
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("sasoi") and st == "DRIFTING":
		f.sasoi_pulse()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_pressed("cancel_cast") and (st == "AIMING" or st == "DRIFTING"):
		f.cancel_aim()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion and (st == "IDLE" or st == "FIGHTING") and _camera != null:
		var mm := event as InputEventMouseMotion
		var origin: Vector3 = _camera.project_ray_origin(mm.position)
		var dir: Vector3 = _camera.project_ray_normal(mm.position)
		var water_plane := Plane(Vector3.UP, 0.0)
		var hit = water_plane.intersects_ray(origin, dir)
		if hit != null and st == "IDLE":
			var hit_point := hit as Vector3
			var wy := Fishing.water_y_at(hit_point.x, hit_point.z)
			if not is_nan(wy):
				var wet_plane := Plane(Vector3.UP, wy)
				var wet_hit = wet_plane.intersects_ray(origin, dir)
				if wet_hit != null:
					_aim_desired = wet_hit as Vector3
					return
			_aim_desired = hit_point


func set_talking_npc(npc_id: String) -> void:
	_talking_npc = _npcs.get(npc_id, null) as CharacterSprite


## Tilt-shift DOF (docs/archive/art/hd2d-look-target.md trait 1): place the sharp band from
## `focus_pos` (the fly / aim point) and `near_subject_pos` (the angler)
## relative to the camera. THE shipping DOF entry point: the game's _process
## calls it every frame, tests call it directly. Both distances glide onto
## their targets over look.json `dof_focus_smooth_s` (~0.25 s) so the band
## follows the fly without popping; the first call after the area enters the
## tree applies exactly (no smoothing). The band shape depends on the active
## mode (Game meta "dof_focus_mode" wins over look.json `dof_focus_mode`,
## read fresh every call): "split" runs the sharp zone from just in front of
## the nearer of subject/focus to just behind the focus, "offset" slides one
## even zone `dof_focus_offset_m` from the focus toward the camera. Edges are
## clamped to [dof_near_distance, dof_far_distance] (floors/ceilings).
## `idle` tells the band the angler is NOT actively fishing (Fishing state
## other than AIMING/DRIFTING/RISING/FIGHTING; the game's _process derives it
## from the same state it reads for the camera and passes true): then the far
## edge glides out to focus distance + dof_idle_band_far_m so the water ahead
## stays readable, while the near edge keeps the mode's formula. Direct API
## callers passing a distinct focus point (fly/aim) leave it false. The blend
## between the two far-edge formulas glides on the same ~0.25 s clock as the
## distances, so an IDLE <-> fishing switch ramps instead of popping. `view_blend` is the
## two-view fishing-view progress (0 = walk view): past 0 the sharp band is widened to cover the
## WHOLE angler (feet to hat) plus the focus point, so the overhead camera never blurs the hat,
## and the NEAR blur fades off (the overhead camera must not blur the foreground/pier/aim
## marker); the walk view keeps today's band exactly.
func update_dof_focus(focus_pos: Vector3, near_subject_pos: Vector3, delta: float = 0.016, idle: bool = false, view_blend: float = 0.0) -> void:
	if _camera == null or _look == null:
		return
	var dist: float = _camera.global_position.distance_to(focus_pos)
	var subject_dist: float = _camera.global_position.distance_to(near_subject_pos)
	var smooth_s: float = maxf(0.001, _look.dof_focus_smooth_s())
	# Clamp the step: a long/stalled frame must not jump most of the glide.
	var step: float = minf(0.5, delta / smooth_s)
	if _dof_dist_smooth < 0.0:
		_dof_dist_smooth = dist
	else:
		_dof_dist_smooth = lerpf(_dof_dist_smooth, dist, step)
	if _dof_subject_smooth < 0.0:
		_dof_subject_smooth = subject_dist
	else:
		_dof_subject_smooth = lerpf(_dof_subject_smooth, subject_dist, step)
	var blend_target: float = 1.0 if idle else 0.0
	if _dof_idle_blend < 0.0:
		_dof_idle_blend = blend_target
	else:
		_dof_idle_blend = lerpf(_dof_idle_blend, blend_target, step)
	# Fishing view (blend > 0): the sharp band must span feet, hat and the focus point
	# (aim/fly); (-1, -1) leaves the band untouched.
	var cover_lo := -1.0
	var cover_hi := -1.0
	if view_blend > 0.0 and _camera != null:
		var hat_dist: float = _camera.global_position.distance_to(
				near_subject_pos + Vector3.UP * _angler_top_height_m())
		cover_lo = minf(minf(dist, subject_dist), hat_dist)
		cover_hi = maxf(maxf(dist, subject_dist), hat_dist)
	_apply_dof_band(_dof_dist_smooth, _dof_subject_smooth, _dof_idle_blend, cover_lo, cover_hi, view_blend)


## Focus target for the DOF band: the fly while DRIFTING/RISING/FIGHTING
## (during a fight `drift.fly_pos` stays parked at the hook), the aim
## reticle while AIMING, the angler otherwise — the angler's origin
## (feet), not the chest point the camera looks at: the brief says "the
## angler", and the ~0.4 m depth difference is far inside the band edges.
func _dof_focus_point(fishing_state: String) -> Vector3:
	var target: Vector3 = _angler.global_position
	var f := get_tree().root.get_node("Fishing") if get_tree().root.has_node("Fishing") else null
	if f != null:
		if fishing_state == "DRIFTING" or fishing_state == "RISING" or fishing_state == "FIGHTING":
			target = f.drift.fly_pos
		elif fishing_state == "AIMING":
			target = f.get_aim_pos()
	return target


## The active DOF focus mode, read fresh every call so a scenario can switch
## it live: Game meta "dof_focus_mode" wins over look.json `dof_focus_mode`.
func _dof_mode() -> String:
	var g := get_tree().root.get_node_or_null("Game")
	if g != null and g.has_meta("dof_focus_mode"):
		return str(g.get_meta("dof_focus_mode"))
	return _look.dof_focus_mode()


## Write the near/far blur edges from the smoothed focus distance `df`,
## smoothed subject distance `ds` and the smoothed idle blend `idle_blend`
## (0 = actively fishing, 1 = idle), clamped to the floors/ceilings from
## look.json (dof_near_distance / dof_far_distance) so tuning look.json stays
## live. The near edge always keeps the active mode's formula. The far edge
## blends from the mode's formula (focus on the fly/aim) at 0 to
## df + dof_idle_band_far_m (the angler's distance + the idle band, focus on
## the angler) at 1; the blend glides on the same ~0.25 s clock as the
## distances, so an IDLE <-> fishing switch ramps instead of popping. `cover_lo`/`cover_hi`
## (set together, >= 0) force the sharp band to span that world-distance range (the fishing
## view's feet-to-hat + aim/fly coverage); they only widen the band, never shrink it.
## `view_blend` > 0 scales the near edge toward 0 (the near DOF blur fades off in the
## fishing view; the floor still applies); 0 = walk view, today's band unchanged.
func _apply_dof_band(df: float, ds: float, idle_blend: float = 0.0, cover_lo: float = -1.0, cover_hi: float = -1.0, view_blend: float = 0.0) -> void:
	var attr := _camera.attributes as CameraAttributesPractical
	if attr == null:
		return
	var far_active: float
	var near_edge: float
	if _dof_mode() == "offset":
		var c: float = maxf(0.5, df - _look.dof_focus_offset_m())
		far_active = c + _look.dof_focus_band_m()
		near_edge = maxf(0.5, c - _look.dof_focus_band_m())
	else:
		far_active = df + _look.dof_band_far_m()
		near_edge = maxf(0.5, minf(ds, df) - _look.dof_band_near_m())
	var far_edge: float = lerpf(far_active, df + _look.dof_idle_band_far_m(), idle_blend)
	if cover_lo >= 0.0 and cover_hi > cover_lo:
		near_edge = minf(near_edge, cover_lo)
		far_edge = maxf(far_edge, cover_hi)
	if view_blend > 0.0:
		# Fishing view: the near blur fades off (the overhead camera sees the pier
		# and aim marker up close; blurring them is the reported fault).
		near_edge *= 1.0 - view_blend
	attr.dof_blur_far_distance = minf(_look.dof_far_edge_ceiling(), far_edge)
	attr.dof_blur_near_distance = maxf(_look.dof_near_edge_floor(), minf(far_edge, near_edge))


## Angler height from feet to hat for the fishing-view DOF band: the Body sprite's drawn world
## height (scale.y included — stretch mode inflates it for the overhead view); 1.75 m fallback.
func _angler_top_height_m() -> float:
	if _angler != null:
		var body := _angler.get_node_or_null("SpriteLayers/Body") as CharacterSprite
		if body != null:
			return body.get_world_height_m() * body.scale.y
	return 1.75


## Screen-space direction (x right, y down) from one world point to another, seen by `cam`.
static func fly_screen_dir(cam: Camera3D, from_pos: Vector3, fly_pos: Vector3) -> Vector2:
	var to_fly: Vector3 = fly_pos - from_pos
	if cam == null:
		return Vector2(to_fly.x, to_fly.z)
	var b: Basis = cam.global_transform.basis
	var d := Vector2(to_fly.dot(b.x), to_fly.dot(b.z))
	return d.normalized() if d.length_squared() > 0.0001 else Vector2.ZERO


## Face the angler toward the fly using the screen direction (back view up-screen, side view left/right).
func _face_toward_fly() -> void:
	if _angler == null or not get_tree().root.has_node("Fishing"):
		return
	var f: Node = get_tree().root.get_node("Fishing")
	var fly: Vector3 = f.drift.fly_pos
	var dir: Vector2 = fly_screen_dir(_camera, _angler.global_position, fly)
	if dir.length_squared() > 0.0001:
		_angler.set_facing(dir)


func _on_fishing_state_changed(st: String) -> void:
	# Two-view camera: a return to IDLE with the aim still locked and the lane
	# cleared is an aim cancel (cancel_aim's fingerprint — reset() zeroes the
	# aim, resolve_catch keeps the lane): release the fishing view.
	if st == "IDLE" and _view_engaged and not _cam_fishing.is_empty():
		var f_chk := get_tree().root.get_node_or_null("Fishing")
		if f_chk != null and str(f_chk.get("active_lane_id")) == "":
			var aim_p: Vector3 = f_chk.call("get_aim_pos")
			if aim_p.length_squared() > 0.000001:
				_view_engaged = false
	if st == "FIGHTING":
		# Fresh fight: reset the relative accumulator and capture the mouse for
		# relative-mode steering (only when the mouse is the active device, so
		# stick/keyboard players are never hijacked).
		_fight_mouse_rod = 0.0
		if _fight_mouse_mode() == "relative" and _last_device == "mouse" and not _any_modal_open():
			_capture_fight_mouse()
	else:
		_release_fight_mouse_capture()
	if _angler == null:
		return
	if st == "AIMING":
		if get_tree().root.has_node("Fishing"):
			var aim_p: Vector3 = get_tree().root.get_node("Fishing").get_aim_pos()
			var dir: Vector2 = fly_screen_dir(_camera, _angler.global_position, aim_p)
			if dir.length_squared() > 0.0001:
				_angler.set_facing(dir)
		_angler.play("idle")
	elif st == "CASTING":
		_face_toward_fly()
		_angler.play("cast")
	elif st == "RISING":
		_rise_pulse = 0.0
	elif st == "FIGHTING":
		_face_toward_fly()
		_angler.play("fight")
	elif st == "NETTING":
		_face_toward_fly()
		_angler.play("net")
	elif st == "IDLE":
		_angler.play("idle")


## One FightCues node per session (root-scoped, survives area travel): the two
## tension loops + gamepad rumble for every fight (spec 3b "Cues").
func _ensure_fight_cues() -> void:
	var r := get_tree().root
	if r == null or r.has_node("FightCues"):
		return
	var cues: Node = _FightCuesScript.new()
	cues.name = "FightCues"
	r.add_child(cues)


## Mount the per-area HUD layers. The ShopPanel rides along in any area that
## sets "shop_area" in its data: full trading post when no area NPC runs a
## shop, the NPC's sell-only mode (open_mode) otherwise.
func _mount_hud(data: Dictionary) -> void:
	var hud_scene: PackedScene = load("res://game/ui/fishing_hud.tscn")
	if hud_scene != null:
		_hud = hud_scene.instantiate()
		add_child(_hud)
	var ask_scene: PackedScene = load("res://game/ui/ask_panel.tscn")
	if ask_scene != null:
		_ask_panel = ask_scene.instantiate()
		_ask_panel.name = "AskPanel"
		add_child(_ask_panel)
	var want_shop := _is_shop_area()
	if not want_shop:
		for raw in data.get("npcs", []):
			if _npc_shop_role(str(raw)) != "":
				want_shop = true
				break
	if not want_shop and not _businesses().keepers_for_area(area_id).is_empty():
		want_shop = true
	if want_shop:
		var shop_scene: PackedScene = load("res://game/ui/shop_panel.tscn")
		if shop_scene != null:
			_shop_panel = shop_scene.instantiate()
			_shop_panel.name = "ShopPanel"
			add_child(_shop_panel)
	var nb_scene: PackedScene = load("res://game/ui/notebook_panel.tscn")
	if nb_scene != null:
		_notebook_panel = nb_scene.instantiate()
		_notebook_panel.name = "NotebookPanel"
		add_child(_notebook_panel)
	var pause_scene: PackedScene = load("res://game/ui/pause_menu.tscn")
	if pause_scene != null:
		_pause_menu = pause_scene.instantiate()
		_pause_menu.name = "PauseMenu"
		add_child(_pause_menu)
	var end_scene: PackedScene = load("res://game/ui/end_screen.tscn")
	if end_scene != null:
		var end_inst := end_scene.instantiate()
		end_inst.name = "EndScreen"
		add_child(end_inst)


func _build_signposts(data: Dictionary) -> void:
	_signposts.clear()
	var post_mat := _mat(Color(0.42, 0.28, 0.15), 0.9)
	var board_mat := _mat(Color(0.68, 0.54, 0.34), 0.85)
	var geo := AreaGeo.for_area(data)
	var model_cache: Dictionary = {}
	for raw in data.get("signposts", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sp := raw as Dictionary
		var id := str(sp.get("id", ""))
		var p := _arr_vec3(sp.get("pos", [0.0, 0.0, 1.5]))
		# Snap the post to the terrain surface (json pos[1] is the fallback).
		if geo.has_terrain():
			var gy := geo.ground_y(p.x, p.z)
			if is_finite(gy):
				p.y = gy
		# Optional "model": a GLB replaces the two placeholder boxes (same
		# load/cache pattern as _build_props and _build_lots).
		var model_node: Node3D = _signpost_model(model_cache, str(sp.get("model", "")))
		if model_node != null:
			model_node.name = "SignPost_" + id
			model_node.position = p
			var target_h := float(sp.get("target_height_m", 0.0))
			if target_h > 0.0:
				# Same real-AABB uniform scaling and base-drop as _build_lots:
				# the model's height becomes target_height_m and its base lands
				# on the snapped ground.
				var aabb := _model_local_aabb(model_node)
				var s := target_h / maxf(0.001, aabb.size.y)
				model_node.scale = Vector3.ONE * s
				model_node.position.y = p.y - aabb.position.y * s
			model_node.rotation_degrees.y = float(sp.get("rot_y", 0.0))
			add_child(model_node)
		else:
			_add_box("SignPost_" + id, p + Vector3(0.0, 0.45, 0.0), Vector3(0.12, 0.9, 0.12), post_mat)
			_add_box("SignBoard_" + id, p + Vector3(0.0, 0.82, 0.0), Vector3(0.75, 0.28, 0.08), board_mat)
		var entry := sp.duplicate(true)
		entry["world_pos"] = p
		# Optional "target_spawn": a 3-element Array the travel handler turns into
		# a spawn Vector3 (anything else is dropped so _unhandled_input can trust
		# the shape it finds here).
		var ts: Variant = sp.get("target_spawn", null)
		if typeof(ts) == TYPE_ARRAY and (ts as Array).size() == 3:
			entry["target_spawn"] = ts
		else:
			entry.erase("target_spawn")
		_signposts.append(entry)
	# The cached templates were only ever duplicated (the duplicates share their
	# refcounted meshes/materials); free them so a headless run does not leak
	# their renderer RIDs at exit (same as _build_props / _build_lots).
	for k in model_cache.keys():
		(model_cache[k] as Node).free()


## Loads the signpost GLB at `path` (cached per path in `model_cache`, the same
## GLTFDocument pattern as _build_props / _build_lots). Returns null when the
## path is empty or the load fails, so the caller can keep the placeholder.
func _signpost_model(model_cache: Dictionary, path: String) -> Node3D:
	if path == "":
		return null
	var cached: Node3D = null
	if model_cache.has(path):
		cached = model_cache[path] as Node3D
	else:
		var doc := GLTFDocument.new()
		var state := GLTFState.new()
		if doc.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
			push_error("AreaBase: cannot load signpost model " + path)
			return null
		cached = doc.generate_scene(state) as Node3D
		if cached == null:
			push_error("AreaBase: empty signpost scene in " + path)
			return null
		model_cache[path] = cached
	return cached.duplicate() as Node3D


## True when the area data marks it "kind": "interior" (indoor rooms: no sky,
## fog, weather or sun; own environment and geometry).
func _is_interior(data: Dictionary) -> bool:
	return str(data.get("kind", "")) == "interior"


## Weather visuals (docs/design/2026-12-19-weather-visuals.md): exterior areas
## only — the WeatherFx node rides beside the environment and _refresh_daylight
## applies its tint right after _look.apply_daylight. The wiring tests pin the
## particle children to "Rain"/"Snow" (the names weather_fx.gd builds them
## with); area_base does no renaming.
func _build_weather_fx() -> void:
	var fx := _WeatherFxScript.new() as Node3D
	if fx == null:
		return
	fx.name = "WeatherFx"
	add_child(fx)
	_weather_fx = fx


## Interior environment: a WorldEnvironment with a flat background colour and
## ambient light only (data "bg_color", "ambient_color", "ambient_energy") —
## no sky, fog, weather or sun (the room's own lights do the job).
func _build_interior_environment(data: Dictionary) -> void:
	# The interior environment lives in SceneLook (like the exterior one).
	_look = SceneLook.new()
	_look.build_interior_environment(self, data)
	_env = _look.env
	_sun = null
	# The clock path scales the data ambient energy from here (shoji job).
	_interior_ambient_base = float(data.get("ambient_energy", 0.55))


## Interior geometry: an optional "room_scene" (.tscn or .glb) loaded as
## 'RoomShell' and occlusion-wrapped, then box meshes for "floors"/"decks"
## (plain material — the player walks on them, no occlusion bubble) and for
## "walls"/"blocked_boxes" (occlusion-wrapped so they cut the bubble).
func _build_interior_geometry(data: Dictionary) -> void:
	var room := str(data.get("room_scene", ""))
	if room != "":
		var holder: Node3D = null
		if room.ends_with(".tscn"):
			var ps := load(room) as PackedScene
			if ps != null:
				holder = ps.instantiate() as Node3D
		else:
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_file(ProjectSettings.globalize_path(room), state) == OK:
				holder = doc.generate_scene(state) as Node3D
		if holder == null:
			push_error("AreaBase: cannot load interior room scene " + room)
		else:
			holder.name = "RoomShell"
			# Pixel-art interiors: NEAREST filtering on the shell's GLB materials
			# before the occlusion wrapper copies them into its shader twin.
			if bool(data.get("pixel_textures", false)):
				_tune_model_materials(holder, 0.0, true)
			_apply_occlusion_to_subtree(holder)
			# Interior cutaway (Option A, Topher 2026-12-18): the RoomShell roof
			# is hidden outright, and every other shell ShaderMaterial gets the
			# data-driven "interior_cutaway_y" clip plane pushed into it.
			_hide_roof_shingles(holder)
			var cutaway_y := float(data.get("interior_cutaway_y", 0.0))
			if cutaway_y > 0.0:
				_apply_cutaway_y(holder, cutaway_y)
			add_child(holder)
	for key: String in ["floors", "decks"]:
		for raw in data.get(key, []):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var e := raw as Dictionary
			# "walk_only": the entry only gives AreaGeo a height (the room_scene
			# GLB already renders the visible floor) — build no box mesh.
			if bool(e.get("walk_only", false)):
				continue
			_interior_box(
				str(e.get("name", key.capitalize())),
				_arr_vec3(e.get("pos", [0.0, 0.0, 0.0])),
				_arr_vec3(e.get("size", [1.0, 0.1, 1.0])),
				_mat(_arr_color(e.get("color", [0.45, 0.42, 0.38])), 0.9),
				float(e.get("rot_y", 0.0))
			)
	for key: String in ["walls", "blocked_boxes"]:
		for raw in data.get(key, []):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var e := raw as Dictionary
			# "collider_only": _build_colliders still boxes it; the room_scene
			# GLB renders the visible walls, so build no box mesh.
			if bool(e.get("collider_only", false)):
				continue
			_interior_box(
				str(e.get("name", key.capitalize())),
				_arr_vec3(e.get("pos", [0.0, 1.0, 0.0])),
				_arr_vec3(e.get("size", [1.0, 2.0, 0.2])),
				_wrap_occlusion_material(_mat(_arr_color(e.get("color", [0.50, 0.46, 0.42])), 0.95)),
				float(e.get("rot_y", 0.0))
			)
	_collect_shoji_surfaces()


## Hide every RoomShell descendant named "roof_shingles": the cutaway view
## looks straight into the room, so the roof never renders.
func _hide_roof_shingles(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n.name.contains("roof_shingles"):
			n.visible = false
		for c in n.get_children():
			stack.append(c)


## Push the cutaway clip plane into every non-roof ShaderMaterial under the
## RoomShell (material_override + per-surface overrides). The occlusion
## wrappers are cached and shared, so each material is duplicated first —
## cached twins are never mutated globally. player_world_pos / occlusion
## bubble stay untouched (the shader clips above cutaway_y only).
func _apply_cutaway_y(root: Node, cutaway_y: float) -> void:
	var stack: Array[Array] = [[root, "roof_shingles" in root.name]]
	while not stack.is_empty():
		var entry: Array = stack.pop_back()
		var n: Node = entry[0]
		var in_roof: bool = bool(entry[1])
		for c: Node in n.get_children():
			stack.append([c, in_roof or "roof_shingles" in c.name])
		if in_roof:
			continue
		var mi := n as MeshInstance3D
		if mi == null:
			continue
		if mi.material_override is ShaderMaterial:
			mi.material_override = _cutaway_copy(mi.material_override as ShaderMaterial, cutaway_y)
		if mi.mesh == null:
			continue
		for si: int in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(si)
			if m == null:
				m = mi.mesh.surface_get_material(si)
			if m is ShaderMaterial:
				mi.set_surface_override_material(si, _cutaway_copy(m as ShaderMaterial, cutaway_y))


## One private duplicate of a shared wrapper carrying cutaway_y.
func _cutaway_copy(mat: ShaderMaterial, cutaway_y: float) -> ShaderMaterial:
	var sm := mat.duplicate() as ShaderMaterial
	sm.set_shader_parameter("cutaway_y", cutaway_y)
	return sm


## Per-material tweaks on a duplicated GLB applied BEFORE occlusion wrapping
## (the wrapper copies alpha scissor and filtering into its shader twin):
## "alpha_scissor" > 0 turns materials into hard cutouts at that threshold;
## an area's "pixel_textures": true pins NEAREST filtering so the pixel-art
## textures stay crisp.
func _tune_model_materials(root: Node, alpha_scissor: float, pixel_tex: bool) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if mi.material_override is BaseMaterial3D:
			_tune_material(mi.material_override as BaseMaterial3D, alpha_scissor, pixel_tex)
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(si)
			if m is BaseMaterial3D:
				_tune_material(m as BaseMaterial3D, alpha_scissor, pixel_tex)


## One BaseMaterial3D: alpha-scissor cutout (when alpha_scissor > 0) and/or
## NEAREST filtering (when pixel_tex).
func _tune_material(m: BaseMaterial3D, alpha_scissor: float, pixel_tex: bool) -> void:
	if alpha_scissor > 0.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = alpha_scissor
	if pixel_tex:
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST


## One room box (rot_y degrees about Y) at pos with the given material.
func _interior_box(node_name: String, pos: Vector3, size: Vector3, mat: Material, rot_y_deg: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees.y = rot_y_deg
	add_child(mi)


## Doors into interiors: "doors" entries plus any lot with a non-empty
## "interior" (flat keys on the lot) or a non-empty "interior" block (its door
## position is the lot's "door"). Each door entry is normalized to
## {pos, target_scene, target_spawn (3-array or absent), label, verb}.
func _build_doors(data: Dictionary) -> void:
	_doors.clear()
	for raw in data.get("doors", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var d := raw as Dictionary
		var scene_path := str(d.get("target_scene", d.get("interior_scene", "")))
		if scene_path == "":
			continue
		var spawn: Variant = d.get("target_spawn", d.get("interior_spawn", null))
		var label := str(d.get("label", d.get("interior_label", "the room")))
		var verb := str(d.get("verb", "exit to" if _is_interior(data) else "enter"))
		_doors.append(_door_entry(_arr_vec3(d.get("pos", [0.0, 0.0, 0.0])), scene_path,
				spawn, label, verb))
	for raw in data.get("lots", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var lot := raw as Dictionary
		if not lot.has("door"):
			continue
		var scene_path := ""
		var spawn: Variant = null
		var label := "the room"
		var inter: Variant = lot.get("interior", null)
		if typeof(inter) == TYPE_STRING and not (inter as String).is_empty():
			scene_path = str(lot.get("interior_scene", "res://game/scenes/%s.tscn" % inter))
			spawn = lot.get("interior_spawn", null)
			label = str(lot.get("interior_label", lot.get("id", "the room")))
		elif typeof(inter) == TYPE_DICTIONARY and not (inter as Dictionary).is_empty():
			scene_path = str((inter as Dictionary).get("interior_scene", ""))
			spawn = (inter as Dictionary).get("interior_spawn", null)
			label = str((inter as Dictionary).get("interior_label", "the room"))
		else:
			continue
		if scene_path == "":
			continue
		_doors.append(_door_entry(_arr_vec3(lot["door"]), scene_path,
				spawn, label, "enter"))


## One normalized door entry; target_spawn is kept only as a 3-element array
## (the same shape rule _build_signposts uses, so _unhandled_input can trust it).
func _door_entry(pos: Vector3, scene_path: String, spawn: Variant, label: String, verb: String) -> Dictionary:
	var entry := {
		"pos": pos,
		"target_scene": scene_path,
		"label": label,
		"verb": verb,
	}
	if typeof(spawn) == TYPE_ARRAY and (spawn as Array).size() == 3:
		entry["target_spawn"] = spawn as Array
	return entry


## The door within max_dist metres of the angler (empty dict when none).
func _nearest_door(max_dist: float = 2.0) -> Dictionary:
	if _angler == null:
		return {}
	var best: Dictionary = {}
	var best_d := max_dist
	for d in _doors:
		var dist := _angler.global_position.distance_to(d["pos"] as Vector3)
		if dist < best_d:
			best_d = dist
			best = d
	return best


## Every door in the area (headless checks read this).
func get_doors() -> Array[Dictionary]:
	return _doors


## Loads the walk-off exit trigger boxes from the area data ("exits"; empty
## when the area carries none — signposts stay the E fallback either way).
func _load_exits(data: Dictionary) -> void:
	_exits.clear()
	for raw in data.get("exits", []):
		if typeof(raw) == TYPE_DICTIONARY:
			_exits.append(raw as Dictionary)


## Parses the area data "stations": [{id, label, pos, panel}]. Entries without
## an id, a 3-element pos or a panel path are dropped; a station whose panel
## resource does not exist is HIDDEN (never instantiated, never hinted). The
## surviving entries keep {id, label, world_pos, panel} for _nearest_station.
func _build_stations(data: Dictionary) -> void:
	_stations.clear()
	for raw in data.get("stations", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var st := raw as Dictionary
		var st_id := str(st.get("id", ""))
		var panel := str(st.get("panel", ""))
		var pos: Variant = st.get("pos", null)
		if st_id == "" or panel == "":
			continue
		if typeof(pos) != TYPE_ARRAY or (pos as Array).size() != 3:
			continue
		if not ResourceLoader.exists(panel):
			continue
		_stations.append({
				"id": st_id,
				"label": str(st.get("label", st_id)),
				"world_pos": _arr_vec3(pos as Array),
				"panel": panel,
			})


## The visible station within max_dist metres of the angler (empty dict when
## none). Hidden stations never reach this list, so they are never returned.
func _nearest_station(max_dist: float = 2.0) -> Dictionary:
	if _angler == null:
		return {}
	var best: Dictionary = {}
	var best_d := max_dist
	for st in _stations:
		var dist := _angler.global_position.distance_to(st["world_pos"] as Vector3)
		if dist < best_d:
			best_d = dist
			best = st
	return best


## E near a station: open its panel scene through the business-panel path
## (open(id)/close()/is_open(), _biz_panels), which already counts the panel
## as a modal and lets the pause key close it first.
func _open_station(st: Dictionary) -> void:
	_open_business(st)


## Walk-off edge guard: advance the 3-state machine. EVERY frame (spawn,
## disarmed, armed, trigger) also asks the attached TransitionManager to
## preload the open exits within EDGE_PRELOAD_RANGE_M. A trigger returned by
## _edge_guard_step() rides the shared seamless travel path: the exit's
## target_spawn becomes Game.pending_spawn (consumed by the destination's
## _spawn_angler), then Game.travel_to_seamless() runs the travel side effects
## (autosave) + the TransitionManager fade and holds is_traveling for the whole
## fade. Never fires twice: the TRANSITIONING state, is_traveling and the
## TransitionManager's own is_transitioning guard all block re-fires.
func _update_edge_guard() -> void:
	if _angler == null or _exits.is_empty() or get_tree() == null:
		return
	var pos_xz := Vector2(_angler.global_position.x, _angler.global_position.z)
	var vel_xz := Vector2.ZERO
	if _angler.is_moving:
		vel_xz = _angler.facing
	var tm := TransitionManager.ensure_instance(get_tree())
	_preload_exits_near(pos_xz, tm)
	# A travel or a TM fade owns the screen: skip arming AND triggering (the
	# preload above may keep running). Triggering here mid-fade would clobber
	# Game.pending_spawn (travel_to_seamless ignores the travel anyway) and
	# flip the guard to TRANSITIONING, permanently deadening a walk-off exit
	# triggered during the fade-in.
	if Game.is_traveling or tm.is_transitioning:
		return
	var trigger := _edge_guard_step(pos_xz, vel_xz)
	if trigger.is_empty():
		return
	var ts: Variant = trigger.get("target_spawn", null)
	if typeof(ts) == TYPE_ARRAY and (ts as Array).size() == 3:
		Game.pending_spawn = _arr_vec3(ts as Array)
	# Carry the exit's outward_dir as the arrival facing on a side channel (Game.
	# pending_spawn stays the plain Vector3 the edge-guard contract pins): on the
	# first visible frame the angler faces away from the exit he walked out of
	# instead of the (0, 1) spawn default.
	_pending_arrival_facing = arrival_facing_from_exit(trigger)
	Game.travel_to_seamless(str(trigger.get("target_scene", "")))


## Pure step of the 3-state guard (no tree/scene access, so headless tests
## drive it by hand): DISARMED_ON_SPAWN arms once outside every box + buffer;
## ARMED returns the exit dict that triggers this frame (open exits only, only
## outward motion) and flips to TRANSITIONING — later steps return {} forever
## (never double-fires). Returns {} when this frame triggers nothing.
func _edge_guard_step(pos_xz: Vector2, vel_xz: Vector2) -> Dictionary:
	match _edge_guard_state:
		EdgeGuardState.DISARMED_ON_SPAWN:
			if is_armed_outside_exits(pos_xz, _exits, EDGE_BUFFER_M):
				_edge_guard_state = EdgeGuardState.ARMED
		EdgeGuardState.ARMED:
			var trigger := first_edge_trigger_exit(pos_xz, vel_xz, _exits)
			if not trigger.is_empty():
				_edge_guard_state = EdgeGuardState.TRANSITIONING
				return trigger
	return {}


## Preload every open exit's target scene within EDGE_PRELOAD_RANGE_M (the
## TransitionManager caps concurrent loads at MAX_IN_FLIGHT on its own).
func _preload_exits_near(pos_xz: Vector2, tm: TransitionManager) -> void:
	for raw in _exits:
		if not (raw is Dictionary):
			continue
		var exit := raw as Dictionary
		if bool(exit.get("open", false)) != true:
			continue
		if exit_box_dist(pos_xz.x, pos_xz.y, exit) <= EDGE_PRELOAD_RANGE_M:
			tm.preload_scene(str(exit.get("target_scene", "")))


## Arrival facing for a walk-off exit: the exit's outward_dir — the direction
## the angler walked when he left — so he faces AWAY from the exit he came
## through on the first visible frame. Exits without a well-formed outward_dir
## fall back to the (0, 1) spawn default (never a zero vector: set_facing()
## ignores those).
static func arrival_facing_from_exit(exit: Dictionary) -> Vector2:
	var facing := Vector2(0.0, 1.0)
	var od: Variant = exit.get("outward_dir", null)
	if typeof(od) == TYPE_ARRAY and (od as Array).size() == 2:
		var od_a := od as Array
		var v := Vector2(float(od_a[0]), float(od_a[1]))
		if v.length_squared() > 0.0001:
			facing = v.normalized()
	return facing


## Horizontal distance from (x, z) to the exit trigger box (0.0 inside).
static func exit_box_dist(x: float, z: float, exit: Dictionary) -> float:
	var cx := clampf(x, float(exit.get("min_x", 0.0)), float(exit.get("max_x", 0.0)))
	var cz := clampf(z, float(exit.get("min_z", 0.0)), float(exit.get("max_z", 0.0)))
	return Vector2(x - cx, z - cz).length()


## True when (x, z) lies inside the exit trigger box.
static func exit_box_contains(x: float, z: float, exit: Dictionary) -> bool:
	return x >= float(exit.get("min_x", 0.0)) and x <= float(exit.get("max_x", 0.0)) \
			and z >= float(exit.get("min_z", 0.0)) and z <= float(exit.get("max_z", 0.0))


## True when (pos_xz) is farther than buffer_m from EVERY exit box (the
## arming rule; closed boxes count too, so a spawn next to a locked gate never
## arms straight onto the neighbouring open one).
static func is_armed_outside_exits(pos_xz: Vector2, exits: Array, buffer_m: float) -> bool:
	for raw in exits:
		if raw is Dictionary and exit_box_dist(pos_xz.x, pos_xz.y, raw as Dictionary) <= buffer_m:
			return false
	return true


## True when the movement direction points outward past EDGE_OUTWARD_DOT_MIN
## (zero/stalled motion is never outward).
static func is_outward_motion(vel_xz: Vector2, outward_dir: Vector2) -> bool:
	if vel_xz.length_squared() < 0.0001:
		return false
	return vel_xz.normalized().dot(outward_dir) > EDGE_OUTWARD_DOT_MIN


## The first OPEN exit whose box contains (pos_xz) and whose outward_dir the
## motion satisfies (dot > EDGE_OUTWARD_DOT_MIN); {} when no exit may trigger.
## Closed exits never trigger (Pillar 5: a closed exit is "not open yet").
static func first_edge_trigger_exit(pos_xz: Vector2, vel_xz: Vector2, exits: Array) -> Dictionary:
	for raw in exits:
		if not (raw is Dictionary):
			continue
		var exit := raw as Dictionary
		if bool(exit.get("open", false)) != true:
			continue
		if not exit_box_contains(pos_xz.x, pos_xz.y, exit):
			continue
		var od: Variant = exit.get("outward_dir", null)
		if not (od is Array) or (od as Array).size() != 2:
			continue
		if is_outward_motion(vel_xz, Vector2(float((od as Array)[0]), float((od as Array)[1]))):
			return exit
	return {}


func _build_pond_details(data: Dictionary) -> void:
	if str(data.get("water_shape", "")) != "pond":
		return
	var pond_mat := SceneLook.water_material(_arr_color(data.get("water", {}).get("color", [0.16, 0.40, 0.56])), "pond")
	_look.water_mats.append(pond_mat)
	for i in range((data.get("pond_lobes", []) as Array).size()):
		var lobe: Dictionary = data["pond_lobes"][i]
		var mi := MeshInstance3D.new()
		mi.name = "PondLobe_%d" % i
		var cm := CylinderMesh.new()
		cm.top_radius = 1.0
		cm.bottom_radius = 1.0
		cm.height = 0.06
		cm.radial_segments = 24
		mi.mesh = cm
		mi.material_override = pond_mat
		mi.position = _arr_vec3(lobe.get("pos", [0.0, -0.02, -3.2]))
		mi.scale = Vector3(float(lobe.get("rx", 3.0)), 1.0, float(lobe.get("rz", 2.0)))
		add_child(mi)

	var pad_mat := _mat(Color(0.22, 0.54, 0.26), 0.85)
	var flower_mat := _mat(Color(0.96, 0.78, 0.84), 0.7)
	for i in range((data.get("lily_pads", []) as Array).size()):
		var lp: Dictionary = data["lily_pads"][i]
		var p := _arr_vec3(lp.get("pos", [0.0, -0.02, -3.0]))
		var r := float(lp.get("radius", 0.25))
		var pad := MeshInstance3D.new()
		pad.name = "LilyPad_%d" % i
		var pm := CylinderMesh.new()
		pm.top_radius = r
		pm.bottom_radius = r
		pm.height = 0.02
		pm.radial_segments = 14
		pad.mesh = pm
		pad.material_override = pad_mat
		pad.position = p
		add_child(pad)
		if bool(lp.get("flower", false)):
			var fl := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.06
			sm.height = 0.08
			fl.mesh = sm
			fl.material_override = flower_mat
			fl.position = p + Vector3(0.0, 0.03, 0.0)
			add_child(fl)

	var reed_mat := _mat(Color(0.24, 0.48, 0.20), 0.9)
	var cattail_mat := _mat(Color(0.38, 0.24, 0.12), 0.95)
	for i in range((data.get("reeds", []) as Array).size()):
		var rd: Dictionary = data["reeds"][i]
		var p := _arr_vec3(rd.get("pos", [0.0, 0.0, -2.0]))
		var h := float(rd.get("height", 0.9))
		for k in range(2):
			var off := Vector3(float(k) * 0.14 - 0.07, 0.0, float(k) * 0.08)
			var stalk := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.02
			cm.bottom_radius = 0.03
			cm.height = h
			stalk.mesh = cm
			stalk.material_override = reed_mat
			stalk.position = p + off + Vector3(0.0, h * 0.5, 0.0)
			add_child(stalk)
			var tip := MeshInstance3D.new()
			var tm := CylinderMesh.new()
			tm.top_radius = 0.04
			tm.bottom_radius = 0.04
			tm.height = 0.16
			tip.mesh = tm
			tip.material_override = cattail_mat
			tip.position = p + off + Vector3(0.0, h * 0.85, 0.0)
			add_child(tip)


## The ice bed (data "ice_bed": a non-empty dict) holds yesterday's sold fish
## as flat sprite cards on the counter (docs/design/2026-12-18-fish-market-install.md).
var _ice_bed_data: Dictionary = {}
var _ice_bed_node: Node3D = null


## Card dimensions of the game's own fish sprites (px), used to size each card
## so it fits cleanly inside the bed depth and its slot width.
const _ICE_CARD_PX := Vector2(160.0, 80.0)


## Flat card transforms for the ice bed (static, headless-testable): up to
## "max_cards" species cards spread evenly along X inside [min_x, max_x] with
## side padding, centered on the bed's z, at the bed y, lying flat
## (rotation_deg.x == -90). Each card's pixel_size is the largest value at
## which the 160x80 sprite still fits inside the bed depth and the slot width.
static func ice_bed_layout(species_ids: Array, rect: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if species_ids.is_empty() or int(rect.get("max_cards", 8)) <= 0:
		return out
	var min_x := float(rect.get("min_x", 0.0))
	var max_x := float(rect.get("max_x", 0.0))
	var min_z := float(rect.get("min_z", 0.0))
	var max_z := float(rect.get("max_z", 0.0))
	var bed_y := float(rect.get("y", 0.92))
	var max_cards := int(rect.get("max_cards", 8))
	var n := mini(maxi(1, species_ids.size()), maxi(1, max_cards))
	var slot_w := (max_x - min_x) / float(n)
	var bed_depth := max_z - min_z
	# 0.9 leaves a hairline gap on both axes so adjacent cards never touch.
	var pixel_size: float = minf(bed_depth / _ICE_CARD_PX.y, slot_w / _ICE_CARD_PX.x) * 0.9
	var z := (min_z + max_z) * 0.5
	for i in n:
		out.append({
			"species_id": str(species_ids[i]),
			"pos": Vector3(min_x + slot_w * (float(i) + 0.5), bed_y, z),
			"rotation_deg": Vector3(-90.0, 0.0, 0.0),
			"pixel_size": pixel_size,
		})
	return out


## Build the ice bed when the area data declares one: an 'IceBedFish' node
## with one flat, unbillboarded, nearest-filter Sprite3D per yesterday's sold
## species, rebuilt on day rollover. Empty yesterday_sold leaves the bed bare.
func _build_ice_bed(data: Dictionary) -> void:
	var ib: Variant = data.get("ice_bed", null)
	if not (ib is Dictionary) or (ib as Dictionary).is_empty():
		return
	_ice_bed_data = ib as Dictionary
	_ice_bed_node = Node3D.new()
	_ice_bed_node.name = "IceBedFish"
	add_child(_ice_bed_node)
	_rebuild_ice_bed()
	if get_tree().root.has_node("Clock"):
		get_tree().root.get_node("Clock").connect("day_changed", _on_clock_day_changed)


## Day rollover: re-read Economy.yesterday_sold and restock the bed.
func _on_clock_day_changed(_day: int) -> void:
	if is_instance_valid(_ice_bed_node):
		_rebuild_ice_bed()


## Restock (or bare) the ice bed from Economy.yesterday_sold.
func _rebuild_ice_bed() -> void:
	if _ice_bed_node == null:
		return
	for ch in _ice_bed_node.get_children():
		_ice_bed_node.remove_child(ch)
		ch.free()
	var sold: Array = []
	if get_tree().root.has_node("Economy"):
		var v: Variant = get_tree().root.get_node("Economy").get("yesterday_sold")
		if typeof(v) == TYPE_ARRAY:
			sold = v as Array
	for entry: Dictionary in ice_bed_layout(sold, _ice_bed_data):
		var tex: Texture2D = Game.get_species_texture(str(entry.get("species_id", "")))
		if tex == null:
			continue
		var s3 := Sprite3D.new()
		s3.name = "IceCard_" + str(entry.get("species_id", ""))
		s3.texture = tex
		s3.pixel_size = float(entry.get("pixel_size", 0.004))
		# Flat (no billboard) pixel-crisp card, set through Sprite3D's own
		# properties (a material_override would replace s3.texture handling and
		# drop the alpha): NEAREST filtering, unshaded. Alpha cut defaults to
		# ALPHA_CUT_DISCARD (0) on GeometryInstance3D — not exposed as an enum
		# constant in this engine build, so no assignment needed.
		s3.billboard = BaseMaterial3D.BILLBOARD_DISABLED
		s3.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s3.shaded = false
		s3.position = entry.get("pos", Vector3.ZERO)
		s3.rotation_degrees = entry.get("rotation_deg", Vector3(-90.0, 0.0, 0.0))
		_ice_bed_node.add_child(s3)


func _build_props(data: Dictionary) -> void:
	# Prop entries with a "model" are glb props (e.g. stream2's framing boulders
	# and ferns): one load per path, cached and duplicated per entry, snapped to
	# the terrain like the model trees in _build_terrain.
	var geo := AreaGeo.for_area(data)
	var model_cache: Dictionary = {}
	var pixel_tex := bool(data.get("pixel_textures", false))
	var i := 0
	for raw in data.get("props", []):
		if typeof(raw) != TYPE_DICTIONARY:
			i += 1
			continue
		var p := raw as Dictionary
		var model_path := str(p.get("model", ""))
		if model_path != "":
			var cached: Node3D = null
			if model_cache.has(model_path):
				cached = model_cache[model_path] as Node3D
			else:
				var pdoc := GLTFDocument.new()
				var pstate := GLTFState.new()
				if pdoc.append_from_file(ProjectSettings.globalize_path(model_path), pstate) != OK:
					push_error("AreaBase: cannot load prop model " + model_path)
					i += 1
					continue
				cached = pdoc.generate_scene(pstate) as Node3D
				if cached == null:
					push_error("AreaBase: empty prop scene in " + model_path)
					i += 1
					continue
				model_cache[model_path] = cached
			var holder := Node3D.new()
			holder.name = "Prop_%d" % i
			holder.position = _arr_vec3(p.get("pos", [0.0, 0.0, 0.0]))
			var target_h := float(p.get("target_height_m", 0.0))
			var model := cached.duplicate() as Node3D
			model.name = "Model"
			if target_h > 0.0:
				# Same real-AABB uniform scaling and base-drop as _build_lots:
				# the model's height becomes target_height_m and its base lands
				# on the terrain (y_offset applied to the model, not the holder).
				var aabb := _model_local_aabb(cached)
				var s := target_h / maxf(0.001, aabb.size.y)
				model.scale = Vector3.ONE * s
				model.position.y = -aabb.position.y * s + float(p.get("y_offset", 0.0))
				holder.scale = Vector3.ONE
				# "snap_ground": false keeps the data pos[1] exactly (interior
				# props placed on their own floor levels / in the irori pit).
				if bool(p.get("snap_ground", true)) and geo.has_terrain():
					var gy := geo.ground_y(holder.position.x, holder.position.z)
					if not is_nan(gy):
						holder.position.y = gy
			else:
				# Existing behavior, untouched: scale on the holder, y_offset
				# folded into the holder's snapped height.
				if bool(p.get("snap_ground", true)) and geo.has_terrain():
					var gy := geo.ground_y(holder.position.x, holder.position.z)
					if not is_nan(gy):
						holder.position.y = gy + float(p.get("y_offset", 0.0))
				holder.scale = Vector3.ONE * float(p.get("scale", 1.0))
			holder.rotation_degrees.y = float(p.get("rot_y", 0.0))
			holder.add_child(model)
			# Interior pixel props (before the occlusion wrapper copies the
			# values): "alpha_scissor" cutout (wall cards) and the area's
			# "pixel_textures" NEAREST filtering.
			var alpha_sc := float(p.get("alpha_scissor", 0.0))
			if alpha_sc > 0.0 or pixel_tex:
				_tune_model_materials(model, alpha_sc, pixel_tex)
			if not bool(p.get("cast_shadow", true)):
				_set_subtree_cast_shadow(model, false)
			_apply_occlusion_to_subtree(holder)
			# P1: in town every tree/prop material gets the near-cam-fade
			# clone (not only "near_cam_fade": true entries), and every prop
			# gets its triangle-budget visibility range.
			if area_id == "town" or bool(p.get("near_cam_fade", false)):
				_apply_near_cam_fade(model)
			if area_id == "town":
				var model_file := model_path.get_file()
				var is_tree := model_file.begins_with("t_") and float(p.get("target_height_m", 0.0)) >= 4.0
				var vis_m := float(Game.tuning.get("tree_vis_range_m", 46.0)) if is_tree else float(Game.tuning.get("prop_vis_range_m", 34.0))
				_apply_visibility_range(holder, vis_m)
			var shade_r := float(p.get("shade_radius_m", 0.0))
			if shade_r > 0.0:
				_add_shade_blob(holder, shade_r, float(p.get("shade_alpha", 0.42)))
			add_child(holder)
		else:
			# Model-less box prop (e.g. the player-house radio placeholder, G3
			# section 3): the box rides inside a Prop_<i> holder like the model
			# props, so direct area children stay holders only.
			var holder := Node3D.new()
			holder.name = "Prop_%d" % i
			holder.position = _arr_vec3(p.get("pos", [0.0, 0.5, 0.0]))
			var box := MeshInstance3D.new()
			box.name = str(p.get("name", "Box"))
			var bm := BoxMesh.new()
			bm.size = _arr_vec3(p.get("size", [1.0, 1.0, 1.0]))
			box.mesh = bm
			box.material_override = _wrap_occlusion_material(_mat(_arr_color(p.get("color", [0.5, 0.4, 0.3])), 0.9))
			holder.add_child(box)
			add_child(holder)
		i += 1
	# The cached templates were only ever duplicated (the duplicates share their
	# refcounted meshes/materials); free them so a headless run does not leak
	# their renderer RIDs at exit (same as _build_lots).
	for k in model_cache.keys():
		(model_cache[k] as Node).free()


## Native length of p_footbridge_walk.glb along its local z (m); "fit_length"
## bridge entries scale the holder by length / this.
const _BRIDGE_NATIVE_LENGTH_M := 6.02
## Walkable bridges (pillar 3 / pillar 5): one Node3D 'Bridge_<id>' per
## "bridges" entry, the GLB loaded at 1:1 real scale and placed at its "pos",
## turned by "rot_y". The footbridge is built to real metre sizes, so no
## target-height scaling here (except "fit_length": true, which scales the
## holder's local z to the declared "length" in metres).
func _build_bridges(data: Dictionary) -> void:
	var bridges: Variant = data.get("bridges", [])
	if not (bridges is Array):
		return
	var model_cache: Dictionary = {}
	for raw in bridges as Array:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var b := raw as Dictionary
		var id := str(b.get("id", ""))
		if id == "":
			continue
		var model_path := str(b.get("model", ""))
		if model_path == "":
			continue
		var cached: Node3D = null
		if model_cache.has(model_path):
			cached = model_cache[model_path] as Node3D
		else:
			var doc := GLTFDocument.new()
			var state := GLTFState.new()
			if doc.append_from_file(ProjectSettings.globalize_path(model_path), state) != OK:
				push_error("AreaBase: cannot load bridge model " + model_path)
				continue
			cached = doc.generate_scene(state) as Node3D
			if cached == null:
				push_error("AreaBase: empty bridge scene in " + model_path)
				continue
			model_cache[model_path] = cached
		var holder := Node3D.new()
		holder.name = "Bridge_" + id
		holder.position = _arr_vec3(b.get("pos", [0.0, 0.0, 0.0]))
		holder.rotation_degrees.y = float(b.get("rot_y", 0.0))
		# fit_length: stretch the bridge along its local z to the declared length.
		# p_footbridge_walk.glb has no textures and a native length of 6.02 m.
		if bool(b.get("fit_length", false)):
			var fit_len := float(b.get("length", _BRIDGE_NATIVE_LENGTH_M))
			if fit_len > 0.0:
				holder.scale.z = fit_len / _BRIDGE_NATIVE_LENGTH_M
		var model := cached.duplicate() as Node3D
		model.name = "Model"
		model.scale = Vector3.ONE  # 1:1 real scale
		holder.add_child(model)
		_apply_occlusion_to_subtree(holder)
		add_child(holder)
	# The cached templates were only ever duplicated (the duplicates share their
	# refcounted meshes/materials); free them so a headless run does not leak
	# their renderer RIDs at exit.
	for k in model_cache.keys():
		(model_cache[k] as Node).free()


## Town lots (pillar 3 A diorama): one Node3D 'Lot_<id>' per "lots" entry at the
## lot position (snapped to the terrain when there is one). With a "model" the
## cached glb is duplicated inside, scaled so its height equals "target_height_m"
## (else "scale"), its base dropped onto the pad ("y_offset") and the holder
## turned by "model_rot_y" so the building's front door faces its door socket.
## Without a model the lot is a reserved gray box ("height_m", "color") with a
## small dark-wood door marker on the face toward the door. A Marker3D
## 'Door_<id>' is added directly on the area at the lot's door position.
func _build_lots(data: Dictionary) -> void:
	var lots: Variant = data.get("lots", [])
	if not (lots is Array):
		return
	var geo := AreaGeo.for_area(data)
	var model_cache: Dictionary = {}
	for raw in lots as Array:
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var lot := raw as Dictionary
		var id := str(lot.get("id", ""))
		if id == "":
			continue
		var pos := _arr_vec3(lot["pos"])
		if geo.has_terrain():
			var gy := geo.ground_y(pos.x, pos.z)
			if not is_nan(gy):
				pos.y = gy
		var holder := Node3D.new()
		holder.name = "Lot_" + id
		holder.position = pos
		var model_path := str(lot.get("model", ""))
		if model_path != "":
			var cached: Node3D = null
			if model_cache.has(model_path):
				cached = model_cache[model_path] as Node3D
			else:
				var doc := GLTFDocument.new()
				var state := GLTFState.new()
				if doc.append_from_file(ProjectSettings.globalize_path(model_path), state) != OK:
					push_error("AreaBase: cannot load lot model " + model_path)
					continue
				cached = doc.generate_scene(state) as Node3D
				if cached == null:
					push_error("AreaBase: empty lot scene in " + model_path)
					continue
				model_cache[model_path] = cached
			var aabb := _model_local_aabb(cached)
			var model := cached.duplicate() as Node3D
			model.name = "Model"
			var target_h := float(lot.get("target_height_m", 0.0))
			var s := (target_h / maxf(0.001, aabb.size.y)) if target_h > 0.0 else float(lot.get("scale", 1.0))
			model.scale = Vector3.ONE * s
			model.position.y = -aabb.position.y * s + float(lot.get("y_offset", -0.06))
			holder.add_child(model)
			holder.rotation_degrees.y = float(lot.get("model_rot_y", 0.0))
			_apply_occlusion_to_subtree(holder)
			# P1: town buildings fade near the camera and cull at the lot range.
			if area_id == "town":
				_apply_near_cam_fade(holder)
				_apply_visibility_range(holder, float(Game.tuning.get("lot_vis_range_m", 52.0)))
			add_child(holder)
		else:
			var h := float(lot.get("height_m", 4.0))
			var szv: Array = lot.get("size", [9.9, 9.2]) as Array
			var w := float(szv[0])
			var dp := float(szv[1])
			var box_mat := _mat(_arr_color(lot.get("color", [0.62, 0.56, 0.50])), 0.9)
			var mi := MeshInstance3D.new()
			mi.name = "Box"
			var bm := BoxMesh.new()
			bm.size = Vector3(w * 0.84, h, dp * 0.84)
			mi.mesh = bm
			mi.material_override = box_mat
			mi.position = Vector3(0.0, h * 0.5, 0.0)
			holder.add_child(mi)
			var rot_y := float(lot.get("rot_y", 0.0))
			holder.rotation_degrees.y = rot_y
			# Small dark-wood door marker on the face toward the door socket.
			var door_p := _arr_vec3(lot["door"])
			var ang := deg_to_rad(rot_y)
			var ca := cos(ang)
			var sa := sin(ang)
			var wx := door_p.x - pos.x
			var wz := door_p.z - pos.z
			var ldx := wx * ca - wz * sa
			var ldz := wx * sa + wz * ca
			var dm := MeshInstance3D.new()
			dm.name = "DoorMarker"
			var dbm := BoxMesh.new()
			if absf(ldx) >= absf(ldz):
				dbm.size = Vector3(0.14, 1.8, 0.9)
				dm.position = Vector3((w * 0.42 + 0.05) * signf(ldx), 0.9, 0.0)
			else:
				dbm.size = Vector3(0.9, 1.8, 0.14)
				dm.position = Vector3(0.0, 0.9, (dp * 0.42 + 0.05) * signf(ldz))
			dm.mesh = dbm
			dm.material_override = _mat(Color(0.22, 0.15, 0.10), 0.9)
			holder.add_child(dm)
			_apply_occlusion_to_subtree(holder)
			if area_id == "town":
				_apply_visibility_range(holder, float(Game.tuning.get("lot_vis_range_m", 52.0)))
			add_child(holder)
		var dm3 := Marker3D.new()
		dm3.name = "Door_" + id
		dm3.position = _arr_vec3(lot["door"])
		add_child(dm3)
	# The cached templates were only ever duplicated (the duplicates share their
	# refcounted meshes/materials); free them so a headless run does not leak
	# their renderer RIDs at exit.
	for k in model_cache.keys():
		(model_cache[k] as Node).free()


## Union of the local-space AABBs of every MeshInstance3D under `root`, each
## mesh's own AABB transformed by its transform relative to the scene root
## (the same frame _model_aabb uses in the tests).
func _model_local_aabb(root: Node) -> AABB:
	var lo := Vector3(INF, INF, INF)
	var hi := Vector3(-INF, -INF, -INF)
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for ch in n.get_children():
			stack.append(ch)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var la := mi.get_aabb()
		var xf := mi.transform
		for i in 8:
			var corner := Vector3(
				la.position.x if (i & 1) == 0 else la.end.x,
				la.position.y if (i & 2) == 0 else la.end.y,
				la.position.z if (i & 4) == 0 else la.end.z)
			var wc: Vector3 = xf * corner
			lo = lo.min(wc)
			hi = hi.max(wc)
	if hi.x < lo.x:
		return AABB()
	return AABB(lo, hi - lo)


## Warm dawn/dusk light pools (pillar 3): one shadowless OmniLight3D per "lights"
## entry, so the gravel spit / cliff seam read as lit spots at dawn. r3 #B:
## the pools follow the clock — energy = data energy x SceneLook.pool_light_at
## (hour), applied in _refresh_daylight (0 at night: moon + ambient only).
var _pool_lights: Array[OmniLight3D] = []
var _pool_light_base_energy: Array[float] = []
## Data ids parallel to _pool_lights (shoji + lantern-glow jobs): the interior
## window lights ("window"-prefixed) follow the window_glow clock block instead
## of the dawn/dusk pool curve; the trail lanterns ("lantern"-prefixed) are
## named LanternLight_<i> and follow SceneLook.lantern_glow_at instead.
var _pool_light_ids: Array[String] = []


func _build_lights(data: Dictionary) -> void:
	var lights: Variant = data.get("lights", [])
	if not (lights is Array):
		return
	for i in range((lights as Array).size()):
		var raw: Variant = (lights as Array)[i]
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var ld := raw as Dictionary
		var li := OmniLight3D.new()
		var lid := str(ld.get("id", ""))
		if lid.begins_with("lantern"):
			li.name = "LanternLight_%d" % i
		else:
			li.name = "PoolLight_%d" % i
		li.position = _arr_vec3(ld.get("pos", [0.0, 2.0, 0.0]))
		li.light_color = _arr_color(ld.get("color", [1.0, 0.85, 0.62]))
		var base_energy := float(ld.get("energy", 2.0))
		li.light_energy = base_energy
		li.omni_range = float(ld.get("range", 6.0))
		li.omni_attenuation = float(ld.get("attenuation", 1.5))
		li.shadow_enabled = false
		add_child(li)
		_pool_lights.append(li)
		_pool_light_base_energy.append(base_energy)
		_pool_light_ids.append(lid)


## Scale every pool light by its hour-keyed multiplier (r3 #B + lantern-glow
## job): plain lights follow the dawn/dusk "pool_light" curve, "lantern"-
## prefixed lights follow the "lantern_glow" dusk-to-dawn curve, both at data
## energy x multiplier (0 for the pools at night: moon + ambient only).
func _apply_pool_lights(hour: float) -> void:
	var pool_mul := SceneLook.pool_light_at(hour)
	var lantern_mul := SceneLook.lantern_glow_at(hour)
	for i in _pool_lights.size():
		var mul := lantern_mul if i < _pool_light_ids.size() and _pool_light_ids[i].begins_with("lantern") else pool_mul
		_pool_lights[i].light_energy = float(_pool_light_base_energy[i]) * mul


## The interior half of the clock (shoji job, docs/design/2026-12-18-shoji-
## night.md): with g = window_glow_at(hour), every "window"-prefixed light
## runs at data energy * g, the interior ambient at data ambient_energy *
## (0.35 + 0.65 * g) and every hm_shoji wall surface scales its occlusion-twin
## albedo_color rgb by (0.45 + 0.55 * g) (alpha unchanged). Other lights
## (irori, lamps, lanterns) keep their data energy — they are what lights the
## room at night. At g = 1 (daytime) every value equals its data value.
func _apply_interior_daylight(hour: float) -> void:
	var g := SceneLook.window_glow_at(hour)
	var albedo_mul := 0.45 + 0.55 * g
	for i in _pool_lights.size():
		if i < _pool_light_ids.size() and _pool_light_ids[i].begins_with("window"):
			_pool_lights[i].light_energy = float(_pool_light_base_energy[i]) * g
	if _env != null and _interior_ambient_base > 0.0:
		_env.ambient_light_energy = _interior_ambient_base * (0.35 + 0.65 * g)
	for s in _shoji_surfaces:
		var base: Color = s["albedo"]
		(s["material"] as ShaderMaterial).set_shader_parameter(
			"albedo_color", Color(base.r * albedo_mul, base.g * albedo_mul, base.b * albedo_mul, base.a))


## Collect the hm_shoji wall surfaces (shoji job): for every mesh surface whose
## SOURCE material name says "shoji", make the occlusion ShaderMaterial twin
## unique (the wrapper cache shares one twin across every surface built from
## one original material) and record it with its build-time albedo_color, so
## the clock path can scale the rgb per surface.
func _collect_shoji_surfaces() -> void:
	var stack: Array[Node] = [self]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if mi.material_override is ShaderMaterial:
			if _is_shoji_source(mi):
				var dup := (mi.material_override as ShaderMaterial).duplicate() as ShaderMaterial
				mi.material_override = dup
				_shoji_surfaces.append({"material": dup, "albedo": _shader_color(dup)})
			continue
		for si in mi.mesh.get_surface_count():
			var src: Material = mi.mesh.surface_get_material(si)
			if src == null or not str(src.resource_name).contains("shoji"):
				continue
			var cur := mi.get_surface_override_material(si)
			if cur is not ShaderMaterial:
				continue
			var dup := (cur as ShaderMaterial).duplicate() as ShaderMaterial
			mi.set_surface_override_material(si, dup)
			_shoji_surfaces.append({"material": dup, "albedo": _shader_color(dup)})


## Whether the mesh's first surface material is a shoji source.
func _is_shoji_source(mi: MeshInstance3D) -> bool:
	if mi.mesh.get_surface_count() == 0:
		return false
	var src := mi.mesh.surface_get_material(0)
	return src != null and str(src.resource_name).contains("shoji")


## The "albedo_color" shader parameter of a twin (WHITE on junk).
static func _shader_color(m: ShaderMaterial) -> Color:
	var v: Variant = m.get_shader_parameter("albedo_color")
	return v as Color if v is Color else Color.WHITE


func _build_colliders(data: Dictionary) -> void:
	_colliders.clear()
	for raw in data.get("props", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var p: Dictionary = raw
		# Foreground decor (model props) must not trap the angler: only a
		# solid: true model prop gets a collider.
		if str(p.get("model", "")) != "" and not bool(p.get("solid", false)):
			continue
		var pos: Vector3 = _arr_vec3(p.get("pos", [0.0, 0.5, 0.0]))
		var sz: Vector3 = _arr_vec3(p.get("size", [1.0, 1.0, 1.0]))
		_colliders.append({"type": "box", "pos": Vector3(pos.x, 0.0, pos.z), "size": Vector3(sz.x, 0.0, sz.z)})
	for raw in data.get("lots", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var lot: Dictionary = raw
		var lp: Vector3 = _arr_vec3(lot["pos"])
		var lsz: Array = lot.get("size", [9.9, 9.2]) as Array
		_colliders.append({
			"type": "box",
			"pos": Vector3(lp.x, 0.0, lp.z),
			"size": Vector3(float(lsz[0]) * 0.78, 0.0, float(lsz[1]) * 0.78),
			"rot_y": float(lot.get("rot_y", 0.0)),
		})
	for raw in data.get("signposts", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var sp: Dictionary = raw
		var p: Vector3 = _arr_vec3(sp.get("pos", [0.0, 0.0, 1.5]))
		_colliders.append({"type": "circle", "pos": Vector3(p.x, 0.0, p.z), "radius": 0.22})
		# Closed exits get a barrier box across the 3.3 m road (the post alone
		# only reaches 0.62 m). Placed so the barrier's inward face lands 0.7 m
		# toward the plaza: the angler is stopped at the sign, probes past the
		# post still push, and 1.6 m inward stays clear (Pillar 5: no hard locks).
		if str(sp.get("status", "open")) == "closed":
			var rot_y := float(sp.get("rot_y", 0.0))
			var d := Vector2(-p.x, -p.z)
			if d.length_squared() > 0.0001:
				d = d.normalized()
			else:
				d = Vector2(0.0, 1.0)
			var ang := deg_to_rad(rot_y)
			var ca := cos(ang)
			var sa := sin(ang)
			# Box axes in XZ: local x -> (ca, -sa), local z -> (sa, ca).
			var extent: float = absf(d.dot(Vector2(ca, -sa))) * 1.7 + absf(d.dot(Vector2(sa, ca))) * 0.4
			var off := 0.7 - extent
			_colliders.append({
				"type": "box",
				"pos": Vector3(p.x + d.x * off, 0.0, p.z + d.y * off),
				"size": Vector3(3.4, 0.0, 0.8),
				"rot_y": rot_y,
			})
	# Bridges (pillar 5): only the two long-side rail strips get colliders,
	# offset by +/- rail_offset_x along the bridge's rotated local X axis, so
	# the deck centre and both ends stay completely open and walkable.
	for raw in data.get("bridges", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var b: Dictionary = raw
		var bp: Vector3 = _arr_vec3(b.get("pos", [0.0, 0.0, 0.0]))
		var rot_y := float(b.get("rot_y", 0.0))
		var length := float(b.get("length", 5.8))
		var rail_x := float(b.get("rail_offset_x", 0.89))
		var ang := deg_to_rad(rot_y)
		# Local x axis in XZ: (cos, -sin) (same convention as the sign barrier).
		var ax := Vector2(cos(ang), -sin(ang))
		for side in [-1.0, 1.0]:
			_colliders.append({
				"type": "box",
				"pos": Vector3(bp.x + ax.x * rail_x * side, 0.0, bp.z + ax.y * rail_x * side),
				"size": Vector3(0.16, 0.0, length),
				"rot_y": rot_y,
			})
	for raw in data.get("boulders", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var bd: Dictionary = raw
		var bp: Vector3 = _arr_vec3(bd["pos"])
		_colliders.append({"type": "circle", "pos": Vector3(bp.x, 0.0, bp.z), "radius": float(bd.get("radius", 0.4)) * 0.8})
	if data.has("camp_chair"):
		var chp: Vector3 = _arr_vec3(data["camp_chair"])
		_colliders.append({"type": "circle", "pos": Vector3(chp.x, 0.0, chp.z), "radius": 0.35})
	# Interior walls and blocked volumes: box colliders (optional rot_y, degrees).
	for key: String in ["walls", "blocked_boxes"]:
		for raw in data.get(key, []):
			if typeof(raw) != TYPE_DICTIONARY:
				continue
			var w := raw as Dictionary
			var wp := _arr_vec3(w.get("pos", [0.0, 0.0, 0.0]))
			var ws := _arr_vec3(w.get("size", [1.0, 1.0, 1.0]))
			_colliders.append({
				"type": "box",
				"pos": Vector3(wp.x, 0.0, wp.z),
				"size": Vector3(ws.x, 0.0, ws.z),
				"rot_y": float(w.get("rot_y", 0.0)),
			})


func _spawn_npcs(data: Dictionary) -> void:
	# Optional per-area NPC placement overrides (data "npc_overrides":
	# {npc_id: {"pos": [...], "facing": [...]}}); keeps data/npc/<id>.json
	# untouched (docs/design/2026-12-18-fish-market-install.md).
	var npc_overrides: Dictionary = {}
	var ovr_raw: Variant = data.get("npc_overrides", {})
	if ovr_raw is Dictionary:
		npc_overrides = ovr_raw as Dictionary
	for raw in data.get("npcs", []):
		var npc_id := str(raw)
		if _npcs.has(npc_id):
			continue
		_spawn_npc(npc_id, data, npc_overrides)
	# Business keepers (business-framework): every keeper whose business
	# area_id is this area spawns in addition to the area's npcs list, so
	# adding a business edits no shared file; npcs-list entries win (dedupe).
	for keeper in _businesses().keepers_for_area(area_id):
		if _npcs.has(keeper):
			continue
		_spawn_npc(keeper, data, npc_overrides)


## The Businesses data helper instance (data/businesses folder scan helpers).
func _businesses() -> RefCounted:
	if _biz_data == null:
		_biz_data = _BusinessesScript.new()
	return _biz_data


## Spawn one NPC by id (shared by the npcs list and the business-keeper scan).
func _spawn_npc(npc_id: String, data: Dictionary, npc_overrides: Dictionary) -> void:
	var path := "res://data/npc/%s.json" % npc_id
	if not FileAccess.file_exists(path):
		return
	var npc_data := DataLoader.load_dict(path, ["id", "character_sprite"])
	var cs := CharacterSprite.new()
	cs.name = "Npc_" + npc_id
	add_child(cs)
	cs.setup(str(npc_data.get("character_sprite", npc_id)))
	var ovr: Dictionary = {}
	var ov: Variant = npc_overrides.get(npc_id, null)
	if ov is Dictionary:
		ovr = ov as Dictionary
	var ovr_pos: Variant = ovr.get("pos", null)
	var has_ovr_pos: bool = typeof(ovr_pos) == TYPE_ARRAY and (ovr_pos as Array).size() == 3
	if has_ovr_pos:
		cs.position = _arr_vec3(ovr_pos as Array)
	else:
		cs.position = _arr_vec3(npc_data.get("spawn", [1.8, 0.0, 1.2]))
		# Terrain areas (Cedar Town): drop the NPC onto the ground surface.
		var npc_geo := AreaGeo.for_area(data)
		if npc_geo.has_terrain():
			var ngy := npc_geo.ground_y(cs.position.x, cs.position.z)
			if is_finite(ngy):
				cs.position.y = ngy
	var facing: Array = npc_data.get("facing", [-1.0, 0.0])
	if ovr.has("facing") and typeof(ovr["facing"]) == TYPE_ARRAY and (ovr["facing"] as Array).size() == 2:
		facing = ovr["facing"] as Array
	cs.set_facing(Vector2(float(facing[0]), float(facing[1])))
	cs.play("idle")
	_npcs[npc_id] = cs
	# An NPC standing at a lot door (the fish-market porch, e.g. Hana on
	# Door_L12) must not block the door: no collider when a Door_ marker is
	# within a metre. This exemption is required, not cosmetic:
	# tests/test_town_buildings.gd::test_town_lot_colliders_block_buildings_and_keep_doors_clear
	# asserts that a radius-0.4 probe at every Door_ position is not pushed
	# by any collider, and the NPC spawns exactly on that door tile.
	var door_nearby := false
	for raw_lot in data.get("lots", []):
		if typeof(raw_lot) != TYPE_DICTIONARY:
			continue
		var door := get_node_or_null("Door_" + str((raw_lot as Dictionary).get("id", ""))) as Node3D
		if door != null and Vector2(
				cs.position.x - door.global_position.x,
				cs.position.z - door.global_position.z).length() <= 1.0:
			door_nearby = true
			break
	if not door_nearby:
		_colliders.append({"type": "circle", "pos": Vector3(cs.position.x, 0.0, cs.position.z), "radius": 0.5})


func _build_fishing_visuals() -> void:
	if _line_chain == null:
		_line_chain = _LineChainScript.new()
	if _rod_line_cfg.is_empty() and FileAccess.file_exists(_ROD_LINE_CFG_PATH):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_ROD_LINE_CFG_PATH))
		if parsed is Dictionary:
			_rod_line_cfg = parsed
	_refresh_rod_flex()
	# Tapered camera-facing ribbon rod (R3): unshaded, double-sided, vertex colors.
	_rod_mesh = RibbonMesh.new()
	_rod_node = MeshInstance3D.new()
	_rod_node.name = "ProceduralRod"
	_rod_node.mesh = _rod_mesh
	var rod_mat := StandardMaterial3D.new()
	rod_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rod_mat.albedo_color = Color.WHITE
	rod_mat.vertex_color_use_as_albedo = true
	rod_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_rod_node.material_override = rod_mat
	add_child(_rod_node)

	# Hi-vis blaze-orange camera-facing ribbon line (R3).
	_line_mesh = RibbonMesh.new()
	_line_node = MeshInstance3D.new()
	_line_node.name = "FishingLine"
	_line_node.mesh = _line_mesh
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color.WHITE
	line_mat.vertex_color_use_as_albedo = true
	line_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line_node.material_override = line_mat
	add_child(_line_node)

	# Boat-wake drag ripples (R3): hidden and empty on a clean dead drift.
	_drag_wake_mesh = ImmediateMesh.new()
	_drag_wake_node = MeshInstance3D.new()
	_drag_wake_node.name = "DragWake"
	_drag_wake_node.mesh = _drag_wake_mesh
	var wake_mat := StandardMaterial3D.new()
	wake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wake_mat.albedo_color = Color.WHITE
	wake_mat.vertex_color_use_as_albedo = true
	wake_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_drag_wake_node.material_override = wake_mat
	_drag_wake_node.visible = false
	add_child(_drag_wake_node)

	_fly_marker = MeshInstance3D.new()
	_fly_marker.name = "FlyMarker"
	var sm := SphereMesh.new()
	sm.radius = 0.08
	sm.height = 0.16
	_fly_marker.mesh = sm
	var fly_mat := StandardMaterial3D.new()
	fly_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fly_mat.albedo_color = Color(1.0, 0.45, 0.15)
	_fly_marker.material_override = fly_mat
	_fly_marker.visible = false
	add_child(_fly_marker)

	_rise_ring = MeshInstance3D.new()
	_rise_ring.name = "RiseRing"
	var tm := TorusMesh.new()
	tm.inner_radius = 0.24
	tm.outer_radius = 0.34
	_rise_ring.mesh = tm
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 1.0, 1.0)
	_rise_ring.material_override = ring_mat
	_rise_ring.visible = false
	add_child(_rise_ring)

	_reach_ring_mesh = ImmediateMesh.new()
	_reach_ring_node = MeshInstance3D.new()
	_reach_ring_node.name = "ReachRing"
	_reach_ring_node.mesh = _reach_ring_mesh
	var reach_mat := StandardMaterial3D.new()
	reach_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	reach_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	reach_mat.vertex_color_use_as_albedo = true
	reach_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_reach_ring_node.material_override = reach_mat
	add_child(_reach_ring_node)

	_aim_reticle = Node3D.new()
	_aim_reticle.name = "AimReticle"
	_aim_reticle_mat = StandardMaterial3D.new()
	_aim_reticle_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_aim_reticle_mat.albedo_color = Color(1.0, 0.9, 0.35)
	var ret_ring := MeshInstance3D.new()
	var rtm := TorusMesh.new()
	rtm.inner_radius = 0.20
	rtm.outer_radius = 0.28
	ret_ring.mesh = rtm
	ret_ring.material_override = _aim_reticle_mat
	_aim_reticle.add_child(ret_ring)
	var ret_dot := MeshInstance3D.new()
	var rdm := SphereMesh.new()
	rdm.radius = 0.06
	rdm.height = 0.12
	ret_dot.mesh = rdm
	ret_dot.material_override = _aim_reticle_mat
	_aim_reticle.add_child(ret_dot)
	_aim_reticle.visible = false
	add_child(_aim_reticle)

	_accuracy_circle_mesh = ImmediateMesh.new()
	_accuracy_circle_node = MeshInstance3D.new()
	_accuracy_circle_node.name = "AccuracyCircle"
	_accuracy_circle_node.mesh = _accuracy_circle_mesh
	_accuracy_circle_node.material_override = reach_mat
	add_child(_accuracy_circle_node)

	_beat_arc_mesh = ImmediateMesh.new()
	_beat_arc_node = MeshInstance3D.new()
	_beat_arc_node.name = "BeatArc"
	_beat_arc_node.mesh = _beat_arc_mesh
	_beat_arc_node.material_override = reach_mat
	add_child(_beat_arc_node)

	_beat_marker = MeshInstance3D.new()
	_beat_marker.name = "BeatMarker"
	var bmm := SphereMesh.new()
	bmm.radius = 0.08
	bmm.height = 0.16
	_beat_marker.mesh = bmm
	_beat_marker_mat = StandardMaterial3D.new()
	_beat_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_beat_marker_mat.albedo_color = Color(1.0, 0.95, 0.3)
	_beat_marker.material_override = _beat_marker_mat
	_beat_marker.visible = false
	add_child(_beat_marker)

	_fish_shadow = MeshInstance3D.new()
	_fish_shadow.name = "FishShadow"
	var fsm := SphereMesh.new()
	fsm.radius = 0.22
	fsm.height = 0.04
	_fish_shadow.mesh = fsm
	_fish_shadow.scale = Vector3(1.6, 1.0, 0.7)
	var fs_mat := StandardMaterial3D.new()
	fs_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fs_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fs_mat.albedo_color = Color(0.08, 0.14, 0.28, 0.78)
	_fish_shadow.material_override = fs_mat
	_fish_shadow.visible = false
	add_child(_fish_shadow)

	_surge_ring = MeshInstance3D.new()
	_surge_ring.name = "SurgeRing"
	var srm := TorusMesh.new()
	srm.inner_radius = 0.30
	srm.outer_radius = 0.44
	_surge_ring.mesh = srm
	var sr_mat := StandardMaterial3D.new()
	sr_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sr_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sr_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.9)
	_surge_ring.material_override = sr_mat
	_surge_ring.visible = false
	add_child(_surge_ring)


func _update_reach_ring(f: Node) -> void:
	_reach_ring_mesh.clear_surfaces()
	if _accuracy_circle_mesh != null:
		_accuracy_circle_mesh.clear_surfaces()
	if _beat_arc_mesh != null:
		_beat_arc_mesh.clear_surfaces()
	var st: String = f.get_state()
	var show_preview := (st == "IDLE" and _angler != null and not _angler.is_moving and not _lanes.is_empty() and not _any_modal_open())
	if (st != "AIMING" and not show_preview) or _angler == null:
		if _aim_reticle != null:
			_aim_reticle.visible = false
		if _beat_marker != null:
			_beat_marker.visible = false
		return
	var reach_r: float = f.get_reach()
	var center: Vector3 = _angler.global_position
	var y_h: float = 0.04
	var half_w: float = 0.055
	var segs: int = 64
	var col_water := Color(0.85, 0.98, 1.0, 0.85)
	var col_land := Color(0.55, 0.60, 0.65, 0.22)

	_reach_ring_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var a0: float = TAU * float(i) / float(segs)
		var a1: float = TAU * float(i + 1) / float(segs)
		var d0 := Vector3(cos(a0), 0.0, sin(a0))
		var d1 := Vector3(cos(a1), 0.0, sin(a1))
		var mid_p := center + ((d0 + d1) * 0.5).normalized() * reach_r
		var col: Color = col_water if f.is_in_water(mid_p, _area_data_cache) else col_land
		var i0 := center + d0 * (reach_r - half_w) + Vector3(0.0, y_h, 0.0)
		var o0 := center + d0 * (reach_r + half_w) + Vector3(0.0, y_h, 0.0)
		var i1 := center + d1 * (reach_r - half_w) + Vector3(0.0, y_h, 0.0)
		var o1 := center + d1 * (reach_r + half_w) + Vector3(0.0, y_h, 0.0)
		_reach_ring_mesh.surface_set_color(col); _reach_ring_mesh.surface_add_vertex(i0)
		_reach_ring_mesh.surface_set_color(col); _reach_ring_mesh.surface_add_vertex(o0)
		_reach_ring_mesh.surface_set_color(col); _reach_ring_mesh.surface_add_vertex(o1)
		_reach_ring_mesh.surface_set_color(col); _reach_ring_mesh.surface_add_vertex(i0)
		_reach_ring_mesh.surface_set_color(col); _reach_ring_mesh.surface_add_vertex(o1)
		_reach_ring_mesh.surface_set_color(col); _reach_ring_mesh.surface_add_vertex(i1)
	_reach_ring_mesh.surface_end()

	if _aim_reticle != null:
		var aim_p: Vector3 = f.get_aim_pos()
		_aim_reticle.visible = true
		_aim_reticle.position = Vector3(aim_p.x, 0.05, aim_p.z)
		if _aim_reticle_mat != null:
			_aim_reticle_mat.albedo_color = Color(1.0, 0.88, 0.25) if f.active_lane_id != "" else Color(0.80, 0.92, 1.0)
		var dir: Vector2 = fly_screen_dir(_camera, _angler.global_position, aim_p)
		if st == "AIMING" and dir.length_squared() > 0.0001:
			_angler.set_facing(dir)

	if st != "AIMING":
		if _beat_marker != null:
			_beat_marker.visible = false
		return

	var phase: Dictionary = f.get_cast_phase()
	var grade: String = str(phase.get("grade", "good"))
	var scatter_r: float = float(phase.get("scatter_m", 0.55))
	if _accuracy_circle_mesh != null:
		var aim_p2: Vector3 = f.get_aim_pos()
		var acc_col := Color(0.35, 1.0, 0.45, 0.9) if grade == "perfect" else (Color(1.0, 0.88, 0.25, 0.85) if (grade == "good" or grade == "ready") else Color(1.0, 0.42, 0.25, 0.85))
		var acc_segs := 40
		var acc_hw := 0.025
		_accuracy_circle_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in range(acc_segs):
			var a0 := TAU * float(i) / float(acc_segs)
			var a1 := TAU * float(i + 1) / float(acc_segs)
			var d0 := Vector3(cos(a0), 0.0, sin(a0))
			var d1 := Vector3(cos(a1), 0.0, sin(a1))
			var i0 := Vector3(aim_p2.x, 0.055, aim_p2.z) + d0 * maxf(0.02, scatter_r - acc_hw)
			var o0 := Vector3(aim_p2.x, 0.055, aim_p2.z) + d0 * (scatter_r + acc_hw)
			var i1 := Vector3(aim_p2.x, 0.055, aim_p2.z) + d1 * maxf(0.02, scatter_r - acc_hw)
			var o1 := Vector3(aim_p2.x, 0.055, aim_p2.z) + d1 * (scatter_r + acc_hw)
			_accuracy_circle_mesh.surface_set_color(acc_col); _accuracy_circle_mesh.surface_add_vertex(i0)
			_accuracy_circle_mesh.surface_set_color(acc_col); _accuracy_circle_mesh.surface_add_vertex(o0)
			_accuracy_circle_mesh.surface_set_color(acc_col); _accuracy_circle_mesh.surface_add_vertex(o1)
			_accuracy_circle_mesh.surface_set_color(acc_col); _accuracy_circle_mesh.surface_add_vertex(i0)
			_accuracy_circle_mesh.surface_set_color(acc_col); _accuracy_circle_mesh.surface_add_vertex(o1)
			_accuracy_circle_mesh.surface_set_color(acc_col); _accuracy_circle_mesh.surface_add_vertex(i1)
		_accuracy_circle_mesh.surface_end()

	var relaxed := bool(phase.get("relaxed", false))
	if _beat_arc_mesh != null and _beat_marker != null:
		if relaxed:
			_beat_marker.visible = false
		else:
			var arc_c := center + Vector3(0.0, 1.35, 0.0)
			var arc_r := 0.82
			var arc_hw := 0.055
			var arc_segs := 20
			var ang_2 := PI / 6.0 # 2 o'clock (right)
			var ang_12 := PI * 0.5 # 12 o'clock (top)
			_beat_arc_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(arc_segs):
				var u0 := float(i) / float(arc_segs)
				var u1 := float(i + 1) / float(arc_segs)
				var th0 := lerpf(ang_2, ang_12, u0)
				var th1 := lerpf(ang_2, ang_12, u1)
				var col := Color(0.30, 1.0, 0.45, 0.95) if u0 < 0.25 else Color(0.85, 0.92, 1.0, 0.55)
				var r0 := Vector3(cos(th0), sin(th0), 0.0)
				var r1 := Vector3(cos(th1), sin(th1), 0.0)
				var i0 := arc_c + r0 * (arc_r - arc_hw)
				var o0 := arc_c + r0 * (arc_r + arc_hw)
				var i1 := arc_c + r1 * (arc_r - arc_hw)
				var o1 := arc_c + r1 * (arc_r + arc_hw)
				_beat_arc_mesh.surface_set_color(col); _beat_arc_mesh.surface_add_vertex(i0)
				_beat_arc_mesh.surface_set_color(col); _beat_arc_mesh.surface_add_vertex(o0)
				_beat_arc_mesh.surface_set_color(col); _beat_arc_mesh.surface_add_vertex(o1)
				_beat_arc_mesh.surface_set_color(col); _beat_arc_mesh.surface_add_vertex(i0)
				_beat_arc_mesh.surface_set_color(col); _beat_arc_mesh.surface_add_vertex(o1)
				_beat_arc_mesh.surface_set_color(col); _beat_arc_mesh.surface_add_vertex(i1)
			_beat_arc_mesh.surface_end()
			var bpos := float(phase.get("beat_pos", 0.0))
			var mth := lerpf(ang_2, ang_12, bpos)
			_beat_marker.visible = true
			_beat_marker.position = arc_c + Vector3(cos(mth) * arc_r, sin(mth) * arc_r, 0.0)
			if _beat_marker_mat != null:
				_beat_marker_mat.albedo_color = Color(0.30, 1.0, 0.45) if grade == "perfect" else (Color(1.0, 0.88, 0.25) if (grade == "good" or grade == "ready") else Color(1.0, 0.45, 0.25))


func _update_fishing_visuals(delta: float) -> void:
	if _rod_mesh == null or _line_mesh == null or not get_tree().root.has_node("Fishing"):
		return
	var f := get_tree().root.get_node("Fishing")
	var st: String = f.get_state()
	_rod_mesh.clear_surfaces()
	_line_mesh.clear_surfaces()
	if _reach_ring_mesh != null:
		_update_reach_ring(f)

	var show_line := (st == "CASTING" or st == "DRIFTING" or st == "RISING" or st == "FIGHTING")
	if show_line or st == "NETTING":
		_face_toward_fly()
	# Sasoi twitch: the fly (and the line end) bob together.
	var fly_bob := Vector3.ZERO
	if st == "DRIFTING" and float(f.drift.sasoi_twitch_timer) > 0.0:
		_sasoi_bob += delta * 26.0
		fly_bob = Vector3(0.0, 0.022 * sin(_sasoi_bob), 0.0)
	if _fly_marker != null:
		_fly_marker.visible = (st == "CASTING" or st == "DRIFTING" or st == "RISING")
		if _fly_marker.visible:
			_fly_marker.position = f.drift.fly_pos + fly_bob + Vector3(0.0, 0.03, 0.0)

	if _fish_shadow != null:
		_fish_shadow.visible = (st == "FIGHTING")
		if st == "FIGHTING":
			var fp: Vector3 = f.get_fish_world_pos()
			# The fight shadow rides the water surface (every area), sized by the
			# fish's rolled length when one exists (tier scale as the fallback).
			var fwy := float(f.call("water_y_at", fp.x, fp.z))
			if not is_finite(fwy):
				# Dry spot under the fish (clamp fallback): hide instead of
				# writing a NaN transform the renderer rejects every frame.
				_fish_shadow.visible = false
			else:
				_fish_shadow.position = Vector3(fp.x, fwy, fp.z)
				var rolled_len_cm := float(f.get("_rolled_length_cm"))
				if rolled_len_cm > 0.0:
					var fight_len := FishShadows.shadow_length_m(rolled_len_cm) / 0.44
					_fish_shadow.scale = Vector3(fight_len, 1.0, fight_len * 0.44)
				else:
					var sc_f := 1.0 + 0.25 * float(maxi(0, f.fight.fish_tier - 1))
					_fish_shadow.scale = Vector3(1.6 * sc_f, 1.0, 0.7 * sc_f)

	if _surge_ring != null:
		_surge_ring.visible = (st == "FIGHTING" and f.is_fish_surging())
		if _surge_ring.visible:
			_surge_pulse += delta * 4.0
			var ssc := 0.85 + fmod(_surge_pulse, 0.9)
			var fp2: Vector3 = f.get_fish_world_pos()
			_surge_ring.position = Vector3(fp2.x, 0.02, fp2.z)
			_surge_ring.scale = Vector3(ssc, 1.0, ssc)

	if _rise_ring != null:
		_rise_ring.visible = (st == "RISING")
		if st == "RISING":
			_rise_pulse += delta * 2.5
			var sc := 0.8 + fmod(_rise_pulse, 1.2)
			_rise_ring.position = f.drift.fly_pos + Vector3(0.0, 0.02, 0.0)
			_rise_ring.scale = Vector3(sc, 1.0, sc)

	if show_line:
		var hand: Vector3 = _angler.hand_position()
		var fly_p: Vector3 = f.get_fish_world_pos() if st == "FIGHTING" else f.drift.fly_pos
		var to_fly: Vector3 = fly_p - hand
		var horiz := Vector3(to_fly.x, 0.0, to_fly.z)
		var fwd := horiz.normalized() if horiz.length() > 0.05 else Vector3(0.0, 0.0, -1.0)
		var tension: float = clampf(f.get_tension() if st == "FIGHTING" else 0.12, 0.0, 1.2)

		# Side pressure runs along the camera's flattened right axis, so "steer
		# right" matches the screen whatever the camera yaw.
		var side_vec := Vector3.ZERO
		var cam_right := Vector3.ZERO
		# r3 fix-up (SPEC A step 1, corrected): only the STEERING moves out of the
		# drawn bend vector (it swings the butt instead -- r3 doc: "Steering no
		# longer goes into the bend vector"); the fish pull stays as the drawn
		# blade's side pressure. The gameplay tip keeps the full legacy vector.
		var draw_side := Vector3.ZERO
		if st == "FIGHTING":
			cam_right = _camera.global_transform.basis.x if _camera != null else Vector3.RIGHT
			cam_right.y = 0.0
			cam_right = cam_right.normalized() if cam_right.length_squared() > 0.0001 else Vector3.RIGHT
			side_vec = cam_right * (f.get_rod_angle() * 0.85)
			# Rod bends toward the running fish (spec 3b / Topher B): the fish's
			# lateral offset from the line's origin steers the drawn bend toward
			# the fish, on top of the fish-pull side pressure (rod.pull_gain in
			# data/rod_line.json).
			var fight_node: Variant = f.get("fight")
			var lat_off: float = float(fight_node.fish_x) if fight_node != null else (f.get_fish_world_pos() - hand).dot(cam_right)
			var pull_gain: float = _rod_cfg_f("pull_gain", 0.9)
			var pull_side := clampf(lat_off / 2.0, -1.0, 1.0) * tension * pull_gain
			side_vec += cam_right * pull_side
			draw_side = cam_right * pull_side

		# Rod tip: stays inside viewport, bends toward the fly + side pressure.
		# While DRIFTING the tip height follows rod_tip_height and drag_tension
		# noses the tip down (R3, Topher's decision).
		var rod_tip: Vector3
		if st == "DRIFTING":
			var tip_height: float = clampf(float(f.get_rod_tip_height()), 0.0, 1.0)
			var tip_y: float = lerpf(0.30, 1.55, tip_height) - float(f.drift.drag_tension) * 0.28
			rod_tip = hand + fwd * (0.95 + tension * 0.45) + side_vec + Vector3(0.0, tip_y, 0.0)
		else:
			rod_tip = hand + fwd * (0.95 + tension * 0.45) + side_vec + Vector3(0.0, 0.95 - tension * 0.55, 0.0)
		# Gameplay reads the UNSprung tip (never spring-lag logic); only the
		# drawn rod/line below use the sprung polyline.
		_last_rod_tip_world = rod_tip

		# Rod v2: load-driven bend from the same hand/side inputs, oriented along
		# the existing rod_tip pose (reach and tip height kept) plus the sprung tip
		# offset. side_vec is SUBTRACTED from the base direction so side pressure
		# only drives the lateral bend, not a second rigid lean. Load = tension
		# fighting, drag_tension drifting, load_default otherwise (data/rod_line.json).
		var rod_load := _rod_cfg_f("load_default", 0.12)
		if st == "FIGHTING":
			rod_load = tension
		elif st == "DRIFTING":
			rod_load = float(f.drift.drag_tension)
		rod_load = clampf(rod_load, 0.0, _rod_cfg_f("load_max", 1.2))
		# Reset the spring ONCE on leaving FIGHTING: resetting every non-fighting
		# frame keeps _t at 0 and freezes the over-load tremor into a constant
		# offset instead of a wobble.
		var fighting := st == "FIGHTING"
		if _rod_spring_was_fighting and not fighting:
			_rod_spring.call("reset")
			# r3 fix-up: the hookset-neutral butt azimuth lives only for the fight.
			_fight_butt_neutral = Vector3.ZERO
		_rod_spring_was_fighting = fighting
		_refresh_rod_flex()
		var base_reach := rod_tip - hand - side_vec
		# r3 fix (reviewer): the butt direction is built the SAME way for every
		# steer value, including 0: the FIGHTING neutral azimuth (direction to the
		# fly captured ONCE at the hookset -- see _fight_butt_neutral) yawed toward
		# the steer side by abs(rod_angle) * rod.butt_lean_deg, then re-elevated to
		# the unflexed base_reach tilt. There is no zero-steer fallback any more, so
		# releasing or re-applying steering cannot jump the rod in yaw or elevation.
		var butt_dir := Vector3.ZERO
		var fish_dir := Vector3.ZERO
		if st == "FIGHTING":
			var steer: float = float(f.get_rod_angle())
			var base_dir_n := base_reach.normalized() if base_reach.length_squared() > 1e-8 else Vector3.FORWARD
			# r3 fix-up spec (1): the butt direction IS the unflexed rod direction
			# (the base_reach tilt, unchanged), rotated about UP by
			# rod_angle * rod.butt_lean_deg -- for EVERY steer value including 0
			# (rot -> 0 smoothly), so releasing/re-applying steering cannot jump
			# the rod, and the first drawn segment equals butt_dir.
			# r3 fix-up (SPEC A step 1, corrected): the neutral azimuth is the
			# horizontal direction to the FLY captured ONCE entering FIGHTING
			# (hookset), NOT the live fish direction: drift.fly_pos is frozen while
			# fighting, so a running fish leaves the butt line (h != 0) and the
			# bend arcs back to it. Captured on the first fighting frame; cleared
			# on leaving FIGHTING.
			if _fight_butt_neutral.length_squared() < 1e-8:
				var fly_cap: Vector3 = f.drift.fly_pos
				var cap := Vector3(fly_cap.x - hand.x, 0.0, fly_cap.z - hand.z)
				_fight_butt_neutral = cap.normalized() if cap.length_squared() > 1e-8 else Vector3.FORWARD
			var flat := _fight_butt_neutral
			if flat.length_squared() < 1e-8:
				flat = Vector3(base_dir_n.x, 0.0, base_dir_n.z)
				flat = flat.normalized() if flat.length_squared() > 1e-8 else Vector3.FORWARD
			var lean_rad: float = deg_to_rad(_rod_cfg_f("butt_lean_deg", 40.0)) * absf(steer)
			var rot := 0.0
			if lean_rad > 1e-9:
				# Empirical sign: pick the rotation that actually moves the butt
				# toward the steer side (never assume a yaw handedness).
				var toward := cam_right * signf(steer)
				rot = lean_rad if flat.rotated(Vector3.UP, lean_rad).dot(toward) > flat.rotated(Vector3.UP, -lean_rad).dot(toward) else -lean_rad
			var butt_horiz := flat.rotated(Vector3.UP, rot)
			var cos_e := sqrt(maxf(0.0, 1.0 - base_dir_n.y * base_dir_n.y))
			butt_dir = Vector3(butt_horiz.x * cos_e, base_dir_n.y, butt_horiz.z * cos_e)
			# r3 fix-up spec (2): h is the fish's horizontal lateral offset from
			# the butt line, dot(fish - HAND, horizontal perpendicular of
			# butt_dir) -- so pass the fish offset from the HAND (the rod tip
			# already carries the legacy side pressure, which would otherwise
			# subtract from h and flip the cue). Unscaled: tension already
			# scales the total bend via tip_bend_deg; rod_visual derives the
			# fish/droop share from the lateral offset only, so an edge-on fish
			# bends with droop only.
			fish_dir = fly_p - hand
		var rod_pts: PackedVector3Array = _rod_spring.call(
				"bend_points", hand, base_reach.normalized(), Vector3.UP, draw_side, rod_load,
				base_reach.length(), _rod_draw_cfg, butt_dir, fish_dir)
		var tip_off: Vector3 = _rod_spring.call("step", delta, rod_load, _rod_draw_cfg)
		if tip_off != Vector3.ZERO:
			var tip_w := rod_pts.size() - 1
			for i in rod_pts.size():
				rod_pts[i] += tip_off * (float(i) / float(tip_w))
		# r3 fix-up spec (1): NO post-bend rigid lean/offset of any kind on
		# rod_pts (only the spring tip_off above). The old linear side_vec lean
		# reintroduced steering and fish pull as a whole-rod rigid lean: the
		# first segment stopped equalling butt_dir and the unflexed elevation
		# changed. The drawn rod reads the arc from bend_points alone; the
		# gameplay tip (_last_rod_tip_world) keeps the legacy side pressure.
		_draw_polyline_ribbon(_rod_mesh, rod_pts, 0.030, 0.010,
				Color(0.55, 0.36, 0.16), Color(0.76, 0.56, 0.30))

		# Hi-vis blaze-orange ribbon line, relaxed catenary sag on a clean drift,
		# taut and darkened toward the fly while dragging (R3).
		var fly_draw: Vector3 = fly_p + fly_bob
		var drag_amt: float = 0.0
		var line_col_end := Color(1.0, 0.42, 0.08)
		if st == "DRIFTING":
			drag_amt = clampf(float(f.drift.drag_amount), 0.0, 1.0)
			if drag_amt > 0.15:
				line_col_end = Color(1.0, 0.42, 0.08).lerp(Color(0.65, 0.24, 0.08), minf(1.0, (drag_amt - 0.15) * 2.0))
		# Line v2: 16-node pinned chain stepped from the drawn (sprung) rod tip
		# to the fly/fish point at the ACTUAL local water surface; same colours
		# and drag darkening as the old bezier.
		var line_tip: Vector3 = rod_pts[rod_pts.size() - 1] if rod_pts.size() > 0 else rod_tip
		var line_water_y := float(f.water_y_at(fly_draw.x, fly_draw.z)) if f.has_method("water_y_at") else -0.04
		_line_chain.call("step", delta, line_tip, fly_draw, rod_load, line_water_y)
		_draw_polyline_ribbon(_line_mesh, _line_chain.call("points"), 0.016, 0.008,
				Color(1.0, 0.42, 0.08), line_col_end)

	_update_drag_wake(f, st)


func _rod_cfg_f(key: String, dflt: float) -> float:
	var rod: Variant = _rod_line_cfg.get("rod", {})
	return float(rod.get(key, dflt)) if rod is Dictionary else dflt


## Per-rod flex of the equipped rod (data/items.json "flex"), read back as the
## `_rod_flex` property; the drawn rod + tip spring use `_rod_draw_cfg`. Rebuilds
## the cached Dictionary only when the equipped rod (or its flex) changes.
func _refresh_rod_flex() -> void:
	var rod_id := ""
	var root := get_tree().root if get_tree() != null else null
	if root != null and root.has_node("Game") and root.has_node("Registry"):
		var lo: Variant = root.get_node("Game").get("active_loadout")
		if lo != null:
			rod_id = str(lo.get("rod_id"))
		var item: Dictionary = (root.get_node("Registry") as Node).call("get_item", rod_id)
		_rod_flex = float(item.get("flex", -1.0))
	if rod_id == _rod_draw_cfg_id and _rod_flex == _rod_draw_cfg_flex:
		return
	_rod_draw_cfg_id = rod_id
	_rod_draw_cfg_flex = _rod_flex
	_rod_draw_cfg = _rod_line_cfg.duplicate(true)
	var rod_sec: Variant = _rod_draw_cfg.get("rod", {})
	if rod_sec is Dictionary and _rod_flex > 0.0:
		(rod_sec as Dictionary)["flex"] = _rod_flex


func _cam_axis_flat(basis_axis: Vector3, dflt: Vector3) -> Vector3:
	var v := basis_axis
	v.y = 0.0
	return v.normalized() if v.length_squared() > 0.0001 else dflt


func _on_rod_spring_hooked(_fish_id: String) -> void:
	if _rod_spring == null:
		return
	# Hookset whip: tip springs up and away from the camera, oriented by the
	# camera axes (never a fixed world direction); magnitude in data/rod_line.json.
	var mag: float = _rod_cfg_f("kick_hooked", 0.5)
	var fwd := _cam_axis_flat(-(_camera.global_transform.basis.z if _camera != null else Vector3.FORWARD), Vector3.FORWARD)
	_rod_spring.call("kick", (Vector3.UP * 0.65 + fwd * 0.45) * mag)


func _on_rod_spring_surge(_fish_id: String) -> void:
	if _rod_spring == null:
		return
	# Surge kick: the fish drives the tip forward and down, again camera-oriented.
	var mag: float = _rod_cfg_f("kick_surge", 0.35)
	var fwd := _cam_axis_flat(-(_camera.global_transform.basis.z if _camera != null else Vector3.FORWARD), Vector3.FORWARD)
	_rod_spring.call("kick", (fwd * 0.55 - Vector3.UP * 0.45) * mag)


## Camera-facing tapered triangle-strip ribbon along a polyline (rod v2 draws
## bend/chain points instead of one bezier; same widths and colours).
func _draw_polyline_ribbon(im: RibbonMesh, pts: PackedVector3Array, hw0: float, hw1: float, col0: Color, col1: Color) -> void:
	if im == null or pts.size() < 2:
		return
	var cam_pos: Vector3 = _camera.global_position if _camera != null else Vector3.ZERO
	var last := pts.size() - 1
	im.begin_strip()
	for i in pts.size():
		var u := float(i) / float(last)
		var pt := pts[i]
		var tan := pts[mini(i + 1, last)] - pts[ maxi(i - 1, 0)]
		if tan.length_squared() < 0.0001:
			tan = pts[last] - pts[0]
		var view_dir := cam_pos - pt
		if view_dir.length_squared() < 0.0001:
			view_dir = Vector3(0.0, 0.0, -1.0)
		var side := tan.cross(view_dir)
		if side.length_squared() < 0.0001:
			side = tan.cross(Vector3.UP)
		if side.length_squared() < 0.0001:
			side = Vector3.RIGHT
		side = side.normalized()
		var hw := lerpf(hw0, hw1, u)
		var col := col0.lerp(col1, u)
		im.surface_set_color(col)
		im.surface_add_vertex(pt - side * hw)
		im.surface_set_color(col)
		im.surface_add_vertex(pt + side * hw)
	im.surface_end()


func get_rod_tip_world_pos() -> Vector3:
	return _last_rod_tip_world


## Camera-facing tapered triangle-strip ribbon along a quadratic bezier.
func _draw_bezier_ribbon(im: RibbonMesh, p0: Vector3, ctrl: Vector3, p1: Vector3, hw0: float, hw1: float, col0: Color, col1: Color, segs: int) -> void:
	if im == null:
		return
	var cam_pos: Vector3 = _camera.global_position if _camera != null else Vector3.ZERO
	im.begin_strip()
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
	im.surface_end()


## Boat-wake drag ripples (R3): twin diverging V-arms behind the fly while the
## line drags; ZERO ripples on a clean dead drift.
func _update_drag_wake(f: Node, st: String) -> void:
	if _drag_wake_mesh == null or _drag_wake_node == null:
		return
	var drag_amt: float = float(f.drift.drag_amount) if st == "DRIFTING" else 0.0
	if st != "DRIFTING" or drag_amt < 0.15:
		_drag_wake_node.visible = false
		_drag_wake_mesh.clear_surfaces()
		return
	_drag_wake_node.visible = true
	_drag_wake_mesh.clear_surfaces()
	var fly_p: Vector3 = f.drift.fly_pos
	var flow: Vector2 = f.drift.flow_dir
	var back := -Vector3(flow.x, 0.0, flow.y)
	if back.length_squared() < 0.0001:
		back = Vector3(1.0, 0.0, 0.0)
	back = back.normalized()
	var side := Vector3(back.z, 0.0, -back.x)
	var arm_len: float = lerpf(0.45, 0.65, clampf(drag_amt, 0.0, 1.0))
	var spread: float = lerpf(0.12, 0.30, clampf(drag_amt, 0.0, 1.0))
	var apex := Vector3(fly_p.x, -0.02, fly_p.z)
	var col_bright := Color(1.0, 1.0, 1.0, 0.85)
	var col_faint := Color(0.6, 0.95, 1.0, 0.0)
	var segs := 6
	for sgn: float in [-1.0, 1.0]:
		var tip_pt := apex + back * arm_len + side * (spread * sgn)
		_drag_wake_mesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		for i in range(segs + 1):
			var u: float = float(i) / float(segs)
			var pt: Vector3 = apex.lerp(tip_pt, u)
			var hw: float = lerpf(0.035, 0.008, u)
			var col: Color = col_bright.lerp(col_faint, u)
			_drag_wake_mesh.surface_set_color(col)
			_drag_wake_mesh.surface_add_vertex(pt - side * hw)
			_drag_wake_mesh.surface_set_color(col)
			_drag_wake_mesh.surface_add_vertex(pt + side * hw)
		_drag_wake_mesh.surface_end()


func apply_season_palette() -> void:
	# Interiors keep their own fixed palette (no season bank/foliage retint).
	if _is_interior(_area_data_cache):
		return
	if not get_tree().root.has_node("Clock"):
		return
	var clk := get_tree().root.get_node("Clock")
	var d := DataLoader.load_dict("res://data/seasons.json", ["seasons"])
	var season: Dictionary = {}
	for raw in d.get("seasons", []):
		if typeof(raw) == TYPE_DICTIONARY and str((raw as Dictionary).get("id", "")) == clk.season_id:
			season = raw as Dictionary
			break
	if season.is_empty():
		season = clk.get_season_data()
	_look.apply_season(season)
	if _bank_mat != null and season.has("bank_color"):
		_bank_mat.set_shader_parameter("base_color", _arr_color(season["bank_color"]))
	if _far_bank_mat != null and season.has("bank_color"):
		_far_bank_mat.set_shader_parameter("base_color", _arr_color(season["bank_color"]).darkened(0.15))
	if _leaf_mat != null and season.has("foliage_color"):
		if _leaf_mat is ShaderMaterial:
			(_leaf_mat as ShaderMaterial).set_shader_parameter(
				"albedo_color", _arr_color(season["foliage_color"]))
	if _foreground != null and season.has("foliage_color"):
		_foreground.apply_foliage(_arr_color(season["foliage_color"]))
	# The daylight blend rides on top of the fresh season palette.
	_refresh_daylight(true)


func _build_current_seams(data: Dictionary) -> void:
	var water: Dictionary = data.get("water", {})
	if water.is_empty() or str(data.get("water_shape", "")) == "pond":
		return
	var seam_mat := StandardMaterial3D.new()
	seam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	seam_mat.albedo_color = Color(0.85, 0.95, 1.0, 0.55)
	seam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in range(6):
		var mi := MeshInstance3D.new()
		mi.name = "Seam_%d" % i
		var bm := BoxMesh.new()
		bm.size = Vector3(1.1, 0.01, 0.06)
		mi.mesh = bm
		mi.material_override = seam_mat
		var z_off := -1.8 - float(i % 3) * 0.65
		mi.position = Vector3(-6.0 + float(i) * 2.4, -0.04, z_off)
		add_child(mi)
		_seams.append(mi)


func _update_seams(delta: float) -> void:
	for s in _seams:
		s.position.x += delta * 0.45
		if s.position.x > 7.5:
			s.position.x = -7.5


## Dawn mist lying on the water (docs/archive/art/hd2d-look-target.md trait 4): one WaterMist
## FogVolume per area that builds a water box, whatever the water_shape
## (stream box, pond lobes, any future shape) — the single place the mist is
## built, so no area can silently miss it.
func _build_water_mist(data: Dictionary) -> void:
	if data.has("water") and not (data["water"] as Dictionary).is_empty():
		var w: Dictionary = data["water"]
		_look.build_mist(self, _arr_vec3(w["pos"]), _arr_vec3(w["size"]))
		return
	# Multi-water areas ("waters", no single water box): one mist volume over
	# the combined water footprint at the average surface level.
	var waters: Variant = data.get("waters", null)
	if not (waters is Array) or (waters as Array).is_empty():
		return
	var min_x := INF
	var max_x := -INF
	var min_z := INF
	var max_z := -INF
	var level_sum := 0.0
	var n := 0
	for raw in waters as Array:
		if not (raw is Dictionary):
			continue
		var w := raw as Dictionary
		min_x = minf(min_x, float(w.get("min_x", 0.0)))
		max_x = maxf(max_x, float(w.get("max_x", 0.0)))
		min_z = minf(min_z, float(w.get("min_z", 0.0)))
		max_z = maxf(max_z, float(w.get("max_z", 0.0)))
		var level_x: Variant = w.get("level_x", null)
		if level_x is Array and (level_x as Array).size() >= 2:
			level_sum += (float((level_x as Array)[0]) + float((level_x as Array)[1])) * 0.5
		else:
			level_sum += float(w.get("level", 0.0))
		n += 1
	if n == 0:
		return
	var avg_y := level_sum / float(n)
	var cx := (min_x + max_x) * 0.5
	var cz := (min_z + max_z) * 0.5
	_look.build_mist(self, Vector3(cx, avg_y - 0.1, cz), Vector3(max_x - min_x, 0.2, max_z - min_z))


## The blurred foreground strip (foreground-props job; DESIGN.md "Look & camera
## canon" trait 1): seeded clumps of grass/fern/reeds/log/rock along the bottom of the
## frame, built from the area json's "foreground" block and the look.json
## foreground_* keys. Its z is driven at the end of _process.
func _build_foreground(data: Dictionary) -> void:
	var foliage := Color(0.16, 0.38, 0.22)
	if get_tree().root.has_node("Clock"):
		var season := (get_tree().root.get_node("Clock") as Node).call("get_season_data") as Dictionary
		if season.has("foliage_color"):
			foliage = _arr_color(season["foliage_color"])
	_foreground = ForegroundProps.build(data, SceneLook.load_look(), foliage)
	add_child(_foreground)
	if _camera != null:
		_foreground.global_position.z = _camera.global_position.z - _look.foreground_depth_m()


func _build_camp_chair(data: Dictionary) -> void:
	_idle_lane_id = str(data.get("idle_lane", ""))
	if not data.has("camp_chair"):
		return
	var p := _arr_vec3(data["camp_chair"])
	_camp_chair_pos = p
	_camp_chair_placed = true
	# A real p_camp_chair GLB prop (data "props") already renders at the spot:
	# skip the fallback boxes so it is not drawn through a stand-in.
	for raw_prop in data.get("props", []):
		if typeof(raw_prop) == TYPE_DICTIONARY and str((raw_prop as Dictionary).get("model", "")).contains("p_camp_chair"):
			return
	var wood_mat := _mat(Color(0.45, 0.30, 0.18), 0.9)
	var seat_mat := _mat(Color(0.72, 0.36, 0.22), 0.85)
	_add_box("CampChairSeat", p + Vector3(0.0, 0.32, 0.0), Vector3(0.55, 0.08, 0.50), seat_mat)
	_add_box("CampChairBack", p + Vector3(0.0, 0.62, 0.22), Vector3(0.55, 0.55, 0.08), wood_mat)


func _idle_node() -> Node:
	if get_tree() != null and get_tree().root.has_node("Idle"):
		return get_tree().root.get_node("Idle") as Node
	return null


func _near_camp_chair() -> bool:
	if _angler == null or _idle_lane_id == "" or not _camp_chair_placed:
		return false
	var d := Vector2(
		_angler.global_position.x - _camp_chair_pos.x,
		_angler.global_position.z - _camp_chair_pos.z)
	return d.length() <= 2.0


func _build_environment() -> void:
	# The look itself (environment, sun, DOF, water) lives in SceneLook + data/look.json;
	# the day/night blend (data/daylight.json) rides on top at the current game hour.
	_look = SceneLook.new()
	var hour := float(Clock.hour)
	_look.build_environment(self, Clock.get_season_data(), hour)
	_env = _look.env
	_sun = _look.sun
	_last_daylight_hour = hour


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


## Perf readout for the occlusion-bubble gshot scenarios (m16-t5): the scenario
## evaluator cannot name the Performance singleton, so it reads the monitors
## through a method on the area root instead.
func perf_summary() -> Dictionary:
	return {
		"fps": Performance.get_monitor(Performance.TIME_FPS),
		"frame_ms": Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0,
		"draw_calls": Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
		"primitives": Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),
	}


## The screen-space occlusion bubble (m16-t5): a ShaderMaterial twin of `orig`
## that keeps the original look (albedo, texture, vertex colour, PBR values,
## alpha scissor) and dithers a hole around the player when the fragment hides
## them. Materials with culling disabled get the double-sided twin so both
## faces stay readable. Wrapped materials are cached: every instance that
## shared one original shares one wrapper (and one shader pipeline).
func _wrap_occlusion_material(orig: Material) -> ShaderMaterial:
	if orig is ShaderMaterial:
		return orig as ShaderMaterial
	if _occlusion_mat_cache.has(orig):
		return _occlusion_mat_cache[orig] as ShaderMaterial
	var cull := BaseMaterial3D.CULL_BACK
	if orig is BaseMaterial3D:
		cull = (orig as BaseMaterial3D).cull_mode
	var sm := ShaderMaterial.new()
	var shader_path := "res://game/shaders/occlusion_cutout.gdshader"
	if cull == BaseMaterial3D.CULL_DISABLED:
		shader_path = "res://game/shaders/occlusion_cutout_double.gdshader"
	sm.shader = load(shader_path) as Shader
	# Bubble size is data (m17 bubble-size): the area's own
	# "occlusion_screen_fraction" wins when set, else the tuning key — never a
	# hard-coded literal.
	var frac := _occlusion_screen_fraction if _occlusion_screen_fraction > 0.0 \
			else float(Game.tuning.get("occlusion_screen_fraction", 0.40))
	var core := float(Game.tuning.get("occlusion_core_ratio", 0.60))
	var depth_m := float(Game.tuning.get("occlusion_depth_margin_m", 0.35))
	if orig is BaseMaterial3D:
		var b := orig as BaseMaterial3D
		# The shader's albedo_color is a source_color uniform (sRGB in, linear
		# inside); BaseMaterial3D.albedo_color is already linear, so hand it over
		# pre-converted to keep the wrapped look pixel-identical.
		sm.set_shader_parameter("albedo_color", b.albedo_color)
		sm.set_shader_parameter("albedo_texture", b.albedo_texture)
		sm.set_shader_parameter("use_albedo_texture", b.albedo_texture != null)
		sm.set_shader_parameter("use_vertex_color", b.vertex_color_use_as_albedo)
		var scissor_t := b.alpha_scissor_threshold
		sm.set_shader_parameter("use_alpha_scissor", scissor_t > 0.0)
		sm.set_shader_parameter("alpha_scissor_threshold", scissor_t)
		sm.set_shader_parameter("roughness_value", b.roughness)
		sm.set_shader_parameter("metallic_value", b.metallic)
		sm.set_shader_parameter("specular_value", b.metallic_specular)
	sm.set_shader_parameter("cutout_screen_fraction", frac)
	sm.set_shader_parameter("cutout_core_ratio", core)
	sm.set_shader_parameter("depth_margin_m", depth_m)
	_occlusion_mat_cache[orig] = sm
	return sm


## Turn shadows off (or on) for every MeshInstance3D under `root`.
func _set_subtree_cast_shadow(root: Node, cast: bool) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null:
			continue
		if cast:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		else:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


## A near-cam-fade twin of a wrapped occlusion ShaderMaterial: a duplicate with
## the fade distance/band from data/tuning.json. Cached by the shared wrapper so
## props that share one wrapper share one fade clone (and one draw call), while
## props without "near_cam_fade" keep the untouched wrapper at 0.0.
func _fade_wrap_material(orig: ShaderMaterial) -> ShaderMaterial:
	if orig == null:
		return null
	if _occlusion_fade_mat_cache.has(orig):
		return _occlusion_fade_mat_cache[orig] as ShaderMaterial
	var sm := orig.duplicate() as ShaderMaterial
	# P1: town applies the near-cam fade to EVERY wrapped lot/tree/prop
	# material (buildings included) from the shared near_cam_fade_* keys;
	# non-town areas keep near_cam_fade_dist at 0.0 (fade disabled).
	var fade_dist := 0.0
	var fade_band := 0.0
	if area_id == "town":
		fade_dist = float(Game.tuning.get("near_cam_fade_m", 9.0))
		fade_band = float(Game.tuning.get("near_cam_fade_band_m", 2.5))
	sm.set_shader_parameter("near_cam_fade_dist", fade_dist)
	sm.set_shader_parameter("near_cam_fade_band", fade_band)
	_occlusion_fade_mat_cache[orig] = sm
	return sm


## Swap the wrapped occlusion materials drawn by every mesh under `root` for
## their near-cam-fade clones ("near_cam_fade": true props, e.g. town trees).
func _apply_near_cam_fade(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var mo := mi.material_override as ShaderMaterial
		if mo != null:
			mi.material_override = _fade_wrap_material(mo)
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.get_surface_override_material(si) as ShaderMaterial
			if m == null:
				continue
			mi.set_surface_override_material(si, _fade_wrap_material(m))


## P1 triangle budget: town MeshInstance3Ds cull beyond `end_m` metres from
## the camera, fading themselves out over vis_fade_margin_m so nothing pops.
## No-op outside town (the range keys are town-only P1 tuning).
func _apply_visibility_range(root: Node, end_m: float) -> void:
	if area_id != "town":
		return
	var margin := float(Game.tuning.get("vis_fade_margin_m", 4.0))
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null:
			continue
		mi.visibility_range_end = end_m
		mi.visibility_range_end_margin = margin
		mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF


## The soft contact-shadow quad under a canopy: cached shader material per alpha.
func _shade_blob_material(alpha: float) -> ShaderMaterial:
	if _shade_blob_mat_cache.has(alpha):
		return _shade_blob_mat_cache[alpha] as ShaderMaterial
	var sm := ShaderMaterial.new()
	sm.shader = load("res://game/shaders/tree_shade_blob.gdshader") as Shader
	sm.set_shader_parameter("shade_alpha", alpha)
	_shade_blob_mat_cache[alpha] = sm
	return sm


## Add the fake contact shadow under a prop: a no-shadow 2-triangle plane the
## size of the declared shade radius. Added AFTER _apply_occlusion_to_subtree
## ran, so the blob is never wrapped in the cutout shader.
func _add_shade_blob(holder: Node3D, radius: float, alpha: float) -> void:
	var blob := MeshInstance3D.new()
	blob.name = "ShadeBlob"
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.0, radius * 2.0)
	blob.mesh = pm
	blob.position = Vector3(0.0, 0.03, 0.0)
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.material_override = _shade_blob_material(alpha)
	holder.add_child(blob)


## Wrap every material drawn by a subtree (material_override first, else each
## surface material): buildings, trees and props occlude the player, terrain,
## water, the angler and NPCs never do.
func _apply_occlusion_to_subtree(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if mi.material_override != null:
			mi.material_override = _wrap_occlusion_material(mi.material_override)
			continue
		for si in mi.mesh.get_surface_count():
			var m := mi.mesh.surface_get_material(si)
			if m == null:
				continue
			mi.set_surface_override_material(si, _wrap_occlusion_material(m))


## Fade the occlusion bubble out with the fishing-view blend: from the overhead
## camera the bubble's dithered cutout reads as a see-through band across the
## pier/bridge/ground cover between camera and angler. As view_blend() goes 0 -> 1
## the bubble's depth margin grows until no fragment can be punched (1e6 m);
## the walk view (blend 0) restores the tuned margin exactly. Skips work while
## the blend is unchanged (the margin is only written when it moves).
func _update_occlusion_view_fade(view_s: float) -> void:
	if is_equal_approx(view_s, _occlusion_view_faded_blend):
		return
	_occlusion_view_faded_blend = view_s
	var depth_m := float(Game.tuning.get("occlusion_depth_margin_m", 0.35))
	var margin := lerpf(depth_m, 1000000.0, view_s)
	for raw: Variant in _occlusion_mat_cache.values():
		(raw as ShaderMaterial).set_shader_parameter("depth_margin_m", margin)
	for raw: Variant in _occlusion_fade_mat_cache.values():
		(raw as ShaderMaterial).set_shader_parameter("depth_margin_m", margin)


## Feed the occlusion shader globals: the bubble centres on the angler's chest
## (feet + 0.9 m) and is only live while an area with the bubble is on screen.
func _update_occlusion_uniform() -> void:
	if _angler == null:
		return
	var chest := _angler.global_position + Vector3(0.0, 0.9, 0.0)
	RenderingServer.global_shader_parameter_set("player_world_pos", chest)
	RenderingServer.global_shader_parameter_set("occlusion_active", 1.0)
	_occlusion_active = true
	_occlusion_player_pos = chest


## Headless-testable getters (m16-t5): the same values as the shader globals.
func is_occlusion_active() -> bool:
	return _occlusion_active


func get_occlusion_player_pos() -> Vector3:
	return _occlusion_player_pos


## The screen fraction this area's occlusion bubble uses: the area's own
## "occlusion_screen_fraction" when set (> 0), else the tuning key.
func get_occlusion_screen_fraction() -> float:
	if _occlusion_screen_fraction > 0.0:
		return _occlusion_screen_fraction
	return float(Game.tuning.get("occlusion_screen_fraction", 0.40))


## Terrain-model areas (m8): load the baked glb at runtime exactly like
## tools/gshot_driver.gd _place_model does, and turn every 'waters' entry into
## a water box whose TOP sits at its level. The riffle (level_x) is a wedge
## (_add_wedge) whose top falls from level_x[0] at min_x to level_x[1] at
## max_x, with vertical end faces flush to its axis-aligned neighbours (an old
## rotated box left a slit the camera saw into: look-notes/fight-cues-dark-line).
## Areas without 'terrain'/'waters' build as before.
func _build_terrain_model(terrain: Dictionary) -> void:
	var path := str(terrain.get("model", ""))
	if path == "":
		return
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(ProjectSettings.globalize_path(path), state) != OK:
		push_error("AreaBase: cannot load terrain model " + path)
		return
	var inst := doc.generate_scene(state) as Node3D
	if inst == null:
		push_error("AreaBase: empty terrain scene in " + path)
		return
	inst.name = "Terrain"
	add_child(inst)
	_apply_terrain_materials(inst, terrain)


## Replace the exported glTF materials of a terrain model with the game's own
## shaders, keyed on the original surface material name (grass / rock /
## gravel / bed): grass takes the ground shader in the season's bank tint (the
## same colour the Bank box uses, kept in _bank_mat so apply_season_palette
## retints it with the season); rock takes the rock shader as kind "cliff";
## gravel and bed take the rock shader with displacement off via
## SceneLook.terrain_rock_material(nm). Surfaces with any other name keep
## their exported material.
##
## When the area's terrain dict carries a "tiles" map (Cedar Town), each named
## surface instead gets a terrain_tile.gdshader ShaderMaterial that paints it
## with its 64 px/m world-space ground tiles (see _apply_tile_materials).
func _apply_terrain_materials(terrain_root: Node, terrain: Dictionary) -> void:
	var tiles: Variant = terrain.get("tiles", null)
	if tiles is Dictionary:
		_apply_tile_materials(terrain_root, tiles as Dictionary)
		return
	var grass_mat := SceneLook.ground_material(_season_bank_color())
	if _bank_mat == null:
		_bank_mat = grass_mat
	var stack: Array[Node] = [terrain_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(i)
			var nm := "" if orig == null else orig.resource_name
			var mat: Material = null
			match nm:
				"grass":
					mat = grass_mat
				"rock":
					mat = SceneLook.terrain_rock_material("cliff")
				"gravel", "bed":
					mat = SceneLook.terrain_rock_material(nm)
			if mat != null:
				mi.set_surface_override_material(i, mat)


const TILE_DIR := "res://game/assets/textures/tiles/"
const TERRAIN_TILE_SHADER := "res://game/shaders/terrain_tile.gdshader"


## One terrain_tile.gdshader ShaderMaterial per surface name in `tiles` (the
## glTF material name is the key). Each entry takes tile_a (required), optional
## tile_b (noise patches), optional tile_inner (inner-radius texture) and the
## boolean/float switches the shader declares. Surfaces not listed keep their
## exported material.
func _apply_tile_materials(terrain_root: Node, tiles: Dictionary) -> void:
	var shader := load(TERRAIN_TILE_SHADER) as Shader
	if shader == null:
		push_error("AreaBase: cannot load " + TERRAIN_TILE_SHADER)
		return
	var stack: Array[Node] = [terrain_root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		for c in n.get_children():
			stack.append(c)
		var mi := n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for i in mi.mesh.get_surface_count():
			var orig := mi.mesh.surface_get_material(i)
			var nm := "" if orig == null else orig.resource_name
			if not tiles.has(nm):
				continue
			var spec := tiles[nm] as Dictionary
			if spec == null or not spec.has("tile_a"):
				continue
			var sm := ShaderMaterial.new()
			sm.shader = shader
			sm.set_shader_parameter("tile_a", _tile_texture(spec["tile_a"]))
			if spec.has("tile_b"):
				sm.set_shader_parameter("tile_b", _tile_texture(spec["tile_b"]))
			if spec.has("tile_inner"):
				sm.set_shader_parameter("tile_inner", _tile_texture(spec["tile_inner"]))
			for flag: String in ["use_patch_b", "use_inner_radius", "use_triplanar", "use_detile", "use_spoke_uv", "use_wall_detile"]:
				if spec.has(flag):
					sm.set_shader_parameter(flag, bool(spec[flag]))
			if spec.has("inner_radius_m"):
				sm.set_shader_parameter("inner_radius_m", float(spec["inner_radius_m"]))
			if spec.has("patch_scale_m"):
				sm.set_shader_parameter("patch_scale_m", float(spec["patch_scale_m"]))
			if spec.has("tile_a_metres"):
				sm.set_shader_parameter("tile_a_metres", float(spec["tile_a_metres"]))
			if spec.has("surface_roughness"):
				sm.set_shader_parameter("surface_roughness", float(spec["surface_roughness"]))
			mi.set_surface_override_material(i, sm)


func _tile_texture(file_name: String) -> Texture2D:
	var tex := load(TILE_DIR + file_name) as Texture2D
	if tex == null:
		push_error("AreaBase: missing ground tile " + TILE_DIR + file_name)
	return tex


## The season's bank tint (the colour the Bank box gets in apply_season_palette)
## for the terrain grass; spring green when Clock has no season bank yet.
func _season_bank_color() -> Color:
	if get_tree() != null and get_tree().root.has_node("Clock"):
		var season := (get_tree().root.get_node("Clock") as Node).call("get_season_data") as Dictionary
		if season.has("bank_color"):
			return _arr_color(season["bank_color"] as Array)
	return Color(0.30, 0.52, 0.22)


func _build_waters(data: Dictionary) -> void:
	var waters: Variant = data.get("waters", null)
	if not (waters is Array):
		return
	var thick := 0.14
	for raw in waters as Array:
		if not (raw is Dictionary):
			continue
		var w := raw as Dictionary
		var color := _arr_color(w.get("color", [0.22, 0.48, 0.62]))
		var min_x := float(w.get("min_x", 0.0))
		var max_x := float(w.get("max_x", 0.0))
		var min_z := float(w.get("min_z", 0.0))
		var max_z := float(w.get("max_z", 0.0))
		var box_name := "Water_" + str(w.get("id", ""))
		var w_kind := str(w.get("kind", "stream"))
		if w_kind != "pond":
			w_kind = "stream"
		var mat := SceneLook.water_material(color, w_kind)
		_look.water_mats.append(mat)
		var level_x: Variant = w.get("level_x", null)
		if level_x is Array and (level_x as Array).size() >= 2:
			var l0 := float((level_x as Array)[0])
			var l1 := float((level_x as Array)[1])
			var span := max_x - min_x
			if not is_equal_approx(span, 0.0) and not is_equal_approx(l0, l1):
				_add_wedge(box_name, min_x, max_x, min_z, max_z, l0, l1, thick, mat)
				continue
			# Flat level_x: one plain box at the middle level, as before.
			_add_box(box_name, _water_box_pos(min_x, max_x, (l0 + l1) * 0.5, min_z, max_z, thick),
					Vector3(span, thick, max_z - min_z), mat)
			continue
		var level := float(w.get("level", 0.0))
		_add_box(box_name, _water_box_pos(min_x, max_x, level, min_z, max_z, thick),
				Vector3(max_x - min_x, thick, max_z - min_z), mat)


func _water_box_pos(min_x: float, max_x: float, level: float, min_z: float, max_z: float, thick: float) -> Vector3:
	return Vector3((min_x + max_x) * 0.5, level - thick * 0.5, (min_z + max_z) * 0.5)


## Cascade falls (Stairstep Falls playtest fix + falls-look rework + crest/veil/
## plunge rework per the 2026-12-23 HD-2D atmosphere research): one Node3D
## "Fall_<id>" per "falls" entry, each joining two touching water rects at
## different levels. The node carries, in front-to-back order:
##  - "Crest": a curved crest lip mesh (ArrayMesh) that rolls smoothly over
##    the top edge onto the drop face (arc of FALL_CREST_R_M, bulging
##    FALL_CREST_BULGE_M over the lip);
##  - "Sheet": the inner core falling sheet facing +z that starts at the top
##    level, curves forward FALL_BEND_M and lands at the bottom level with a
##    jittered (uneven) hem;
##  - "Veil": a slightly detached, faster-scrolling semi-transparent outer
##    sheet FALL_VEIL_OFFSET_M in front of the core sheet for real parallax;
##  - "FoamMound" + "FoamApron": a two-layer plunge boil collar (inner mound
##    + wider soft apron) at the base of the drop where it hits the lower
##    pool; low-profile (never a wall across a walkable path) and scaled by
##    daylight_mul at night so the falls never glow like neon.
## The sheets are painted pool-water teal (slightly lighter than the pools)
## with ~30% broken white streaks of uneven width/length (never full-height
## bars, seamless vertically so the scroll loops); the inline shader is a
## plain LIT spatial shader (never unshaded, so night darkens the fall) that
## scrolls the streaks down at FALL_SCROLL_SPEED m/s (the veil at
## FALL_VEIL_SCROLL_MUL times that), adds a thin bright lip line at the top
## and extra white density near the lip and the bottom. Textures are
## generated at FALL_TEX_PPU px/m with nearest filter. Total added geometry
## per fall stays under ~650 tris. Areas without "falls" build nothing.
const FALL_BEND_M := 0.25
const FALL_FOAM_DEPTH_M := 0.5
const FALL_TEX_PPU := 64.0
## Vertical tile height of the streak texture (metres): the texture repeats
## every FALL_TILE_M so the downward scroll loops without a jump.
const FALL_TILE_M := 2.0
const FALL_SCROLL_SPEED := 1.2
## Thin bright lip line at the top of the sheet (metres).
const FALL_LIP_M := 0.06
const FALL_ALPHA := 0.8
## Curved crest lip: the arc rolls over the top edge on this radius, bulging
## FALL_CREST_BULGE_M over the lip (kept under the 0.05 m test bounds).
const FALL_CREST_R_M := 0.22
const FALL_CREST_BULGE_M := 0.035
## Outer veil: detached FALL_VEIL_OFFSET_M in front of the core sheet, scrolls
## at FALL_VEIL_SCROLL_MUL times the core speed, semi-transparent.
const FALL_VEIL_OFFSET_M := 0.07
const FALL_VEIL_SCROLL_MUL := 1.6
const FALL_VEIL_ALPHA := 0.55
## Plunge boil collar (metres): inner mound height above the lower level and
## the wider soft apron depth; both stay low-profile so the collar never
## blocks a walkable path.
const FALL_PLUNGE_MOUND_H := 0.16
const FALL_PLUNGE_APRON_D := 0.75

static var _fall_shader: Shader = null
static var _collar_shader: Shader = null


func _build_falls(data: Dictionary) -> void:
	var falls: Variant = data.get("falls", null)
	if not (falls is Array):
		return
	for raw in falls as Array:
		if not (raw is Dictionary):
			continue
		_build_one_fall(raw as Dictionary)


func _build_one_fall(fall: Dictionary) -> void:
	var id := str(fall.get("id", ""))
	if id == "":
		return
	var x0 := float(fall.get("x0", 0.0))
	var x1 := float(fall.get("x1", 0.0))
	var z := float(fall.get("z", 0.0))
	var top := float(fall.get("top", 0.0))
	var bottom := float(fall.get("bottom", 0.0))
	var drop := top - bottom
	if is_equal_approx(drop, 0.0) or is_equal_approx(x1, x0):
		return
	var root := Node3D.new()
	root.name = "Fall_" + id
	add_child(root)
	var streak := _streak_texture(x1 - x0, drop)
	var mat := _fall_material(streak, drop)
	# falls-colour: the sheet/veil/collar emission follows the clock;
	# _refresh_daylight re-drives daylight_mul every hour tick, this seeds the
	# build-time value.
	_register_fall_mat(mat)
	_add_fall_crest(root, x0, x1, z, top, mat)
	_add_fall_sheet(root, x0, x1, z, top, bottom, mat)
	_add_fall_veil(root, x0, x1, z, top, bottom, streak, drop)
	_add_fall_plunge_foam(root, x0, x1, z, bottom, _foam_texture(x1 - x0))


## Register a fall ShaderMaterial for the daylight drive: _refresh_daylight
## sets "daylight_mul" on every registered material every hour tick; this
## seeds the build-time value.
func _register_fall_mat(mat: Material) -> void:
	if mat is ShaderMaterial:
		_fall_mats.append(mat as ShaderMaterial)
		(mat as ShaderMaterial).set_shader_parameter("daylight_mul", _fall_daylight_mul())


## The fall-sheet emission multiplier at the current clock hour (falls-colour
## job): the same daylight keyframe value water.gdshader's daylight_mul uses
## (SceneLook.water_daylight_mul), 1.0 before the clock exists.
func _fall_daylight_mul() -> float:
	if get_tree() != null and get_tree().root.has_node("Clock"):
		var hour := float(get_tree().root.get_node("Clock").get("hour"))
		return SceneLook.water_daylight_mul(hour)
	return 1.0


## The falling sheet: a quad strip down a curve that starts flush with the
## top rect edge (z, y = top), bulges forward about FALL_BEND_M and lands at
## the bottom level FALL_BEND_M downstream. The hem is jittered +-3 cm per
## column so the bottom edge is uneven (the foam patch hides it). UV v runs
## 0 (top) -> 1 (bottom) so the streak texture scrolls downward; UV u spans
## the sheet width.
func _add_fall_sheet(root: Node3D, x0: float, x1: float, z: float, top: float, bottom: float, mat: Material) -> void:
	const segs := 10
	const cols := 12
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ix := PackedInt32Array()
	for c in range(cols):
		var ca := float(c) / float(cols)
		var cb := float(c + 1) / float(cols)
		var xa := lerpf(x0, x1, ca)
		var xb := lerpf(x0, x1, cb)
		for i in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var p00 := _fall_curve_point(xa, z, top, bottom, t0)
			var p10 := _fall_curve_point(xb, z, top, bottom, t0)
			var p01 := _fall_curve_point(xa, z, top, bottom, t1)
			var p11 := _fall_curve_point(xb, z, top, bottom, t1)
			if t1 >= 0.999:
				p01.y += _fall_hem_jitter(xa)
				p11.y += _fall_hem_jitter(xb)
			_wedge_face(vs, ns, uvs, ix, [p00, p10, p11, p01], Vector3(0.0, 0.0, 1.0),
					[Vector2(ca, t0), Vector2(cb, t0), Vector2(cb, t1), Vector2(ca, t1)])
	var am := _arrays_to_mesh(vs, ns, uvs, ix)
	var mi := MeshInstance3D.new()
	mi.name = "Sheet"
	mi.mesh = am
	mi.material_override = mat
	root.add_child(mi)


## Uneven hem: small deterministic +-3 cm jitter per x position so the sheet
## bottom edge is not a straight line (the foam patch on the pool hides it).
static func _fall_hem_jitter(x: float) -> float:
	return (_fall_hash01(int(round(x * 64.0)) * 977 + 31) - 0.5) * 0.06


func _fall_curve_point(x: float, z: float, top: float, bottom: float, t: float) -> Vector3:
	var off := FALL_BEND_M * (t + 0.2 * sin(PI * t))
	return Vector3(x, lerpf(top, bottom, t), z + off)


## Curved crest lip: an ArrayMesh strip that rolls smoothly over the top edge
## onto the drop face. The arc starts flush with the upper water surface
## FALL_CREST_R_M upstream of the edge, bulges FALL_CREST_BULGE_M over the
## lip and lands on the drop face at the top level where the core sheet takes
## over. Node name "Crest"; carries the same streak material as the sheet.
func _add_fall_crest(root: Node3D, x0: float, x1: float, z: float, top: float, mat: Material) -> void:
	const cols := 12
	const segs := 3
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ix := PackedInt32Array()
	for c in range(cols):
		var ca := float(c) / float(cols)
		var cb := float(c + 1) / float(cols)
		var xa := lerpf(x0, x1, ca)
		var xb := lerpf(x0, x1, cb)
		for i in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			_wedge_face(vs, ns, uvs, ix,
					[_crest_point(xa, z, top, t0), _crest_point(xb, z, top, t0),
						_crest_point(xb, z, top, t1), _crest_point(xa, z, top, t1)],
					Vector3(0.0, 0.6, 0.8).normalized(),
					[Vector2(ca, t0), Vector2(cb, t0), Vector2(cb, t1), Vector2(ca, t1)])
	var mi := MeshInstance3D.new()
	mi.name = "Crest"
	mi.mesh = _arrays_to_mesh(vs, ns, uvs, ix)
	mi.material_override = mat
	root.add_child(mi)


## One point of the crest arc: t 0 = flush with the upper surface
## (z - FALL_CREST_R_M), t 1 = on the drop face at the top level (z); the lip
## bulges FALL_CREST_BULGE_M over the edge in between.
func _crest_point(x: float, z: float, top: float, t: float) -> Vector3:
	return Vector3(x, top + FALL_CREST_BULGE_M * sin(PI * t),
			z - FALL_CREST_R_M + FALL_CREST_R_M * t)


## Outer veil: the same falling curve as the core sheet but detached
## FALL_VEIL_OFFSET_M in front of it, scrolling faster (parallax) and
## semi-transparent. Node name "Veil"; own ShaderMaterial (faster scroll,
## lower alpha) registered for the daylight drive. The veil never widens past
## x0..x1 so the banks stay walkable.
func _add_fall_veil(root: Node3D, x0: float, x1: float, z: float, top: float, bottom: float,
		streak: Texture2D, drop_m: float) -> void:
	const segs := 8
	const cols := 12
	var zv := z + FALL_VEIL_OFFSET_M
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ix := PackedInt32Array()
	for c in range(cols):
		var ca := float(c) / float(cols)
		var cb := float(c + 1) / float(cols)
		var xa := lerpf(x0, x1, ca)
		var xb := lerpf(x0, x1, cb)
		for i in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var p00 := _fall_curve_point(xa, zv, top, bottom, t0)
			var p10 := _fall_curve_point(xb, zv, top, bottom, t0)
			var p01 := _fall_curve_point(xa, zv, top, bottom, t1)
			var p11 := _fall_curve_point(xb, zv, top, bottom, t1)
			if t1 >= 0.999:
				p01.y += _fall_hem_jitter(xa)
				p11.y += _fall_hem_jitter(xb)
			_wedge_face(vs, ns, uvs, ix, [p00, p10, p11, p01], Vector3(0.0, 0.0, 1.0),
					[Vector2(ca, t0), Vector2(cb, t0), Vector2(cb, t1), Vector2(ca, t1)])
	var mat := _fall_material(streak, drop_m)
	mat.set_shader_parameter("scroll_speed", FALL_SCROLL_SPEED * FALL_VEIL_SCROLL_MUL)
	mat.set_shader_parameter("alpha", FALL_VEIL_ALPHA)
	_register_fall_mat(mat)
	var mi := MeshInstance3D.new()
	mi.name = "Veil"
	mi.mesh = _arrays_to_mesh(vs, ns, uvs, ix)
	mi.material_override = mat
	root.add_child(mi)


## Two-layer plunge boil collar where the drop hits the lower pool: an inner
## mound (a low dome over the landing point) plus a wider soft apron hugging
## the water surface just downstream. Both layers stay within x0..x1 and are
## low-profile (<= 0.2 m above the lower level), so the collar never blocks a
## walkable path; their emission scales by daylight_mul so the foam dims to
## night instead of glowing like neon. Nodes "FoamMound" and "FoamApron".
func _add_fall_plunge_foam(root: Node3D, x0: float, x1: float, z: float, bottom: float,
		foam: Texture2D) -> void:
	var span := x1 - x0
	var z0 := z + FALL_BEND_M
	var mat := _collar_material(foam)
	_register_fall_mat(mat)
	# Inner mound: a dome over the landing point, 70% of the channel wide.
	_add_foam_grid(root, "FoamMound", x0 + 0.15 * span, x1 - 0.15 * span, z0, 0.5,
			bottom + 0.02, FALL_PLUNGE_MOUND_H, 8, 4, mat)
	# Wider soft apron: flat, full channel width, downstream of the mound.
	_add_foam_grid(root, "FoamApron", x0, x1, z0 - 0.1, FALL_PLUNGE_APRON_D,
			bottom + 0.015, 0.0, 10, 4, mat)


## One collar layer as a grid over [xa..xb] x [za..za+depth]. A zero height
## builds a flat apron; a positive height domes the grid
## (y = y0 + height * sin(PI*u) * sin(PI*v)). UV spans the layer so the
## collar shader fades its edges.
func _add_foam_grid(root: Node3D, node_name: String, xa: float, xb: float, za: float,
		depth: float, y0: float, height: float, cols: int, rows: int, mat: Material) -> void:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ix := PackedInt32Array()
	for c in range(cols):
		var ca := float(c) / float(cols)
		var cb := float(c + 1) / float(cols)
		for r in range(rows):
			var va := float(r) / float(rows)
			var vb := float(r + 1) / float(rows)
			var za_z := za + depth * va
			var zb_z := za + depth * vb
			var pa := Vector3(lerpf(xa, xb, ca), y0 + height * sin(PI * ca) * sin(PI * va), za_z)
			var pb := Vector3(lerpf(xa, xb, cb), y0 + height * sin(PI * cb) * sin(PI * va), za_z)
			var pc := Vector3(lerpf(xa, xb, cb), y0 + height * sin(PI * cb) * sin(PI * vb), zb_z)
			var pd := Vector3(lerpf(xa, xb, ca), y0 + height * sin(PI * ca) * sin(PI * vb), zb_z)
			_wedge_face(vs, ns, uvs, ix, [pa, pb, pc, pd], Vector3(0.0, 1.0, 0.0),
					[Vector2(ca, va), Vector2(cb, va), Vector2(cb, vb), Vector2(ca, vb)])
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _arrays_to_mesh(vs, ns, uvs, ix)
	mi.material_override = mat
	root.add_child(mi)


func _arrays_to_mesh(vs: PackedVector3Array, ns: PackedVector3Array, uvs: PackedVector2Array, ix: PackedInt32Array) -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = ns
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return am


## Per-fall sheet ShaderMaterials (falls-colour job): _refresh_daylight drives
## their "daylight_mul" from the clock so the emission colour follows the day.
var _fall_mats: Array[ShaderMaterial] = []


## Sheet inline shader: streak texture sampled in metres (v_m = UV.y * drop_m)
## and scrolled DOWN at scroll_speed m/s; the texture tiles every tile_m, so
## the loop is seamless. Thin bright lip line at the top, extra white density
## near the lip and the bottom. LIT (no unshaded flag) so the scene's
## day/night light darkens the fall like every other surface. Never edits an
## existing shader file; the code lives here only.
## Colour canon (falls-colour job): the pools stay blue because water.gdshader
## keeps the albedo dark and carries sky reflection as EMISSION. A pure
## diffuse sheet picks the warm 08:00 sun tint into olive next to the blue
## pools, so the sheet splits the same way: a REDUCED diffuse share (albedo
## scaled by diffuse_share) plus a base-colour EMISSION scaled by daylight_mul
## (the area's daylight keyframe, water_daylight_mul) so the teal hue survives
## sunlight and the sheet still dims to night. _refresh_daylight drives
## daylight_mul from the clock; no glowing sheet at 22:00.
static func _fall_material(streak: Texture2D, drop_m: float) -> ShaderMaterial:
	if _fall_shader == null:
		_fall_shader = Shader.new()
		_fall_shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D streak_tex : source_color, filter_nearest, repeat_enable;
uniform float scroll_speed = 1.2;
uniform float tile_m = 2.0;
uniform float drop_m = 1.0;
uniform float lip_m = 0.06;
uniform float alpha = 0.8;
uniform float daylight_mul = 1.0;
uniform float diffuse_share = 0.08;
uniform float emit_scale = 0.75;
void fragment() {
\tfloat v_m = UV.y * drop_m;
\tvec4 tex = texture(streak_tex, vec2(UV.x, (v_m - TIME * scroll_speed) / tile_m));
\tvec3 col = tex.rgb;
\tfloat lip = 1.0 - clamp(v_m / lip_m, 0.0, 1.0);
\tcol = mix(col, vec3(0.92, 0.97, 1.0), lip);
\tfloat dens = clamp(0.6 * exp(-v_m / 0.25) + 0.6 * exp(-(drop_m - v_m) / 0.25), 0.0, 0.6);
\tcol = mix(col, vec3(0.88, 0.95, 0.97), dens * 0.65);
\tALBEDO = col * diffuse_share;
\tEMISSION = col * emit_scale * daylight_mul;
\tALPHA = alpha;
}"""
	var sm := ShaderMaterial.new()
	sm.shader = _fall_shader
	sm.set_shader_parameter("streak_tex", streak)
	sm.set_shader_parameter("scroll_speed", FALL_SCROLL_SPEED)
	sm.set_shader_parameter("tile_m", FALL_TILE_M)
	sm.set_shader_parameter("drop_m", drop_m)
	sm.set_shader_parameter("lip_m", FALL_LIP_M)
	sm.set_shader_parameter("alpha", FALL_ALPHA)
	return sm


## Plunge collar inline shader: static chunky foam texture, alpha from the
## texture faded at the UV edges (the apron reads as a soft collar), and an
## emission scaled by daylight_mul so the foam dims to night instead of
## glowing like neon (_refresh_daylight drives daylight_mul). LIT like the
## sheet. Never edits an existing shader file; the code lives here only.
static func _collar_material(foam: Texture2D) -> ShaderMaterial:
	if _collar_shader == null:
		_collar_shader = Shader.new()
		_collar_shader.code = """shader_type spatial;
render_mode cull_disabled;
uniform sampler2D foam_tex : source_color, filter_nearest, repeat_enable;
uniform float daylight_mul = 1.0;
void fragment() {
\tvec4 tex = texture(foam_tex, UV);
\tfloat eu = smoothstep(0.0, 0.12, UV.x) * (1.0 - smoothstep(0.88, 1.0, UV.x));
\tfloat ev = smoothstep(0.0, 0.15, UV.y) * (1.0 - smoothstep(0.85, 1.0, UV.y));
\tALBEDO = tex.rgb * 0.9;
\tEMISSION = vec3(0.9, 0.95, 0.97) * tex.a * 0.55 * daylight_mul;
\tALPHA = tex.a * eu * ev * 0.9;
}"""
	var sm := ShaderMaterial.new()
	sm.shader = _collar_shader
	sm.set_shader_parameter("foam_tex", foam)
	return sm


## Small generated streak texture at FALL_TEX_PPU px per metre: pool-water
## teal body (slightly lighter than the pool rects) with ~30% broken white
## streaks of uneven width (1-5 px) and length (36-104 px, never full-height
## bars). Streaks wrap vertically AND horizontally so the texture tiles
## seamlessly and the downward scroll loops without a jump. Deterministic
## hash so the look is stable; alpha 1 (the shader carries the transparency).
static func _streak_texture(width_m: float, _height_m: float) -> ImageTexture:
	var w := maxi(int(ceil(width_m * FALL_TEX_PPU)), 8)
	var h := maxi(int(FALL_TILE_M * FALL_TEX_PPU), 8)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.13, 0.60, 0.68, 1.0))
	var x := 0
	var i := 0
	while x < w:
		var width := 1 + int(_fall_hash01(i * 311 + 11) * 4.0)
		var gap := int(_fall_hash01(i * 911 + 29) * 3.0)
		if _fall_hash01(i * 131 + 7) > 0.15:
			var length := 36 + int(_fall_hash01(i * 547 + 17) * 68.0)
			var y0 := int(_fall_hash01(i * 787 + 23) * float(h))
			var shade := 0.86 + _fall_hash01(i * 401 + 3) * 0.10
			var col := Color(shade, minf(shade + 0.06, 1.0), minf(shade + 0.09, 1.0), 1.0)
			for dy in range(length):
				var yy := (y0 + dy) % h
				for dx in range(width):
					img.set_pixel((x + dx) % w, yy, col)
		x += width + gap
		i += 1
	return ImageTexture.create_from_image(img)


## Generated foam texture at FALL_TEX_PPU px per metre: chunky white foam
## cells (6 px) with ~30% of cells left transparent so the patch reads as
## irregular foam with gaps. Deterministic hash; stable look.
static func _foam_texture(width_m: float) -> ImageTexture:
	var w := maxi(int(ceil(width_m * FALL_TEX_PPU)), 8)
	var h := maxi(int(FALL_FOAM_DEPTH_M * FALL_TEX_PPU), 8)
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.0, 0.0, 0.0, 0.0))
	const cell := 6
	for cy in range(h / cell):
		for cx in range(w / cell):
			if _fall_hash01((cy * 131 + cx) * 977 + 7) < 0.3:
				continue
			var shade := 0.82 + _fall_hash01((cy * 71 + cx) * 547 + 13) * 0.14
			var col := Color(shade, minf(shade + 0.08, 1.0), minf(shade + 0.10, 1.0), 1.0)
			for dy in range(cell):
				for dx in range(cell):
					img.set_pixel(cx * cell + dx, cy * cell + dy, col)
	return ImageTexture.create_from_image(img)


static func _fall_hash01(n: int) -> float:
	var x: int = (n * 2654435761) % 4294967291
	if x < 0:
		x += 4294967291
	return float(x) / 4294967291.0


## A water box with a sloped top (the riffle): the top runs from level l0 at
## min_x down/up to l1 at max_x over a flat base at min(l0, l1), so both
## vertical end faces stay flush with the axis-aligned neighbour boxes and no
## slit can open along x (a rotated box corner pulled ~1 cm clear --
## docs/art/look-notes/fight-cues-dark-line.md). Built as a closed solid from
## flat-shaded quads; zero-area end faces (where the top meets the base) are
## skipped.
func _add_wedge(node_name: String, min_x: float, max_x: float, min_z: float, max_z: float,
		l0: float, l1: float, thick: float, mat: Material) -> void:
	var y_bot := minf(l0, l1)
	var t00 := Vector3(min_x, l0, min_z)
	var t10 := Vector3(max_x, l1, min_z)
	var t01 := Vector3(min_x, l0, max_z)
	var t11 := Vector3(max_x, l1, max_z)
	var b00 := Vector3(min_x, y_bot, min_z)
	var b10 := Vector3(max_x, y_bot, min_z)
	var b01 := Vector3(min_x, y_bot, max_z)
	var b11 := Vector3(max_x, y_bot, max_z)
	var span := max_x - min_x
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var uvs := PackedVector2Array()
	var ix := PackedInt32Array()
	var n_top := Vector3(-(l1 - l0), span, 0.0).normalized()
	_wedge_face(vs, ns, uvs, ix, [t00, t10, t11, t01], n_top,
			[Vector2(min_x, min_z), Vector2(max_x, min_z), Vector2(max_x, max_z), Vector2(min_x, max_z)])
	_wedge_face(vs, ns, uvs, ix, [b00, b10, b11, b01], Vector3(0.0, -1.0, 0.0),
			[Vector2(min_x, min_z), Vector2(max_x, min_z), Vector2(max_x, max_z), Vector2(min_x, max_z)])
	_wedge_face(vs, ns, uvs, ix, [t00, t10, b10, b00], Vector3(0.0, 0.0, -1.0),
			[Vector2(min_x, l0), Vector2(max_x, l1), Vector2(max_x, y_bot), Vector2(min_x, y_bot)])
	_wedge_face(vs, ns, uvs, ix, [t01, t11, b11, b01], Vector3(0.0, 0.0, 1.0),
			[Vector2(min_x, l0), Vector2(max_x, l1), Vector2(max_x, y_bot), Vector2(min_x, y_bot)])
	if not is_equal_approx(l0, y_bot):
		_wedge_face(vs, ns, uvs, ix, [t00, t01, b01, b00], Vector3(-1.0, 0.0, 0.0),
				[Vector2(min_z, l0), Vector2(max_z, l0), Vector2(max_z, y_bot), Vector2(min_z, y_bot)])
	if not is_equal_approx(l1, y_bot):
		_wedge_face(vs, ns, uvs, ix, [t10, t11, b11, b10], Vector3(1.0, 0.0, 0.0),
				[Vector2(min_z, l1), Vector2(max_z, l1), Vector2(max_z, y_bot), Vector2(min_z, y_bot)])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = ns
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = ix
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = am
	mi.material_override = mat
	add_child(mi)


## One quad as two triangles, wound so Godot shows the outward face: Godot
## treats CLOCKWISE (as seen from the front) as front-facing, so the emitted
## triangles must have their right-hand normal OPPOSING the outward normal n
## (the fight-cues-3 regression: CCW winding had the sloped top culled and the
## bare bed showed through the riffle). uq carries one UV per corner.
func _wedge_face(vs: PackedVector3Array, ns: PackedVector3Array, uvs: PackedVector2Array,
		ix: PackedInt32Array, q: Array[Vector3], n: Vector3, uq: Array[Vector2]) -> void:
	var order: Array[int] = [0, 1, 2, 3]
	if (q[1] - q[0]).cross(q[2] - q[0]).dot(n) > 0.0:
		order = [0, 3, 2, 1]
	var base := vs.size()
	for i in order:
		vs.append(q[i])
		ns.append(n)
		uvs.append(uq[i])
	ix.push_back(base)
	ix.push_back(base + 1)
	ix.push_back(base + 2)
	ix.push_back(base)
	ix.push_back(base + 2)
	ix.push_back(base + 3)


func _build_terrain(data: Dictionary) -> void:
	var terrain: Variant = data.get("terrain", null)
	if terrain is Dictionary and not (terrain as Dictionary).is_empty():
		_build_terrain_model(terrain as Dictionary)
		_build_waters(data)
		_build_falls(data)
	if data.has("bank"):
		var b: Dictionary = data["bank"]
		_bank_mat = SceneLook.ground_material(_arr_color(b["color"]))
		_add_box("Bank", _arr_vec3(b["pos"]), _arr_vec3(b["size"]), _bank_mat)
	if data.has("water") and not (data["water"] as Dictionary).is_empty() and str(data.get("water_shape", "")) != "pond":
		var w: Dictionary = data["water"]
		var wpos := _arr_vec3(w["pos"])
		var wsize := _arr_vec3(w["size"])
		var stream_mat := SceneLook.water_material(_arr_color(w["color"]), "stream")
		_look.water_mats.append(stream_mat)
		_add_box("Water", wpos, wsize, stream_mat)
	if data.has("far_bank"):
		var fb: Dictionary = data["far_bank"]
		_far_bank_mat = SceneLook.ground_material(_arr_color(fb["color"]))
		_add_box("FarBank", _arr_vec3(fb["pos"]), _arr_vec3(fb["size"]), _far_bank_mat)

	# Rocks (boulders and shoreline stones) share one rock material; the shader
	# lumps each instance differently from its translation (MODEL_MATRIX) and
	# flattens its base. The mesh is a unit sphere (radius 0.5, height 1.0) so
	# the shader's object-space noise and base cut work at a known scale; the
	# instance scale carries the rock's real size (xz radius r, height 1.4r).
	var rock_mat := SceneLook.rock_material()
	for i in range((data.get("boulders", []) as Array).size()):
		var bd: Dictionary = data["boulders"][i]
		var r := float(bd.get("radius", 0.4))
		var mi := MeshInstance3D.new()
		mi.name = "Boulder_%d" % i
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		mi.mesh = sm
		mi.material_override = rock_mat
		mi.position = _arr_vec3(bd["pos"])
		mi.scale = Vector3(2.0 * r, 1.4 * r, 2.0 * r)
		add_child(mi)

	# Small stones along the waterline and in the shallows: same rock shader,
	# no colliders (decor only, like the boulders).
	for i in range((data.get("stones", []) as Array).size()):
		var sd: Dictionary = data["stones"][i]
		var sr := clampf(float(sd.get("radius", 0.12)), 0.06, 0.2)
		var mi := MeshInstance3D.new()
		mi.name = "Stone_%d" % i
		var sm := SphereMesh.new()
		sm.radius = 0.5
		sm.height = 1.0
		mi.mesh = sm
		mi.material_override = rock_mat
		mi.position = _arr_vec3(sd["pos"])
		mi.scale = Vector3(2.0 * sr, 1.4 * sr, 2.0 * sr)
		add_child(mi)

	var trunk_mat := _wrap_occlusion_material(_mat(Color(0.36, 0.25, 0.16), 0.95))
	_leaf_mat = _wrap_occlusion_material(_mat(Color(0.16, 0.36, 0.22), 0.9))
	var geo := AreaGeo.for_area(data)
	var tree_model_cache: Dictionary = {}
	for i in range((data.get("trees", []) as Array).size()):
		var td: Dictionary = data["trees"][i]
		var s := float(td.get("scale", 1.0))
		var p := _arr_vec3(td["pos"])
		# A tree entry with a "model" is a glb (e.g. the cedar tree line on
		# stream2): one load per path, cached and duplicated per tree.
		var model_path := str(td.get("model", ""))
		if model_path != "":
			var cached: Node3D = null
			if tree_model_cache.has(model_path):
				cached = tree_model_cache[model_path] as Node3D
			else:
				var tdoc := GLTFDocument.new()
				var tstate := GLTFState.new()
				if tdoc.append_from_file(ProjectSettings.globalize_path(model_path), tstate) != OK:
					push_error("AreaBase: cannot load tree model " + model_path)
					continue
				cached = tdoc.generate_scene(tstate) as Node3D
				if cached == null:
					push_error("AreaBase: empty tree scene in " + model_path)
					continue
				tree_model_cache[model_path] = cached
			var holder := Node3D.new()
			holder.name = "Tree_%d" % i
			holder.position = p
			if geo.has_terrain():
				var tgy := geo.ground_y(p.x, p.z)
				if is_nan(tgy):
					# Off the baked grid (an edge-apron tree): stand it on the
					# apron surface, not on the JSON y, or it floats over the shelf.
					tgy = _edge_apron_surface_height(data, geo, p)
				if not is_nan(tgy):
					holder.position.y = tgy
			holder.scale = Vector3.ONE * s
			holder.rotation_degrees.y = float(td.get("rot_y", 0.0))
			var model := cached.duplicate() as Node3D
			model.name = "Model"
			holder.add_child(model)
			_apply_occlusion_to_subtree(holder)
			add_child(holder)
			continue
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
		crown.material_override = _leaf_mat
		crown.position = p + Vector3(0.0, 2.4 * s, 0.0)
		add_child(crown)


## Edge apron (opt-in per area via data "edge_apron": {metres, sides, tile}).
## For each opted-in side one MeshInstance3D EdgeApron_w / _e / _s is built
## just OUTSIDE the terrain grid: its inner edge carries the grid's own edge
## node heights (AreaGeo's baked grid, so there is no crack) and those heights
## continue level outward for "metres"; the s apron spans the full grid width,
## covering both south corners. Scenery only: walking bounds and the AreaGeo
## grid are untouched, and areas without the field build no apron nodes.
func _build_edge_aprons(data: Dictionary) -> void:
	var ap: Variant = data.get("edge_apron", null)
	if not (ap is Dictionary):
		return
	var geo := AreaGeo.for_area(data)
	if not geo.has_terrain():
		return
	var metres := float((ap as Dictionary).get("metres", 12.0))
	if metres <= 0.0:
		return
	var sides: Variant = (ap as Dictionary).get("sides", [])
	if not (sides is Array):
		return
	var tex := _tile_texture(str((ap as Dictionary).get("tile", "tp_grass_top.png")))
	for raw in sides as Array:
		var side := str(raw)
		if side != "w" and side != "e" and side != "s":
			push_warning("AreaBase: edge_apron unknown side '%s' (want w/e/s)" % side)
			continue
		_build_edge_apron(geo, side, metres, tex)


## Inward subdivisions of one apron (the level rows from the terrain edge out).
const EDGE_APRON_INWARD_STEPS := 16

## Cached double-sided copy of terrain_tile.gdshader (see _build_edge_apron).
static var _apron_shader: Shader = null


func _build_edge_apron(geo: AreaGeo, side: String, metres: float, tex: Texture2D) -> void:
	var x0 := geo._x0
	var z0 := geo._z0
	var cell := geo._cell
	var nx := geo._nx
	var nz := geo._nz
	var plane: float
	var outward: float
	var along_n: int
	match side:
		"w":
			plane = x0
			outward = -1.0
			along_n = nz
		"e":
			plane = x0 + float(nx - 1) * cell
			outward = 1.0
			along_n = nz
		_:
			# "s": camera-side edge; the along axis spans the full grid width,
			# so the apron also covers both south corners.
			plane = z0 + float(nz - 1) * cell
			outward = 1.0
			along_n = nx
	# Along-edge node heights: the grid's own edge values (a null edge cell
	# falls back to a finite value in the same grid row/column).
	var hs := PackedFloat32Array()
	hs.resize(along_n)
	for i in along_n:
		hs[i] = _edge_apron_edge_height(geo, side, i, nx, nz)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := PackedVector3Array()
	for j in range(EDGE_APRON_INWARD_STEPS):
		var d0 := metres * float(j) / float(EDGE_APRON_INWARD_STEPS)
		var d1 := metres * float(j + 1) / float(EDGE_APRON_INWARD_STEPS)
		for i in along_n - 1:
			var p00 := _edge_apron_vertex(side, plane, outward, x0, z0, cell, i, d0, hs[i])
			var p10 := _edge_apron_vertex(side, plane, outward, x0, z0, cell, i + 1, d0, hs[i + 1])
			var p01 := _edge_apron_vertex(side, plane, outward, x0, z0, cell, i, d1, hs[i])
			var p11 := _edge_apron_vertex(side, plane, outward, x0, z0, cell, i + 1, d1, hs[i + 1])
			# Wind each quad so its normal points up (+y), whichever way the
			# apron runs (SurfaceTool takes vertices in triangle order).
			if (p10 - p00).cross(p01 - p00).y >= 0.0:
				for v in [p00, p10, p11, p00, p11, p01]:
					st.add_vertex(v)
			else:
				for v in [p00, p11, p10, p00, p01, p11]:
					st.add_vertex(v)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "EdgeApron_%s" % side
	mi.mesh = st.commit()
	# Same world-space ground tile the terrain's grass surface uses, but
	# double-sided: the shared terrain shader culls back faces, and one flipped
	# winding on one side would delete that strip from view entirely.
	if _apron_shader == null:
		var src := (load(TERRAIN_TILE_SHADER) as Shader).code
		_apron_shader = Shader.new()
		_apron_shader.code = src.replace("render_mode cull_back;", "render_mode cull_disabled;")
	var sm := ShaderMaterial.new()
	sm.shader = _apron_shader
	sm.set_shader_parameter("tile_a", tex)
	mi.material_override = sm
	add_child(mi)


## One apron vertex: `along` runs along the terrain edge (z for w/e, x for s),
## `d` is the distance outward from the edge plane, `h` the (level) height.
func _edge_apron_vertex(side: String, plane: float, outward: float, x0: float, z0: float, cell: float, i: int, d: float, h: float) -> Vector3:
	var along := (x0 if side == "s" else z0) + float(i) * cell
	if side == "s":
		return Vector3(along, h, plane + outward * d)
	return Vector3(plane + outward * d, h, along)


## Apron surface height at (x,z): the mesh is piecewise linear between two
## along-edge node rows (each row level outward), so interpolate the two edge
## node heights at the fractional along-position. NAN when (x,z) is off every
## built apron strip (then the tree is not an apron tree).
func _edge_apron_surface_height(data: Dictionary, geo: AreaGeo, p: Vector3) -> float:
	var ap: Variant = data.get("edge_apron", null)
	if not (ap is Dictionary):
		return NAN
	var metres := float((ap as Dictionary).get("metres", 0.0))
	var sides: Variant = (ap as Dictionary).get("sides", [])
	if metres <= 0.0 or not (sides is Array):
		return NAN
	var x0 := geo._x0
	var z0 := geo._z0
	var cell := geo._cell
	var nx := geo._nx
	var nz := geo._nz
	var x1 := x0 + float(nx - 1) * cell
	var z1 := z0 + float(nz - 1) * cell
	for raw in sides as Array:
		var side := str(raw)
		var t: float
		var i0: int
		match side:
			"w":
				if p.x >= x0 or p.x < x0 - metres or p.z < z0 or p.z > z1:
					continue
				t = (p.z - z0) / cell
				i0 = clampi(int(floor(t)), 0, nz - 2)
			"e":
				if p.x <= x1 or p.x > x1 + metres or p.z < z0 or p.z > z1:
					continue
				t = (p.z - z0) / cell
				i0 = clampi(int(floor(t)), 0, nz - 2)
			"s":
				if p.z <= z1 or p.z > z1 + metres or p.x < x0 or p.x > x1:
					continue
				t = (p.x - x0) / cell
				i0 = clampi(int(floor(t)), 0, nx - 2)
			_:
				continue
		var h0 := _edge_apron_edge_height(geo, side, i0, nx, nz)
		var h1 := _edge_apron_edge_height(geo, side, i0 + 1, nx, nz)
		if is_nan(h0) or is_nan(h1):
			return NAN
		return lerpf(h0, h1, clampf(t - float(i0), 0.0, 1.0))
	return NAN


## The grid's own height at an edge node of one apron side (node i along the
## edge). Null edge cells fall back to the nearest finite value in the same
## grid row/column (scenery only; a crack there would be no worse than the
## null cell itself).
func _edge_apron_edge_height(geo: AreaGeo, side: String, i: int, nx: int, nz: int) -> float:
	var ix: int
	var iz: int
	if side == "s":
		ix = i
		iz = nz - 1
	elif side == "w":
		ix = 0
		iz = i
	else:
		ix = nx - 1
		iz = i
	var h := geo._h[iz * nx + ix]
	if not is_nan(h):
		return h
	if side == "s":
		for k in range(maxi(ix - 24, 0), mini(ix + 24, nx - 1) + 1):
			h = geo._h[iz * nx + k]
			if not is_nan(h):
				return h
	else:
		for k in range(maxi(iz - 24, 0), mini(iz + 24, nz - 1) + 1):
			h = geo._h[k * nx + ix]
			if not is_nan(h):
				return h
	return 0.0


func _spawn_angler(data: Dictionary) -> void:
	var scene: PackedScene = load("res://game/scenes/angler.tscn")
	_angler = scene.instantiate() as Angler
	_angler.name = "Angler"
	_angler.position = _arr_vec3(data.get("spawn", [0.0, 0.0, 1.4]))
	_angler.geo = AreaGeo.for_area(data)
	# A signpost travel with a "target_spawn" overrides the area's spawn point;
	# the terrain snap below fixes y (pending_spawn y is only a fallback).
	if Game.pending_spawn is Vector3:
		_angler.position = Game.pending_spawn as Vector3
	# Snap to the ground surface whenever there is one, even without a heightmap
	# (ground_y returns the deck/bridge height there, 0.0 on flat ground), so deck
	# spawns land at deck height.
	var gy := _angler.geo.ground_y(_angler.position.x, _angler.position.z)
	if is_finite(gy):
		_angler.position.y = gy
	Game.pending_spawn = null
	_angler.bounds = data.get("bounds", {})
	_angler.wade_bounds = data.get("wade_bounds", {})
	add_child(_angler)
	# Interpolation reset (seamless edge job): global_position FIRST, then
	# reset_physics_interpolation() — never before. Without the reset the first
	# physics frame interpolates from the pre-spawn position and drags the
	# angler back across the previous area's edge. AreaBase is the scene root,
	# so the freshly assigned local position IS the global position here.
	_angler.global_position = _angler.position
	_angler.reset_physics_interpolation()
	# Arrival facing (walk-off travels): face away from the exit on frame one.
	if _pending_arrival_facing.length_squared() >= 0.0001:
		_angler.arrive_facing(_pending_arrival_facing)
	_pending_arrival_facing = Vector2.ZERO
	# Pet follower (optional feature script): when it exists, its static
	# spawn(area_node, angler_node) hooks onto the freshly spawned angler.
	if FileAccess.file_exists(_PET_FOLLOWER_SCRIPT):
		var pf_script := load(_PET_FOLLOWER_SCRIPT) as Script
		if pf_script != null:
			for m in pf_script.get_script_method_list():
				var md := m as Dictionary
				if str(md.get("name", "")) == "spawn" and (int(md.get("flags", 0)) & METHOD_FLAG_STATIC) != 0:
					pf_script.call("spawn", self, _angler)
					break


func _build_camera(data: Dictionary) -> void:
	_cam_offset = Vector3(
		0.0,
		float(Game.tuning.get("cam_base_offset_y", 6.4)),
		float(Game.tuning.get("cam_base_offset_z", 9.2))
	)
	# Optional per-area "camera" override: {"offset_y", "offset_z", "look_y"}.
	# Absent keys keep the tuning / default values.
	var cam_cfg: Dictionary = data.get("camera", {})
	if cam_cfg.has("offset_y"):
		_cam_offset.y = float(cam_cfg["offset_y"])
	if cam_cfg.has("offset_z"):
		_cam_offset.z = float(cam_cfg["offset_z"])
	if cam_cfg.has("look_y"):
		_cam_look_y = float(cam_cfg["look_y"])
	_camera = Camera3D.new()
	_camera.name = "Camera3D"
	_camera.fov = float(Game.tuning.get("cam_fov", 32.0))
	_cam_base_fov = _camera.fov
	# Optional overhead fishing view: {"pitch_deg", "distance_m", "fov"}.
	# Absent = the single walk view (today's behaviour everywhere else).
	var fish_raw: Variant = cam_cfg.get("fishing", null)
	_cam_fishing = fish_raw as Dictionary if typeof(fish_raw) == TYPE_DICTIONARY else {}
	_camera.attributes = _look.make_camera_attributes()
	# Interior cutaway (Option A): no near DOF indoors — the close walls/ceiling
	# must not smear the cutaway view.
	if _is_interior(data) and _camera.attributes is CameraAttributesPractical:
		(_camera.attributes as CameraAttributesPractical).dof_blur_near_enabled = false
	add_child(_camera)
	# Camera yaw zones: snap to the spawn, sync the angler, place the camera on
	# the yaw-rotated offset (yaw 0 — areas without zones — is the old placement).
	_camera_zones = CameraZones.from_area(data)
	var yaw_deg := _camera_zones.snap_to_position(_angler.global_position)
	var yaw_rad := deg_to_rad(yaw_deg)
	_angler.camera_yaw_rad = yaw_rad
	_angler.refresh_facing_for_camera()
	_camera.global_position = _angler.global_position + _cam_offset.rotated(Vector3.UP, yaw_rad)
	_camera.look_at(_angler.global_position + Vector3(0.0, _cam_look_y, 0.0))


## Current camera yaw in degrees (0.0 with no zones; zones ease it per area data).
func get_camera_yaw_deg() -> float:
	return _camera_zones.current_yaw_deg if _camera_zones != null else 0.0


## Smoothstep of the linear blend progress (the 0.7 s swing easing).
static func _view_smoothstep(t: float) -> float:
	var x := clampf(t, 0.0, 1.0)
	return x * x * (3.0 - 2.0 * x)


## Two-view blend, 0 (walk view) .. 1 (overhead fishing view), smoothstepped.
## Areas without camera.fishing stay at 0 forever.
func view_blend() -> float:
	return _view_smoothstep(_view_blend_raw)


## Force the view: "" resumes automatic behaviour, "walk"/"fishing" snap to
## 0/1 and "mid" snaps to 0.5; each snaps immediately and holds.
func set_view_override(v: String) -> void:
	_view_override = v
	match v:
		"fishing":
			_view_blend_raw = 1.0
			_view_engaged = true
		"mid":
			_view_blend_raw = 0.5
		"walk":
			_view_blend_raw = 0.0
			_view_engaged = false
		_:
			pass
	_view_snap = true


## Automatic two-view state: engage when the Fishing state leaves IDLE (AIMING
## onward); while IDLE hold only while the angler has not moved from the
## engagement anchor. Ramps the linear blend toward its target over 0.7 s.
## Overrides snap and hold (set_view_override), so they skip the ramp.
func _update_two_view_state(f: Node, f_state: String, delta: float) -> void:
	if _view_override != "":
		return
	if f_state != "IDLE":
		_view_engaged = true
		_view_move_anchor = _angler.global_position
	elif _view_engaged:
		if _angler.global_position.distance_to(_view_move_anchor) > 0.05:
			_view_engaged = false
	var target := 1.0 if _view_engaged else 0.0
	var step := delta / _VIEW_BLEND_S
	if _view_blend_raw < target:
		_view_blend_raw = minf(target, _view_blend_raw + step)
	elif _view_blend_raw > target:
		_view_blend_raw = maxf(target, _view_blend_raw - step)


## ---- Fish shadows (docs/design/2026-12-22-two-view-camera-fish-shadows.md,
## build job 6): one flat dark fish-shaped mesh per visible shadow of the Fishing
## model, just above the lane water height, facing its dir with a slight tail
## wiggle; wading the angler near a shadow scares it (dart + fade + hide); the
## alpha drops at night. Runs only where the area data has fish_shadows: true.

func _update_shadow_visuals(delta: float) -> void:
	if get_tree() == null or not get_tree().root.has_node("Fishing"):
		return
	var f: Node = get_tree().root.get_node("Fishing")
	var model: Variant = f.get("shadows")
	if model == null:
		return
	_shadow_wiggle_t += delta
	# Wading: the angler moving through water scatters shadows inside the radius.
	if _angler != null and _angler.is_moving and not is_nan(float(f.call("water_y_at", _angler.global_position.x, _angler.global_position.z))):
		var tun: Dictionary = Game.tuning
		model.call("scare_near", _angler.global_position,
				float(tun.get("shadow_wade_radius_m", 1.2)),
				float(tun.get("shadow_scare_s", 11.0)))
	var night := _shadow_night_alpha()
	var seen: Dictionary = {}
	var list: Array = model.call("shadows")
	for v_raw in list:
		var s := v_raw as Dictionary
		var id := int(s["id"])
		seen[id] = true
		var node: MeshInstance3D = _shadow_nodes.get(id, null)
		if bool(s.get("visible", false)):
			if node == null:
				node = _make_shadow_node(id)
				_shadow_nodes[id] = node
			if _shadow_darts.has(id):
				_shadow_darts.erase(id)
			node.visible = true
			var p: Vector3 = s["pos"]
			var wy := float(f.call("water_y_at", p.x, p.z))
			if not is_finite(wy):
				# No finite water surface here (dry bank, or a shadow wandered
				# under a bridge deck, where ground_y is the deck and water_level
				# reads dry): hide instead of writing a NaN transform (the
				# renderer rejects it every frame otherwise).
				node.visible = false
				continue
			var len_m := FishShadows.shadow_length_m(float(s["length_cm"]))
			var dir: Vector3 = s["dir"]
			# Face the shadow's dir; a slight yaw wiggle reads as a tail beat.
			var yaw := atan2(-dir.z, dir.x) + sin(_shadow_wiggle_t * 3.0 + float(id) * 1.7) * 0.12
			node.global_transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, wy + 0.01, p.z))
			node.scale = Vector3(len_m, 1.0, len_m)
			var mat := _shadow_mats.get(id, null) as StandardMaterial3D
			if mat != null:
				mat.albedo_color.a = 0.7 * night
		elif node != null and node.visible and not _shadow_darts.has(id):
			# Just scared: dart along the shadow's dir while fading, then hide.
			var sdir: Vector3 = s["dir"]
			_shadow_darts[id] = {"t": 0.0, "node": node, "dir": Vector2(sdir.x, sdir.z)}
	# Advance in-flight darts (0.8 m over _SHADOW_DART_S, alpha to zero, then hide).
	var done_darts: Array = []
	for id in _shadow_darts.keys():
		var d: Dictionary = _shadow_darts[id]
		d["t"] = float(d["t"]) + delta
		var node := d["node"] as MeshInstance3D
		var k := clampf(float(d["t"]) / _SHADOW_DART_S, 0.0, 1.0)
		var dirv: Vector2 = d["dir"]
		if dirv.length_squared() < 0.0001:
			dirv = Vector2.RIGHT
		dirv = dirv.normalized()
		node.global_position += Vector3(dirv.x, 0.0, dirv.y) * (0.8 * delta / _SHADOW_DART_S)
		var mat := _shadow_mats.get(int(id), null) as StandardMaterial3D
		if mat != null:
			mat.albedo_color.a = 0.7 * night * (1.0 - k)
		if k >= 1.0:
			done_darts.append(int(id))
	for id in done_darts:
		(_shadow_darts[id]["node"] as Node).visible = false
		_shadow_darts.erase(id)
		_shadow_nodes.erase(id)
	# Shadows gone from the model (kept/released): drop their nodes.
	for id in _shadow_nodes.keys():
		if not seen.has(int(id)):
			(_shadow_nodes[id] as Node).visible = false
			_shadow_nodes.erase(int(id))


## One flat dark fish mesh node per shadow id (shared unit-length mesh, own material).
func _make_shadow_node(id: int) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = "FishShadow_%d" % id
	node.mesh = _shadow_mesh()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.05, 0.09, 0.16, 0.7)
	node.material_override = mat
	_shadow_mats[id] = mat
	add_child(node)
	return node


## Shared unit-length flat fish mesh (nose at +X 0.5, tail notch at -X), built once.
func _shadow_mesh() -> ArrayMesh:
	if _fish_shadow_mesh != null:
		return _fish_shadow_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := PackedVector3Array([
		Vector3(0.50, 0.0, 0.00),
		Vector3(0.30, 0.0, 0.16),
		Vector3(0.00, 0.0, 0.22),
		Vector3(-0.25, 0.0, 0.14),
		Vector3(-0.38, 0.0, 0.06),
		Vector3(-0.50, 0.0, 0.18),
		Vector3(-0.42, 0.0, 0.00),
		Vector3(-0.50, 0.0, -0.18),
		Vector3(-0.38, 0.0, -0.06),
		Vector3(-0.25, 0.0, -0.14),
		Vector3(0.00, 0.0, -0.22),
		Vector3(0.30, 0.0, -0.16),
	])
	for i in range(1, pts.size() - 1):
		st.add_vertex(pts[0])
		st.add_vertex(pts[i])
		st.add_vertex(pts[i + 1])
	_fish_shadow_mesh = st.commit()
	return _fish_shadow_mesh


## Night halves the shadow alpha (0.7 -> 0.35): 1.0 by day, 0.5 at night.
func _shadow_night_alpha() -> float:
	var hour := 12.0
	if get_tree() != null and get_tree().root.has_node("Clock"):
		hour = float(get_tree().root.get_node("Clock").get("hour"))
	return 0.5 if (hour >= 18.0 or hour < 6.0) else 1.0


## Diagnostic (nonfinite-2 job): paths of every Node3D in the tree whose
## global_transform is not finite (the renderer's instance_set_transform check).
func debug_nonfinite_nodes() -> Array:
	var out: Array = []
	if get_tree() == null:
		return out
	for n in get_tree().root.find_children("*", "Node3D", true, false):
		var n3 := n as Node3D
		if n3 != null and not n3.global_transform.is_finite():
			out.append(str(n3.get_path()))
	return out
