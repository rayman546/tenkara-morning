class_name FishingFight
extends RefCounted

var fish_id: String = ""
var fish_tier: int = 1
var gear_max_tier: int = 1
var tension: float = 0.45
var stamina: float = 1.0
var elapsed: float = 0.0
var over_tension_time: float = 0.0
var snap_sustain_s: float = 0.4
var target_duration: float = 14.0
var outcome: String = ""


func start(p_fish_id: String, p_fish_tier: int, p_gear_max_tier: int, p_target_duration: float = 14.0, p_snap_sustain: float = 0.4) -> void:
	fish_id = p_fish_id
	fish_tier = p_fish_tier
	gear_max_tier = p_gear_max_tier
	target_duration = clampf(p_target_duration, 10.0, 25.0)
	snap_sustain_s = maxf(0.05, p_snap_sustain)
	tension = 0.45
	stamina = 1.0
	elapsed = 0.0
	over_tension_time = 0.0
	outcome = ""


func step(dt: float, rod_tip_up: float) -> void:
	if outcome != "" or dt <= 0.0:
		return
	elapsed += dt
	var tip: float = clampf(rod_tip_up, 0.0, 1.0)

	if fish_tier > gear_max_tier:
		# Fish outclasses rod/tippet: tension spikes past 1.0 and snaps quickly
		tension = minf(1.6, tension + 2.4 * dt)
	else:
		var surge: float = 0.25 + 0.15 * sin(elapsed * 2.2)
		var target_tension: float = 0.2 + surge + tip * 0.72
		tension = lerpf(tension, target_tension, minf(1.0, dt * 6.0))
		if tension >= 0.25 and tension <= 0.98:
			stamina = maxf(0.0, stamina - (dt / target_duration))

	if tension > 1.0:
		over_tension_time += dt
		if over_tension_time >= snap_sustain_s:
			outcome = "snapped"
			return
	else:
		over_tension_time = maxf(0.0, over_tension_time - dt * 0.5)

	if stamina <= 0.0:
		outcome = "landed"
	elif elapsed >= 25.0 and fish_tier <= gear_max_tier:
		outcome = "landed"
