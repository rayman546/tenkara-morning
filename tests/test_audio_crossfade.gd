extends RefCounted
## Ambience crossfade (game/scripts/audio/sfx.gd): switching area beds crossfades
## over ~1 s, a bed both areas share keeps running without a restart, and quick
## travels never leave two copies of an old bed playing. Runs against the live
## Sfx autoload like test_sfx.gd; every test resets the bed with set_ambience("")
## so frames between tests never inherit a fading bed.

const AMB_CROSSFADE_EXPECTED_S := 1.0


func _sfx() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sfx")


## The two ambience voices (main + crossfade partner), never null.
func _amb_players(sfx: Node) -> Array:
	return [sfx.get("_amb"), sfx.get("_amb_x")]


## Voices that currently carry a bed stream (live or mid-fade).
func _stream_holders(sfx: Node) -> Array:
	var out: Array = []
	for p: Variant in _amb_players(sfx):
		if p != null and (p as AudioStreamPlayer).stream != null:
			out.append(p)
	return out


func _reset(sfx: Node) -> void:
	sfx.call("set_ambience", "")


func test_crossfade_duration_is_about_one_second(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null:
		return
	var consts: Dictionary = (sfx.get_script() as Script).get_script_constant_map()
	t.assert_true(consts.has("AMB_CROSSFADE_S"), "Sfx must define AMB_CROSSFADE_S")
	if not consts.has("AMB_CROSSFADE_S"):
		return
	var dur := float(consts["AMB_CROSSFADE_S"])
	t.assert_true(dur >= 0.8 and dur <= 1.5, "crossfade is about 1 s (got %.2f)" % dur)


func test_shared_bed_keeps_running_without_restart(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null:
		return
	_reset(sfx)
	# stream2 and cascade_steps share the amb_stream bed: the second call must
	# not stop/restart the running bed or open a crossfade.
	sfx.call("set_ambience", "stream2")
	var amb: AudioStreamPlayer = sfx.get("_amb")
	var bed_before: AudioStream = amb.stream
	t.assert_true(bed_before != null, "first bed is playing")
	sfx.call("set_ambience", "cascade_steps")
	t.assert_eq(sfx.get("_amb_name"), "amb_stream", "shared bed name unchanged")
	t.assert_eq(sfx.get("_amb_dying"), null, "shared bed starts no crossfade")
	t.assert_eq(sfx.get("_amb_fade"), null, "shared bed starts no fade tween")
	t.assert_eq((sfx.get("_amb_x") as AudioStreamPlayer).stream, null, "shared bed keeps the second voice silent")
	t.assert_eq(amb.stream, bed_before, "shared bed is not restarted")
	_reset(sfx)


func test_bed_change_crossfades_over_one_second(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null:
		return
	_reset(sfx)
	sfx.call("set_ambience", "stream2")   # amb_stream live on the main voice
	sfx.call("set_ambience", "pond")      # amb_pond: different bed -> crossfade
	t.assert_eq(sfx.get("_amb_name"), "amb_pond", "new bed becomes the current bed")
	var dying: AudioStreamPlayer = sfx.get("_amb_dying")
	t.assert_true(dying != null, "old bed is fading out, not cut")
	if dying != null:
		t.assert_eq(dying.stream, load("res://game/assets/audio/amb_stream.wav"),
				"fading voice still carries the old bed")
	var fresh: AudioStreamPlayer = sfx.get("_amb_x") as AudioStreamPlayer
	t.assert_true(fresh.stream != null, "new bed starts on the second voice")
	t.assert_eq(sfx.get("_amb_fade") != null, true, "a crossfade tween runs")
	_reset(sfx)
	t.assert_eq(_stream_holders(sfx).size(), 0, "silence stops every ambience voice")


func test_bed_change_during_fade_aborts_only_the_dying_voice(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null:
		return
	_reset(sfx)
	sfx.call("set_ambience", "stream2")
	sfx.call("set_ambience", "pond")       # crossfade 1: stream -> pond
	var dying1: AudioStreamPlayer = sfx.get("_amb_dying")
	var live1: AudioStreamPlayer = sfx.get("_amb_live")
	t.assert_true(dying1 != null and live1 != null, "first change opens a crossfade")
	t.assert_eq(live1, sfx.get("_amb_x"), "the new bed fades in on the second voice")
	sfx.call("set_ambience", "cascade_steps")  # second change mid-fade: abort dying only
	t.assert_true(dying1 != null and is_instance_valid(dying1), "aborted voice still valid to inspect")
	t.assert_eq(live1.stream, load("res://game/assets/audio/amb_pond.wav"),
			"the live bed keeps running through the abort (no hard cut)")
	var dying2: AudioStreamPlayer = sfx.get("_amb_dying")
	t.assert_true(dying2 != null and dying2 != dying1, "a fresh single dying voice replaces the aborted one")
	t.assert_eq(dying2, live1, "the aborted crossfade's live voice is now the dying one")
	t.assert_eq(dying1.stream, load("res://game/assets/audio/amb_stream.wav"),
			"the aborted voice is recycled as the live voice for the new bed")
	t.assert_true(sfx.get("_amb_fade") != null, "the new bed change crossfades from the live bed")
	t.assert_eq(_stream_holders(sfx).size(), 2, "one live + one dying voice during the new crossfade")
	_reset(sfx)


func test_quick_travels_never_leave_two_copies(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null:
		return
	_reset(sfx)
	for area in ["stream2", "pond", "stream2", "town", "cascade_steps"]:
		sfx.call("set_ambience", area)
	t.assert_eq(sfx.get("_amb_name"), "amb_stream", "final bed is the last area's")
	var holders := _stream_holders(sfx)
	t.assert_true(holders.size() <= 2, "never more than two ambience voices carry a bed")
	var dying: AudioStreamPlayer = sfx.get("_amb_dying")
	t.assert_true(dying != null, "the last switch left a crossfade fading")
	if dying != null:
		t.assert_true(holders.has(dying), "the only extra voice is the one dying")
		var live: AudioStreamPlayer = sfx.get("_amb_live")
		t.assert_true(live != null and live != dying and live.stream != null, "exactly one live voice besides the dying one")
		t.assert_true(live.stream != dying.stream, "the two voices carry different beds — no duplicate")
	_reset(sfx)
	t.assert_eq(_stream_holders(sfx).size(), 0, "silence stops every ambience voice")


func test_crossfade_completion_leaves_one_bed(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null:
		return
	_reset(sfx)
	sfx.call("set_ambience", "stream2")
	sfx.call("set_ambience", "pond")       # crossfade running: stream out, pond in
	var dying: AudioStreamPlayer = sfx.get("_amb_dying")
	var live: AudioStreamPlayer = sfx.get("_amb_live")
	t.assert_true(dying != null and live != null, "crossfade is running")
	var tw: Tween = sfx.get("_amb_fade")
	t.assert_true(tw != null and tw.is_running(), "the crossfade tween runs")
	# Drive the ~1 s fade to completion by hand (runner tests are synchronous).
	var guard := 0
	while tw != null and tw.is_running() and guard < 100:
		tw.custom_step(0.25)
		guard += 1
	t.assert_true(not tw.is_running(), "the fade tween finished within its duration")
	t.assert_eq(sfx.get("_amb_dying"), null, "the outgoing voice is released")
	t.assert_eq(dying.stream, null, "the outgoing voice is stopped and cleared")
	t.assert_eq(_stream_holders(sfx).size(), 1, "only the live bed remains after completion")
	t.assert_eq(live.stream, load("res://game/assets/audio/amb_pond.wav"), "the live bed keeps its stream")
	t.assert_eq(sfx.get("_amb_fade"), null, "the finished tween is dropped")
	_reset(sfx)