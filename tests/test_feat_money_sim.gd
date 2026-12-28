extends RefCounted
## money_sim: the buy/cook/tie/donate/sell loop never gains coins without catches.

const MoneySim := preload("res://game/scripts/features/money_sim.gd")


func test_report_no_gain_without_catches(t) -> void:
	var rep := MoneySim.report(12)
	t.assert_true(rep is Dictionary, "report is not a Dictionary")
	# Every action is attempted every iteration; the coin paths refuse on the empty
	# creel, so their failed attempts are counted, not skipped.
	var run := rep.get("actions_run", {}) as Dictionary
	for a in ["buy", "cook", "tie", "donate", "sell"]:
		t.assert_eq(int(run.get(a, -1)), 12, "actions_run.%s != iterations" % a)
	var ok := rep.get("actions_ok", {}) as Dictionary
	t.assert_eq(int(ok.get("donate", -1)), 0, "donate succeeded without fish")
	t.assert_eq(int(ok.get("sell", -1)), 0, "sell succeeded without fish")
	# Tracked values, not constants: no fish added by the loop, no coins paid,
	# no creel growth from any action.
	t.assert_eq(int(rep.get("loop_catches", -1)), 0, "loop_catches")
	t.assert_true(not bool(rep.get("creel_grew", true)), "creel grew from an action")
	t.assert_eq(int(rep.get("coin_incoming", -1)), 0, "coin_incoming")
	t.assert_true(bool(rep.get("no_gain", false)), "no_gain flag false")
	# Wallet is one source: ending == start - spent + incoming.
	t.assert_eq(int(rep.get("ending_money", 0)),
			int(rep.get("starting_money", 0)) - int(rep.get("coin_spent", 0)) + int(rep.get("coin_incoming", 0)),
			"wallet identity")
	t.assert_true(int(rep.get("ending_money", 0)) <= int(rep.get("starting_money", 0)),
			"money rose without catches: %s -> %s" % [rep.get("starting_money"), rep.get("ending_money")])
	# The non-coin paths really ran (the sim is not vacuous).
	t.assert_true(int(ok.get("buy", 0)) > 0, "buy never succeeded (empty data?)")
	t.assert_true(int(ok.get("cook", 0)) > 0, "cook never succeeded (no cookable recipe?)")
	t.assert_true(int(ok.get("tie", 0)) > 0, "tie never succeeded (no insects seeded?)")
	# Creel recorded after every step never increases.
	var trace := rep.get("creel_trace", []) as Array
	var prev := 1 << 30
	for i in trace.size():
		t.assert_true(int(trace[i]) <= prev, "creel grew mid-loop")
		prev = int(trace[i])


func test_loop_with_catches_does_gain(t) -> void:
	# Sanity: the sim is not vacuous — a seeded creel pays coins, and a fish that
	# cannot be donated (equal length) still sells. Proceeds come only from the
	# consumed creel fish; buy/cook must actually have succeeded.
	var state := MoneySim.fresh_state(2000)
	var creel := state.get("creel") as Array
	creel.append({"species_id": "fish_bluegill_t2", "length_cm": 20.0})
	creel.append({"species_id": "fish_bluegill_t2", "length_cm": 20.0})  # equal -> not donatable
	var rep := MoneySim.simulate(state, 8)
	var run := rep.get("actions_run", {}) as Dictionary
	var ok := rep.get("actions_ok", {}) as Dictionary
	t.assert_eq(int(run.get("donate", -1)), 8, "donate attempts != iterations")
	t.assert_eq(int(run.get("sell", -1)), 8, "sell attempts != iterations")
	t.assert_true(int(ok.get("buy", 0)) > 0, "buy never succeeded")
	t.assert_true(int(ok.get("cook", 0)) > 0, "cook never succeeded")
	t.assert_true(int(ok.get("sell", 0)) > 0, "sell never succeeded (equal-length fish?)")
	t.assert_true(int(ok.get("donate", 0)) >= 1, "donate never paid with a fish")
	t.assert_true(int(rep.get("coin_incoming", 0)) > 0, "no coins with fish in the creel")
	t.assert_true(not bool(rep.get("no_gain", true)), "no_gain true despite incoming>0")
	t.assert_eq(int(rep.get("loop_catches", -1)), 0, "loop_catches")
	t.assert_true(not bool(rep.get("creel_grew", true)), "creel grew from an action")
	# Wallet is one source: ending == start - spent + incoming.
	t.assert_eq(int(rep.get("ending_money", 0)),
			int(rep.get("starting_money", 0)) - int(rep.get("coin_spent", 0)) + int(rep.get("coin_incoming", 0)),
			"wallet identity")
	# Creel recorded after every step never increases and ends fully consumed.
	var trace := rep.get("creel_trace", []) as Array
	var prev := 1 << 30
	for i in trace.size():
		t.assert_true(int(trace[i]) <= prev, "creel grew mid-loop")
		prev = int(trace[i])
	t.assert_true((state.get("creel") as Array).is_empty(), "creel not fully consumed")


