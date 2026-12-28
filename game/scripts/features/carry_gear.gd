extends RefCounted
# Carry gear (skeleton): owned creels and vests raise creel capacity through the
# existing carry_capacity stat on the Modifiers node, source "carry_gear". Best
# creel plus best vest (owned extras in a slot are ignored), stacking with meal
# buffs on the same stat. Ownership lives in Game.owned_items (saved in the
# state blob); restore_after_load() re-applies from a loaded owned list.
# ensure() keeps the live node in step allocation-free: it caches the Modifiers
# node plus the best bonuses and verifies the live stat as a lower bound, so a
# cleared or replaced node with the same bonuses still re-applies.

const SOURCE := "carry_gear"
const STAT := "carry_capacity"
const ITEMS_PATH := "res://data/items.json"

static var _gear: Array = []        # cached gear records with a carry_bonus
static var _last_mods: Node = null  # the node the cache was written to
static var _last_creel: float = -1.0
static var _last_vest: float = -1.0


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


## Best carry_bonus per slot among the owned ids: {"creel": float, "vest": float}.
static func best_bonus(owned: Array) -> Dictionary:
	var best := {"creel": 0.0, "vest": 0.0}
	for row in gear_items():
		var d := row as Dictionary
		if not owned.has(str(d.get("id", ""))):
			continue
		var slot := str(d.get("slot", ""))
		if best.has(slot):
			best[slot] = maxf(float(best.get(slot, 0.0)), float(d.get("carry_bonus", 0.0)))
	return best


## Drop every carry_gear entry and register the best creel + best vest bonuses.
## Updates the cache (node + bonuses) so a later ensure() cannot skip on a stale
## cache after this write.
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
	_last_mods = modifiers
	_last_creel = creel
	_last_vest = vest


## Re-apply the owned gear after a save load (the Modifiers node starts empty).
static func restore_after_load(modifiers: Node, owned: Array) -> void:
	apply(modifiers, owned)


## Keep the live node in step with the owned list, allocation-free (scan of the
## cached gear records + one get_stat): skips only when the node, the best
## bonuses AND the live stat all still agree, so a cleared node or a replaced
## node re-applies even with identical bonuses.
static func ensure(modifiers: Node, owned: Array) -> void:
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
	if modifiers == _last_mods and creel == _last_creel and vest == _last_vest \
			and modifiers.get_stat(STAT, 0.0) >= creel + vest:
		return
	apply(modifiers, owned)
