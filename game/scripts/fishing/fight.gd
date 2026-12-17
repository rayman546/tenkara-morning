class_name FishingFight
extends RefCounted

var fish_id: String = ""
var fish_tier: int = 1
var gear_max_tier: int = 1
var current_speed: float = 0.8
var tension: float = 0.25
var stamina: float = 1.0
var elapsed: float = 0.0
var over_tension_time: float = 0.0
var snap_sustain_s: float = 0.55
var target_duration: float = 11.0
var outcome: String = ""
var fail_reason: String = ""
var weak_hook: bool = false

var fish_x: float = 0.0
var min_lateral_x: float = -3.6
var max_lateral_x: float = 3.6
var run_dir: int = 1
var run_timer: float = 2.5
var is_surging: bool = false
var surge_timer: float = 0.0
var surge_cooldown: float = 3.0
var line_out: float = 0.0
var line_out_max: float = 0.0
var max_tension: float = 0.0
var max_line_out: float = 4.5
var rod_angle: float = 0.0
var fish_velocity: float = 0.0

var _run_min_s: float = 1.5
var _run_max_s: float = 4.0
var _base_speed: float = 1.1
var _surge_dur_s: float = 1.1
var _surge_cd_min_s: float = 2.8
var _surge_cd_max_s: float = 5.0
var _surge_load_mul: float = 1.55
var _over_tier_1_mul: float = 1.45
var _over_tier_2_mul: float = 2.60
var _fast_water_mul: float = 1.35
var _opp_drain_mul: float = 1.35
var _center_drain_mul: float = 0.35
var _opposite_speed_mul: float = 0.35
var _center_speed_mul: float = 0.85
var _same_dir_speed_mul: float = 1.30
var _surge_speed_mul: float = 1.5
var _velocity_tau_s: float = 0.25
var _slip_tension: float = 0.12
var _slip_base_s: float = 2.6
var _slip_grace_s: float = 0.8
var _slip_decay_mul: float = 2.0
var _slip_weak_mul: float = 0.6
var _oppose_load_slope: float = 0.50
var _follow_base_load: float = 0.16
var _slack_time: float = 0.0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func start(p_fish_id: String, p_fish_tier: int, p_gear_max_tier: int, p_tuning: Dictionary = {}, p_current_speed: float = 0.8, p_seed: int = 1) -> void:
	fish_id = p_fish_id
	fish_tier = clampi(p_fish_tier, 1, 5)
	gear_max_tier = maxi(1, p_gear_max_tier)
	current_speed = p_current_speed
	_rng.seed = p_seed

	var dur_arr: Array = p_tuning.get("fight_duration_by_tier_s", [6.0, 11.0, 18.0, 26.0, 34.0])
	target_duration = float(dur_arr[clampi(fish_tier - 1, 0, dur_arr.size() - 1)]) if not dur_arr.is_empty() else 11.0
	if p_tuning.has("snap_sustain_seconds"):
		snap_sustain_s = maxf(0.05, float(p_tuning["snap_sustain_seconds"]))
	else:
		# Tier-scaled sustain from data; without data the legacy 0.55 scalar stays.
		var sustain_arr: Array = p_tuning.get("snap_sustain_s", [])
		if sustain_arr.is_empty():
			# Legacy scalar: no tier table in tuning.
			snap_sustain_s = 0.55
		else:
			snap_sustain_s = maxf(0.05, float(sustain_arr[clampi(fish_tier - 1, 0, sustain_arr.size() - 1)]))
	var slip_arr: Array = p_tuning.get("fight_slip_s", [2.6, 2.0, 1.4, 1.2, 1.0])
	_slip_base_s = float(slip_arr[clampi(fish_tier - 1, 0, slip_arr.size() - 1)])
	_slip_tension = float(p_tuning.get("fight_slip_tension", 0.12))
	_slip_grace_s = float(p_tuning.get("fight_slip_grace_s", 0.8))
	_slip_decay_mul = float(p_tuning.get("fight_slip_decay_mul", 2.0))
	_slip_weak_mul = float(p_tuning.get("fight_weak_hook_slip_limit_mul", 0.6))
	_oppose_load_slope = float(p_tuning.get("fight_oppose_load_slope", 0.50))
	_follow_base_load = float(p_tuning.get("fight_follow_base_load", 0.16))
	_run_min_s = float(p_tuning.get("fight_run_min_s", 1.5))
	_run_max_s = float(p_tuning.get("fight_run_max_s", 4.0))
	_base_speed = float(p_tuning.get("fight_fish_base_speed", 1.1))
	_surge_dur_s = float(p_tuning.get("fight_surge_duration_s", 1.1))
	_surge_cd_min_s = float(p_tuning.get("fight_surge_cooldown_min_s", 2.8))
	_surge_cd_max_s = float(p_tuning.get("fight_surge_cooldown_max_s", 5.0))
	_surge_load_mul = float(p_tuning.get("fight_surge_load_mul", 1.55))
	_over_tier_1_mul = float(p_tuning.get("over_tier_1_load_mul", 1.45))
	_over_tier_2_mul = float(p_tuning.get("over_tier_2_load_mul", 2.60))
	_fast_water_mul = float(p_tuning.get("fast_water_load_mul", 1.35))
	max_line_out = float(p_tuning.get("fight_line_out_limit_m", 4.5))
	_opp_drain_mul = float(p_tuning.get("fight_opposite_drain_mul", 1.35))
	_center_drain_mul = float(p_tuning.get("fight_center_drain_mul", 0.35))
	_opposite_speed_mul = float(p_tuning.get("fight_opposite_speed_mul", 0.35))
	_center_speed_mul = float(p_tuning.get("fight_center_speed_mul", 0.85))
	_same_dir_speed_mul = float(p_tuning.get("fight_same_dir_speed_mul", 1.30))
	_surge_speed_mul = float(p_tuning.get("fight_surge_speed_mul", 1.5))
	_velocity_tau_s = float(p_tuning.get("fight_velocity_tau_s", 0.25))

	tension = 0.25
	stamina = 1.0
	elapsed = 0.0
	over_tension_time = 0.0
	outcome = ""
	fail_reason = ""
	weak_hook = false
	_slack_time = 0.0
	fish_x = 0.0
	min_lateral_x = -3.6
	max_lateral_x = 3.6
	line_out = 0.0
	line_out_max = 0.0
	max_tension = 0.0
	rod_angle = 0.0
	fish_velocity = 0.0
	run_dir = 1 if _rng.randf() >= 0.5 else -1
	run_timer = _rng.randf_range(_run_min_s, _run_max_s)
	is_surging = false
	surge_timer = 0.0
	surge_cooldown = 1.6 if fish_tier >= 2 else _rng.randf_range(_surge_cd_min_s, _surge_cd_max_s)


