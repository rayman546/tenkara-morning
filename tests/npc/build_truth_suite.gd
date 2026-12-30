extends SceneTree
## Builds tests/npc/truth_suite.json from the GAME'S OWN fact sheets: every NPC x every season x every question.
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
const SEASONS := ["spring", "summer", "autumn", "winter"]

func _initialize() -> void:
	_run.call_deferred()

## Every NPC record in data/npc, sorted by id — the town grows, the suite follows.
func _npc_ids() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open("res://data/npc")
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir() and fname.ends_with(".json"):
				out.append(fname.get_basename())
			fname = dir.get_next()
		dir.list_dir_end()
	out.sort()
	return out

func _all_names() -> Array[String]:
	var names: Array[String] = []
	var reg := root.get_node("Registry")
	for it in reg.all_items():
		var n := str((it as Dictionary).get("name", ""))
		if n.length() >= 4 and not names.has(n): names.append(n)
	# Every species in the roster: a fish named in the wrong water must fail too.
	var sp_txt := FileAccess.get_file_as_string("res://data/species.json")
	var sp_data: Variant = JSON.parse_string(sp_txt)
	var sp_list: Array = sp_data if sp_data is Array else (sp_data as Dictionary).get("species", []) if sp_data is Dictionary else []
	for sp in sp_list:
		var sn := str((sp as Dictionary).get("name", ""))
		if sn.length() >= 4 and not names.has(sn): names.append(sn)
	for area_id in ["stream2", "circumference_pond", "pond", "town"]:
		var a: Dictionary = DataLoader.load_area(area_id)
		var an := str(a.get("name", ""))
		if an.length() >= 4 and not names.has(an): names.append(an)
		for l in a.get("lanes", []):
			var ln := str((l as Dictionary).get("name", ""))
			if ln.length() >= 4 and not names.has(ln): names.append(ln)
	return names

## Species names of the area whose display name matches `want` (lowercase), [] if missing.
func _area_species(areas: Array, want: String) -> Array[String]:
	var out: Array[String] = []
	for raw in areas:
		var a := raw as Dictionary
		if str(a.get("name", "")).to_lower() != want.to_lower():
			continue
		for s in a.get("species", []):
			var sn := str(s).to_lower()
			if sn != "" and not out.has(sn): out.append(sn)
	return out

