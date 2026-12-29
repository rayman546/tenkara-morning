extends RefCounted
# Audio buses (music/ambience/effects/voice): Music, Ambience, Sfx and Voice buses
# exist at runtime (created via AudioServer, no project.godot edit), every existing
# player is routed to one of them, each bus has a pause-menu slider, and the four
# volumes persist next to the master volume in GameSettings. GameSettings.path points
# at a temp file and is restored afterwards, like test_volume_setting.gd.

const TMP_PATH := "user://settings_test_audio_buses.json"
const MENU_PATH := "res://game/ui/pause_menu.tscn"
const BUS_KEYS: Array[String] = ["music", "ambience", "sfx", "voice"]


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _fresh() -> void:
	GameSettings.path = TMP_PATH
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))


func _cleanup(prev: String) -> void:
	GameSettings.path = prev
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))


func test_runtime_buses_exist(t) -> void:
	GameSettings.ensure_buses()
	for key: String in BUS_KEYS:
		var idx := AudioServer.get_bus_index(GameSettings.BUS_NAMES[key])
		t.assert_true(idx >= 0, "bus %s must exist at runtime" % GameSettings.BUS_NAMES[key])
	t.assert_true(AudioServer.get_bus_index("Master") >= 0, "Master bus still exists")


func test_sfx_players_routed(t) -> void:
	var sfx: Node = _root().get_node_or_null("Sfx")
	t.assert_true(sfx != null, "Sfx autoload missing")
	if sfx == null:
		return
	var amb: Node = sfx.get("_amb") as AudioStreamPlayer
	t.assert_true(amb != null and amb.bus == "Ambience", "ambience player must be on the Ambience bus")
	var pool: Array = sfx.get("_pool")
	var on_sfx := 0
	for p: Variant in pool:
		if p is AudioStreamPlayer and (p as AudioStreamPlayer).bus == "Sfx":
			on_sfx += 1
	t.assert_eq(on_sfx, pool.size(), "every pool player must be on the Sfx bus")


func test_new_players_routed_by_tree_hook(t) -> void:
	# A player that enters the tree still on Master is routed to Sfx; players under
	# an AskPanel (NPC voice playback) go to the Voice bus.
	var host := Node.new()
	host.name = "BusRouteTestHost"
	_root().add_child(host)
	var plain := AudioStreamPlayer.new()
	host.add_child(plain)
	t.assert_eq(plain.bus, "Sfx", "a plain new player routes to the Sfx bus")
	var voice_host := Node.new()
	voice_host.name = "AskPanel"
	_root().add_child(voice_host)
	var voiced := AudioStreamPlayer.new()
	voice_host.add_child(voiced)
	t.assert_eq(voiced.bus, "Voice", "a player under AskPanel routes to the Voice bus")
	host.queue_free()
	voice_host.queue_free()


func test_bus_volume_persists_and_applies(t) -> void:
	var prev := GameSettings.path
	_fresh()
	t.assert_eq(GameSettings.bus_volume("music"), 10, "bus_volume defaults to 10 on a missing file")
	GameSettings.set_bus_volume("voice", 0)
	t.assert_true(AudioServer.is_bus_mute(AudioServer.get_bus_index("Voice")),
			"bus volume 0 mutes the bus")
	t.assert_eq(GameSettings.load_settings().get("voice"), 0, "bus volume 0 persists")
	GameSettings.set_bus_volume("music", 5)
	t.assert_near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music")),
			linear_to_db(0.5), 0.001, "bus volume 5 is linear_to_db(0.5)")
	# Setting another key must not wipe the bus keys, and vice versa.
	GameSettings.set_volume(7)
	var d := GameSettings.load_settings()
	t.assert_eq(d.get("music"), 5, "set_volume keeps the music bus key")
	t.assert_eq(d.get("voice"), 0, "set_volume keeps the voice bus key")
	t.assert_eq(d.get("volume"), 7, "set_volume still saves the master volume")
	GameSettings.set_bus_volume("sfx", -3)
	t.assert_eq(GameSettings.bus_volume("sfx"), 0, "bus volume clamps below 0")
	GameSettings.set_bus_volume("sfx", 10)
	t.assert_true(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Sfx")),
			"bus volume 10 unmutes the bus")
	_cleanup(prev)


func test_pause_menu_has_one_slider_per_bus(t) -> void:
	var prev := GameSettings.path
	_fresh()
	var scene := load(MENU_PATH) as PackedScene
	t.assert_true(scene != null, "pause_menu.tscn must load")
	if scene == null:
		_cleanup(prev)
		return
	var menu: Node = scene.instantiate()
	_root().add_child(menu)
	menu.call("open")
	for key: String in BUS_KEYS:
		var bus_name: String = GameSettings.BUS_NAMES[key]
		var slider := menu.find_child(bus_name + "Slider", true, false) as HSlider
		t.assert_true(slider != null, "%s slider must exist" % bus_name)
		if slider == null:
			continue
		t.assert_true(slider.get_parent() is HBoxContainer, "%s slider sits in a row" % bus_name)
		t.assert_eq(slider.max_value, 10.0, "%s slider max is 10" % bus_name)
		t.assert_eq(slider.value, float(GameSettings.bus_volume(key)),
				"%s slider shows the saved volume" % bus_name)
		slider.value = 3.0
		t.assert_eq(GameSettings.bus_volume(key), 3,
				"moving the %s slider saves bus volume 3" % bus_name)
		GameSettings.set_bus_volume(key, 10)
	menu.call("close")
	_root().remove_child(menu)
	menu.free()
	_cleanup(prev)