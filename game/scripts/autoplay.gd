class_name Autoplay
extends RefCounted


## Living world: Hana's counter has hours (data in data/npc/fishmonger.json).
## Sell only at open hours, through the real paths: the bed path
## (Clock.apply_sleep) covers the night closure and Clock.advance (the same
## call the game loop ticks) covers the short stretch left before opening.
## Never a debug bypass flag.
static func _sell_creel(econ: Node, clk: Node) -> int:
	if econ != null and clk != null and not bool(econ.is_market_open(float(clk.hour))):
		clk.call("apply_sleep", float(clk.hour))
		var day_len := 1008.0
		var root := (Engine.get_main_loop() as SceneTree).root
		var g := root.get_node_or_null("Game") if root != null else null
		if g != null:
			day_len = float(g.get("tuning").get("day_length_seconds", 1008.0))
		var guard := 0
		while not bool(econ.is_market_open(float(clk.hour))) and guard < 48:
			clk.advance(day_len / 24.0)
			guard += 1
	return int(econ.sell_all_creel())


static func run(area_id: String, seed_val: int = 1, policy: String = "balanced") -> Dictionary:
	if area_id.begins_with("natural:"):
		return _run_natural_area(area_id.substr("natural:".length()), seed_val, policy)
	if area_id == "campaign":
		return _run_campaign(seed_val, policy)
	if area_id == "natural" or area_id == "--natural":
		return _run_natural(seed_val, policy)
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
	g.money = 0
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1"
	var stuck: Array[String] = []
	var catches := 0
	var trophy_landed := false
	var elapsed := 0.0

	var lanes: Array = area.get("lanes", [])
	if lanes.is_empty():
		# Lane-less areas (town, interiors): nowhere to fish — return the
		# verdict instead of indexing lanes[0] out of bounds.
		return {"finished": false, "seconds": 0.0, "stuck": ["no lanes"]}
	var trophy_cfg: Dictionary = area.get("trophy", {})
	var trophy_sp := str(trophy_cfg.get("species_id", "fish_char_trophy_t3"))
	var trophy_season := str(trophy_cfg.get("season_id", "autumn"))
	var trophy_hour := lerpf(float(trophy_cfg.get("start_hour", 5.5)), float(trophy_cfg.get("end_hour", 8.0)), 0.4)

	var round_idx := 0
	while (g.money + cr.count() * 14) < 170 and round_idx < 40 and stuck.is_empty():
		var lane: Dictionary = lanes[rng.randi_range(0, maxi(0, lanes.size() - 1))] as Dictionary
		var lane_id := str(lane.get("id", "deep_pool"))
		h.inspect(area_id, "flip_rock")
		fsh.cast(lane_id, 0.7)
		fsh.advance_time(0.4)
		var sp_id := "fish_iwana_t1" if (round_idx % 2 == 0) else "fish_yamame_t2"
		fsh.trigger_rise(sp_id, true)
		if not fsh.strike():
			stuck.append("failed strike in round %d" % round_idx)
			break
		for step_i in range(400):
			if fsh.get_state() != "FIGHTING":
				break
			var rod := 0.0 if fsh.is_fish_surging() else -float(fsh.get_fish_run_dir())
			fsh.advance_time(0.1, rod)
			elapsed += 0.1
		if fsh.get_state() == "NETTING":
			fsh.advance_time(0.7)
			elapsed += 0.7
		if fsh.get_state() != "CAUGHT":
			stuck.append("did not reach CAUGHT in round %d (state=%s)" % [round_idx, fsh.get_state()])
			fsh.reset()
			break
		var keep: bool = (policy == "keep") or (policy == "balanced" and not cr.is_full())
		if policy == "release":
			keep = false
		fsh.resolve_catch(keep)
		catches += 1
		if cr.is_full():
			_sell_creel(econ, clk)
		round_idx += 1

	if cr.count() > 0:
		_sell_creel(econ, clk)
	if g.money >= 170:
		econ.buy_item("rod_carbon_t2")
		econ.buy_item("tippet_3x_t2")

	clk.season_id = trophy_season
	clk.hour = trophy_hour
	if g.is_trophy_active(area_id, clk.season_id, clk.hour):
		var lane_id := str((lanes[0] as Dictionary).get("id", "deep_pool")) if not lanes.is_empty() else "deep_pool"
		fsh.cast(lane_id, 0.8)
		fsh.advance_time(0.4)
		fsh.trigger_rise(trophy_sp, true)
		if fsh.strike():
			for step_i in range(400):
				if fsh.get_state() != "FIGHTING":
					break
				var rod := 0.0 if fsh.is_fish_surging() else -float(fsh.get_fish_run_dir())
				fsh.advance_time(0.1, rod)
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
		"cheats_used": false,
		"stuck": stuck,
	}


