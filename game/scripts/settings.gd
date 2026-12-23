class_name GameSettings
extends RefCounted
# Player settings persisted to a JSON file. Static only — no autoload. `path` is a static var so
# tests can point it at a temp file. `load_settings()` tolerates missing or broken JSON by returning
# the default volume. `set_volume()` clamps 0..10, saves, and applies. `apply_volume()` maps 0 to a
# muted Master bus and v/10.0 otherwise, via linear_to_db().

const DEFAULT_VOLUME := 10
const MASTER_BUS := "Master"

static var path: String = "user://settings.json"


static func load_settings() -> Dictionary:
	var out := {"volume": DEFAULT_VOLUME}
	if not FileAccess.file_exists(path):
		return out
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var text := f.get_as_text()
	f.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed is Dictionary and (parsed as Dictionary).has("volume"):
		out["volume"] = (parsed as Dictionary)["volume"]
	return out


static func save_settings(d: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify(d))
	f.close()


static func volume() -> int:
	var v: Variant = load_settings().get("volume")
	return int(v) if typeof(v) in [TYPE_INT, TYPE_FLOAT] else DEFAULT_VOLUME


static func set_volume(v: int) -> void:
	var clamped: int = clampi(v, 0, 10)
	save_settings({"volume": clamped})
	apply_volume(clamped)


static func apply_volume(v: int) -> void:
	var bus_idx := AudioServer.get_bus_index(MASTER_BUS)
	if bus_idx < 0:
		return
	AudioServer.set_bus_mute(bus_idx, v == 0)
	if v > 0:
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(float(v) / 10.0))
