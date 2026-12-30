extends RefCounted
# Late-night fishmonger (DESIGN.md "Late-night fishmonger"): the night counter
# in Cedar Town buys fish ONLY while Hana's market is shut, pays LESS than the
# day price (the business record's "price_multiplier"), and stays hidden behind
# the museum unlock (the record's "unlock.museum_species" donated-species count,
# a placeholder). All numbers are DATA in data/businesses/keeper_night.json
# (plus Hana's market hours in data/npc/fishmonger.json); nothing here is
# hard-coded. Static helpers over plain data, like Museum: no autoloads, no
# scene access, no per-frame work.

const BIZ_PATH := "res://data/businesses/keeper_night.json"
const MONGER_PATH := "res://data/npc/fishmonger.json"
const MUSEUM_SECTION := "museum"

const _MuseumScript := preload("res://game/scripts/features/museum.gd")
const _FeatureStoreScript := preload("res://game/scripts/features/feature_store.gd")

static var _cached_biz: Dictionary = {}


## The business record ({} when the file is missing or malformed).
static func record() -> Dictionary:
	if not _cached_biz.is_empty():
		return _cached_biz
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(BIZ_PATH)) \
			if FileAccess.file_exists(BIZ_PATH) else null
	if parsed is Dictionary:
		_cached_biz = parsed
	return _cached_biz


## The business id the shop panel keys its night mode on ("" when missing).
static func biz_id() -> String:
	return str(record().get("id", ""))


## The night pay rate: a fraction of the market price, strictly between 0 and
## 1 in the shipped data; 1.0 (no discount) when the record is missing.
static func price_multiplier() -> float:
	var m: Variant = record().get("price_multiplier", null)
	if m is float or m is int:
		var v := float(m)
		if v > 0.0 and v < 1.0:
			return v
	return 1.0


## How many donated species unlock the counter (data; 0 = always open when
## the record carries no unlock).
static func unlock_species_count() -> int:
	var u: Variant = record().get("unlock", null)
	if u is Dictionary:
		var n: Variant = (u as Dictionary).get("museum_species", null)
		if n is int or n is float:
			return maxi(0, int(n))
	return 0


## True while the museum unlock is met: the donated-species count in the live
## FeatureStore section reaches the data threshold.
static func is_unlocked() -> bool:
	var need := unlock_species_count()
	if need <= 0:
		return true
	return _MuseumScript.donated_count(_FeatureStoreScript.section(MUSEUM_SECTION)) >= need


## Hana's market window straight from her record (the Economy fallback:
## 6 AM - 7 PM when the data is missing).
static func market_hours() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MONGER_PATH)) \
			if FileAccess.file_exists(MONGER_PATH) else null
	var d := parsed as Dictionary if parsed is Dictionary else {}
	var mh: Variant = d.get("market_hours", null)
	if mh is Dictionary and (mh as Dictionary).has("open") and (mh as Dictionary).has("close"):
		return {"open": float((mh as Dictionary)["open"]), "close": float((mh as Dictionary)["close"])}
	return {"open": 6.0, "close": 19.0}


## True while [open, close) covers the hour — the same window rule as
## Economy.is_market_open (the close hour is closed; a wrapping window stays
## open across midnight). Kept local so the night helper needs no scene tree.
static func _in_market_window(hour: float) -> bool:
	var win := market_hours()
	var open_hour := float(win["open"])
	var close_hour := float(win["close"])
	if open_hour <= close_hour:
		return hour >= open_hour and hour < close_hour
	return hour >= open_hour or hour < close_hour


## The night counter's own hours: open exactly while Hana's market is SHUT
## (the complement of her window). The unlock gate is separate (is_unlocked):
## the counter may be night-open yet still hidden.
static func is_open(hour: float) -> bool:
	return not _in_market_window(hour)