static func _fish_one(fsh: Node, h: Node, area_id: String, lane_id: String, sp_id: String, eco: Node, elapsed_ref: Array[float], stuck: Array[String]) -> bool:
	h.inspect(area_id, "flip_rock")
	# Living world: stock (in (0,1]) drives the simulated wait, floored so an
	# absent stock never hangs the bot.
	var bite_mul: float = maxf(0.15, float(eco.stock(area_id, sp_id)))
	var wait_s: float = 12.0 / bite_mul
	elapsed_ref[0] += wait_s
	fsh.cast(lane_id, 0.7)
	fsh.advance_time(0.4)
	fsh.trigger_rise(sp_id, true)
	if not fsh.strike():
		stuck.append("strike failed on " + sp_id)
		return false
	for _s in range(400):
		if fsh.get_state() != "FIGHTING":
			break
		var rod := 0.0 if fsh.is_fish_surging() else -float(fsh.get_fish_run_dir())
		fsh.advance_time(0.1, rod)
		elapsed_ref[0] += 0.1
	if fsh.get_state() == "NETTING":
		fsh.advance_time(0.7)
		elapsed_ref[0] += 0.7
	if fsh.get_state() != "CAUGHT":
		stuck.append("fight ended in %s on %s" % [fsh.get_state(), sp_id])
		fsh.reset()
		return false
	return true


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

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val

	eco.reset()
	cr.clear()
	fsh.reset()
	g.money = 0
	g.end_screen_reached = false
	g.free_play = false
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1"
	g.owned_items.assign(["rod_bamboo_t1", "line_level_t1", "tippet_4x_t1", "fly_kebari_t1"])

	var stuck: Array[String] = []
	var catches := 0
	var kept_count := 0
	var elapsed_ref: Array[float] = [0.0]

	# 1. Hub -> Cedar Brook: fish tier-1/tier-2 species honestly until we can afford Master Rod (200) + 2X Tippet (90) = 290
	g.load_area("town")
	var stream_data: Dictionary = g.load_area("stream2")
	var s_lanes: Array = stream_data.get("lanes", [])
	var max_rounds := 100
	var round_i := 0
	while (g.money + cr.count() * 14) < 290 and round_i < max_rounds and stuck.is_empty():
		var lane: Dictionary = s_lanes[rng.randi_range(0, maxi(0, s_lanes.size() - 1))] as Dictionary
		var lane_id := str(lane.get("id", "deep_pool"))
		var sp_id := "fish_yamame_t2" if (rng.randf() < 0.55) else "fish_iwana_t1"
		if _fish_one(fsh, h, "stream", lane_id, sp_id, eco, elapsed_ref, stuck):
			var do_keep: bool = (policy == "keep") or (policy == "balanced" and not cr.is_full())
			if policy == "release":
				do_keep = false
			fsh.resolve_catch(do_keep)
			catches += 1
			if do_keep:
				kept_count += 1
			if do_keep and cr.is_full():
				g.load_area("town")
				_sell_creel(econ, clk)
				if g.money < 290:
					g.load_area("stream2")
		round_i += 1

	# 2. Return to Hub, sell any remaining creel, buy Master Rod (200) + 2X Heavy Tippet (90)
	g.load_area("town")
	if cr.count() > 0:
		_sell_creel(econ, clk)
	var b1: Dictionary = econ.buy_item("rod_master_t3")
	var b2: Dictionary = econ.buy_item("tippet_2x_t3")
	var upgraded := bool(b1.get("ok", false)) and bool(b2.get("ok", false))
	if not upgraded:
		stuck.append("failed to buy pond upgrade (money=%d)" % g.money)

	# 3. Walk to Mirror Pond (area 2), catch carp + trophy Golden Pond Koi -> triggers EndScreen
	var pond_data: Dictionary = g.load_area("pond")
	var p_lanes: Array = pond_data.get("lanes", [])
	clk.season_id = "spring"
	clk.hour = 7.0
	var trophy_landed := false
	for sp_id in ["fish_carp_t3", "fish_koi_trophy_t4"]:
		var lane_id := str((p_lanes[rng.randi_range(0, maxi(0, p_lanes.size() - 1))] as Dictionary).get("id", "lily_pad_channel")) if not p_lanes.is_empty() else "lily_pad_channel"
		if _fish_one(fsh, h, "pond", lane_id, sp_id, eco, elapsed_ref, stuck):
			var do_keep: bool = (policy == "keep") or (policy == "balanced")
			if policy == "release":
				do_keep = false
			if sp_id == "fish_koi_trophy_t4":
				trophy_landed = true
			fsh.resolve_catch(do_keep)
			catches += 1
			if do_keep:
				kept_count += 1

	return {
		"mode": "scripted",
		"finished": stuck.is_empty() and upgraded and trophy_landed and g.end_screen_reached,
		"area_id": "campaign",
		"seed": seed_val,
		"policy": policy,
		"upgraded": upgraded,
		"trophy_landed": trophy_landed,
		"end_screen_reached": g.end_screen_reached,
		"seconds": snappedf(elapsed_ref[0], 0.1),
		"catches": catches,
		"kept_count": kept_count,
		"cheats_used": false,
		"stuck": stuck,
	}


