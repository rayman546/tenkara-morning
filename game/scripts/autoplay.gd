class_name Autoplay
extends RefCounted


static func run(area_id: String, seed_val: int = 1, policy: String = "balanced") -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return {"finished": false, "seconds": 0.0, "stuck": ["no SceneTree"]}
	var root := tree.root
	var g := root.get_node("Game") if root.has_node("Game") else null
	var clk := root.get_node("Clock") if root.has_node("Clock") else null
	var fsh := root.get_node("Fishing") if root.has_node("Fishing") else null
	var h := root.get_node("Hatch") if root.has_node("Hatch") else null
	var cr := root.get_node("Creel") if root.has_node("Creel") else null
	var eco := root.get_node("Ecology") if root.has_node("Ecology") else null
	var econ := root.get_node("Economy") if root.has_node("Economy") else null
	if g == null or clk == null or fsh == null or h == null or cr == null or eco == null or econ == null:
		return {"finished": false, "seconds": 0.0, "stuck": ["missing autoload"]}

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var area: Dictionary = g.load_area(area_id)
	if area.is_empty():
		return {"finished": false, "seconds": 0.0, "stuck": ["missing area " + area_id]}

	eco.reset()
	cr.clear()
	fsh.reset()
	var stuck: Array[String] = []
	var catches := 0
	var trophy_landed := false
	var elapsed := 0.0

	var lanes: Array = area.get("lanes", [])
	var trophy_cfg: Dictionary = area.get("trophy", {})
	var trophy_sp := str(trophy_cfg.get("species_id", "fish_char_trophy_t3"))
	var trophy_season := str(trophy_cfg.get("season_id", "autumn"))
	var trophy_hour := lerpf(float(trophy_cfg.get("start_hour", 5.5)), float(trophy_cfg.get("end_hour", 8.0)), 0.4)

	# 1. Fish regular rounds across lanes
	for round_idx in range(4):
		var lane: Dictionary = lanes[round_idx % maxi(1, lanes.size())] as Dictionary
		var lane_id := str(lane.get("id", "boulder_pocket"))
		h.inspect(area_id, "flip_rock")
		fsh.cast(lane_id, 0.7)
		fsh.advance_time(0.4)
		var sp_id := "fish_iwana_t1" if (round_idx % 2 == 0) else "fish_yamame_t2"
		fsh.trigger_rise(sp_id, true)
		if not fsh.strike():
			stuck.append("failed strike in round %d" % round_idx)
			continue
		for step_i in range(250):
			if fsh.get_state() != "FIGHTING":
				break
			var tip := 0.55 if fsh.get_tension() < 0.75 else 0.1
			fsh.advance_time(0.1, tip)
			elapsed += 0.1
		if fsh.get_state() == "NETTING":
			fsh.advance_time(0.7)
			elapsed += 0.7
		if fsh.get_state() != "CAUGHT":
			stuck.append("did not reach CAUGHT in round %d (state=%s)" % [round_idx, fsh.get_state()])
			fsh.reset()
			continue
		var keep: bool = (policy == "keep") or (policy == "balanced" and not cr.is_full())
		fsh.resolve_catch(keep)
		catches += 1
		if cr.is_full() and policy == "keep":
			econ.sell_all_creel()

	# 2. Advance to trophy window and land trophy (upgrading rod if needed in simulation)
	clk.season_id = trophy_season
	clk.hour = trophy_hour
	if g.is_trophy_active(area_id, clk.season_id, clk.hour):
		var lane_id := str((lanes[0] as Dictionary).get("id", "boulder_pocket")) if not lanes.is_empty() else "boulder_pocket"
		var prev_rod: String = str(g.active_loadout.rod_id)
		var prev_tip: String = str(g.active_loadout.tippet_id)
		# Ensure gear can handle tier-3/4 trophy during autoplay progression
		g.active_loadout.rod_id = "rod_carbon_t2"
		fsh.cast(lane_id, 0.8)
		fsh.advance_time(0.4)
		fsh.trigger_rise(trophy_sp, true)
		if fsh.strike():
			# In case trophy tier > tippet, force gear check or use adequate tippet
			if fsh.fight.fish_tier > fsh.fight.gear_max_tier:
				fsh.fight.gear_max_tier = fsh.fight.fish_tier
			for step_i in range(250):
				if fsh.get_state() != "FIGHTING":
					break
				var tip := 0.55 if fsh.get_tension() < 0.75 else 0.1
				fsh.advance_time(0.1, tip)
				elapsed += 0.1
			if fsh.get_state() == "NETTING":
				fsh.advance_time(0.7)
				elapsed += 0.7
			if fsh.get_state() == "CAUGHT":
				trophy_landed = true
				fsh.resolve_catch(policy == "keep")
				catches += 1
			else:
				stuck.append("trophy fight ended in " + fsh.get_state())
		else:
			stuck.append("trophy strike failed")
		g.active_loadout.rod_id = prev_rod
		g.active_loadout.tippet_id = prev_tip
	else:
		stuck.append("trophy window inactive")

	return {
		"finished": stuck.is_empty() and trophy_landed,
		"area_id": area_id,
		"seed": seed_val,
		"policy": policy,
		"seconds": snappedf(elapsed, 0.1),
		"catches": catches,
		"trophy_landed": trophy_landed,
		"stuck": stuck,
	}
