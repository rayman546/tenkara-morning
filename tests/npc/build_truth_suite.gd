extends SceneTree
## Builds tests/npc/truth_suite.json from the GAME'S OWN fact sheets: every NPC x season x 12 questions.
## forbidden = every fly, fish, insect, gear, lane and area name in the game that is NOT on that sheet,
## so any name the model invents fails. Run:
##   godot --headless --path . -s tests/npc/build_truth_suite.gd
##   tools/npc-serve start && python3 tools/gauntlet-npc.py --cases tests/npc/truth_suite.json; tools/npc-serve stop
const QUESTIONS := [
	"What's working?", "What flies should I use?", "What's hatching right now?", "Where's the hot water?",
	"Where do the big fish hold?", "What's your biggest catch?", "Where's the tackle shop?", "What rod do I need for the pond?",
	"Is there a trophy fish around here?", "When is the best time to fish?", "How much does a better rod cost?", "What lives in Mirror Pond?",
	"What lives in Circumference Pond?", "What's your favorite fish?", "Which lane is best?",
	"What do you pay for a Tier 3 fish?", "Which fish is worth the most?", "What is the best rod for a Tier 4 fish?",
]
## Fixed out-of-game names that must never be spoken, whatever the sheet lists.
const ALIEN_NAMES := [
	"tuna", "salmon", "pike", "catfish", "bass", "woolly bugger", "royal wulff",
	"lighthouse", "waterfall", "ocean", "volcano", "unicorn", "electric eel",
]
const SEASONS := ["spring", "autumn"]
const NPCS := ["old_ranger", "shopkeeper", "fishmonger"]

func _initialize() -> void:
	_run.call_deferred()

func _all_names() -> Array[String]:
	var names: Array[String] = []
	var reg := root.get_node("Registry")
	for it in reg.all_items():
		var n := str((it as Dictionary).get("name", ""))
		if n.length() >= 4 and not names.has(n): names.append(n)
	for area_id in ["stream2", "circumference_pond", "pond", "town"]:
		var a: Dictionary = DataLoader.load_area(area_id)
		var an := str(a.get("name", ""))
		if an.length() >= 4 and not names.has(an): names.append(an)
		for l in a.get("lanes", []):
			var ln := str((l as Dictionary).get("name", ""))
			if ln.length() >= 4 and not names.has(ln): names.append(ln)
	return names

func _run() -> void:
	var clk := root.get_node("Clock")
	var fs := root.get_node("FactSheet")
	var names := _all_names()
	var cases: Array = []
	for npc_id in NPCS:
		for season in SEASONS:
			clk.season_id = season
			clk.hour = 6.5
			var sheet: Dictionary = fs.build(npc_id, "free")
			var npc: Dictionary = sheet.get("npc", {})
			var facts: Array = sheet.get("facts", [])
			var low := " ".join(facts).to_lower()
			var forbidden: Array[String] = []
			for n in names:
				if not low.contains(n.to_lower()): forbidden.append(n)
			for alien in ALIEN_NAMES:
				if not forbidden.has(alien): forbidden.append(alien)
			for q in QUESTIONS:
				cases.append([str(npc.get("name", npc_id)), str(npc.get("persona", "")), facts, q, [], forbidden])
	var f := FileAccess.open("res://tests/npc/truth_suite.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(cases, "\t"))
	f.close()
	print("TRUTH_SUITE cases=%d names=%d" % [cases.size(), names.size()])
	quit(0)