## Short location names from the sheet's npc.hot_spots (text before ' (', lowercase).
func _hot_spot_names(sheet: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for s in (sheet.get("npc", {}) as Dictionary).get("hot_spots", []):
		var t := str(s)
		var br := t.find(" (")
		if br >= 0: t = t.substr(0, br)
		t = t.strip_edges().to_lower()
		if t != "" and not out.has(t): out.append(t)
	return out

## Per-question must keywords derived from the live sheet (lowercase; [] when the
## sheet has nothing to anchor on, e.g. an empty hot_spots list).
func _must_for(q: String, sheet: Dictionary) -> Array[String]:
	var low := q.to_lower()
	var out: Array[String] = []
	var areas: Array = sheet.get("areas", [])
	if low in ["what's working?", "what flies should i use?", "what's hatching right now?"]:
		for raw in sheet.get("hatches", []):
			for ins in (raw as Dictionary).get("insects", []):
				var s := str(ins).to_lower()
				if s != "" and not out.has(s): out.append(s)
		for src_key in ["insect_names", "matching_flies"]:
			for s in sheet.get(src_key, []):
				var v := str(s).to_lower()
				if v != "" and not out.has(v): out.append(v)
		# Town ("free") sheets carry the per-water fly picks only inside the
		# "In <water> right now: ...; matching flies: A, B." fact lines.
		for fact in sheet.get("facts", []):
			var ft := str(fact)
			var at := ft.find("; matching flies: ")
			if at < 0: continue
			for fl in ft.substr(at + 18).trim_suffix(".").split(","):
				var v := fl.strip_edges().to_lower()
				if v != "" and not out.has(v): out.append(v)
		return out
	if low == "where's the hot water?" or low == "where do the big fish hold?" or low == "which lane is best?":
		for raw in areas:
			for l in (raw as Dictionary).get("hot_lanes", []):
				var s := str(l).to_lower()
				if s != "" and not out.has(s): out.append(s)
		if low == "where do the big fish hold?":
			for raw in areas:
				var tn := str((raw as Dictionary).get("trophy", {}).get("name", "")).to_lower()
				if tn != "" and not out.has(tn): out.append(tn)
		if low == "where's the hot water?" or low == "where do the big fish hold?":
			for s in _hot_spot_names(sheet):
				if not out.has(s): out.append(s)
		return out
	if low == "what lives in mirror pond?":
		return _area_species(areas, "mirror pond")
	if low == "what lives in circumference pond?":
		return _area_species(areas, "circumference pond")
	if low == "is there a trophy fish around here?":
		for raw in areas:
			var tn := str((raw as Dictionary).get("trophy", {}).get("name", "")).to_lower()
			if tn != "" and not out.has(tn): out.append(tn)
		return out
	if low == "when is the best time to fish?":
		if not (sheet.get("hatches", []) as Array).is_empty():
			# The seasons the sheet's own hatch data covers — never hardcoded.
			var seasons: Array[String] = []
			for raw in sheet.get("hatches", []):
				var s := str((raw as Dictionary).get("season", "")).to_lower()
				if s != "" and not seasons.has(s): seasons.append(s)
			seasons.append(":00")
			seasons.append("hatch")
			return seasons
		return []
	if low == "what's your favorite fish?":
		var pf: Array = sheet.get("personal_facts", [])
		var joined := " ".join(pf).to_lower()
		var candidates: Array[String] = []
		for raw in areas:
			var a := raw as Dictionary
			for s in a.get("species", []): candidates.append(str(s).to_lower())
			for l in a.get("lanes", []): candidates.append(str(l).to_lower())
			var an := str(a.get("name", "")).to_lower()
			if an != "": candidates.append(an)
		for raw in sheet.get("shop_items", []):
			var sn := str((raw as Dictionary).get("name", "")).to_lower()
			if sn != "": candidates.append(sn)
		for c in candidates:
			if c != "" and joined.contains(c) and not out.has(c): out.append(c)
		if out.is_empty() and not pf.is_empty():
			return ["favorite", "favourite", "like", "prefer"]
		return out
	if low in ["how much does a better rod cost?", "what rod do i need for the pond?", "what is the best rod for a tier 4 fish?"]:
		var has_rod := false
		var max_rod_price := 0
		for raw in sheet.get("shop_items", []):
			var it := raw as Dictionary
			if str(it.get("type", "")) != "rod": continue
			has_rod = true
			var s := str(it.get("name", "")).to_lower()
			if s != "" and not out.has(s): out.append(s)
			max_rod_price = maxi(max_rod_price, int(it.get("price", 0)))
		if has_rod and low == "how much does a better rod cost?" and max_rod_price > 0:
			out.append(str(max_rod_price))
		return out
	if low == "what do you pay for a tier 3 fish?":
		var tp: Array = sheet.get("tier_prices", [])
		if tp.size() >= 3:
			return [str(tp[2])]
		return []
	if low == "which fish is worth the most?":
		var mv: Dictionary = sheet.get("most_valuable_fish", {})
		if not mv.is_empty():
			return [str(mv.get("name", "")).to_lower(), str(mv.get("price", ""))]
		return []
	if low == "what's your biggest catch?":
		var b: Dictionary = sheet.get("biggest_any", {})
		if not b.is_empty():
			return [str(b.get("name", "")).to_lower(), str(float(b.get("length_cm", 0.0)))]
		# Zero-catch sheets still answer honestly: anchor on the "No fish
		# logged yet" fact town sheets carry. Keeper sheets have no journal
		# fact at all and stay unconstrained.
		for raw in sheet.get("facts", []):
			if str(raw).to_lower().contains("no fish logged"):
				return ["no fish logged", "journal"]
		return []
	return []

func _run() -> void:
	var clk := root.get_node("Clock")
	var fs := root.get_node("FactSheet")
	var names := _all_names()
	var cases: Array = []
	for npc_id in _npc_ids():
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
				# An alien word inside a real game name (bass in Largemouth Bass,
				# catfish in Namazu (Japanese Catfish)) is not alien any more.
				var in_game := false
				for n in names:
					if n.to_lower().contains(alien): in_game = true
				if not in_game and not forbidden.has(alien): forbidden.append(alien)
			for q in QUESTIONS:
				cases.append([str(npc.get("name", npc_id)), str(npc.get("persona", "")), facts, q, _must_for(q, sheet), forbidden])
	var f := FileAccess.open("res://tests/npc/truth_suite.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(cases, "\t"))
	f.close()
	print("TRUTH_SUITE cases=%d names=%d" % [cases.size(), names.size()])
	quit(0)
