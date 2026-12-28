extends RefCounted
# Meal hooks (skeleton): the live wiring around meal_buffs.gd — expires the
# meal when Clock.day_changed fires and re-applies the stored record after a
# load. No autoload and NO per-panel lifetime: everything is static, so the
# day_changed hook lives as long as the Clock/Modifiers (one wiring per clock)
# and custom business panels can be freed when the player leaves an area
# without the meal ever stopping expiring. The meal record lives in
# FeatureStore.section("meal") — fetched fresh on every event, because a save
# load (FeatureStore.from_dict) replaces the live sections and would orphan a
# held dictionary.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const MealBuffss := preload("res://game/scripts/features/meal_buffs.gd")

## FeatureStore section holding the meal record (state["meal"]).
const SECTION := "meal"

## The nodes the wiring points at (static: one wiring per Clock lifetime).
static var _clock: Node = null
static var _modifiers: Node = null
## The clock we are currently connected to (null when none yet).
static var _hooked: Node = null


## Wire the day-changed expiry to clock (idempotent per clock) and remember
## the Modifiers node expire()/restore_after_load() write through. Missing
## nodes are fine: a null clock simply is not connected.
static func attach(clock: Node, modifiers: Node) -> void:
	_clock = clock
	_modifiers = modifiers
	if _hooked != _clock:
		if _hooked != null and _hooked.is_connected("day_changed", _on_day_changed):
			_hooked.day_changed.disconnect(_on_day_changed)
		if _clock != null:
			_clock.day_changed.connect(_on_day_changed)
		_hooked = _clock


## The day rolled over: the meal expires (state record + modifiers gone).
static func _on_day_changed(_day: int) -> void:
	expire()


## Expire the live meal now (idempotent).
static func expire() -> void:
	if _modifiers != null:
		MealBuffss.expire(FeatureStore.section(SECTION), _modifiers)


## Re-apply the stored meal record after a save load (the Modifiers node
## starts empty); Game.apply_state() calls this right after FeatureStore
## restores the sections, so a loaded meal is live again without any panel
## being opened. No-op when no meal is recorded.
static func restore_after_load() -> void:
	if _modifiers == null:
		return
	# Only touch the section when a meal record exists: section() creates an
	# empty dict on access, and a load of an old save must leave the store clean.
	var snapshot := FeatureStore.to_dict()
	var record: Variant = snapshot.get(SECTION, {})
	if typeof(record) != TYPE_DICTIONARY or (record as Dictionary).is_empty():
		return
	MealBuffss.restore(FeatureStore.section(SECTION), _modifiers)