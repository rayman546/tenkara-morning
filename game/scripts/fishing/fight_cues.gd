extends Node

# Fight cues (docs/design/2026-12-16-fight-cues-fish-loss.md, "Cues"): the two
# tension loops (line hum + taut creak) with smoothed pitch/volume, gamepad
# rumble, and the PURE mapping funcs every cue reads. All curves come from
# data/fight_cues.json (audio_for / rumble_for take the cfg as an argument).
#
# Rumble rules (spec): weak motor 0.10-0.35 in the 0.3-0.75 sweet spot, strong
# 0.40-0.85 above 0.75, +0.15 strong while surging at tension >= 0.3, pulsed
# while over-tension accrues. Vibration only ever starts with a connected
# joypad; stop_all() ALWAYS stops it (every fight exit and every pause).

const CFG_PATH := "res://data/fight_cues.json"
const HUM_PATH := "res://game/assets/audio/line_hum.wav"
const CREAK_PATH := "res://game/assets/audio/line_creak.wav"
## Volume/pitch glide time constant (no steps: exponential smoothing only).
const SMOOTH_TAU_S := 0.08

## Test seam: true once stop_all() ran since the last check.
var last_vibration_stopped: bool = false

var _cfg: Dictionary = {}
var _hum_player: AudioStreamPlayer = null
var _creak_player: AudioStreamPlayer = null
var _active: bool = false
## Smoothed audio targets (no per-frame steps).
var _sm_hum_pitch: float = 0.75
var _sm_hum_db: float = -40.0
var _sm_creak_pitch: float = 0.75
var _sm_creak_db: float = -80.0
var _smooth_ready: bool = false


func _ready() -> void:
	_cfg = _load_cfg()
	_hum_player = AudioStreamPlayer.new()
	_hum_player.name = "LineHum"
	_hum_player.stream = _loop_stream(HUM_PATH)
	add_child(_hum_player)
	_creak_player = AudioStreamPlayer.new()
	_creak_player.name = "LineCreak"
	_creak_player.stream = _loop_stream(CREAK_PATH)
	add_child(_creak_player)
	if get_tree() != null:
		var f: Node = get_tree().root.get_node_or_null("Fishing")
		if f != null:
			f.landed.connect(_on_fight_exit)
			f.escaped.connect(_on_fight_exit)
			f.hooked.connect(_on_hooked)


func _load_cfg() -> Dictionary:
	if not FileAccess.file_exists(CFG_PATH):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(CFG_PATH))
	return parsed if parsed is Dictionary else {}


## The loop stream, forced to loop in code (the .wav imports are NOT looped and
## the import sidecars are not editable from a crew worktree). Round 2 fix:
## loop_end must be the stream's FULL sample count, never 0 (a 0 loop_end is a
## zero-length loop -> the cue went inaudible after the first pass). The wavs
## import as QOA (compress/mode=2), where data.size() is the compressed byte
## count, so the sample count is get_length() * mix_rate - the same number the
## playback loops on.
func _loop_stream(path: String) -> AudioStreamWAV:
	if not ResourceLoader.exists(path):
		return null
	var stream := load(path) as AudioStreamWAV
	if stream != null:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_begin = 0
		stream.loop_end = int(round(stream.get_length() * float(stream.mix_rate)))
	return stream


func _on_hooked(_fish_id: Variant = null) -> void:
	_active = true
	_smooth_ready = false
	if _hum_player != null:
		_hum_player.play()
	if _creak_player != null:
		_creak_player.play()


func _on_fight_exit(_arg: Variant = null) -> void:
	stop_all()


## The pause path AND every fight exit: stop both loops, ALWAYS stop the
## joypad vibration (safe without a pad) and set the test seam.
func stop_all() -> void:
	_active = false
	if _hum_player != null:
		_hum_player.stop()
	if _creak_player != null:
		_creak_player.stop()
	Input.stop_joy_vibration(0)
	last_vibration_stopped = true


func _process(delta: float) -> void:
	if get_tree() == null:
		return
	# Pause entry point (pause_menu.open() pauses the world Clock): always stop.
	var clk: Node = get_tree().root.get_node_or_null("Clock")
	if clk != null and bool(clk.get("paused")):
		stop_all()
		return
	var f: Node = get_tree().root.get_node_or_null("Fishing")
	if f == null or str(f.get_state()) != "FIGHTING":
		if _active:
			stop_all()
		return
	if not _active:
		return
	var fight: Variant = f.get("fight")
	var over_time: float = float(fight.over_tension_time) if fight != null and "over_tension_time" in fight else 0.0
	var tension: float = float(f.get_tension())
	var surging: bool = bool(f.is_fish_surging())
	# Targets from the pure mapping (data/fight_cues.json curves).
	var target: Dictionary = audio_for(tension, _cfg)
	var creak_db: float = float(target["creak_db"])
	# Short warning creak while over-tension accrues (spec 3b cue 2).
	if over_time > 0.0:
		creak_db = minf(0.0, creak_db + float((_cfg.get("audio", {}) as Dictionary).get("over_creak_boost_db", 10.0)))
	# Exponential smoothing: volume/pitch glide, never step.
	var k: float = 1.0 - exp(-delta / SMOOTH_TAU_S)
	if not _smooth_ready:
		_sm_hum_pitch = float(target["hum_pitch"])
		_sm_hum_db = float(target["hum_db"])
		_sm_creak_pitch = float(target["creak_pitch"])
		_sm_creak_db = creak_db
		_smooth_ready = true
	else:
		_sm_hum_pitch = lerpf(_sm_hum_pitch, float(target["hum_pitch"]), k)
		_sm_hum_db = lerpf(_sm_hum_db, float(target["hum_db"]), k)
		_sm_creak_pitch = lerpf(_sm_creak_pitch, float(target["creak_pitch"]), k)
		_sm_creak_db = lerpf(_sm_creak_db, creak_db, k)
	if _hum_player != null:
		_hum_player.pitch_scale = maxf(0.05, _sm_hum_pitch)
		_hum_player.volume_db = _sm_hum_db
	if _creak_player != null:
		_creak_player.pitch_scale = maxf(0.05, _sm_creak_pitch)
		_creak_player.volume_db = _sm_creak_db
	# Rumble: ONLY with a connected joypad (spec 3b cue 3).
	var rumble: Vector2 = rumble_for(tension, over_time, surging, _cfg)
	if not Input.get_connected_joypads().is_empty():
		Input.start_joy_vibration(0, rumble.x, rumble.y)


