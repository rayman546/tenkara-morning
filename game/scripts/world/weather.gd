extends Node
# Weather core backbone (docs/design/2026-12-16-weather-core.md): deterministic
# day plans from per-season tables with a persistence bias, snow cover that
# builds while it snows and melts with a half-life, and a save/restore dict.
# Logic only: no visuals, no HUD (look work is a separate item).
#
# Determinism: every draw is a fresh RandomNumberGenerator seeded by a hash of
# (world seed, season id, day, segment, salt), so the same save replays the same
# weather and call order never matters. Per-day plans are memoised.
#
# Persistence: every segment keeps the previous segment's weather with
# probability stay_prob — dawn continues the previous day's evening (day 1
# starts fresh), day/evening continue the previous segment. On a change the
# segment redraws from the season table EXCLUDING the previous weather
# (renormalised), so the measured stay rate equals stay_prob. Known tension:
# excluding the previous weather moves the long-run frequencies OFF the table
# weights (the chain's stationary distribution is not the table), worst when
# one weather dominates the table (summer clear ~57 %) — flagged to the
# orchestrator as a spec/test conflict, not solved here.
#
# Snow cover: builds at snow_build_per_hour while it snows, melts with a
# half-life of snow_melt_half_life_days game days otherwise (DESIGN: melts over
# 1-2 days), clamped 0..1, advanced in game time (Clock) — including slept
# hours, which step segment by segment through the day plans.

signal weather_changed(old_id: String, new_id: String)

const DATA_PATH := "res://data/weather.json"
const FALLBACK_SEASON := "spring"
## Fallback table if data/weather.json is missing (never expected; keeps the
## autoload from crashing a headless run).
const FALLBACK_WEIGHTS: Dictionary = {"clear": 4.0, "overcast": 3.0, "rain": 3.0, "fog": 1.0}
## Segment names of a day (dawn 5-11, day 11-17, evening 17-5).
const SEGMENT_NAMES: Array[String] = ["dawn", "day", "evening"]

## Ground snow 0..1 (snow cover builds while it snows, melts otherwise).
var snow_cover: float = 0.0
## Segment-transition blend 0..1 for future visuals; eases over blend_minutes
## game minutes after a weather change (1.0 when no transition is in flight).
var blend: float = 1.0

var _world_seed: int = 0
var _override_id: String = ""
var _data: Dictionary = {}
## Memoised per-day plans: day -> Array[String] (3 segments), for the current
## (world seed, season) only; cleared by set_seed or a season change.
var _plan_cache: Dictionary = {}
var _cache_season: String = ""
var _cache_day: int = 0
var _last_id: String = ""
var _last_hour: float = -1.0
var _last_day: int = -1


func _ready() -> void:
	_data = DataLoader.load_dict(DATA_PATH)
	var clk := _clock()
	if clk != null:
		_last_hour = float(clk.hour)
		_last_day = int(clk.day)
		_last_id = current_id()


func _process(_delta: float) -> void:
	var clk := _clock()
	if clk == null:
		return
	var hour := float(clk.hour)
	var day := int(clk.day)
	var game_hours := 0.0
	if _last_hour >= 0.0:
		game_hours = hour - _last_hour
		if game_hours < 0.0:
			game_hours += 24.0
	if game_hours > 0.0 and _last_day >= 0:
		# Sleep jumps cross whole segments: step snow through the day plans
		# hour-segment by hour-segment instead of one flat step at the final
		# weather, so slept build/melt integrates over the weather it spanned.
		_integrate_snow(_last_hour, _last_day, game_hours)
		blend = minf(1.0, blend + game_hours * 60.0 / _blend_minutes())
	_last_hour = hour
	_last_day = day
	var current := current_id()
	if _last_id != "" and current != _last_id:
		weather_changed.emit(_last_id, current)
		blend = 0.0
	_last_id = current


# ---------------------------------------------------------------- seed / data

## Fixed world seed (Game supplies the save's world seed). Clears the plan
## cache so every day re-plans from the new seed, and resyncs the change/blend
## trackers so a seed swap never looks like a weather transition.
func set_seed(seed_val: int) -> void:
	_world_seed = seed_val
	_plan_cache.clear()
	_cache_day = 0
	_last_id = current_id()
	_last_hour = -1.0


