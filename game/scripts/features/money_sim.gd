extends RefCounted
# Money-loop simulation (skeleton): static helpers over a plain state Dictionary
# the caller owns and serializes; JSON-safe values only (strings, ints, floats,
# arrays, dicts), no autoloads, no scene access. Proves the buy / cook / tie /
# donate / sell loop cannot print coins without catching fish: the only
# coin-paying actions (donate, sell) need a creel fish, and the creel is only
# filled by catches, so every one of them fails on an empty creel — but the sim
# ATTEMPTS all five actions every iteration and counts failed attempts, so
# actions_run is `iterations` for every action while actions_ok stays 0 for
# donate/sell. Buy and cook only spend or do nothing; tie needs caught insects
# but the flies it adds are never sold. The sim rides the real feature call
# paths (Recipes.buy_recipe/cook, FlyTying.tie, Museum.donate); both coin actions
# go through shared helpers (donate_fish / sell_fish) that refuse an empty creel.
# Selling prices via the real Economy rule: Economy.tier_price over the species
# tier/trophy with the data/tuning.json ladder, Economy.sell_price's size factor
# and unknown-species fallback (the tree-only Modifiers/tuning node is replaced by
# reading data/tuning.json directly). Wallet key is "money". Placeholders only.

const Recipes := preload("res://game/scripts/features/recipes.gd")
const FlyTying := preload("res://game/scripts/features/fly_tying.gd")
const Museum := preload("res://game/scripts/features/museum.gd")
const Economy := preload("res://game/scripts/world/economy.gd")

const _MONEY := "money"      # state["money"] -> int (the real wallet key)
const _CREEL := "creel"      # state["creel"] -> Array of {species_id, length_cm}
const _SPECIES_PATH := "res://data/species.json"
const _TUNING_PATH := "res://data/tuning.json"
const _DEFAULT_LADDER := [10, 25, 60, 140, 320]  # Economy's fallback ladder

static var _species_rows: Dictionary = {}  # species_id -> {tier, trophy, min_cm, max_cm}
static var _ladder: Array = []             # economy_tier_base_prices from tuning.json


## The species row for an id from data/species.json (cached; {} when unknown).
static func _species_row(species_id: String) -> Dictionary:
	if _species_rows.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_SPECIES_PATH)) if FileAccess.file_exists(_SPECIES_PATH) else null
		var rows: Variant = (parsed as Dictionary).get("species", []) if parsed is Dictionary else []
		for row in (rows as Array):
			if row is Dictionary:
				var rid := str((row as Dictionary).get("id", ""))
				_species_rows[rid] = {"tier": int((row as Dictionary).get("tier", 1)),
						"trophy": bool((row as Dictionary).get("trophy", false)),
						"min_cm": float((row as Dictionary).get("min_cm", 0.0)),
						"max_cm": float((row as Dictionary).get("max_cm", 30.0))}
	return _species_rows.get(species_id, {})


## The base-price ladder from data/tuning.json (Economy reads the Game tuning node;
## here the file is read directly), falling back to Economy's default.
static func ladder() -> Array:
	if _ladder.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(_TUNING_PATH)) if FileAccess.file_exists(_TUNING_PATH) else null
		var arr: Variant = (parsed as Dictionary).get("economy_tier_base_prices", []) if parsed is Dictionary else []
		if typeof(arr) == TYPE_ARRAY and not (arr as Array).is_empty():
			_ladder = arr as Array
	return _ladder if not _ladder.is_empty() else _DEFAULT_LADDER