static func _natural_point_in_lane(lane: Dictionary, rng: RandomNumberGenerator) -> Vector3:
	var pts: Array = lane.get("points", [])
	var px := 0.0
	var pz := -2.5
	if pts.size() >= 2:
		var idx := rng.randi_range(0, pts.size() - 2)
		var a: Array = pts[idx]
		var b: Array = pts[idx + 1]
		var u := rng.randf_range(0.2, 0.8)
		px = lerpf(float(a[0]), float(b[0]), u)
		pz = lerpf(float(a[1]), float(b[1]), u)
	else:
		var p: Array = lane.get("pos", [0.0, -0.04, -2.5])
		px = float(p[0])
		pz = float(p[2])
	var jitter := float(lane.get("width", 1.1)) * 0.2
	px += rng.randf_range(-jitter, jitter)
	pz += rng.randf_range(-jitter, jitter)
	return Vector3(px, float(lane.get("pos", [0.0, -0.04, 0.0])[1]), pz)


## Bank stand for areas without wade_bounds (stream2): stand a couple of
## metres outside the water rectangle nearest the lane target, so the cast
## point is within reach of real water. Returns Vector3.ZERO when the area
## has no matching waters[] rectangle.
static func _natural_bank_stand(area: Dictionary, target: Vector3) -> Vector3:
	var waters: Array = area.get("waters", [])
	for raw in waters:
		var w := raw as Dictionary
		var min_x := float(w.get("min_x", 0.0))
		var max_x := float(w.get("max_x", 0.0))
		var min_z := float(w.get("min_z", 0.0))
		var max_z := float(w.get("max_z", 0.0))
		if min_x >= max_x or min_z >= max_z:
			continue
		if target.x < min_x - 0.5 or target.x > max_x + 0.5 or target.z < min_z - 0.5 or target.z > max_z + 0.5:
			continue
		var d_left := target.x - min_x
		var d_right := max_x - target.x
		var d_near := target.z - min_z
		var d_far := max_z - target.z
		var m := minf(minf(d_left, d_right), minf(d_near, d_far))
		var sx := target.x
		var sz := target.z
		if m == d_near:
			sz = min_z - 2.0
		elif m == d_far:
			sz = max_z + 2.0
		elif m == d_left:
			sx = min_x - 2.0
		else:
			sx = max_x + 2.0
		var b: Dictionary = area.get("bounds", {})
		sx = clampf(sx, float(b.get("min_x", sx)), float(b.get("max_x", sx)))
		sz = clampf(sz, float(b.get("min_z", sz)), float(b.get("max_z", sz)))
		return Vector3(sx, 0.0, sz)
	return Vector3.ZERO


static func _natural_stand_pos(area: Dictionary, rng: RandomNumberGenerator, lane_x: float) -> Vector3:
	var b: Dictionary = area.get("bounds", {})
	var wb: Dictionary = area.get("wade_bounds", {})
	var use_wade := (not wb.is_empty()) and rng.randf() < 0.5
	var min_x := float(wb.get("min_x", b.get("min_x", -5.0))) if use_wade else float(b.get("min_x", -5.0))
	var max_x := float(wb.get("max_x", b.get("max_x", 5.0))) if use_wade else float(b.get("max_x", 5.0))
	var x := clampf(lane_x + rng.randf_range(-1.2, 1.2), min_x, max_x)
	var z := float(wb.get("min_z", -1.2)) + 0.15 if use_wade else float(b.get("min_z", -0.35)) + 0.15
	return Vector3(x, 0.0, z)


