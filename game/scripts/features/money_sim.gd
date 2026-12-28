extends RefCounted
# Money-loop simulation (skeleton): static helpers over a plain state Dictionary
# the caller owns and serializes; JSON-safe values only (strings, ints, floats,
# arrays, dicts), no autoloads, no scene access. Proves the buy / cook / tie /
# donate / sell loop cannot print coins without catching fish: the only
# coin-paying actions (donate, sell) need a creel fish, and the creel is only
# filled by catches, so every one of them fails on an empty creel. Buy and cook
# only spend or do nothing; tie needs caught insects but the flies it adds are
# never sold. The sim rides the real feature call paths (Recipes.buy_recipe/cook,
# FlyTying.tie, Museum.donate); selling uses a placeholder price here because
# Economy.sell_price needs the scene tree. Wallet key is "money" (matches
# Game.serialize_state / Recipes / Outfits). All names and prices are placeholders.

const Recipes := preload("res://game/scripts/features/recipes.gd")
const FlyTying := preload("res://game/scripts/features/fly_tying.gd")
const Museum := preload("res://game/scripts/features/museum.gd")

const _MONEY := "money"      # state["money"] -> int (the real wallet key)
const _CREEL := "creel"      # state["creel"] -> Array of {species_id, length_cm}


## Placeholder sell price: 10 coins per species tier (tier from data/species.json,
## 1 for an unknown species). Placeholder only; the real price lives in Economy.
static func placeholder_sell_price(species_id: String) -> int:
	return 10 * Museum.tier_of(species_id)


## A fresh state: placeholder money, no fish, but caught insects so tying can run.
## The caller may override any key (e.g. seed a creel) before simulating.
static func fresh_state(money: int = 2000) -> Dictionary:
	return {"money": money, _CREEL: [],
			"insects": {"caddis": 20, "midge": 20, "bwo": 20, "mayfly": 20,
						"stonefly": 10, "damselfly": 10},
			"recipes_known": [], "flies": {}, "by_species": {}}


## Run the loop: each iteration tries buy, cook, tie, donate, sell in that order
## against the caller's state (each action mutates it, mirroring the panels).
## Returns {iterations, starting_money, ending_money, delta, actions_run,
## actions_ok, coin_incoming, coin_spent, loop_catches, no_gain}. loop_catches is
## always 0: the loop itself never catches — a seeded creel comes from the caller,
## not from this simulation, which is the whole point.
static func simulate(state: Dictionary, iterations: int = 12) -> Dictionary:
	var money := int(state.get(_MONEY, 0))
	var start := money
	var run := {"buy": 0, "cook": 0, "tie": 0, "donate": 0, "sell": 0}
	var ok := {"buy": 0, "cook": 0, "tie": 0, "donate": 0, "sell": 0}
	var incoming := 0
	var spent := 0
	var creel: Array = state.get(_CREEL, []) as Array if typeof(state.get(_CREEL, [])) == TYPE_ARRAY else []
	state[_CREEL] = creel

	for _i in iterations:
		# Buy the first unbought recipe the money allows (spends only).
		for row in Recipes.load_recipes():
			var rid := str((row as Dictionary).get("id", ""))
			if rid == "" or Recipes.is_known(state, rid):
				continue
			var prev := money
			var res: Dictionary = Recipes.buy_recipe(state, rid, float(money))
			run["buy"] += 1
			if bool(res.get("ok", false)):
				money = int(res.get("money", money))
				spent += prev - money
				ok["buy"] += 1
			break  # one buy attempt per iteration
		# Cook: walk every owned recipe until one is cookable (fish-free dishes
		# run with no fish; a fish dish eats the first matching creel fish).
		var known: Variant = state.get("recipes_known", [])
		if typeof(known) == TYPE_ARRAY:
			for rid in (known as Array):
				var res: Dictionary = Recipes.cook(state, str(rid), creel)
				run["cook"] += 1
				if bool(res.get("ok", false)):
					ok["cook"] += 1
					break
		# Tie the first tieable fly (needs caught insects; flies are never sold).
		for row in FlyTying.load_recipes():
			var fid := str((row as Dictionary).get("fly", ""))
			if fid == "" or not FlyTying.can_tie(state, fid):
				continue
			var res: Dictionary = FlyTying.tie(state, fid)
			run["tie"] += 1
			if bool(res.get("ok", false)):
				ok["tie"] += 1
			break
		# Donate the first creel fish that passes the one-per-species rule: the
		# fish leaves the creel first, as museum_panel._donate_at does, then the
		# tier coins land (placeholder coins_for from data/museum.json).
		if not creel.is_empty():
			var fish := creel[0] as Dictionary
			var sid := str(fish.get("species_id", ""))
			var len_cm := float(fish.get("length_cm", 0.0))
			if Museum.can_donate(state, sid, len_cm):
				creel.remove_at(0)
				var res: Dictionary = Museum.donate(state, sid, len_cm)
				run["donate"] += 1
				if bool(res.get("ok", false)):
					money += int(res.get("coins", 0))
					incoming += int(res.get("coins", 0))
					ok["donate"] += 1
		# Sell the first remaining creel fish at the placeholder price.
		if not creel.is_empty():
			var fish := creel[0] as Dictionary
			var price := placeholder_sell_price(str(fish.get("species_id", "")))
			creel.remove_at(0)
			money += price
			incoming += price
			run["sell"] += 1
			ok["sell"] += 1

	state[_MONEY] = money
	var delta := money - start
	return {"iterations": iterations, "starting_money": start, "ending_money": money,
			"delta": delta, "actions_run": run, "actions_ok": ok,
			"coin_incoming": incoming, "coin_spent": spent, "loop_catches": 0,
			"no_gain": incoming == 0 and delta <= 0}


## The headline result: the loop run on a fresh state (no fish, but caught
## insects so tying runs; money seeded so buying/cooking run). No gain expected.
static func report(iterations: int = 12) -> Dictionary:
	return simulate(fresh_state(), iterations)