## The real sale price of a creel fish, mirroring Economy.sell_price minus the
## tree-only Modifiers stat: tier/trophy from data/species.json (unknown species
## falls back to the fish's own tier, no trophy), the tuning ladder, and BOTH
## size-factor branches of Economy.size_factor — the plain clampf(len/max, 0.2,
## 1.5) and the rolled (shadow-water) branch. The rolled branch is mirrored
## exactly: today's factor at the 0.55 midpoint scaled by len / mean rolled
## length, floored at 0.05.
static func fish_price(fish: Dictionary) -> int:
	var row := _species_row(str(fish.get("species_id", "")))
	var tier := int(row.get("tier", int(fish.get("tier", 1))))
	var trophy := bool(row.get("trophy", false))
	var max_cm := maxf(1.0, float(row.get("max_cm", 30.0)))
	var min_cm := float(row.get("min_cm", 0.0))
	var len_cm := float(fish.get("length_cm", max_cm * 0.5))
	var factor: float
	if not bool(fish.get("rolled", false)):
		factor = clampf(len_cm / max_cm, 0.2, 1.5)
	else:
		var rolled_max := maxf(min_cm + 1.0, max_cm)
		var today := clampf((min_cm + 0.55 * (rolled_max - min_cm)) / rolled_max, 0.2, 1.5)
		var mean_len := min_cm + (rolled_max - min_cm) / 3.5
		factor = maxf(0.05, today * len_cm / maxf(0.001, mean_len))
	var base := float(Economy.tier_price(tier, trophy, ladder()))
	return maxi(1, int(roundf(base * factor)))


## Donate the first creel fish through the shared guard: an empty creel is refused;
## otherwise Museum.donate runs and the fish leaves the creel on success. Returns
## {ok, coins, message} — coins are NOT added to money here (the caller owns the
## wallet), so there is no double-write.
static func donate_fish(state: Dictionary) -> Dictionary:
	var creel: Array = state.get(_CREEL, []) if typeof(state.get(_CREEL, [])) == TYPE_ARRAY else []
	if creel.is_empty():
		return {"ok": false, "coins": 0, "message": "Nothing in the creel to donate."}
	var fish := creel[0] as Dictionary
	var sid := str(fish.get("species_id", ""))
	var len_cm := float(fish.get("length_cm", 0.0))
	var res: Dictionary = Museum.donate(state, sid, len_cm)
	var ok := bool(res.get("ok", false))
	if ok:
		creel.remove_at(0)
	return {"ok": ok, "coins": int(res.get("coins", 0)), "message": str(res.get("message", ""))}


## Sell the first creel fish through the shared guard: an empty creel is refused;
## otherwise the fish leaves the creel and fish_price's full mirror (both size
## branches) is returned. Coins are NOT added to money here (the caller owns the
## wallet), so there is no double-write. NOTE: the live sale path Economy.
## sell_all_creel / sell_price is tree-bound (get_tree(), Modifiers stat), so it
## cannot be reused here; this is a pure mirror of the complete rule, not a
## claim to be the live rule — the Modifiers sell_price stat is the only thing
## the mirror omits.
static func sell_fish(state: Dictionary) -> Dictionary:
	var creel: Array = state.get(_CREEL, []) if typeof(state.get(_CREEL, [])) == TYPE_ARRAY else []
	if creel.is_empty():
		return {"ok": false, "coins": 0, "message": "Nothing in the creel to sell."}
	var fish := creel[0] as Dictionary
	var coins := fish_price(fish)
	creel.remove_at(0)
	return {"ok": true, "coins": coins,
			"message": "Sold %s for %d coins." % [str(fish.get("species_id", "")), coins]}


## A fresh state: placeholder money, no fish, but caught insects so tying can run.
## The caller may override any key (e.g. seed a creel) before simulating.
static func fresh_state(money: int = 2000) -> Dictionary:
	return {"money": money, _CREEL: [],
			"insects": {"caddis": 20, "midge": 20, "bwo": 20, "mayfly": 20,
						"stonefly": 10, "damselfly": 10},
			"recipes_known": [], "flies": {}, "by_species": {}}


