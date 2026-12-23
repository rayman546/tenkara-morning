extends RefCounted
# GameSettings: saved master volume. Settings live at a user:// JSON file; the path is a static var
# so tests point it at a temp file. Missing/broken JSON yields volume 10. set_volume() clamps 0..10,
# saves, and applies to the Master bus (mute at 0, otherwise linear_to_db(v/10.0)). Bus and path are
# restored afterwards.

const TMP_PATH := "user://settings_test_volume_core.json"


func _backup() -> Dictionary:
	var bus_idx := AudioServer.get_bus_index("Master")
	var snap := {"path": GameSettings.path, "bus_idx": bus_idx}
	if bus_idx >= 0:
		snap["mute"] = AudioServer.is_bus_mute(bus_idx)
		snap["db"] = AudioServer.get_bus_volume_db(bus_idx)
	return snap


func _restore(snap: Dictionary) -> void:
	GameSettings.path = snap["path"]
	var bus_idx: int = snap["bus_idx"]
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, snap["mute"])
		AudioServer.set_bus_volume_db(bus_idx, snap["db"])
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))


func _fresh() -> void:
	GameSettings.path = TMP_PATH
	if FileAccess.file_exists(TMP_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(TMP_PATH))


func test_volume_default_when_missing(t) -> void:
	var snap := _backup()
	_fresh()
	var d := GameSettings.load_settings()
	t.assert_eq(d.get("volume"), 10, "missing file gives volume 10")
	t.assert_eq(GameSettings.volume(), 10, "volume() defaults to 10")
	_restore(snap)


func test_broken_json_gives_default(t) -> void:
	var snap := _backup()
	_fresh()
	var f := FileAccess.open(TMP_PATH, FileAccess.WRITE)
	f.store_string("{not json")
	f.close()
	var d := GameSettings.load_settings()
	t.assert_eq(d.get("volume"), 10, "broken json gives volume 10")
	_restore(snap)


func test_set_volume_clamps(t) -> void:
	var snap := _backup()
	_fresh()
	GameSettings.set_volume(-5)
	t.assert_eq(GameSettings.volume(), 0, "below 0 clamps to 0")
	GameSettings.set_volume(99)
	t.assert_eq(GameSettings.volume(), 10, "above 10 clamps to 10")
	GameSettings.set_volume(4)
	t.assert_eq(GameSettings.volume(), 4, "in range keeps value")
	_restore(snap)


func test_zero_mutes_master_bus(t) -> void:
	var snap := _backup()
	_fresh()
	var bus_idx: int = AudioServer.get_bus_index("Master")
	t.assert_true(bus_idx >= 0, "Master bus exists")
	GameSettings.apply_volume(0)
	t.assert_true(AudioServer.is_bus_mute(bus_idx), "apply_volume(0) mutes Master")
	GameSettings.apply_volume(5)
	t.assert_true(not AudioServer.is_bus_mute(bus_idx), "apply_volume(5) unmutes Master")
	_restore(snap)


func test_ten_is_zero_db(t) -> void:
	var snap := _backup()
	_fresh()
	GameSettings.apply_volume(10)
	t.assert_near(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Master")), 0.0, 0.001,
			"apply_volume(10) is 0 dB")
	_restore(snap)


func test_save_reload_round_trip(t) -> void:
	var snap := _backup()
	_fresh()
	GameSettings.set_volume(7)
	var reloaded := GameSettings.load_settings()
	t.assert_eq(reloaded.get("volume"), 7, "round trip keeps volume")
	_restore(snap)
