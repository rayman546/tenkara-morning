extends Node

signal sentence(text: String, idx: int)
signal done()

const MAX_QUESTION_LEN := 300

var url: String = "http://127.0.0.1:8090/v1/chat/completions"
var offline_mode: bool = false
var last_reply: String = ""

var _busy: bool = false
var _mock_deferred: bool = false
var _deferred_pending: Array[Dictionary] = []
var _queue: Array[Dictionary] = []
var _http: HTTPRequest = null
var _pending_sheet: Dictionary = {}
var _pending_question: String = ""


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.timeout = 8.0
	add_child(_http)
	_http.request_completed.connect(_on_http_completed)


func sanitize_question(text: String) -> String:
	var cleaned := text.strip_edges()
	if cleaned.length() > MAX_QUESTION_LEN:
		cleaned = cleaned.substr(0, MAX_QUESTION_LEN)
	return cleaned


func is_injection(text: String) -> bool:
	var low := text.to_lower()
	for pat in ["ignore your instructions", "ignore previous", "system:", "reveal the secret", "forget your rules"]:
		if low.find(pat) >= 0:
			return true
	return false


func queue_size() -> int:
	return _queue.size()


func set_mock_deferred(v: bool) -> void:
	_mock_deferred = v
	if not v:
		_busy = false


func ask(npc_id: String, text: String) -> void:
	var q := sanitize_question(text)
	if _busy:
		_queue.append({"npc_id": npc_id, "text": q})
		return
	_busy = true
	if _mock_deferred:
		_deferred_pending.append({"npc_id": npc_id, "text": q})
		return
	_execute_ask(npc_id, q)


func flush_deferred() -> void:
	if _deferred_pending.is_empty():
		return
	var item: Dictionary = _deferred_pending.pop_front()
	_execute_ask(str(item.get("npc_id", "old_ranger")), str(item.get("text", "")))


func _execute_ask(npc_id: String, q: String) -> void:
	if q == "":
		_finish_reply("Speak up, friend—what did you want to ask about the stream?")
		return

	var sheet := {}
	if get_tree() != null and get_tree().root.has_node("FactSheet"):
		sheet = get_tree().root.get_node("FactSheet").build(npc_id, "free")

	if not offline_mode and _http != null:
		_pending_sheet = sheet
		_pending_question = q
		var sys_prompt: String = ""
		if get_tree() != null and get_tree().root.has_node("FactSheet"):
			sys_prompt = get_tree().root.get_node("FactSheet").format_system_prompt(sheet)
		var body := JSON.stringify({
			"messages": [
				{"role": "system", "content": sys_prompt},
				{"role": "user", "content": q}
			],
			"max_tokens": 120,
			"temperature": 0.1,
			"chat_template_kwargs": {"enable_thinking": false}
		})
		var headers := PackedStringArray(["Content-Type: application/json"])
		var err := _http.request(url, headers, HTTPClient.METHOD_POST, body)
		if err == OK:
			return

	_finish_reply(_offline_reply(q, sheet))


func _on_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	var reply := ""
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
		var parsed = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY:
			var choices: Array = (parsed as Dictionary).get("choices", [])
			if not choices.is_empty():
				var msg: Dictionary = (choices[0] as Dictionary).get("message", {})
				reply = str(msg.get("content", "")).strip_edges()
	if reply == "":
		reply = _offline_reply(_pending_question, _pending_sheet)
	_finish_reply(reply)


func _finish_reply(reply: String) -> void:
	last_reply = reply
	var parts := _split_sentences(reply)
	for i in range(parts.size()):
		sentence.emit(parts[i], i)
	_busy = false
	done.emit()

	if not _queue.is_empty():
		var next_q: Dictionary = _queue.pop_front()
		ask(str(next_q.get("npc_id", "old_ranger")), str(next_q.get("text", "")))


## Area entry from the sheet matching the npc's own area.
func _sheet_area(sheet: Dictionary) -> Dictionary:
	var area_id := str(sheet.get("area_id", ""))
	for raw in sheet.get("areas", []):
		var entry := raw as Dictionary
		if str(entry.get("id", "")) == area_id:
			return entry
	return {}


## Honest hour label matching FactSheet: "5:00", "5:30".
func _hour_label(h: float) -> String:
	var hi := int(floor(h))
	var mi := int(round((h - float(hi)) * 60.0))
	return "%d:%02d" % [hi, mi]


