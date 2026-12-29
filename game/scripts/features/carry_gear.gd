extends RefCounted
# Carry gear (skeleton): owned creels and vests raise creel capacity through the
# existing carry_capacity stat on the Modifiers node, source "carry_gear". Best
# creel plus best vest (owned extras in a slot are ignored), stacking with meal
# buffs on the same stat. Ownership lives in Game.owned_items (saved in the
# state blob); restore_after_load() re-applies from a loaded owned list.
# ensure() re-applies unconditionally: the live stat alone cannot tell gear
# entries apart from meal buffs on the same stat, so no cache is kept.

const SOURCE := "carry_gear"
const STAT := "carry_capacity"
const ITEMS_PATH := "res://data/items.json"

static var _gear: Array = []        # cached gear records with a carry_bonus


## Gear records from data/items.json: type "gear", slot "creel"/"vest",
## carry_bonus > 0 (cached; empty when the file is missing).
static func gear_items() -> Array:
	if _gear.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(ITEMS_PATH)) if FileAccess.file_exists(ITEMS_PATH) else null
		var rows: Variant = (parsed as Dictionary).get("items", []) if parsed is Dictionary else []
		if typeof(rows) == TYPE_ARRAY:
			for raw in rows as Array:
				if raw is Dictionary and str((raw as Dictionary).get("type", "")) == "gear" \
						and float((raw as Dictionary).get("carry_bonus", 0.0)) > 0.0:
					_gear.append(raw as Dictionary)
	return _gear


## Drop every carry_gear entry and register the best creel + best vest bonuses.
static func apply(modifiers: Node, owned: Array) -> void:
	modifiers.remove(SOURCE)
	var creel := 0.0
	var vest := 0.0
	for row in gear_items():
		var d := row as Dictionary
		if not owned.has(str(d.get("id", ""))):
			continue
		var bonus := float(d.get("carry_bonus", 0.0))
		match str(d.get("slot", "")):
			"creel":
				creel = maxf(creel, bonus)
			"vest":
				vest = maxf(vest, bonus)
	if creel > 0.0:
		modifiers.add(SOURCE, STAT, "add", creel)
	if vest > 0.0:
		modifiers.add(SOURCE, STAT, "add", vest)


## Re-apply the owned gear after a save load (the Modifiers node starts empty).
static func restore_after_load(modifiers: Node, owned: Array) -> void:
	apply(modifiers, owned)


## Keep the live node in step with the owned list. Re-applies unconditionally:
## a meal buff on the same stat can satisfy a stale lower-bound check, so the
## gear entries are rebuilt every call (cheap scan of the cached records).
static func ensure(modifiers: Node, owned: Array) -> void:
	apply(modifiers, owned)