func _weights_for_season(season_id: String) -> Dictionary:
	var tables: Dictionary = _data.get("season_weights", {})
	var weights: Variant = tables.get(season_id, null)
	if typeof(weights) != TYPE_DICTIONARY:
		return FALLBACK_WEIGHTS
	return weights as Dictionary


func _stay_prob() -> float:
	return clampf(float(_data.get("stay_prob", 0.6)), 0.0, 1.0)


func _blend_minutes() -> float:
	return maxf(0.1, float(_data.get("blend_minutes", 20.0)))


func _snow_build_per_hour() -> float:
	return float(_data.get("snow_build_per_hour", 0.08))


func _snow_melt_half_life_hours() -> float:
	return float(_data.get("snow_melt_half_life_days", 0.75)) * 24.0


# ------------------------------------------------------------------ forecast

## Deterministic 3-segment plan for one game day: dawn / day / evening.
func forecast(day: int) -> Array[String]:
	var season := _season_id()
	if _cache_season != season:
		_plan_cache.clear()
		_cache_day = 0
		_cache_season = season
	if day < 1:
		return ["clear", "clear", "clear"]
	while _cache_day < day:
		_cache_day += 1
		_plan_cache[_cache_day] = _plan_day(_cache_day, season)
	var out: Array[String] = []
	for raw in _plan_cache[day] as Array:
		out.append(str(raw))
	return out


func _plan_day(day: int, season: String) -> Array[String]:
	var weights := _weights_for_season(season)
	var segs: Array[String] = []
	# Persistence crosses the day boundary too: dawn continues the previous
	# day's evening (day 1 starts fresh with an empty previous).
	var prev := ""
	if day > 1:
		prev = str((_plan_cache[day - 1] as Array)[2])
	for seg in 3:
		var drawn := _draw_segment(season, day, seg, prev, weights)
		segs.append(drawn)
		prev = drawn
	return segs


# One segment: keeps the previous segment's weather with probability stay_prob,
# otherwise redraws from the season table excluding the previous weather
# (renormalised), so the measured stay rate equals stay_prob. prev == ""
# draws fresh from the full table. NOTE: exclusion biases the long-run
# frequencies away from the table weights (stationary distribution != table);
# see the header — open spec/test conflict, do not "fix" by special-casing.
func _draw_segment(season: String, day: int, seg: int, prev: String, weights: Dictionary) -> String:
	if prev != "" and _draw_float(season, day, seg, 0) < _stay_prob():
		return prev
	var roll := _draw_float(season, day, seg, 1)
	if prev == "":
		return _weighted_pick(weights, roll)
	return _weighted_pick(weights, roll, prev)


func _weighted_pick(weights: Dictionary, roll: float, exclude: String = "") -> String:
	var ids: Array[String] = []
	var ws: Array[float] = []
	var total := 0.0
	for key in weights.keys():
		if str(key) == exclude:
			continue
		var weight := float(weights[key])
		if weight <= 0.0:
			continue
		ids.append(str(key))
		ws.append(weight)
		total += weight
	if ids.is_empty() or total <= 0.0:
		return "clear"
	var x := roll * total
	var acc := 0.0
	for i in ids.size():
		acc += ws[i]
		if x <= acc:
			return ids[i]
	return ids[ids.size() - 1]


func _draw_float(season: String, day: int, seg: int, salt: int) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash("%d|%s|%d|%d|%d" % [_world_seed, season, day, seg, salt])
	return rng.randf()


# ------------------------------------------------------------ current weather

## Weather id for the current Clock day/hour (dawn 5-11, day 11-17, evening
## 17-5); hours 0-5 belong to the PREVIOUS day's evening segment. The debug
## override wins when set.
func current_id() -> String:
	if _override_id != "":
		return _override_id
	var resolved := _resolve_plan(_today(), _hour())
	var segments := forecast(int(resolved[0]))
	var idx := int(resolved[1])
	if idx >= 0 and idx < segments.size():
		return segments[idx]
	return "clear"


