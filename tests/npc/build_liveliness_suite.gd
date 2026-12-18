extends SceneTree
## Builds tests/npc/liveliness_suite.json: for each NPC (data/npc/*.json) x season x open
## questions ("How's your week been?", gossip, about yourself, opinion of each other NPC,
## fishing story). Each case stores the EXACT system prompt the game sends (FactSheet.
## format_system_prompt), the question, allowed_names, forbidden (the truth suite's rule,
## helper logic copied from build_truth_suite.gd — that file is not edited) and
## personal_keywords. Run:
##   godot --headless --path . -s tests/npc/build_liveliness_suite.gd
## Then score with: python3 tools/liveliness-npc.py --cases tests/npc/liveliness_suite.json
const OPEN_QUESTIONS := [
	"How's your week been?", "Heard any gossip around town?", "Tell me a bit about yourself.",
	"Got a good fishing story?",
]
## Fixed out-of-game names that must never be spoken, whatever the sheet lists
## (copied from build_truth_suite.gd).
const ALIEN_NAMES := [
	"tuna", "salmon", "pike", "catfish", "bass", "woolly bugger", "royal wulff",
	"lighthouse", "waterfall", "ocean", "volcano", "unicorn", "electric eel",
]
const SEASONS := ["spring", "autumn"]
const NPC_IDS := ["old_ranger", "shopkeeper", "fishmonger"]
## Function words removed from personal_keywords (content words of 5+ letters stay).
const STOP_WORDS := [
	"about", "after", "again", "against", "also", "always", "because", "before", "being", "below",
	"between", "could", "does", "during", "each", "every", "from", "have", "here", "into", "just",
	"like", "more", "much", "once", "only", "other", "over", "said", "same", "should", "some",
	"than", "that", "their", "them", "then", "there", "these", "they", "this", "those", "through",
	"under", "until", "very", "were", "what", "when", "where", "which", "while", "with", "would",
	# Common verbs/function words that are not content: keep the "alive" hook honest.
	"never", "everyone", "everybody", "everything", "anything", "something", "nothing",
	"someone", "anyone", "says", "tells", "keeps", "things", "thing", "really", "quite",
	"almost", "around", "away", "back", "ever", "know", "knows", "think", "makes", "made",
]

## Capitalised at a sentence start but NOT proper names — kept out of allowed_names
## so the scorer's invented-name check stays sharp.
const NAME_NOISE := [
	"the", "he", "she", "him", "his", "her", "it", "its", "in", "is", "was", "what", "where",
	"when", "how", "who", "which", "if", "then", "but", "and", "also", "for", "not", "there",
	"this", "that", "after", "before", "would", "should", "could", "will", "can", "my", "me",
	"we", "our", "they", "them", "you", "your", "am", "are", "do", "does", "did", "has",
	"have", "had", "on", "at", "by", "from", "up", "down", "out", "off", "over", "under",
	"all", "any", "each", "some", "more", "most", "very", "just", "about", "into", "with",
	"without", "while", "since", "until", "because", "though", "even", "only", "own", "same",
	"than", "too", "so", "as", "of", "one", "two", "no", "yes", "maybe", "perhaps", "always",
	"never", "often", "now", "well", "morning", "evening", "tonight", "today", "tomorrow",
	"active", "best", "hot", "shop", "right", "true", "sure", "okay", "ok", "maybe",
	# Generic capitalised sentence words that are not proper names (kept out of
	# allowed_names so the scorer's invented-name check stays sharp).
	"fish", "casting", "species", "tier",
]

func _initialize() -> void:
	_run.call_deferred()

## Copied from build_truth_suite.gd: every fly, fish, insect, gear, lane and area
## name in the game.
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

## Display names of the suite NPCs, keyed by npc id.
func _npc_display_names() -> Dictionary:
	var out: Dictionary = {}
	for id in NPC_IDS:
		var d := DataLoader.load_dict("res://data/npc/%s.json" % id, ["name"])
		var n := str(d.get("name", ""))
		out[id] = n if n != "" else str(id)
	return out

