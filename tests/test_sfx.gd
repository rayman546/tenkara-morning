extends RefCounted
## Sfx autoload: files exist and are loadable, ambience beds loop, fishing signals trigger the right one-shots.

func _sfx() -> Node:
	return (Engine.get_main_loop() as SceneTree).root.get_node_or_null("Sfx")

func test_sound_files_load(t) -> void:
	for n in ["amb_stream", "amb_pond", "cast_whoosh", "fly_plop", "rise_splash", "fish_splash", "line_snap", "coin", "step_grass_0", "step_grass_1", "step_grass_2"]:
		var path := "res://game/assets/audio/%s.wav" % n
		t.assert_true(ResourceLoader.exists(path), "missing " + path)
		t.assert_true(load(path) is AudioStream, "not an AudioStream: " + path)

func test_ambience_loops(t) -> void:
	for n in ["amb_stream", "amb_pond"]:
		var s := load("res://game/assets/audio/%s.wav" % n) as AudioStreamWAV
		t.assert_true(s != null and s.loop_mode == AudioStreamWAV.LOOP_FORWARD, n + " does not loop")

func test_ambience_covers_every_area_scene(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null: return
	for area in ["stream2", "town", "circumference_pond", "reed_marsh", "cascade_steps", "terraced_pool"]:
		if not ResourceLoader.exists("res://game/scenes/%s.tscn" % area):
			continue
		sfx.set_ambience("")   # reset so the call below always applies
		var amb: AudioStreamPlayer = sfx.get("_amb")
		if amb != null: amb.stream = null
		sfx.set_ambience(area)
		var stream: AudioStream = amb.stream if amb != null else null
		var looping: bool = stream is AudioStreamWAV and (stream as AudioStreamWAV).loop_mode == AudioStreamWAV.LOOP_FORWARD
		t.assert_true(looping, area + " has no looping ambience bed")

func test_fishing_signals_play_sounds(t) -> void:
	var sfx := _sfx()
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null: return
	var f := (Engine.get_main_loop() as SceneTree).root.get_node("Fishing")
	sfx.played.clear()
	f.state_changed.emit("CASTING"); f.state_changed.emit("DRIFTING")
	f.rise.emit("fish_x", "lane_x"); f.hooked.emit("fish_x"); f.escaped.emit("snap")
	t.assert_eq(sfx.played, ["cast_whoosh", "fly_plop", "rise_splash", "fish_splash", "line_snap"], "fishing one-shots")
	f.state_changed.emit("IDLE")