## Natural aim target for one cast (docs/design/2026-12-22-two-view-camera-fish-shadows.md):
## when the area's fish shadows are active, the nearest visible shadow within reach of the
## stand point; otherwise the lane target as before (waters without shadows keep today's
## behaviour; no RNG is consumed here).
static func _natural_aim_target(fsh: Node, stand_pos: Vector3, lane_target: Vector3) -> Vector3:
	var sm := fsh.get("shadows") as FishShadows
	if sm != null:
		var near: Dictionary = sm.nearest(stand_pos, fsh.get_reach())
		if not near.is_empty():
			return near["pos"] as Vector3
	return lane_target


static func _natural_fish_once(fsh: Node, rng: RandomNumberGenerator, area: Dictionary, elapsed_ref: Array[float], snaps_ref: Array[int]) -> String:
	var lanes: Array = area.get("lanes", [])
	var reach: float = fsh.get_reach()
	var lane: Dictionary = lanes[rng.randi_range(0, maxi(0, lanes.size() - 1))] as Dictionary
	var raw_target: Vector3 = _natural_point_in_lane(lane, rng)
	var stand_pos: Vector3 = _natural_stand_pos(area, rng, raw_target.x)
	raw_target = _natural_aim_target(fsh, stand_pos, raw_target)
	if Vector2(raw_target.x - stand_pos.x, raw_target.z - stand_pos.z).length() > reach:
		# Areas without wade_bounds (stream2): stand on the bank beside the
		# water rectangle that holds the lane target.
		var bank_pos := _natural_bank_stand(area, raw_target)
		if bank_pos != Vector3.ZERO:
			stand_pos = bank_pos
		else:
			var wb: Dictionary = area.get("wade_bounds", {})
			var b: Dictionary = area.get("bounds", {})
			var wx := clampf(raw_target.x, float(wb.get("min_x", b.get("min_x", -5.0))), float(wb.get("max_x", b.get("max_x", 5.0))))
			var wz := float(wb.get("min_z", b.get("min_z", -0.35))) + 0.15
			stand_pos = Vector3(wx, 0.0, wz)
	var target_pos: Vector3 = fsh.clamp_aim_point(stand_pos, raw_target, reach, area)
	fsh.lock_aim(stand_pos, target_pos)
	fsh.start_swing()
	var beat_s := float(fsh._tuning().get("cast_beat_seconds", 0.65))
	var roll := rng.randf()
	var hold_s := beat_s * 2.0 if roll < 0.50 else (beat_s * 2.0 - 0.22 if roll < 0.85 else beat_s * 3.0)
	fsh.advance_time(hold_s)
	elapsed_ref[0] += hold_s
	fsh.release_swing(stand_pos)
	if fsh.active_lane_id == "":
		fsh.cancel_aim()
		return "missed"
	# Hold the rod tip at the drag band midpoint so the drift stays clean.
	var tip_t: Dictionary = fsh._tuning()
	var band_mid: float = (float(tip_t.get("drag_tip_band_low", 0.55)) + float(tip_t.get("drag_tip_band_high", 0.85))) * 0.5
	fsh.set_rod_tip_height(band_mid)
	var wait_steps := 0
	var sasoi_done := false
	while fsh.get_state() != "RISING" and wait_steps < 200:
		fsh.advance_time(0.25)
		elapsed_ref[0] += 0.25
		wait_steps += 1
		if not sasoi_done and wait_steps == 4:
			var d: Object = fsh.get("drift")
			if d != null and float(d.get("current_speed")) <= 0.85:
				fsh.sasoi_pulse()
				sasoi_done = true
	if fsh.get_state() != "RISING":
		fsh.reset()
		return "no_rise"
	if not fsh.strike():
		return "missed"
	var rod_cmd := 0.0
	for s_i in range(450):
		if fsh.get_state() != "FIGHTING":
			break
		if s_i % 2 == 0:
			if fsh.is_fish_surging():
				rod_cmd = -float(fsh.get_fish_run_dir()) if rng.randf() < 0.15 else 0.0
			else:
				rod_cmd = -float(fsh.get_fish_run_dir())
		fsh.advance_time(0.1, rod_cmd)
		elapsed_ref[0] += 0.1
	if fsh.get_state() == "NETTING":
		fsh.advance_time(0.7)
		elapsed_ref[0] += 0.7
	if fsh.get_state() == "CAUGHT":
		return "caught"
	if fsh.last_escape_message != "":
		snaps_ref[0] += 1
	fsh.reset()
	return "snapped"