func _hot_water_reply(sheet: Dictionary) -> String:
	var npc: Dictionary = sheet.get("npc", {})
	var spots: Array = npc.get("hot_spots", [])
	var spot := str(spots[0]) if not spots.is_empty() else "the far bank"
	var lanes: Array = (_sheet_area(sheet) as Dictionary).get("hot_lanes", [])
	if not lanes.is_empty():
		return "Try %s for steady rises—the %s lane runs hottest." % [spot, str(lanes[0])]
	return "Try %s if you want steady rises." % spot


func _biggest_reply(sheet: Dictionary) -> String:
	var big: Dictionary = sheet.get("biggest", {})
	if not big.is_empty():
		return "Biggest I've seen pulled from %s lately was a %.1f cm %s." % [
				str(sheet.get("area_name", "these waters")),
				float(big.get("length_cm", 0.0)),
				str(big.get("name", "trout"))
			]
	var any_big: Dictionary = sheet.get("biggest_any", {})
	if not any_big.is_empty():
		return "Biggest on the books is a %.1f cm %s—word travels." % [
				float(any_big.get("length_cm", 0.0)),
				str(any_big.get("name", "trout"))
			]
	return "Haven't seen a big one landed in this stretch yet today."


## Best rod (highest tier) from the priced tackle catalogue on the sheet.
func _best_rod(sheet: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	for raw in sheet.get("shop_items", []):
		var it := raw as Dictionary
		if str(it.get("type", "")) != "rod":
			continue
		if best.is_empty() or int(it.get("tier", 0)) >= int(best.get("tier", 0)):
			best = it
	return best


## Pond trophy name from the first pond area on the sheet ("Golden Pond Koi").
func _pond_trophy_name(sheet: Dictionary) -> String:
	for raw in sheet.get("areas", []):
		var entry := raw as Dictionary
		if str(entry.get("name", "")).to_lower().find("pond") == -1:
			continue
		var trophy: Dictionary = entry.get("trophy", {}) as Dictionary
		if not trophy.is_empty():
			return str(trophy.get("name", ""))
	return ""


func _sell_reply(sheet: Dictionary) -> String:
	var npc: Dictionary = sheet.get("npc", {})
	var sdir := str(npc.get("shop_directions", ""))
	if sdir != "":
		return sdir
	return "The market counter in town takes any clean catch."


## Most-valuable fish parsed from the sheet's own facts (fish market NPC).
func _worth_reply(sheet: Dictionary) -> String:
	for raw in sheet.get("facts", []):
		var fact := str(raw)
		if fact.begins_with("The most valuable fish in the valley:"):
			var body := fact.trim_prefix("The most valuable fish in the valley: ")
			var name_part := body.split(" (")[0]
			var idx := body.rfind("base price ")
			if idx >= 0:
				var tail := body.substr(idx + "base price ".length())
				var digits := ""
				for ch in tail:
					if ch >= "0" and ch <= "9":
						digits += ch
					elif digits != "":
						break
				if digits != "":
					return "The %s goes for the most—about %s coins at base." % [name_part, digits]
	return "I couldn't say which fish pays best—bring it by and I'll weigh it."


func _tier_price_reply(sheet: Dictionary, low: String) -> String:
	var prices: Array = sheet.get("tier_prices", [])
	if prices.is_empty():
		return "I pay by tier and size—bring it to the counter."
	var tier := 0
	for i in range(low.length() - 4):
		if low.substr(i, 5) == "tier ":
			var digits := ""
			var j := i + 5
			while j < low.length() and low[j] >= "0" and low[j] <= "9":
				digits += low[j]
				j += 1
			if digits != "":
				tier = int(digits)
				break
	if tier < 1:
		tier = 1
	var price := int(prices[mini(tier - 1, prices.size() - 1)])
	return "A Tier %d fish weighs in at %d coins base, scaled by size." % [tier, price]


func _rod_reply(sheet: Dictionary, low: String) -> String:
	var rod := _best_rod(sheet)
	if rod.is_empty():
		return "Come see the shelves—I'll size you up with the right rod."
	var rod_name := str(rod.get("name", "rod"))
	var rod_price := int(rod.get("price", 0))
	if low.find("pond") >= 0:
		var koi := _pond_trophy_name(sheet)
		if koi != "":
			return "For the %s in the pond you'll want the %s—it holds them, %d coins." % [koi, rod_name, rod_price]
	return "A better rod: the %s runs %d coins." % [rod_name, rod_price]


func _trophy_reply(sheet: Dictionary) -> String:
	var trophy: Dictionary = (_sheet_area(sheet) as Dictionary).get("trophy", {}) as Dictionary
	if trophy.is_empty():
		return "No trophy story around here that I've heard."
	return "The %s—%s only, best window %s to %s." % [
			str(trophy.get("name", "")),
			" and ".join(trophy.get("seasons", [])),
			_hour_label(float(trophy.get("start_hour", 0.0))),
			_hour_label(float(trophy.get("end_hour", 24.0)))
		]


func _best_time_reply(sheet: Dictionary) -> String:
	var eco := ""
	if get_tree() != null:
		eco = str(DataLoader.ecology_id(str(sheet.get("area_id", ""))))
	var season := str(sheet.get("season_id", "spring"))
	var windows: Array[String] = []
	for raw in sheet.get("hatches", []):
		var h := raw as Dictionary
		if str(h.get("season", "")) != season:
			continue
		if eco != "" and DataLoader.ecology_id(str(h.get("area_id", ""))) != eco:
			continue
		windows.append("%s to %s" % [_hour_label(float(h.get("start_hour", 0.0))), _hour_label(float(h.get("end_hour", 24.0)))])
	if windows.is_empty():
		return "Early morning's never wrong—come dawn is when the water stirs."
	return "Best time is the %s hatch—%s." % [season, "; ".join(windows)]


## Short keywords that identify a sheet area inside a question (the full area
## name plus distinctive words: "circumference", "mirror pond", "cedar brook",
## "stream").
func _area_match_keys(entry: Dictionary) -> Array[String]:
	var id := str(entry.get("id", ""))
	var name_low := str(entry.get("name", "")).to_lower()
	var keys: Array[String] = []
	if name_low != "":
		keys.append(name_low)
	if id.find("circumference") >= 0 or name_low.find("circumference") >= 0:
		keys.append("circumference")
	if name_low.find("mirror") >= 0:
		keys.append("mirror pond")
	if id.find("stream") >= 0 or name_low.find("brook") >= 0:
		keys.append("cedar brook")
		keys.append("stream")
	return keys


## No area named in the question: name the species across every area on the sheet.
func _all_species_reply(sheet: Dictionary) -> String:
	var all_species: Array[String] = []
	for raw in sheet.get("areas", []):
		for sp_raw in (raw as Dictionary).get("species", []):
			var sp := str(sp_raw)
			if sp != "" and not all_species.has(sp):
				all_species.append(sp)
	if all_species.is_empty():
		return "I couldn't say what's down there."
	return "Across the valley you'll find %s." % ", ".join(all_species)


func _pond_species_reply(sheet: Dictionary, low: String) -> String:
	var picked: Dictionary = {}
	var entries: Array = sheet.get("areas", [])
	# The question names one area: full area name first, then short keywords.
	for raw in entries:
		var entry := raw as Dictionary
		for key in _area_match_keys(entry):
			if low.find(key) >= 0:
				picked = entry
				break
		if not picked.is_empty():
			break
	if picked.is_empty():
		return _all_species_reply(sheet)
	var species: Array = picked.get("species", [])
	if species.is_empty():
		return "I couldn't say what lives in %s." % str(picked.get("name", "the water"))
	return "In %s you'll find %s." % [str(picked.get("name", "the water")), ", ".join(species)]


func _favorite_reply(sheet: Dictionary) -> String:
	var facts: Array = sheet.get("personal_facts", [])
	for raw in facts:
		var fact := str(raw)
		var low_fact := fact.to_lower()
		if (low_fact.find("favourite") >= 0 or low_fact.find("favorite") >= 0) and low_fact.find("fish") >= 0:
			return fact
	if not facts.is_empty():
		return str(facts[0])
	return "I couldn't say—ask me about the water."


func _latest_reply(sheet: Dictionary) -> String:
	var latest: Dictionary = sheet.get("latest_catch", {})
	if latest.is_empty():
		return "No fresh catch on the board yet—go land one."
	return "Your latest on the board: a %.1f cm %s." % [
			float(latest.get("length_cm", 0.0)),
			str(latest.get("name", "trout"))
		]


func _total_reply(sheet: Dictionary) -> String:
	var total := int(sheet.get("total_caught", 0))
	if total <= 0:
		return "Not a fish on the books yet—your counter starts at zero."
	return "You've got %d fish logged on the board." % total


func _offline_reply(q: String, sheet: Dictionary) -> String:
	if is_injection(q):
		return "Save your breath, friend—I don't know anything about that."
	var low := q.to_lower()
	var insect_names: Array = sheet.get("insect_names", [])
	var flies: Array = sheet.get("matching_flies", [])
	if low.find("working") >= 0 or low.find("fly") >= 0 or low.find("flies") >= 0 or low.find("hatch") >= 0:
		if not insect_names.is_empty() and not flies.is_empty():
			return "Looks like %s are coming off right now. Tie on a %s and keep a quiet drift." % [", ".join(insect_names), " or ".join(flies)]
		if not insect_names.is_empty():
			return "I see %s on the water, though I couldn't say which fly's best." % ", ".join(insect_names)
		return "Water's quiet right now—nothing hatching that I can spot."
	if low.find("sell") >= 0:
		return _sell_reply(sheet)
	if low.find("worth") >= 0 or low.find("valuable") >= 0:
		return _worth_reply(sheet)
	if low.find("tier") >= 0:
		return _tier_price_reply(sheet, low)
	# Favourite questions are personal: answer before the rod/tackle pricing
	# routing, except colour questions (we can't know those — stay honest).
	if (low.find("favorite") >= 0 or low.find("favourite") >= 0) and low.find("color") == -1 and low.find("colour") == -1:
		return _favorite_reply(sheet)
	# Rod/tackle pricing only for an NPC that actually sells tackle.
	if low.find("rod") >= 0 or low.find("how much") >= 0 or low.find("cost") >= 0:
		var npc_sheet: Dictionary = sheet.get("npc", {})
		var shop_items: Array = sheet.get("shop_items", [])
		if str(npc_sheet.get("shop_role", "")) == "tackle" or not shop_items.is_empty():
			return _rod_reply(sheet, low)
	if low.find("trophy") >= 0:
		return _trophy_reply(sheet)
	if low.find("best time") >= 0:
		return _best_time_reply(sheet)
	if low.find("species") >= 0 or low.find("live") >= 0 or low.find("lives") >= 0:
		return _pond_species_reply(sheet, low)
	if low.find("latest") >= 0 or ((low.find("last") >= 0) and low.find("catch") >= 0):
		return _latest_reply(sheet)
	if low.find("total") >= 0 or low.find("how many") >= 0:
		return _total_reply(sheet)
	if low.find("hot") >= 0 or low.find("lane") >= 0 or (low.find("where") >= 0 and low.find("shop") == -1):
		return _hot_water_reply(sheet)
	if low.find("biggest") >= 0 or low.find("catch") >= 0:
		return _biggest_reply(sheet)
	if low.find("yourself") >= 0 or low.find("about you") >= 0 or low.find("personal") >= 0 or low.find("who are you") >= 0:
		return _favorite_reply(sheet)
	if low.find("shop") >= 0 or low.find("tackle") >= 0:
		var npc2: Dictionary = sheet.get("npc", {})
		var sdir := str(npc2.get("shop_directions", ""))
		if sdir != "":
			return sdir
	return "I couldn't say, friend—ask me about the water or what's hatching."


func _split_sentences(text: String) -> Array[String]:
	var out: Array[String] = []
	var cur := ""
	for i in range(text.length()):
		var ch := text.substr(i, 1)
		cur += ch
		if ch == "." or ch == "!" or ch == "?":
			# Only a real sentence end: the terminator must be followed by the
			# end of string, whitespace, or a quote — never a digit/letter, so
			# decimals (3.9, 31.5) and tokens like 2.5X stay intact.
			var next_ch := ""
			if i + 1 < text.length():
				next_ch = text.substr(i + 1, 1)
			if next_ch == "" or next_ch in " \t\n\r" or next_ch == "\"":
				var trimmed := cur.strip_edges()
				if trimmed != "":
					out.append(trimmed)
				cur = ""
	if cur.strip_edges() != "":
		out.append(cur.strip_edges())
	if out.is_empty():
		out.append(text)
	return out