func test_rejected_donation_pays_nothing_and_keeps_the_fish(t) -> void:
	# A fish that fails the one-per-species rule must be attempted, rejected, and
	# left in the creel (no coins, no removal); only the sell takes it afterwards.
	var state := MoneySim.fresh_state(2000)
	state["by_species"]["fish_bluegill_t2"] = {"best_cm": 30.0}  # already donated longer
	var creel := state.get("creel") as Array
	creel.append({"species_id": "fish_bluegill_t2", "length_cm": 25.0})
	# Direct helper call: the rejection itself leaves the creel untouched, pays nothing.
	var d := MoneySim.donate_fish(state)
	t.assert_true(not bool(d.get("ok", false)), "rejected donation reported ok")
	t.assert_eq(int(d.get("coins", -1)), 0, "rejected donation paid coins")
	t.assert_eq((state.get("creel") as Array).size(), 1, "rejected donation removed the fish")
	# Now simulate: only the 25-coin sale adds coins; the wallet identity holds.
	var rep := MoneySim.simulate(state, 3)
	var ok := rep.get("actions_ok", {}) as Dictionary
	t.assert_eq(int(ok.get("donate", -1)), 0, "rejected donation paid in sim")
	t.assert_eq(int(ok.get("sell", -1)), 1, "the rejected fish should still sell")
	t.assert_eq(int(rep.get("coin_incoming", 0)), 25, "incoming != the bluegill sale price")
	t.assert_eq(int(rep.get("ending_money", 0)),
			int(rep.get("starting_money", 0)) - int(rep.get("coin_spent", 0)) + int(rep.get("coin_incoming", 0)),
			"wallet identity")
	t.assert_true((state.get("creel") as Array).is_empty(), "creel not fully consumed")


func test_sale_price_real_rule(t) -> void:
	# Trophy char at max size: tier 3 trophy -> tier 4 base 140, factor 1.0 -> 140.
	t.assert_eq(MoneySim.fish_price({"species_id": "fish_char_trophy_t3", "length_cm": 48.0}), 140,
			"trophy sale price")
	# Non-trophy bluegill (tier 2 base 25) at 20/25 cm -> factor 0.8 -> 20.
	t.assert_eq(MoneySim.fish_price({"species_id": "fish_bluegill_t2", "length_cm": 20.0}), 20,
			"size-factor sale price")
	# Unknown species falls back to the fish's own tier (Economy.sell_price rule):
	# tier 3 base 60, length 15 of default max 30 -> factor 0.5 -> 30.
	t.assert_eq(MoneySim.fish_price({"species_id": "fish_nope", "tier": 3, "length_cm": 15.0}), 30,
			"unknown-species sale price")
	# Rolled (shadow-water) fish: bluegill tier2 base25, min12 max25, len20.
	# rolled_max 25, today (12+0.55*13)/25=0.766, mean 12+13/3.5=15.714,
	# factor 0.766*20/15.714=0.975 -> 25*0.975=24.4 -> 24.
	t.assert_eq(MoneySim.fish_price({"species_id": "fish_bluegill_t2", "length_cm": 20.0, "rolled": true}), 24,
			"rolled sale price")
	# Rolled guard: sell_fish prices the rolled fish and still refuses an empty creel.
	var st := MoneySim.fresh_state(2000)
	t.assert_true(not bool(MoneySim.sell_fish(st).get("ok", false)), "rolled sell guard on empty creel")
	var rst := MoneySim.fresh_state(2000)
	(rst.get("creel") as Array).append({"species_id": "fish_bluegill_t2", "length_cm": 20.0, "rolled": true})
	var rs := MoneySim.sell_fish(rst)
	t.assert_eq(int(rs.get("coins", -1)), 24, "rolled sell coins")


func test_empty_creel_actions_refuse(t) -> void:
	var st := MoneySim.fresh_state(2000)
	var d: Dictionary = MoneySim.donate_fish(st)
	t.assert_true(not bool(d.get("ok", false)), "donate on empty creel reported ok")
	t.assert_eq(int(d.get("coins", -1)), 0, "donate on empty creel paid")
	t.assert_eq((st.get("creel") as Array).size(), 0, "donate on empty creel removed something")
	var s: Dictionary = MoneySim.sell_fish(st)
	t.assert_true(not bool(s.get("ok", false)), "sell on empty creel reported ok")
	t.assert_eq(int(s.get("coins", -1)), 0, "sell on empty creel paid")
	t.assert_eq((st.get("creel") as Array).size(), 0, "sell on empty creel removed something")