## Natural single-area run (shadow play, docs/art/look-notes/shadow-play.md):
## spawn in <area_id>, hunt its fish shadows with honest casts (no trigger_rise, no
## cheats) until 20 catches or 30 game-minutes of play. No trophy gate. Verdict fields:
## casts, catches, from_shadow, hidden, snaps, dead_drifts, per-species lengths
## min/mean/max, income, stuck. Waters without shadows fall back to lane aiming.
const NATURAL_AREA_MAX_CATCHES := 20
const NATURAL_AREA_MAX_SECONDS := 1800.0
const NATURAL_AREA_MAX_ROUNDS := 300


## Walk toward target_xz in 0.25 m AreaGeo steps until within reach (or stuck).
## Shadows wander while we walk, so the caller re-checks reach afterwards.
static func _natural_area_walk(geo: AreaGeo, fsh: Node, stand_pos: Vector3, target_xz: Vector2, reach: float, elapsed_ref: Array[float]) -> Vector3:
	var steps := 0
	while steps < 80:
		var to := target_xz - Vector2(stand_pos.x, stand_pos.z)
		if to.length() <= reach:
			break
		var dir := to.normalized()
		var next := geo.move(stand_pos, dir * 0.25)
		if next == stand_pos:
			next = geo.move(stand_pos, Vector2(-dir.y, dir.x) * 0.25)
		if next == stand_pos:
			next = geo.move(stand_pos, Vector2(dir.y, -dir.x) * 0.25)
		if next == stand_pos:
			break
		stand_pos = next
		steps += 1
		fsh.advance_time(0.2)
		elapsed_ref[0] += 0.2
	return stand_pos