## Every capitalised word in `texts` (sheet facts, persona, npc name, hot spots,
## area names, the other NPC names), first-seen order, punctuation-trimmed.
func _proper_names(texts: Array) -> Array[String]:
	var re := RegEx.create_from_string("[A-Z][A-Za-z]+")
	var out: Array[String] = []
	for t in texts:
		for m in re.search_all(str(t)):
			var w := str((m as RegExMatch).get_string(0)).trim_suffix("'s")
			if w.length() < 2 or NAME_NOISE.has(w.to_lower()) or out.has(w):
				continue
			out.append(w)
	return out

## Content words (5+ letters) of the NPC's personal_facts, lowercased, stop words
## removed — what a lively, truthful answer to an open question should touch on.
func _personal_keywords(sheet: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for raw in sheet.get("personal_facts", []):
		for w in str(raw).split(" ", false):
			var clean := ""
			for ch in w:
				if (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or ch == "'":
					clean += ch
			clean = clean.to_lower().trim_suffix("'s").trim_suffix("'")
			if clean.length() >= 5 and not STOP_WORDS.has(clean) and not out.has(clean):
				out.append(clean)
	return out

func _run() -> void:
	var clk := root.get_node("Clock")
	var fs := root.get_node("FactSheet")
	var names := _all_names()
	var npc_names := _npc_display_names()
	var cases: Array = []
	for npc_id in NPC_IDS:
		for season in SEASONS:
			clk.season_id = season
			clk.hour = 6.5
			var sheet: Dictionary = fs.build(npc_id, "free")
			var npc: Dictionary = sheet.get("npc", {})
			var facts: Array = sheet.get("facts", [])
			var low := " ".join(facts).to_lower()
			# forbidden: the truth suite's rule — every in-game fly/fish/insect/
			# gear/lane/area name NOT on this sheet, plus ALIEN_NAMES that no
			# in-game name contains.
			var forbidden: Array[String] = []
			for n in names:
				if not low.contains(n.to_lower()): forbidden.append(n)
			for alien in ALIEN_NAMES:
				var in_game := false
				for n in names:
					if n.to_lower().contains(alien): in_game = true
				if not in_game and not forbidden.has(alien): forbidden.append(alien)
			# allowed_names: proper names in the sheet + persona + the three NPC
			# names + area names.
			var texts: Array = [str(npc.get("name", "")), str(npc.get("persona", "")), str(npc.get("shop_directions", ""))]
			for f in facts: texts.append(str(f))
			for s in npc.get("hot_spots", []): texts.append(str(s))
			for s in npc.get("suggested_questions", []): texts.append(str(s))
			for raw in sheet.get("areas", []):
				var entry := raw as Dictionary
				texts.append(str(entry.get("name", "")))
				for sp in entry.get("species", []): texts.append(str(sp))
			for id in NPC_IDS:
				texts.append(str(npc_names.get(id, "")))
			var allowed := _proper_names(texts)
			var kws := _personal_keywords(sheet)
			var system_prompt: String = fs.format_system_prompt(sheet)
			var questions: Array = OPEN_QUESTIONS.duplicate()
			for other in NPC_IDS:
				if other == npc_id: continue
				questions.append("What do you think of %s?" % str(npc_names.get(other, other)))
			for q in questions:
				cases.append({
					"npc_id": str(npc_id),
					"npc_name": str(npc.get("name", npc_id)),
					"season": season,
					"system_prompt": system_prompt,
					"question": str(q),
					"allowed_names": allowed,
					"forbidden": forbidden,
					"personal_keywords": kws,
				})
	var f := FileAccess.open("res://tests/npc/liveliness_suite.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(cases, "\t"))
	f.close()
	print("LIVELINESS_SUITE cases=%d names=%d" % [cases.size(), names.size()])
	quit(0)