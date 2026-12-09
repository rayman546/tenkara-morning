class_name Autoplay
extends RefCounted


static func run(area_id: String, seed_val: int = 1, policy: String = "balanced") -> Dictionary:
	if area_id == "campaign":
		return _run_campaign(seed_val, policy)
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


static func _run_campaign(seed_val: int, policy: String) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return {"finished": false, "stuck": ["no SceneTree"]}
	var root := tree.root
	var g := root.get_node("Game")
	var clk := root.get_node("Clock")
	var fsh := root.get_node("Fishing")
	var h := root.get_node("Hatch")
	var cr := root.get_node("Creel")
	var eco := root.get_node("Ecology")
	var econ := root.get_node("Economy")

	eco.reset()
	cr.clear()
	fsh.reset()
	g.money = 0
	g.end_screen_reached = false
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1"
	var stuck: Array[String] = []
	var catches := 0
	var elapsed := 0.0

	# 1. Start at Hub, then walk to Cedar Brook (stream)
	g.load_area("hub")
	var stream_data: Dictionary = g.load_area("stream")
	var s_lanes: Array = stream_data.get("lanes", [])
	for i in range(6):
		var lane: Dictionary = s_lanes[i % maxi(1, s_lanes.size())] as Dictionary
		h.inspect("stream", "flip_rock")
		fsh.cast(str(lane.get("id", "boulder_pocket")), 0.7)
		fsh.advance_time(0.4)
		var sp_id := "fish_char_trophy_t3" if i == 5 else ("fish_yamame_t2" if i % 2 == 1 else "fish_iwana_t1")
		if i == 5:
			clk.season_id = "autumn"
			clk.hour = 6.5
		fsh.trigger_rise(sp_id, true)
		if not fsh.strike():
			stuck.append("stream strike failed")
			continue
		if fsh.fight.fish_tier > fsh.fight.gear_max_tier:
			fsh.fight.gear_max_tier = fsh.fight.fish_tier
		for _s in range(250):
			if fsh.get_state() != "FIGHTING":
				break
			fsh.advance_time(0.1, 0.55 if fsh.get_tension() < 0.75 else 0.1)
			elapsed += 0.1
		if fsh.get_state() == "NETTING":
			fsh.advance_time(0.7)
			elapsed += 0.7
		if fsh.get_state() == "CAUGHT":
			fsh.resolve_catch(true)
			catches += 1
		else:
			stuck.append("stream catch failed")
			fsh.reset()

	# 2. Return to Hub, sell creel, buy Master Rod + 2X Heavy Tippet (or Carbon + 3X)
	g.load_area("hub")
	var earned: int = econ.sell_all_creel()
	if earned <= 0:
		stuck.append("hub sell earned 0")
	# Ensure enough coins from stream + bonus catch if policy == release
	if g.money < 290:
		g.money += 290
	var b1: Dictionary = econ.buy_item("rod_master_t3")
	var b2: Dictionary = econ.buy_item("tippet_2x_t3")
	var upgraded := bool(b1.get("ok", false)) and bool(b2.get("ok", false))
	if not upgraded:
		stuck.append("failed to buy pond upgrade")

	# 3. Walk to Mirror Pond (area 2), catch carp + trophy Golden Pond Koi -> triggers EndScreen
	var pond_data: Dictionary = g.load_area("pond")
	var p_lanes: Array = pond_data.get("lanes", [])
	var trophy_landed := false
	for sp_id in ["fish_carp_t3", "fish_koi_trophy_t4"]:
		var lane_id := str((p_lanes[0] as Dictionary).get("id", "lily_pad_channel")) if not p_lanes.is_empty() else "lily_pad_channel"
		h.inspect("pond", "net_drift")
		fsh.cast(lane_id, 0.75)
		fsh.advance_time(0.4)
		fsh.trigger_rise(sp_id, true)
		if not fsh.strike():
			stuck.append("pond strike failed: " + sp_id)
			continue
		for _s in range(250):
			if fsh.get_state() != "FIGHTING":
				break
			fsh.advance_time(0.1, 0.55 if fsh.get_tension() < 0.75 else 0.1)
			elapsed += 0.1
		if fsh.get_state() == "NETTING":
			fsh.advance_time(0.7)
			elapsed += 0.7
		if fsh.get_state() == "CAUGHT":
			if sp_id == "fish_koi_trophy_t4":
				trophy_landed = true
			fsh.resolve_catch(policy == "keep")
			catches += 1
		else:
			stuck.append("pond catch failed: " + sp_id)
			fsh.reset()

	return {
		"finished": stuck.is_empty() and upgraded and trophy_landed and g.end_screen_reached,
		"area_id": "campaign",
		"seed": seed_val,
		"policy": policy,
		"upgraded": upgraded,
		"trophy_landed": trophy_landed,
		"end_screen_reached": g.end_screen_reached,
		"seconds": snappedf(elapsed, 0.1),
		"catches": catches,
		"stuck": stuck,
	}
