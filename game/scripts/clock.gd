extends Node

signal hour_changed(hour: float)
signal day_changed(day: int)
signal season_changed(season_id: String)

var hour: float = 6.5
var day: int = 1
var season_index: int = 0
var season_id: String = "spring"
var paused: bool = false

var _day_length_seconds: float = 1008.0
var _days_per_season: int = 14
var _seasons: Array = []
## Living-world sleep schedule (data/tuning.json): wake 5, drowsy from 1, the
## 2 AM auto-sleep sends the player home, latest wake 7.
var _wake_hour: float = 5.0
var _drowsy_hour: float = 1.0
var _sleep_hour: float = 2.0
var _latest_wake_hour: float = 7.0


func _ready() -> void:
	var tuning := DataLoader.load_tuning()
	_day_length_seconds = float(tuning.get("day_length_seconds", 1008.0))
	_days_per_season = int(tuning.get("days_per_season", 14))
	_wake_hour = float(tuning.get("wake_hour", 5.0))
	_drowsy_hour = float(tuning.get("drowsy_hour", 1.0))
	_sleep_hour = float(tuning.get("sleep_hour", 2.0))
	_latest_wake_hour = float(tuning.get("latest_wake_hour", 7.0))
	hour = float(tuning.get("start_hour", 5.0))
	load_seasons()


func load_seasons(path: String = "res://data/seasons.json") -> void:
	var d := DataLoader.load_dict(path, ["seasons"])
	var arr: Array = d.get("seasons", [])
	if arr.is_empty():
		return
	_seasons = arr.duplicate(true)
	season_index = clampi(season_index, 0, _seasons.size() - 1)
	season_id = str(_seasons[season_index].get("id", "spring"))


func get_season_data() -> Dictionary:
	if _seasons.is_empty():
		return {}
	return _seasons[clampi(season_index, 0, _seasons.size() - 1)]


func advance(dt: float) -> void:
	if paused or dt <= 0.0 or _day_length_seconds <= 0.0:
		return
	var hours_delta := (dt / _day_length_seconds) * 24.0
	hour += hours_delta
	while hour >= 24.0:
		hour -= 24.0
		_roll_day()
	hour_changed.emit(hour)


## Dev time skip (docs/design/2026-12-18-dev-time-skip.md): jump forward by
## `hours`, wrapping midnight and rolling day/season normally regardless of
## `paused`. Multi-day skips roll whole days with one floor() division, so
## large inputs cannot loop or drift. Non-positive input is rejected (no
## state change, no signal). Emits hour_changed.
func advance_hours(hours: float) -> void:
	if hours <= 0.0:
		return
	var total := hour + hours
	var extra_days := floori(total / 24.0)
	for _i in extra_days:
		_roll_day()
	if extra_days > 0:
		hour = total - 24.0 * float(extra_days)
	else:
		hour = total
	hour_changed.emit(hour)


## One day forward: day + 1, then the season rolls once every
## _days_per_season days complete (day 14, 28, ...).
func _roll_day() -> void:
	day += 1
	day_changed.emit(day)
	if _seasons.size() > 0 and ((day - 1) % _days_per_season) == 0:
		season_index = (season_index + 1) % _seasons.size()
		season_id = str(_seasons[season_index].get("id", "spring"))
		season_changed.emit(season_id)


## The wake hour for a bed hour: a bed before midnight (or after the latest
## wake band) wakes at the plain wake hour; a bed from midnight up to the
## latest wake hour wakes at wake_hour + hours past midnight, clamped at
## latest_wake_hour (bed 0.25 -> 5.25, bed 2.0 -> 7.0, bed 3.0 -> 7.0).
func wake_hour_for(bed_hour: float) -> float:
	var wake := _wake_hour
	if bed_hour >= 0.0 and bed_hour <= _latest_wake_hour:
		wake += bed_hour
	return minf(wake, _latest_wake_hour)


## True inside the drowsy band [drowsy_hour, sleep_hour): old enough to be
## heading to bed, not yet asleep.
func is_drowsy() -> bool:
	return hour >= _drowsy_hour and hour < _sleep_hour


## Sleeping in: jump to the wake hour for `bed_hour`. A bed BEFORE midnight
## (outside [0, latest_wake_hour]) wakes the next day, so the day (and the
## season the day count completes) rolls here; a bed after midnight already had
## its day rolled by advance() at midnight, so no roll happens. Emits
## hour_changed.
func apply_sleep(bed_hour: float) -> void:
	hour = wake_hour_for(bed_hour)
	if bed_hour > _latest_wake_hour:
		_roll_day()
	hour_changed.emit(hour)


func to_dict() -> Dictionary:
	return {
		"hour": hour,
		"day": day,
		"season_index": season_index,
		"season_id": season_id,
	}


func from_dict(d: Dictionary) -> void:
	hour = float(d.get("hour", 6.5))
	day = int(d.get("day", 1))
	season_index = int(d.get("season_index", 0))
	if _seasons.size() > 0:
		season_index = clampi(season_index, 0, _seasons.size() - 1)
		season_id = str(_seasons[season_index].get("id", "spring"))
	else:
		season_id = str(d.get("season_id", "spring"))
