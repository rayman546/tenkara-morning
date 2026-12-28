extends RefCounted
# Spooking (skeleton): a gentle wariness that recovers in ~11 s and always
# shows why. Sources (run, wade, shadow) add wariness with distance falloff.
# Pure static helpers over a plain state Dictionary the caller owns and
# serializes; JSON-safe values only, no autoloads, no scene access. Tuning
# lives in data/spook.json (placeholder weights; DESIGN.md "Spooking" R7).

const _CONFIG_PATH := "res://data/spook.json"
static var _cfg: Dictionary = {}   # cached parse of data/spook.json


## Add wariness from a source at a distance to one lane. Strength falls off
## linearly to zero at the source falloff distance; a later short source never
## truncates an existing longer recovery window. No-op when nothing lands.
static func apply(state: Dictionary, lane_id: String, source: String, distance_m: float, now_s: float) -> void:
	var cfg := _load_config()
	var add := _source_add(cfg, source, distance_m)
	if lane_id == "" or add <= 0.0:
		return
	var lanes := _lanes(state)
	var entry: Dictionary = lanes.get(lane_id, {})
	var cur := _wariness(entry, now_s)
	lanes[lane_id] = {
		"value": clampf(cur + add, 0.0, 1.0),
		"updated_s": now_s,
		"recovery_s": maxf(maxf(1.0, float(entry.get("recovery_s", 1.0))), float(cfg.get("recovery_s", 11.0))),
		"source": source,
	}


## Bite multiplier 0..1 for a lane: 1.0 when calm, easing toward penalty_mul
## with wariness; wariness decays linearly over its recovery window.
static func multiplier(state: Dictionary, lane_id: String, now_s: float) -> float:
	var cfg := _load_config()
	var w := _wariness(_lanes(state).get(lane_id, {}), now_s)
	if w <= 0.0:
		return 1.0
	return maxf(float(cfg.get("penalty_mul", 0.5)), lerpf(1.0, float(cfg.get("penalty_mul", 0.5)), clampf(w, 0.0, 1.0)))


## Why the lane is spooked, or "" when it is calm. Placeholder prose.
static func reason(state: Dictionary, lane_id: String, now_s: float) -> String:
	var cfg := _load_config()
	var entry: Dictionary = _lanes(state).get(lane_id, {})
	if _wariness(entry, now_s) <= 0.0:
		return ""
	var source := str(entry.get("source", ""))
	var src: Dictionary = (cfg.get("sources", {}) as Dictionary).get(source, {})
	var label := str(src.get("label", source)) if source != "" else "Something spooked them"
	return "%s — the fish are wary." % label


## Wariness contribution of one source at one distance (linear falloff).
static func _source_add(cfg: Dictionary, source: String, distance_m: float) -> float:
	var src: Dictionary = (cfg.get("sources", {}) as Dictionary).get(source, {})
	if src.is_empty():
		return 0.0
	var falloff := maxf(0.001, float(src.get("falloff_m", 1.0)))
	var falloff_frac := clampf(1.0 - maxf(0.0, distance_m) / falloff, 0.0, 1.0)
	return float(src.get("strength", 0.0)) * falloff_frac


## Live wariness of a lane entry after linear decay since updated_s.
static func _wariness(entry: Dictionary, now_s: float) -> float:
	if entry.is_empty():
		return 0.0
	var dt := maxf(0.0, now_s - float(entry.get("updated_s", now_s)))
	var rate := 1.0 / maxf(1.0, float(entry.get("recovery_s", 11.0)))
	return maxf(0.0, float(entry.get("value", 0.0)) - dt * rate)


## The per-lane wariness dict inside state, created on first use.
static func _lanes(state: Dictionary) -> Dictionary:
	if not state.has("spook") or typeof(state["spook"]) != TYPE_DICTIONARY:
		state["spook"] = {}
	return state["spook"] as Dictionary


## data/spook.json, parsed once.
static func _load_config() -> Dictionary:
	if _cfg.is_empty():
		var parsed: Dictionary = load("res://game/scripts/data_loader.gd").load_json(_CONFIG_PATH) as Dictionary
		if typeof(parsed) == TYPE_DICTIONARY:
			_cfg = parsed
	return _cfg
