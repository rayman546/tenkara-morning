class_name GameSettings
extends RefCounted
# Player settings persisted to a JSON file. Static only — no autoload. `path` is a static var so
# tests can point it at a temp file. `load_settings()` tolerates missing or broken JSON by returning
# the defaults. Volumes are ints 0..10: the master volume plus one per audio bus (music, ambience,
# sfx, voice); 0 mutes, otherwise linear_to_db(v/10.0). The Music/Ambience/Sfx/Voice buses are
# created at runtime by ensure_buses() (AudioServer only — no project.godot edit); every writer
# merges its key into the saved dict so no other key is ever wiped.

const DEFAULT_VOLUME := 10
const MASTER_BUS := "Master"
## Settings key -> runtime bus name, in the order the pause menu lists them.
const BUS_NAMES := {"music": "Music", "ambience": "Ambience", "sfx": "Sfx", "voice": "Voice"}
## Iteration order (dictionaries are unordered): UI rows and startup apply.
const BUS_KEYS_ORDER: Array[String] = ["music", "ambience", "sfx", "voice"]

static var path: String = "user://settings.json"


static func _defaults() -> Dictionary:
	var out := {"volume": DEFAULT_VOLUME}
	for key: String in BUS_KEYS_ORDER:
		out[key] = DEFAULT_VOLUME
	return out


static func load_settings() -> Dictionary:
	var out := _defaults()
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary:
		for key: String in out:
			if (parsed as Dictionary).has(key):
				out[key] = (parsed as Dictionary)[key]
	return out


static func save_settings(d: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()


## Merges `d` into the saved dict (defaults for anything missing) and saves.
static func _save_merged(d: Dictionary) -> void:
	var merged := load_settings()
	for key: String in d:
		merged[key] = d[key]
	save_settings(merged)


static func volume() -> int:
	var v: Variant = load_settings().get("volume")
	return int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else DEFAULT_VOLUME


static func bus_volume(key: String) -> int:
	var v: Variant = load_settings().get(key)
	return int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else DEFAULT_VOLUME


static func set_volume(v: int) -> void:
	var clamped: int = clampi(v, 0, 10)
	_save_merged({"volume": clamped})
	apply_volume(clamped)


## Clamps, saves and applies one bus volume (music/ambience/sfx/voice).
static func set_bus_volume(key: String, v: int) -> void:
	if not BUS_NAMES.has(key):
		return
	var clamped: int = clampi(v, 0, 10)
	ensure_buses()
	_save_merged({key: clamped})
	apply_bus_volume(key, clamped)


static func apply_volume(v: int) -> void:
	var bus_idx := AudioServer.get_bus_index(MASTER_BUS)
	if bus_idx < 0:
		return
	AudioServer.set_bus_mute(bus_idx, v == 0)
	if v > 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(float(v) / 10.0))


## Mutes the bus at 0, otherwise linear_to_db(v/10.0) — same mapping as Master.
static func apply_bus_volume(key: String, v: int) -> void:
	if not BUS_NAMES.has(key):
		return
	var bus_idx := AudioServer.get_bus_index(BUS_NAMES[key])
	if bus_idx < 0:
		return
	AudioServer.set_bus_mute(bus_idx, v == 0)
	if v > 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(float(v) / 10.0))


## Creates any missing Music/Ambience/Sfx/Voice bus (idempotent) and applies the
## saved volumes, so a fresh settings file leaves every bus at the default.
static func ensure_buses() -> void:
	for key: String in BUS_KEYS_ORDER:
		if AudioServer.get_bus_index(BUS_NAMES[key]) >= 0:
			continue
		AudioServer.add_bus()
		var bus_idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(bus_idx, BUS_NAMES[key])
		AudioServer.set_bus_send(bus_idx, MASTER_BUS)
	var saved := load_settings()
	for key: String in BUS_KEYS_ORDER:
		var v: Variant = saved.get(key)
		apply_bus_volume(key, int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else DEFAULT_VOLUME)