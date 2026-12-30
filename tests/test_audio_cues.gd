extends RefCounted
## Audio cues: bite / strike / line-strain one-shots must never be dropped while other
## effects are playing (reserved cue players; the oldest cue voice is stolen if needed).
## Footsteps vary sample AND pitch so walks never sound mechanical, and use the water
## variant while wading.

func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

func _sfx() -> Node:
	return _tree().root.get_node_or_null("Sfx")

## Minimal stand-in for Angler: Sfx only reads "is_wading".
class FakeAngler extends Node:
	var is_wading: bool = false

func _players(sfx: Node, key: String) -> Array:
	var v: Variant = sfx.get(key)
	return v if v is Array else []

func _fill(players: Array, stream: AudioStream) -> void:
	for p in players:
		var pl := p as AudioStreamPlayer
		pl.stream = stream
		pl.play()

func _stop_all(sfx: Node) -> void:
	for key in ["_pool", "_cue_pool"]:
		for p in _players(sfx, key):
			(p as AudioStreamPlayer).stop()

## Stops ONLY the reserved cue voices (the normal pool must stay untouched/saturated).
func _stop_cues(sfx: Node) -> void:
	for p in _players(sfx, "_cue_pool"):
		(p as AudioStreamPlayer).stop()

## True when one of the cue players is playing exactly this wav (so an earlier cue
## cannot mask a dropped one).
func _cue_playing_with(players: Array, wav: String) -> bool:
	var want := "res://game/assets/audio/%s.wav" % wav
	for p in players:
		var pl := p as AudioStreamPlayer
		if pl.playing and pl.stream != null and pl.stream.resource_path == want:
			return true
	return false

func test_cue_players_are_reserved_and_separate(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null: return
	var cue := _players(sfx, "_cue_pool")
	var normal := _players(sfx, "_pool")
	t.assert_true(cue.size() >= 1, "Sfx must reserve at least one cue player (_cue_pool)")
	t.assert_true(normal.size() >= 1, "Sfx must keep normal effect players (_pool)")
	for c in cue:
		t.assert_true(not normal.has(c), "cue player must not be shared with the normal pool")

## True when exactly `count` cue players play this wav (0 when none does).
func _cue_count_with(players: Array, wav: String) -> int:
	var want := "res://game/assets/audio/%s.wav" % wav
	var n := 0
	for p in players:
		var pl := p as AudioStreamPlayer
		if pl.playing and pl.stream != null and pl.stream.resource_path == want:
			n += 1
	return n

func test_bite_strike_strain_never_dropped_when_pool_full(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null: return
	var cue := _players(sfx, "_cue_pool")
	var normal := _players(sfx, "_pool")
	t.assert_true(cue.size() >= 3, "Sfx must reserve one cue player per important cue (3): bite / strike / line-strain")
	if cue.size() < 3 or normal.is_empty(): return
	# Saturate every normal voice with long ambience-like one-shots...
	_fill(normal, load("res://game/assets/audio/amb_pond.wav"))
	var f := _tree().root.get_node("Fishing")
	sfx.played.clear()
	# ...then bite, strike and line-strain must still be audible on the reserved players.
	# Stop only the CUE voices once (the normal pool is never touched) so an earlier
	# leftover cue cannot mask a dropped one; the normal pool stays saturated.
	_stop_cues(sfx)
	f.rise.emit("fish_x", "lane_x")            # bite
	f.hooked.emit("fish_x")                    # strike
	f.surge_started.emit("fish_x")             # line strain — all in one tick
	t.assert_true(_cue_playing_with(cue, "rise_splash"), "bite cue (rise) dropped while the normal pool is full")
	t.assert_eq(_cue_count_with(cue, "fish_splash"), 2, "strike and line-strain cues must each keep a reserved voice")
	for n in ["rise_splash", "fish_splash"]:
		t.assert_true(sfx.played.has(n), "cue %s was not registered in played" % n)
	for p in normal:
		t.assert_true((p as AudioStreamPlayer).playing, "the normal pool must stay saturated (cue setup dropped a normal voice)")
	_stop_all(sfx)

func test_more_cues_than_cue_players_steals_oldest(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null: return
	var cue := _players(sfx, "_cue_pool")
	t.assert_true(cue.size() >= 3, "Sfx must reserve one cue player per important cue (3) so stealing is observable")
	if cue.size() < 3: return
	var a: AudioStream = load("res://game/assets/audio/fish_splash.wav")
	var b: AudioStream = load("res://game/assets/audio/rise_splash.wav")
	var c: AudioStream = load("res://game/assets/audio/cast_whoosh.wav")
	var snap: AudioStream = load("res://game/assets/audio/line_snap.wav")
	var p0 := cue[0] as AudioStreamPlayer
	var p1 := cue[1] as AudioStreamPlayer
	var p2 := cue[2] as AudioStreamPlayer
	# All cue voices busy with DIFFERENT streams; order starts by a monotonic sequence
	# number (never wall-clock ms: two cues in the same tick must not tie), with p1 oldest.
	p0.stream = a; p0.play()
	p1.stream = b; p1.play()
	p2.stream = c; p2.play()
	var seqs := sfx.get("_cue_start_seq") as Dictionary
	t.assert_true(seqs != null, "Sfx must track cue start order in _cue_start_seq")
	if seqs == null: return
	seqs[p0] = 10
	seqs[p1] = 5
	seqs[p2] = 20
	# A cue beyond the reserved voices must never be dropped: it steals the oldest voice.
	sfx.play_cue("line_snap", -2.0)
	t.assert_true(p1.playing and p1.stream == snap,
			"the newest cue must replace the oldest cue voice (stream %s)" % (p1.stream.resource_path if p1.stream != null else "null"))
	t.assert_true(p0.playing and p0.stream == a, "cue voice 0 must keep playing its cue")
	t.assert_true(p2.playing and p2.stream == c, "cue voice 2 must keep playing its cue")
	t.assert_true(sfx.played.has("line_snap"), "stolen cue must be registered in played")
	_stop_all(sfx)

func test_footsteps_vary_sample_and_pitch(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null: return
	t.assert_true(sfx.has_method("play_footstep"), "Sfx must expose play_footstep(angler) for footsteps")
	if not sfx.has_method("play_footstep"): return
	seed(7)
	var angler := FakeAngler.new()
	var samples := {}
	var pitches := {}
	for i in 12:
		sfx.call("play_footstep", angler)
		samples[str(sfx.get("last_step_name"))] = true
		pitches[float(sfx.get("last_step_pitch"))] = true
	t.assert_true(samples.size() >= 2, "footstep sample must vary (got %d distinct: %s)" % [samples.size(), str(samples.keys())])
	t.assert_true(pitches.size() >= 2, "footstep pitch must vary (got %d distinct)" % pitches.size())
	_stop_all(sfx)
	angler.free()

func test_wading_uses_water_variant(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null: return
	t.assert_true(sfx.has_method("play_footstep"), "Sfx must expose play_footstep(angler)")
	if not sfx.has_method("play_footstep"): return
	var angler := FakeAngler.new()
	angler.is_wading = true
	sfx.call("play_footstep", angler)
	t.assert_eq(str(sfx.get("last_step_name")), "step_water", "wading angler must use the water step variant")
	angler.is_wading = false
	sfx.call("play_footstep", angler)
	t.assert_true(str(sfx.get("last_step_name")).begins_with("step_grass_"),
			"land angler must use a grass step variant, got %s" % str(sfx.get("last_step_name")))
	_stop_all(sfx)
	angler.free()