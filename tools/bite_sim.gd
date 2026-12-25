extends SceneTree
# Zone bite simulation (docs/design/2026-12-25-zone-ecology.md build step 5).
# Headless SceneTree script: godot --headless --path . -s tools/bite_sim.gd
# Optional base-seed override: append "-- <int>" after the script path.
# For every water x season x day x hour point: clear weather, starting stock
# (Ecology.reset()), RNG seeded with hash([base seed, area, season, day,
# hour]) so every point draws an independent sequence and a re-run with the
# same base seed replays identically. Fishing._pick_natural_species called
# PICKS_PER_POINT times with Game.current_area_data set to the area under
# test. Prints one JSON line per area+season with each species' share, plus
# the trophy's in-window picks / total / rate, then exits 0.
# 1400 picks x 3 days = 4200 picks inside the sparsest trophy window (one
# hour x 3 days), enough to measure a 3% rate to about half a percentage
# point; the floor is 4000 in-window picks per trophy and season.

const PICKS_PER_POINT := 1400
const FIXED_SEED := 20261225
const AREAS := ["stream2", "circumference_pond", "cascade_steps", "reed_marsh", "terraced_pool"]
const SEASONS := ["spring", "autumn"]
const DAYS := [3, 8, 13]
# Three hours cover every trophy window (inclusive ends): 5.5 sits inside the
# 05:00-08:00 windows, 20.0 inside 17:00-20:00 and 20:00-24:00, and 13.0
# samples midday (inside circumference_pond's 05:00-20:00 window). The
# sparsest window still gets 1 hour x 3 days x 1400 = 4200 in-window picks
# (floor: 4000).
const HOURS := [5.5, 13.0, 20.0]

var _elapsed: float = 0.0
var _done: bool = false
var _base_seed: int = FIXED_SEED


func _initialize() -> void:
	call_deferred("_run")


func _process(delta: float) -> bool:
	_elapsed += delta
	if not _done and _elapsed >= 480.0:
		printerr("BITE SIM TIMEOUT after 480s")
		_done = true
		quit(2)
		return true
	return false


func _node(node_name: String) -> Node:
	return root.get_node(node_name) if root.has_node(node_name) else null


func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		var text := str(arg)
		if text.is_valid_int():
			_base_seed = int(text)
			break
	print("BITE SIM base seed ", _base_seed)
	var g := _node("Game")
	var fsh := _node("Fishing")
	var clk := _node("Clock")
	var wx := _node("Weather")
	var eco := _node("Ecology")
	if g == null or fsh == null or clk == null or wx == null or eco == null:
		printerr("BITE SIM missing autoload (Game/Fishing/Clock/Weather/Ecology)")
		_done = true
		quit(1)
		return
	wx.call("set_override", "clear")
	# Every trophy window must contain at least one simulated hour, else its
	# in-window rate would be measured on zero picks.
	for area_id in AREAS:
		var t: Dictionary = DataLoader.load_area(area_id).get("trophy", {})
		if t.is_empty():
			continue
		var covered := false
		for hour in HOURS:
			if float(t.get("start_hour", 0.0)) <= hour and hour <= float(t.get("end_hour", 24.0)):
				covered = true
		if not covered:
			printerr("BITE SIM no simulated hour inside trophy window of %s" % area_id)
			_done = true
			quit(1)
			return
	for area_id in AREAS:
		for season in SEASONS:
			_simulate_area_season(g, fsh, clk, eco, area_id, season)
	_done = true
	quit(0)


func _simulate_area_season(g: Node, fsh: Node, clk: Node, eco: Node, area_id: String, season: String) -> void:
	g.call("load_area", area_id)
	eco.call("reset")
	var counts: Dictionary = {}
	var total: int = 0
	for day in DAYS:
		for hour in HOURS:
			clk.season_id = season
			clk.day = day
			clk.hour = hour
			# Independent dice per point: the seed mixes in area, season, day
			# and hour, so no point repeats another point's random stream.
			fsh.set_seed(hash([_base_seed, area_id, season, day, hour]))
			for _i in range(PICKS_PER_POINT):
				# No reset() per pick: reset() only writes fields this pick
				# never reads (the RNG stream is untouched), so dropping it
				# keeps the measurement identical and the run fast.
				var sp_id := str(fsh._pick_natural_species(area_id))
				counts[sp_id] = int(counts.get(sp_id, 0)) + 1
				total += 1
	var shares: Dictionary = {}
	for sp_id in counts:
		shares[sp_id] = round(float(counts[sp_id]) / float(total) * 10000.0) / 10000.0
	var out: Dictionary = {
		"area": area_id,
		"season": season,
		"picks": total,
		"counts": counts,
		"shares": shares,
	}
	var trophy: Dictionary = g.get("current_area_data").get("trophy", {})
	if not trophy.is_empty():
		var in_window_hours := 0
		for hour in HOURS:
			if float(trophy.get("start_hour", 0.0)) <= hour and hour <= float(trophy.get("end_hour", 24.0)):
				in_window_hours += 1
		var in_window_total := in_window_hours * DAYS.size() * PICKS_PER_POINT
		var season_open := false
		if trophy.has("seasons"):
			season_open = (trophy["seasons"] as Array).has(season)
		else:
			season_open = str(trophy.get("season_id", "")) == season
		var trophy_picks := int(counts.get(str(trophy.get("species_id", "")), 0))
		var rate: Variant = null
		if season_open and in_window_total > 0:
			rate = round(float(trophy_picks) / float(in_window_total) * 10000.0) / 100.0
		out["trophy"] = {
			"species_id": str(trophy.get("species_id", "")),
			"season_open": season_open,
			"in_window_picks": trophy_picks,
			"in_window_total": in_window_total,
			"rate_pct": rate,
		}
	print(JSON.stringify(out))