extends Node

signal hour_changed(hour: float)
signal day_changed(day: int)
signal season_changed(season_id: String)

var hour: float = 6.5
var day: int = 1
var season_index: int = 0
var season_id: String = "spring"
var paused: bool = false

var _day_length_seconds: float = 720.0
var _days_per_season: int = 6
var _seasons: Array = []


func _ready() -> void:
	var tuning := DataLoader.load_tuning()
	_day_length_seconds = float(tuning.get("day_length_seconds", 720.0))
	_days_per_season = int(tuning.get("days_per_season", 6))
	hour = float(tuning.get("start_hour", 6.5))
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
		day += 1
		day_changed.emit(day)
		if _seasons.size() > 0 and ((day - 1) % _days_per_season) == 0:
			season_index = (season_index + 1) % _seasons.size()
			season_id = str(_seasons[season_index].get("id", "spring"))
			season_changed.emit(season_id)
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