static func _run_natural_area(area_id: String, seed_val: int, policy: String) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return {"mode": "natural_area", "finished": false, "area_id": area_id, "seed": seed_val,
			"casts": 0, "catches": 0, "kept_count": 0, "from_shadow": 0, "hidden": 0,
			"snaps": 0, "dead_drifts": 0, "lengths": {}, "income": 0, "cheats_used": false,
			"stuck": ["no SceneTree"]}
	var root := tree.root
	var g := root.get_node("Game")
	var clk := root.get_node("Clock")
	var fsh := root.get_node("Fishing")
	var cr := root.get_node("Creel")
	var eco := root.get_node("Ecology")
	var econ := root.get_node("Economy")

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	fsh.set_seed(seed_val)
	fsh.natural_bites_enabled = true

	eco.reset()
	cr.clear()
	fsh.reset()
	# reset() keeps _clock_s (the spook-window time base) running, so real frames
	# processed before the bot starts leak into bite timers. Zero it for a clean run.
	fsh.set("_clock_s", 0.0)
	g.money = 0
	g.end_screen_reached = false
	g.free_play = false
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1"
	g.owned_items.assign(["rod_bamboo_t1", "line_level_t1", "tippet_4x_t1", "fly_kebari_t1"])
	clk.season_id = "spring"
	clk.hour = 7.0
	clk.day = 1

	var area: Dictionary = g.load_area(area_id)
	if area.is_empty():
		return {"mode": "natural_area", "finished": false, "area_id": area_id, "seed": seed_val,
			"policy": policy, "seconds": 0.0, "casts": 0, "catches": 0, "kept_count": 0,
			"from_shadow": 0, "hidden": 0, "snaps": 0, "dead_drifts": 0,
			"mean_cast_to_bite_s": 0.0, "shadow_mismatches": 0, "lengths": {},
			"income": 0, "cheats_used": false, "stuck": ["missing area " + area_id]}
	fsh.ensure_shadows(area)
	var geo := AreaGeo.for_area(area)
	var spawn_arr: Array = area.get("spawn", [0.0, 0.0, 0.0])
	var stand_pos := Vector3(float(spawn_arr[0]), 0.0, float(spawn_arr[2]))
	var reach: float = fsh.get_reach()

	var stuck: Array[String] = []
	var elapsed_ref: Array[float] = [0.0]
	var casts := 0
	var catches := 0
	var kept_count := 0
	var from_shadow := 0
	var hidden := 0
	var snaps := 0
	var dead_drifts := 0
	var lengths: Dictionary = {}
	var no_target_rounds := 0
	var round_i := 0
	var bites := 0
	var bite_wait_sum := 0.0
	var shadow_mismatches := 0
	while catches < NATURAL_AREA_MAX_CATCHES and elapsed_ref[0] < NATURAL_AREA_MAX_SECONDS \
			and stuck.is_empty() and round_i < NATURAL_AREA_MAX_ROUNDS:
		round_i += 1
		var sm := fsh.get("shadows") as FishShadows
		var aim := Vector3.ZERO
		if sm != null:
			# Hunt the nearest visible shadow; walk to it when out of reach.
			var near_any: Dictionary = sm.nearest(stand_pos, 100000.0)
			if near_any.is_empty():
				no_target_rounds += 1
				if no_target_rounds >= 30:
					stuck.append("no visible shadows after %d rounds" % round_i)
					break
				fsh.advance_time(5.0)
				elapsed_ref[0] += 5.0
				continue
			var np: Vector3 = near_any["pos"] as Vector3
			if Vector2(stand_pos.x - np.x, stand_pos.z - np.z).length() > reach:
				stand_pos = _natural_area_walk(geo, fsh, stand_pos, Vector2(np.x, np.z), reach, elapsed_ref)
				var near_reach: Dictionary = sm.nearest(stand_pos, reach)
				if near_reach.is_empty():
					no_target_rounds += 1
					if no_target_rounds >= 30:
						stuck.append("no shadow in reach after %d rounds" % round_i)
						break
					fsh.advance_time(5.0)
					elapsed_ref[0] += 5.0
					continue
				near_any = near_reach
			aim = near_any["pos"] as Vector3
		else:
			# Waters without shadows: honest lane fishing, as the natural
			# campaign leg does (bank stand when the lane point is out of reach).
			var lanes: Array = area.get("lanes", [])
			var lane: Dictionary = lanes[rng.randi_range(0, maxi(0, lanes.size() - 1))] as Dictionary
			var raw_target: Vector3 = _natural_point_in_lane(lane, rng)
			stand_pos = _natural_stand_pos(area, rng, raw_target.x)
			if Vector2(raw_target.x - stand_pos.x, raw_target.z - stand_pos.z).length() > reach:
				var bank_pos := _natural_bank_stand(area, raw_target)
				if bank_pos != Vector3.ZERO:
					stand_pos = bank_pos
				else:
					var wb: Dictionary = area.get("wade_bounds", {})
					var b: Dictionary = area.get("bounds", {})
					var wx := clampf(raw_target.x, float(wb.get("min_x", b.get("min_x", -5.0))), float(wb.get("max_x", b.get("max_x", 5.0))))
					var wz := float(wb.get("min_z", b.get("min_z", -0.35))) + 0.15
					stand_pos = Vector3(wx, 0.0, wz)
			aim = raw_target
		var target_pos: Vector3 = fsh.clamp_aim_point(stand_pos, aim, reach, area)
		fsh.lock_aim(stand_pos, target_pos)
		fsh.start_swing()
		var beat_s := float(fsh._tuning().get("cast_beat_seconds", 0.65))
		var roll := rng.randf()
		var hold_s := beat_s * 2.0 if roll < 0.50 else (beat_s * 2.0 - 0.22 if roll < 0.85 else beat_s * 3.0)
		fsh.advance_time(hold_s)
		elapsed_ref[0] += hold_s
		fsh.release_swing(stand_pos)
		if fsh.get_state() != "CASTING" and fsh.get_state() != "DRIFTING":
			fsh.cancel_aim()
			continue
		casts += 1
		# Hold the rod tip at the drag band midpoint so the drift stays clean.
		var tip_t: Dictionary = fsh._tuning()
		var band_mid: float = (float(tip_t.get("drag_tip_band_low", 0.55)) + float(tip_t.get("drag_tip_band_high", 0.85))) * 0.5
		fsh.set_rod_tip_height(band_mid)
		# Wait for a NATURAL bite only. A drift over 60 s with no bite timer
		# running (cast landed outside a lane) is a dead drift: cancel and count it.
		var wait_s := 0.0
		var sasoi_done := false
		var dead := false
		while (fsh.get_state() == "CASTING" or fsh.get_state() == "DRIFTING") and wait_s < 130.0:
			fsh.advance_time(0.25)
			elapsed_ref[0] += 0.25
			wait_s += 0.25
			if not sasoi_done and wait_s >= 1.0:
				var d: Object = fsh.get("drift")
				if d != null and float(d.get("current_speed")) <= 0.85:
					fsh.sasoi_pulse()
					sasoi_done = true
			if fsh.get_state() == "DRIFTING" and float(fsh.get("_drift_bite_timer")) <= 0.0:
				dead = true
				break
		if dead:
			dead_drifts += 1
			fsh.cancel_aim()
			continue
		if fsh.get_state() != "RISING":
			fsh.reset()
			continue
		bites += 1
		bite_wait_sum += wait_s
		# Shadow fidelity: the risen fish must be the very shadow that took it
		# (same species, same rolled length) — count any mismatch for the report.
		var rise_id_chk := int(fsh.get("_shadow_rise_id"))
		if rise_id_chk >= 0 and sm != null:
			for s_raw in sm.shadows():
				var s_chk := s_raw as Dictionary
				if int(s_chk["id"]) != rise_id_chk:
					continue
				if str(s_chk["species_id"]) != str(fsh.current_fish_id):
					shadow_mismatches += 1
				if not is_equal_approx(float(s_chk["length_cm"]), float(fsh.get("_rolled_length_cm"))):
					shadow_mismatches += 1
				break
		if not fsh.strike():
			fsh.reset()
			continue
		var rod_cmd := 0.0
		for s_i in range(450):
			if fsh.get_state() != "FIGHTING":
				break
			if s_i % 2 == 0:
				if fsh.is_fish_surging():
					rod_cmd = -float(fsh.get_fish_run_dir()) if rng.randf() < 0.15 else 0.0
				else:
					rod_cmd = -float(fsh.get_fish_run_dir())
			fsh.advance_time(0.1, rod_cmd)
			elapsed_ref[0] += 0.1
		if fsh.get_state() == "NETTING":
			fsh.advance_time(0.7)
			elapsed_ref[0] += 0.7
		if fsh.get_state() != "CAUGHT":
			if "snapped" in fsh.last_escape_message:
				snaps += 1
			fsh.reset()
			continue
		# Landed: a risen shadow id >= 0 means the fish was a visible shadow.
		if int(fsh.get("_shadow_rise_id")) >= 0:
			from_shadow += 1
		else:
			hidden += 1
		var rec: Dictionary = fsh.current_catch
		var sp_id := str(rec.get("species_id", "?"))
		var len_cm := float(rec.get("length_cm", 0.0))
		var bucket: Dictionary = lengths.get(sp_id, {"min": len_cm, "max": len_cm, "sum": 0.0, "n": 0})
		bucket["min"] = minf(float(bucket["min"]), len_cm)
		bucket["max"] = maxf(float(bucket["max"]), len_cm)
		bucket["sum"] = float(bucket["sum"]) + len_cm
		bucket["n"] = int(bucket["n"]) + 1
		lengths[sp_id] = bucket
		var keep := (catches % 2 == 0)
		fsh.resolve_catch(keep)
		catches += 1
		if keep:
			kept_count += 1
		if cr.is_full():
			_sell_creel(econ, clk)

	if cr.count() > 0:
		_sell_creel(econ, clk)
	var lengths_out: Dictionary = {}
	for sp_key in lengths.keys():
		var bkt: Dictionary = lengths[sp_key]
		var n := maxi(1, int(bkt["n"]))
		lengths_out[sp_key] = {
			"min": snappedf(float(bkt["min"]), 0.1),
			"mean": snappedf(float(bkt["sum"]) / float(n), 0.1),
			"max": snappedf(float(bkt["max"]), 0.1),
		}
	return {
		"mode": "natural_area",
		"finished": stuck.is_empty(),
		"area_id": area_id,
		"seed": seed_val,
		"policy": policy,
		"seconds": snappedf(elapsed_ref[0], 0.1),
		"casts": casts,
		"catches": catches,
		"kept_count": kept_count,
		"from_shadow": from_shadow,
		"hidden": hidden,
		"snaps": snaps,
		"dead_drifts": dead_drifts,
		"mean_cast_to_bite_s": snappedf(bite_wait_sum / maxf(1.0, float(bites)), 0.1),
		"shadow_mismatches": shadow_mismatches,
		"lengths": lengths_out,
		"income": int(g.money),
		"cheats_used": false,
		"stuck": stuck,
	}