# --- pure mappings (static, pinned by tests/test_fight_cues.gd) --------------


static func _section(cfg: Dictionary, name: String) -> Dictionary:
	var s: Variant = cfg.get(name, {})
	return s if s is Dictionary else {}


## Tension -> {hum_pitch, hum_db, creak_pitch, creak_db} (+creak_muted).
## Pitch 0.75->1.85 across the tension curve (clamped >= pitch_floor); hum
## ramps over the whole range (levels set relative to the Sfx ambience, AMB_DB,
## round 2); creak_muted is tied to creak_audible_onset - below the onset the
## creak is silent, at/above it the creak is genuinely audible (round 2). Every
## number read from cfg (data/fight_cues.json).
static func audio_for(tension: float, cfg: Dictionary) -> Dictionary:
	var a := _section(cfg, "audio")
	var t_min := float(a.get("tension_min", 0.0))
	var t_max := float(a.get("tension_max", 1.2))
	var p_min := float(a.get("pitch_min", 0.75))
	var p_max := float(a.get("pitch_max", 1.85))
	var p_floor := float(a.get("pitch_floor", 0.05))
	var h_db0 := float(a.get("hum_db_min", -18.0))
	var h_db1 := float(a.get("hum_db_max", -2.0))
	var aud_onset := float(a.get("creak_audible_onset", 0.35))
	var c_db0 := float(a.get("creak_db_min", -18.0))
	var c_db1 := float(a.get("creak_db_max", -8.0))
	var silent := float(a.get("db_silent", -80.0))
	var tc := clampf(tension, t_min, t_max)
	var u := (tc - t_min) / maxf(1e-6, t_max - t_min)
	var pitch := maxf(p_floor, lerpf(p_min, p_max, u))
	var hum_db := lerpf(h_db0, h_db1, u)
	var creak_db := silent
	var muted := tc < aud_onset
	if tc >= aud_onset:
		var cu := clampf((tc - aud_onset) / maxf(1e-6, t_max - aud_onset), 0.0, 1.0)
		creak_db = lerpf(c_db0, c_db1, cu)
	return {
		"hum_pitch": pitch,
		"hum_db": hum_db,
		"creak_pitch": pitch,
		"creak_db": creak_db,
		"creak_muted": muted,
	}


## Tension + over-tension accrual + surge -> Vector2(weak, strong) motor
## strengths. Zero below the sweet spot; weak-only 0.3-0.75; strong above;
## +surge_boost strong at tension >= surge_tension_min while surging; pulsed
## while over-tension accrues. Every number read from cfg.
static func rumble_for(tension: float, over_time: float, surging: bool, cfg: Dictionary) -> Vector2:
	var r := _section(cfg, "rumble")
	var s_lo := float(r.get("sweet_low", 0.3))
	var s_hi := float(r.get("sweet_high", 0.75))
	var w_lo := float(r.get("weak_low", 0.10))
	var w_hi := float(r.get("weak_high", 0.35))
	var st_lo := float(r.get("strong_low", 0.40))
	var st_hi := float(r.get("strong_high", 0.85))
	var t_max := float(r.get("tension_max", 1.2))
	var weak := 0.0
	var strong := 0.0
	if tension >= s_lo and tension < s_hi:
		weak = lerpf(w_lo, w_hi, (tension - s_lo) / maxf(1e-6, s_hi - s_lo))
	elif tension >= s_hi:
		weak = w_hi
		strong = lerpf(st_lo, st_hi, clampf((tension - s_hi) / maxf(1e-6, t_max - s_hi), 0.0, 1.0))
	if surging and tension >= float(r.get("surge_tension_min", 0.3)):
		strong += float(r.get("surge_boost", 0.15))
	if over_time > 0.0:
		var ot := clampf(over_time / maxf(1e-6, float(r.get("pulse_over_max", 1.0))), 0.0, 1.0)
		var pulse_mul := 1.0 + float(r.get("pulse_gain", 0.5)) * ot
		weak *= pulse_mul
		strong *= pulse_mul
	return Vector2(clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0))