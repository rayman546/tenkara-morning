extends RefCounted
## money_sim: the buy/cook/tie/donate/sell loop never gains coins without catches.

const MoneySim := preload("res://game/scripts/features/money_sim.gd")


func test_report_no_gain_without_catches(t) -> void:
	var rep := MoneySim.report(12)
	t.assert_true(rep is Dictionary, "report is not a Dictionary")
	t.assert_eq(int(rep.get("loop_catches", -1)), 0, "loop_catches")
	t.assert_eq(int(rep.get("coin_incoming", -1)), 0, "coin_incoming")
	t.assert_true(int(rep.get("ending_money", 0)) <= int(rep.get("starting_money", 0)),
			"money rose without catches: %s -> %s" % [rep.get("starting_money"), rep.get("ending_money")])
	t.assert_true(bool(rep.get("no_gain", false)), "no_gain flag false")
	var ok := rep.get("actions_ok", {}) as Dictionary
	# The coin-free paths actually ran: buy, cook (fish-free dish), tie (insects).
	t.assert_true(int(ok.get("buy", 0)) > 0, "buy never succeeded (empty data?)")
	t.assert_true(int(ok.get("cook", 0)) > 0, "cook never succeeded (no cookable recipe?)")
	t.assert_true(int(ok.get("tie", 0)) > 0, "tie never succeeded (no insects seeded?)")
	# The coin-paying paths stayed dark with no fish.
	t.assert_eq(int(ok.get("donate", -1)), 0, "donate succeeded without fish")
	t.assert_eq(int(ok.get("sell", -1)), 0, "sell succeeded without fish")


func test_loop_with_catches_does_gain(t) -> void:
	# Sanity: the sim is not vacuous — a seeded creel pays coins, and a fish that
	# cannot be donated (equal length) still sells. Proceeds come only from the
	# consumed creel fish; buy/cook must actually have succeeded.
	var state := MoneySim.fresh_state(2000)
	var creel := state.get("creel") as Array
	creel.append({"species_id": "fish_bluegill_t2", "length_cm": 20.0})
	creel.append({"species_id": "fish_bluegill_t2", "length_cm": 20.0})  # equal -> not donatable
	var rep := MoneySim.simulate(state, 8)
	var ok := rep.get("actions_ok", {}) as Dictionary
	t.assert_true(int(ok.get("buy", 0)) > 0, "buy never succeeded")
	t.assert_true(int(ok.get("cook", 0)) > 0, "cook never succeeded")
	t.assert_true(int(ok.get("sell", 0)) > 0, "sell never succeeded (equal-length fish?)")
	t.assert_true(int(ok.get("donate", 0)) >= 1, "donate never paid with a fish")
	t.assert_true(int(rep.get("coin_incoming", 0)) > 0, "no coins with fish in the creel")
	# Proceeds only from consumed fish: the creel is empty at the end.
	t.assert_true((state.get("creel") as Array).is_empty(), "creel not fully consumed")