func step(dt: float, rod_input: float) -> bool:
	if outcome != "" or dt <= 0.0:
		return false
	elapsed += dt
	# Hook slip (barbless): slack below fight_slip_tension accrues slack_time, above it
	# decays at 2x rate; past the (weak-hookset x0.6) tier limit the hook pulls free.
	# Uses the tension set by the caller for this step, before the fight maths moves it.
	if tension < _slip_tension:
		_slack_time += dt
	else:
		_slack_time = maxf(0.0, _slack_time - dt * _slip_decay_mul)
	var slip_limit := _slip_base_s * (_slip_weak_mul if weak_hook else 1.0)
	if _slack_time > slip_limit and elapsed >= _slip_grace_s:
		outcome = "slipped"
		fail_reason = "weak_hookset" if weak_hook else "slack"
		return false
	rod_angle = clampf(rod_input, -1.0, 1.0)
	var opposition := -rod_angle * float(run_dir)
	var started_surge := false

	if is_surging:
		surge_timer -= dt
		if surge_timer <= 0.0:
			is_surging = false
			surge_cooldown = _rng.randf_range(_surge_cd_min_s, _surge_cd_max_s)
	else:
		surge_cooldown -= dt
		if surge_cooldown <= 0.0 and fish_tier >= 2:
			is_surging = true
			surge_timer = _surge_dur_s
			started_surge = true

	var tier_diff := fish_tier - gear_max_tier
	var tier_mul := 1.0 if tier_diff <= 0 else (_over_tier_1_mul if tier_diff == 1 else _over_tier_2_mul)
	var water_mul := _fast_water_mul if current_speed >= 1.1 else 1.0
	var surge_mul := _surge_load_mul if is_surging else 1.0
	# Following the fish gives slack (round 2 item 1): opposition < 0 lowers the
	# load toward 0 (base = follow_floor * (1 + opposition)); opposition >= 0 keeps
	# the old slope + floor, so centred stays 0.16 and full oppose 0.66 (tier 1).
	var base_load: float
	if opposition < 0.0:
		base_load = _follow_base_load * (1.0 + clampf(opposition, -1.0, 0.0))
	else:
		base_load = _oppose_load_slope * clampf(opposition, 0.0, 1.0) + _follow_base_load
	base_load += 0.28 if tier_diff >= 2 else 0.0
	var target_load := base_load * tier_mul * water_mul * surge_mul
	tension = lerpf(tension, target_load, minf(1.0, dt * 8.0))

	var nominal_speed := _base_speed * (0.85 + 0.20 * float(fish_tier)) * (_surge_speed_mul if is_surging else 1.0)
	var speed_factor := _center_speed_mul
	if opposition > 0.0:
		speed_factor = lerpf(_center_speed_mul, _opposite_speed_mul, clampf(opposition, 0.0, 1.0))
	elif opposition < 0.0:
		speed_factor = lerpf(_center_speed_mul, _same_dir_speed_mul, clampf(-opposition, 0.0, 1.0))
	var target_vel := float(run_dir) * nominal_speed * speed_factor
	fish_velocity = lerpf(fish_velocity, target_vel, 1.0 - exp(-dt / maxf(0.01, _velocity_tau_s)))

	if opposition > 0.25:
		var drain_scale := 0.4 if is_surging else 1.0
		stamina = maxf(0.0, stamina - (dt / target_duration) * _opp_drain_mul * clampf(opposition, 0.25, 1.0) * drain_scale)
		run_timer -= dt * 1.8
		fish_x += fish_velocity * dt
		line_out = maxf(0.0, line_out - 0.6 * dt)
	elif absf(rod_angle) <= 0.25 and opposition <= 0.25:
		stamina = maxf(0.0, stamina - (dt / target_duration) * _center_drain_mul)
		run_timer -= dt
		fish_x += fish_velocity * dt
		if is_surging:
			line_out += 0.35 * dt
	else:
		run_timer -= dt * 0.7
		fish_x += fish_velocity * dt
		line_out += absf(fish_velocity) * dt

	if fish_x >= max_lateral_x:
		fish_x = max_lateral_x
		run_dir = -1
		run_timer = _rng.randf_range(_run_min_s, _run_max_s)
	elif fish_x <= min_lateral_x:
		fish_x = min_lateral_x
		run_dir = 1
		run_timer = _rng.randf_range(_run_min_s, _run_max_s)
	elif run_timer <= 0.0:
		run_dir = -run_dir
		run_timer = _rng.randf_range(_run_min_s, _run_max_s)

	line_out_max = maxf(line_out_max, line_out)
	max_tension = maxf(max_tension, tension)

	if line_out >= max_line_out:
		outcome = "line_out"
		fail_reason = "line_out"
		return started_surge

	if tension > 1.0:
		over_tension_time += dt
		if over_tension_time >= snap_sustain_s:
			outcome = "snapped"
			fail_reason = "over_tier" if tier_diff >= 2 else ("surge" if is_surging else "overload")
			return started_surge
	else:
		over_tension_time = maxf(0.0, over_tension_time - dt * 0.6)

	if stamina <= 0.0:
		outcome = "landed"
	return started_surge


# Set the fight lateral bounds (metres relative to the hook point). A side may
# be as tight as 0 (clamped lo <= 0 <= hi); the range only expands when both
# sides collapse to zero, so the fish can never freeze in place.
func set_lateral_bounds(lo: float, hi: float) -> void:
	min_lateral_x = minf(lo, 0.0)
	max_lateral_x = maxf(hi, 0.0)
	if min_lateral_x == 0.0 and max_lateral_x == 0.0:
		min_lateral_x = -0.2
		max_lateral_x = 0.2


func get_fish_pull() -> float:
	var nominal := _base_speed * (0.85 + 0.20 * float(fish_tier))
	return clampf(fish_velocity / maxf(0.05, nominal), -1.0, 1.0)
