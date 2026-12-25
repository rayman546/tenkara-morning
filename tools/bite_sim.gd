extends SceneTree
# Zone bite simulation (docs/design/2026-12-25-zone-ecology.md build step 5).
# Headless SceneTree script: godot --headless --path . -s tools/bite_sim.gd
# For every water x season x day x hour point: clear weather, starting stock
# (Ecology.reset()), fixed RNG seed, Fishing._pick_natural_species called 400
# times with Game.current_area_data set to the area under test. Prints one
# JSON line per area+season with each species' share, then exits 0.

const PICKS_PER_POINT := 400
const FIXED_SEED := 20261225
const AREAS := ["stream2", "circumference_pond", "cascade_steps", "reed_marsh", "terraced_pool"]
const SEASONS := ["spring", "autumn"]
const DAYS := [3, 8, 13]
const HOURS := [5.5, 9.0, 13.0, 18.0, 22.0]

var _elapsed: float = 0.0
var _done: bool = false


func _initialize() -> void:
	call_deferred("_run")


func _process(delta: float) -> bool:
	_elapsed += delta
	if not _done and _elapsed >= 120.0:
		printerr("BITE SIM TIMEOUT after 120s")
		_done = true
		quit(2)
		return true
	return false


func _node(node_name: String) -> Node:
	return root.get_node(node_name) if root.has_node(node_name) else null


func _run() -> void:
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
			fsh.call("set_seed", FIXED_SEED)
			for _i in range(PICKS_PER_POINT):
				fsh.call("reset")
				var sp_id := str(fsh.call("_pick_natural_species", area_id))
				counts[sp_id] = int(counts.get(sp_id, 0)) + 1
				total += 1
	var shares: Dictionary = {}
	for sp_id in counts:
		shares[sp_id] = round(float(counts[sp_id]) / float(total) * 10000.0) / 10000.0
	print(JSON.stringify({
		"area": area_id,
		"season": season,
		"picks": total,
		"counts": counts,
		"shares": shares,
	}))