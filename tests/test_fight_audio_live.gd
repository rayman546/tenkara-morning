extends RefCounted

# Fight-audio "round 2" (docs/design/2026-12-16-fight-cues-fish-loss.md, section
# "Topher's play (2026-12-16 night) -> round 2", item 2: Audio inaudible). RED
# tests, NO `await` anywhere: the loops in fight_cues.gd are currently forced
# with loop_end = 0 (may be a zero-length loop) and the levels sit far under the
# ambience (hum -40 dB at rest, creak silent < 0.5). The fix must:
#   * set each loop region to the stream's FULL sample count (data size / bytes
#     per frame), never 0, with loop_mode LOOP_FORWARD,
#   * set levels relative to the Sfx ambience (AMB_DB): hum >= ambience - 4 dB
#     from tension 0.2, rising to ambience + 6 dB at 1.0,
#   * make the creak audible from tension 0.35,
#   * keep audio_for monotonic with no dB step > 1 per 0.01 tension.
# Everything is reached through load()/Variant.get()/static .call() so missing
# files/APIs are FAIL lines, never a SCRIPT ERROR.

const FC_SCRIPT := "res://game/scripts/fishing/fight_cues.gd"
const FC_CFG_PATH := "res://data/fight_cues.json"
const SFX_SCRIPT := "res://game/scripts/audio/sfx.gd"


# --- helpers ----------------------------------------------------------------


func _fc_script(t) -> Variant:
	var script: Variant = load(FC_SCRIPT)
	if script == null or not (script is GDScript):
		t.assert_true(false, "game/scripts/fishing/fight_cues.gd must exist and load as a GDScript")
		return null
	return script


func _fc_cfg(t) -> Dictionary:
	if not FileAccess.file_exists(FC_CFG_PATH):
		t.assert_true(false, "data/fight_cues.json must exist (all 3b cue tunables)")
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(FC_CFG_PATH))
	if not (parsed is Dictionary) or (parsed as Dictionary).is_empty():
		t.assert_true(false, "data/fight_cues.json must parse to a non-empty Dictionary")
		return {}
	return parsed as Dictionary


## The ambience level the fight layers must sit around: read the AMB_DB
## constant from sfx.gd itself (never hardcode -12 here).
func _amb_db(t) -> float:
	var script: Variant = load(SFX_SCRIPT)
	if script == null or not (script is GDScript):
		t.assert_true(false, "game/scripts/audio/sfx.gd must exist and load as a GDScript")
		return NAN
	var consts: Dictionary = script.get_script_constant_map()
	if not consts.has("AMB_DB"):
		t.assert_true(false, "sfx.gd must define the AMB_DB const (the ambience reference level for the fight loops)")
		return NAN
	var amb := float(consts["AMB_DB"])
	if not is_finite(amb):
		t.assert_true(false, "AMB_DB in sfx.gd must be a finite dB value (got %s)" % str(consts["AMB_DB"]))
		return NAN
	return amb


func _audio_for(t, script: Variant, cfg: Dictionary, tension: float) -> Dictionary:
	var d: Variant = script.call("audio_for", tension, cfg)
	if not (d is Dictionary):
		t.assert_true(false, "audio_for(%.2f) must return a Dictionary, got %s" % [tension, str(d)])
		return {}
	for k in ["hum_db", "creak_db"]:
		if not d.has(k) or not (d[k] is float or d[k] is int):
			t.assert_true(false, "audio_for(%.2f) must provide numeric '%s'" % [tension, k])
			return {}
	return d


## The stream as _ready() built it, via the node's own players.
func _player_stream(t, inst: Node, player_name: String) -> AudioStreamWAV:
	var player: Variant = inst.get("_%s_player" % player_name.to_lower())
	if not (player is AudioStreamPlayer):
		t.assert_true(false, "FightCues must own a '%s_player' AudioStreamPlayer" % player_name)
		return null
	var stream: Variant = (player as AudioStreamPlayer).stream
	if stream == null:
		t.assert_true(false, "the %s AudioStreamPlayer must carry a stream (%s exists as data)" % [player_name, "line_hum.wav" if player_name == "hum" else "line_creak.wav"])
		return null
	if not (stream is AudioStreamWAV):
		t.assert_true(false, "the %s stream must be an AudioStreamWAV (got %s)" % [player_name, stream.get_class()])
		return null
	return stream as AudioStreamWAV


## Full sample count of the stream, never 0. For a raw PCM stream this is
## data.size() / bytes per frame; the shipped wavs import as QOA (Godot 4.7
## compress/mode=2), where data.size() is the COMPRESSED byte count, so the
## sample count comes from get_length() * mix_rate — the same number the
## playback loops on. Either way loop_end must equal the stream's sample count.
func _expected_loop_end(stream: AudioStreamWAV) -> int:
	var len_s: float = stream.get_length()
	if not is_finite(len_s) or len_s <= 0.0:
		return -1
	return int(round(len_s * float(stream.mix_rate)))


# --- loop regions: full sample count, forward loop ---------------------------