static func _run_natural(seed_val: int, policy: String) -> Dictionary:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return {"mode": "natural", "finished": false, "stuck": ["no SceneTree"]}
	var root := tree.root
	var g := root.get_node("Game")
	var clk := root.get_node("Clock")
	var fsh := root.get_node("Fishing")
	var cr := root.get_node("Creel")
	var eco := root.get_node("Ecology")
	var econ := root.get_node("Economy")

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	fsh.set_seed(seed_val)
	fsh.natural_bites_enabled = true

	eco.reset()
	cr.clear()
	fsh.reset()
	g.money = 0
	g.end_screen_reached = false
	g.free_play = false
	g.active_loadout.rod_id = "rod_bamboo_t1"
	g.active_loadout.tippet_id = "tippet_4x_t1"
	g.owned_items.assign(["rod_bamboo_t1", "line_level_t1", "tippet_4x_t1", "fly_kebari_t1"])

	var stuck: Array[String] = []
	var catches := 0
	var kept_count := 0
	var snaps_ref: Array[int] = [0]
	var elapsed_ref: Array[float] = [0.0]

	# 1. Start at Hub -> Cedar Brook; fish naturally (no trigger_rise!) until >= 290 coins
	g.load_area("town")
	var stream_data: Dictionary = g.load_area("stream2")
	clk.season_id = "spring"
	clk.hour = 7.0
	var round_i := 0
	while (g.money + cr.count() * 6) < 290 and round_i < 160:
		var res: String = _natural_fish_once(fsh, rng, stream_data, elapsed_ref, snaps_ref)
		if res == "caught":
			var do_keep: bool = (policy == "keep") or (policy == "balanced" and not cr.is_full())
			if policy == "release":
				do_keep = false
			fsh.resolve_catch(do_keep)
			catches += 1
			if do_keep:
				kept_count += 1
			if do_keep and cr.is_full():
				g.load_area("town")
				_sell_creel(econ, clk)
				if g.money < 290:
					g.load_area("stream2")
		elif res == "no_rise":
			stuck.append("natural stream bite timeout")
			break
		round_i += 1

	# 2. Return to Hub, sell remaining creel, buy Master Rod + 2X Heavy Tippet
	g.load_area("town")
	if cr.count() > 0:
		_sell_creel(econ, clk)
	var b1: Dictionary = econ.buy_item("rod_master_t3")
	var b2: Dictionary = econ.buy_item("tippet_2x_t3")
	var upgraded := bool(b1.get("ok", false)) and bool(b2.get("ok", false))
	if not upgraded:
		stuck.append("natural failed upgrade (money=%d)" % g.money)

	# 3. Walk to Mirror Pond, fish naturally until Golden Pond Koi rises and lands -> EndScreen
	var pond_data: Dictionary = g.load_area("pond")
	clk.season_id = "spring"
	clk.hour = 7.0
	var trophy_landed := false
	var pond_rounds := 0
	while not trophy_landed and pond_rounds < 200 and stuck.is_empty():
		var pres: String = _natural_fish_once(fsh, rng, pond_data, elapsed_ref, snaps_ref)
		if pres == "caught":
			var sp_id := str(fsh.current_catch.get("species_id", ""))
			if sp_id == "fish_koi_trophy_t4":
				trophy_landed = true
			var do_keep: bool = (policy != "release")
			fsh.resolve_catch(do_keep)
			catches += 1
			if do_keep:
				kept_count += 1
		elif pres == "no_rise":
			stuck.append("natural pond bite timeout")
			break
		pond_rounds += 1

	return {
		"mode": "natural",
		"finished": stuck.is_empty() and upgraded and trophy_landed and g.end_screen_reached,
		"area_id": "natural",
		"seed": seed_val,
		"policy": policy,
		"upgraded": upgraded,
		"trophy_landed": trophy_landed,
		"end_screen_reached": g.end_screen_reached,
		"seconds": snappedf(elapsed_ref[0], 0.1),
		"catches": catches,
		"kept_count": kept_count,
		"snaps": snaps_ref[0],
		"cheats_used": false,
		"stuck": stuck,
	}
