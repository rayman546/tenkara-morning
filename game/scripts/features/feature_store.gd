extends RefCounted
# Skeleton feature store: named sections of per-save flags/progress for new
# systems. Static on purpose (no autoload): Game.serialize_state() writes
# to_dict() under "features", Game.apply_state() restores with from_dict(),
# and a new game calls clear(). Placeholder data only; all names/values live
# in the sections callers write.


## Live sections of the current save.
static var _sections: Dictionary = {}


## The live dictionary for a section (created on first access): callers mutate
## it directly and the store follows.
static func section(name: String) -> Dictionary:
	if not _sections.has(name):
		_sections[name] = {}
	return _sections[name]


## Snapshot for saving: deep copy, safe to JSON-serialize.
static func to_dict() -> Dictionary:
	return _sections.duplicate(true)


## Restore from a save blob: replaces the live sections (deep copy).
static func from_dict(d: Dictionary) -> void:
	_sections = {}
	for k in d.keys():
		if typeof(d[k]) == TYPE_DICTIONARY:
			_sections[str(k)] = (d[k] as Dictionary).duplicate(true)


## Wipe the store (called on new game).
static func clear() -> void:
	_sections = {}