## Resolve (day, hour) to the day plan segment that owns it: the evening
## segment spans 17-5, so hours 0-5 belong to the PREVIOUS day's plan
## (hours 0-5 of day 1 have no plan -> the clear fallback day). Returns
## [plan_day, segment_index].
func _resolve_plan(day: int, hour: float) -> Array:
	var idx := _segment_index(hour)
	var plan_day := day
	if idx == 2 and hour < 5.0:
		plan_day = maxi(day - 1, 0)
	return [plan_day, idx]


func _segment_index(hour: float) -> int:
	var h := fmod(hour, 24.0)
	if h < 0.0:
		h += 24.0
	if h >= 5.0 and h < 11.0:
		return 0
	if h >= 11.0 and h < 17.0:
		return 1
	return 2


## Debug/tests: force a weather id; "" clears the override.
func set_override(id: String) -> void:
	_override_id = id


# ----------------------------------------------------------------- snow cover

## Advance snow cover by delta_hours game hours at the current weather: builds
## at snow_build_per_hour while it snows, melts with the snow_melt_half_life_days
## half-life otherwise; clamped 0..1.
func step_snow(delta_hours: float) -> void:
	if delta_hours <= 0.0:
		return
	_apply_snow_step(delta_hours, current_id() == "snow")


# Walks the day plans from (from_day, from_hour) for total_hours game hours,
# stepping snow cover segment by segment at the PLANNED weather (a sleep jump
# integrates over the build/melt it spanned, DESIGN: sleeping advances it).
func _integrate_snow(from_hour: float, from_day: int, total_hours: float) -> void:
	var hour := from_hour
	var day := from_day
	var remaining := total_hours
	var guard := 0
	while remaining > 0.0 and guard < 512:
		guard += 1
		var idx := _segment_index(hour)
		var step := minf(remaining, _hours_to_segment_end(hour, idx))
		_apply_snow_step(step, _planned_id(day, hour) == "snow")
		remaining -= step
		hour += step
		if hour >= 24.0:
			hour -= 24.0
			day += 1


func _apply_snow_step(delta_hours: float, is_snow: bool) -> void:
	if delta_hours <= 0.0:
		return
	if is_snow:
		snow_cover = clampf(snow_cover + _snow_build_per_hour() * delta_hours, 0.0, 1.0)
	else:
		var half_life_h := _snow_melt_half_life_hours()
		if half_life_h > 0.0:
			snow_cover = clampf(snow_cover * pow(0.5, delta_hours / half_life_h), 0.0, 1.0)


func _hours_to_segment_end(hour: float, idx: int) -> float:
	if idx == 0:
		return 11.0 - hour
	if idx == 1:
		return 17.0 - hour
	return (29.0 - hour) if hour >= 17.0 else (5.0 - hour)


func _planned_id(day: int, hour: float) -> String:
	var resolved := _resolve_plan(day, hour)
	var segments := forecast(int(resolved[0]))
	var idx := int(resolved[1])
	if idx >= 0 and idx < segments.size():
		return segments[idx]
	return "clear"


# ----------------------------------------------------------------- save state

func to_dict() -> Dictionary:
	return {
		"seed": _world_seed,
		"snow_cover": snow_cover,
		"override": _override_id,
	}


func from_dict(d: Dictionary) -> void:
	if d.has("seed"):
		set_seed(int(d["seed"]))
	_override_id = str(d.get("override", ""))
	snow_cover = clampf(float(d.get("snow_cover", 0.0)), 0.0, 1.0)
	_last_id = ""


# ------------------------------------------------------------------- helpers

func _clock() -> Node:
	if get_tree() == null:
		return null
	return get_tree().root.get_node_or_null("Clock")


func _today() -> int:
	var clk := _clock()
	if clk == null:
		return 1
	return int(clk.day)


func _hour() -> float:
	var clk := _clock()
	if clk == null:
		return 6.5
	return float(clk.hour)


func _season_id() -> String:
	var clk := _clock()
	if clk == null:
		return FALLBACK_SEASON
	return str(clk.season_id)