## Run the loop: every iteration attempts buy, cook, tie, donate and sell once
## each against the caller's state (each action mutates it, mirroring the
## panels); failed attempts are counted too, so actions_run is `iterations` for
## every action. The wallet is ONE source: coins land on the local `money` and
## state["money"] is written once at the end, so ending == start - spent + incoming.
## Creel is recorded after every action step (creel_trace). loop_catches counts
## fish the loop actually CAUGHT (always 0 — there is no catch action in this
## loop) and is kept separate from creel_grew, which only flags creel growth;
## the "no loop catches" proof is never conflated with "no creel growth."
## Returns {iterations, starting_money, ending_money, delta, actions_run,
## actions_ok, coin_incoming, coin_spent, loop_catches, creel_grew, creel_trace,
## no_gain}. On an empty creel donate/sell refuse, so coin_incoming stays 0 and
## no_gain is a real outcome.
static func simulate(state: Dictionary, iterations: int = 12) -> Dictionary:
	var money := int(state.get(_MONEY, 0))
	var start := money
	var run := {"buy": 0, "cook": 0, "tie": 0, "donate": 0, "sell": 0}
	var ok := {"buy": 0, "cook": 0, "tie": 0, "donate": 0, "sell": 0}
	var incoming := 0
	var spent := 0
	var creel: Array = state.get(_CREEL, []) if typeof(state.get(_CREEL, [])) == TYPE_ARRAY else []
	state[_CREEL] = creel
	var trace: Array = []
	var tr := {"prev": creel.size(), "grew": false}
	var loop_catches := 0  # fish the loop caught (none: no catch action); separate from creel_grew

	for _i in iterations:
		run["buy"] += 1
		# Buy the first unbought recipe the money allows (spends only).
		for row in Recipes.load_recipes():
			var rid := str((row as Dictionary).get("id", ""))
			if rid == "" or Recipes.is_known(state, rid):
				continue
			var pm := money
			var res: Dictionary = Recipes.buy_recipe(state, rid, float(money))
			if bool(res.get("ok", false)):
				money = int(res.get("money", money))
				spent += pm - money
				ok["buy"] += 1
				break  # one successful buy per iteration
		_step(trace, tr, creel)
		run["cook"] += 1
		# Cook the first cookable owned recipe (fish-free dishes run with no fish;
		# a fish dish eats the first matching creel fish).
		var known: Variant = state.get("recipes_known", [])
		if typeof(known) == TYPE_ARRAY:
			for rid in (known as Array):
				var res: Dictionary = Recipes.cook(state, str(rid), creel)
				if bool(res.get("ok", false)):
					ok["cook"] += 1
					break
		_step(trace, tr, creel)
		run["tie"] += 1
		# Tie the first tieable fly (needs caught insects; flies are never sold).
		for row in FlyTying.load_recipes():
			var fid := str((row as Dictionary).get("fly", ""))
			if fid == "" or not FlyTying.can_tie(state, fid):
				continue
			var res: Dictionary = FlyTying.tie(state, fid)
			if bool(res.get("ok", false)):
				ok["tie"] += 1
			break
		_step(trace, tr, creel)
		run["donate"] += 1
		# Donate the first creel fish through the shared guard (refuses empty creel;
		# a rejected donation moves nothing and pays nothing — the attempt counts).
		var dres: Dictionary = donate_fish(state)
		if bool(dres.get("ok", false)):
			money += int(dres.get("coins", 0))
			incoming += int(dres.get("coins", 0))
			ok["donate"] += 1
		_step(trace, tr, creel)
		run["sell"] += 1
		# Sell the first remaining creel fish through the shared guard (refuses empty creel).
		var sres: Dictionary = sell_fish(state)
		if bool(sres.get("ok", false)):
			money += int(sres.get("coins", 0))
			incoming += int(sres.get("coins", 0))
			ok["sell"] += 1
		_step(trace, tr, creel)

	state[_MONEY] = money
	var delta := money - start
	return {"iterations": iterations, "starting_money": start, "ending_money": money,
			"delta": delta, "actions_run": run, "actions_ok": ok,
			"coin_incoming": incoming, "coin_spent": spent,
			"loop_catches": loop_catches, "creel_grew": bool(tr["grew"]), "creel_trace": trace,
			"no_gain": incoming == 0 and delta <= 0}


## Record the creel size after one action step; flag growth only (creel_grew),
## never counted as catches.
static func _step(trace: Array, tr: Dictionary, creel: Array) -> void:
	var now := creel.size()
	trace.append(now)
	if now > int(tr["prev"]):
		tr["grew"] = true
	tr["prev"] = now


## The headline result: the loop run on a fresh state (no fish, but caught
## insects so tying runs; money seeded so buying/cooking run). No gain expected:
## donate and sell are attempted every iteration and refuse on the empty creel,
## so coin_incoming stays 0 and no_gain is a real outcome, not a constant.
static func report(iterations: int = 12) -> Dictionary:
	return simulate(fresh_state(), iterations)