func test_loop_streams_forward_over_full_sample_count(t) -> void:
	var script: Variant = _fc_script(t)
	if script == null:
		return
	var inst: Variant = script.new()
	if inst == null or not (inst is Node):
		t.assert_true(false, "fight_cues.gd must instantiate as a Node (FightCues)")
		return
	# _ready builds both players and forces their loop regions.
	(Engine.get_main_loop() as SceneTree).root.add_child(inst)
	for name in ["hum", "creak"]:
		var stream := _player_stream(t, inst, name)
		if stream == null:
			continue
		t.assert_true(stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
				"the %s loop stream must be LOOP_FORWARD (got %s) — a zero-length or non-looping region makes the cue inaudible after a second" % [name, str(stream.loop_mode)])
		var expected: int = _expected_loop_end(stream)
		t.assert_true(expected > 0,
				"the %s stream must report a real sample count (get_length %.3f s * %d Hz); data holds %d bytes (import format %s)" % [name, stream.get_length(), stream.mix_rate, stream.data.size(), str(stream.get("format"))])
		t.assert_true(stream.loop_end != 0,
				"the %s loop_end must never be 0 (a 0 loop_end is a zero-length loop)" % name)
		t.assert_true(stream.loop_end == expected,
				"the %s loop region must cover the FULL sample count: loop_end must equal the stream's sample count (%d), got %d" % [name, expected, stream.loop_end])
	inst.queue_free()


# --- levels: relative to the Sfx ambience, creak audible from 0.35 -----------


func test_audio_levels_audible_relative_to_ambience(t) -> void:
	var script: Variant = _fc_script(t)
	var cfg := _fc_cfg(t)
	if script == null or cfg.is_empty():
		return
	var amb := _amb_db(t)
	if not is_finite(amb):
		return
	# From tension 0.2 the hum must be at least ambience - 4 dB (currently
	# around -36 dB: far under the -12 dB ambience bed).
	var d_low := _audio_for(t, script, cfg, 0.2)
	if d_low.is_empty():
		return
	var hum_low := float(d_low["hum_db"])
	t.assert_true(hum_low >= amb - 4.0,
			"hum_db at tension 0.2 must be >= ambience - 4 dB (%.1f dB): got %.1f dB" % [amb - 4.0, hum_low])
	# At tension 1.0 it must rise to at least ambience + 6 dB (- 0.5 tolerance).
	var d_high := _audio_for(t, script, cfg, 1.0)
	if d_high.is_empty():
		return
	var hum_high := float(d_high["hum_db"])
	t.assert_true(hum_high >= amb + 6.0 - 0.5,
			"hum_db at tension 1.0 must rise to ambience + 6 dB (%.1f dB): got %.1f dB" % [amb + 6.0 - 0.5, hum_high])
	# The taut creak must be audible from 0.35 (currently silent until 0.5).
	var a := _section(cfg, "audio")
	var silent := float(a.get("db_silent", -80.0))
	var d_early := _audio_for(t, script, cfg, 0.35)
	if d_early.is_empty():
		return
	var creak_early := float(d_early["creak_db"])
	t.assert_true(creak_early > -30.0,
			"creak_db at tension 0.35 must be > -30 dB (audible from 0.35): got %.1f dB" % creak_early)
	t.assert_true(absf(creak_early - silent) > 0.01,
			"creak_db at tension 0.35 must not be the silent value (%.1f dB)" % silent)


# --- mapping stays smooth: monotonic, no step > 1 dB per 0.01 tension --------


func _section(cfg: Dictionary, name: String) -> Dictionary:
	var s: Variant = cfg.get(name, {})
	return s if s is Dictionary else {}


func test_mapping_monotonic_with_no_db_steps(t) -> void:
	var script: Variant = _fc_script(t)
	var cfg := _fc_cfg(t)
	if script == null or cfg.is_empty():
		return
	var prev := _audio_for(t, script, cfg, 0.0)
	if prev.is_empty():
		return
	var tension := 0.01
	while tension <= 1.2 + 1e-9:
		var d := _audio_for(t, script, cfg, tension)
		if d.is_empty():
			return
		# Hum: non-decreasing over the whole range, no step > 1 dB.
		var hum := float(d["hum_db"])
		var prev_hum := float(prev["hum_db"])
		t.assert_true(hum >= prev_hum - 1e-6,
				"hum_db must stay non-decreasing with tension (tension %.2f: %.2f < %.2f)" % [tension, hum, prev_hum])
		var hstep := absf(hum - prev_hum)
		t.assert_true(hstep <= 1.0,
				"hum_db must not step > 1 dB between tension samples 0.01 apart (tension %.2f: step %.2f dB)" % [tension, hstep])
		# Creak: monotonic + smooth INSIDE the audible range only; the silence
		# before the onset is tested by test_audio_levels_audible_relative_to_ambience.
		var muted := bool(d.get("creak_muted", float(d["creak_db"]) <= -60.0))
		var prev_muted := bool(prev.get("creak_muted", float(prev["creak_db"]) <= -60.0))
		if not muted and not prev_muted:
			var creak := float(d["creak_db"])
			var prev_creak := float(prev["creak_db"])
			t.assert_true(creak >= prev_creak - 1e-6,
					"creak_db must stay non-decreasing with tension (tension %.2f: %.2f < %.2f)" % [tension, creak, prev_creak])
			var cstep := absf(creak - prev_creak)
			t.assert_true(cstep <= 1.0,
					"creak_db must not step > 1 dB between tension samples 0.01 apart (tension %.2f: step %.2f dB)" % [tension, cstep])
		prev = d
		tension += 0.01