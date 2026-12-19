extends RefCounted
# Red-first tests for the cozy spirit spec
# (docs/design/2026-12-18-npc-spirit-guardrails.md):
# the Qwen3.5 prompt drops the harsh "35 words" cap and invites playful
# banter, keeps grounding ("Only"/"ONLY" the facts) and the never-deny rule,
# the game request and the scoring tools share one max_tokens (160), and
# tools/gauntlet-npc.py's SYS template must not drift from
# FactSheet.format_system_prompt. Synchronous: no await; file checks read
# sources as text.

const FS_SCRIPT := "res://game/scripts/npc/factsheet.gd"
const CLIENT_SRC := "res://game/scripts/npc/npc_client.gd"
const GAUNTLET_SRC := "res://tools/gauntlet-npc.py"
const LIVELINESS_SRC := "res://tools/liveliness-npc.py"


func _sample_sheet() -> Dictionary:
	return {
		"npc": {"name": "Hana", "persona": "a calm fisher at the mirror pond"},
		"facts": ["Weather today: clear.", "Best fly now: caddis"],
	}


func _read_source(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	return f.get_as_text()


func _format_prompt() -> String:
	var scr: Script = load(FS_SCRIPT) as Script
	if scr == null or not scr.can_instantiate():
		return ""
	var node: Node = scr.new()
	if node == null or not (node is Node):
		return ""
	var prompt := (node as Node).call("format_system_prompt", _sample_sheet()) as String
	node.free()
	return prompt


func test_system_prompt_has_no_word_cap(t) -> void:
	var prompt := _format_prompt()
	t.assert_true(prompt != "", "format_system_prompt must return a prompt")
	if prompt == "":
		return
	t.assert_true(prompt.findn("35 words") < 0,
		"prompt must NOT carry the harsh '35 words' cap anymore")


func test_system_prompt_has_cozy_grounding(t) -> void:
	var prompt := _format_prompt()
	if prompt == "":
		return
	t.assert_true(prompt.contains("Playful banter"),
		"prompt must invite 'Playful banter' (cozy spirit spec)")
	t.assert_true(prompt.contains("Only") or prompt.contains("ONLY"),
		"prompt must keep grounding language (Only/ONLY for game facts)")
	t.assert_true(prompt.contains("Never deny a person or place named in Facts"),
		"prompt must carry the never-deny rule verbatim")


func test_system_prompt_preserves_sheet(t) -> void:
	var prompt := _format_prompt()
	if prompt == "":
		return
	var sheet := _sample_sheet()
	var npc: Dictionary = sheet.get("npc", {})
	t.assert_true(prompt.contains(str(npc.get("name", ""))), "prompt must keep the NPC name")
	t.assert_true(prompt.contains(str(npc.get("persona", ""))), "prompt must keep the persona")
	t.assert_true(prompt.contains("Facts:"), "prompt must keep the 'Facts:' header")
	for fact in (sheet.get("facts", []) as Array):
		t.assert_true(prompt.contains("- " + str(fact)),
			"prompt must keep every fact line: '%s'" % str(fact))


# Round 2 (Topher 2026-12-19): the cozy prompt clipped replies mid-word
# (110-129 words against max_tokens 160) and invented named people/shops/
# fish. The prompt must cap length and ban invented proper nouns.
func test_system_prompt_caps_length_and_bans_inventions(t) -> void:
	var prompt := _format_prompt()
	if prompt == "":
		return
	t.assert_true(prompt.contains("2-4 short sentences"),
		"prompt must ask for '2-4 short sentences' (round-2 length cap)")
	t.assert_true(prompt.contains("always finish your last sentence"),
		"prompt must carry 'always finish your last sentence' (anti-clipping rule)")
	t.assert_true(prompt.contains("never invent named people, shops, fish or places"),
		"prompt must carry the invented-names ban verbatim")


func test_npc_client_max_tokens_160(t) -> void:
	var src := _read_source(CLIENT_SRC)
	t.assert_true(src != "", "npc_client.gd must be readable")
	if src == "":
		return
	t.assert_true(src.contains("\"max_tokens\": 160"),
		"npc_client.gd request must set max_tokens 160 (cozy spirit spec)")
	t.assert_true(not src.contains("\"max_tokens\": 80")
			and not src.contains("\"max_tokens\": 120"),
		"npc_client.gd request must no longer set max_tokens 80 or 120")


func test_scoring_tools_max_tokens_160(t) -> void:
	for path in [GAUNTLET_SRC, LIVELINESS_SRC]:
		var src := _read_source(path)
		t.assert_true(src != "", "%s must be readable" % path)
		if src == "":
			continue
		t.assert_true(src.contains("\"max_tokens\": 160"),
			"%s must send max_tokens 160 so scoring matches the game" % path)
		t.assert_true(not src.contains("\"max_tokens\": 80")
				and not src.contains("\"max_tokens\": 120"),
			"%s must no longer send max_tokens 80 or 120" % path)


# The rule sentences of the game prompt: everything between the intro
# ("You are <name>, <persona>. ") and the "\nFacts:" block. Every one of them
# must appear verbatim in the gauntlet SYS template, so the tool prompt can
# never drift from the game prompt's wording.
func _rule_sentences(prompt: String) -> Array[String]:
	var out: Array[String] = []
	var intro_end := prompt.find(". ")
	var facts_at := prompt.find("\nFacts:")
	if intro_end < 0 or facts_at <= intro_end:
		return out
	var rules := prompt.substr(intro_end + 2, facts_at - (intro_end + 2))
	for sentence in rules.split(". "):
		var s := str(sentence).strip_edges()
		if s != "":
			out.append(s)
	return out


func test_gauntlet_sys_matches_game_prompt(t) -> void:
	var prompt := _format_prompt()
	var src := _read_source(GAUNTLET_SRC)
	if prompt == "" or src == "":
		return
	var start := src.find("SYS =")
	var end := src.find("DK =")
	t.assert_true(start >= 0 and end > start, "gauntlet-npc.py must define a SYS template")
	if start < 0 or end <= start:
		return
	var sys_src := src.substr(start, end - start)
	var sentences := _rule_sentences(prompt)
	t.assert_true(not sentences.is_empty(),
		"the game prompt must expose rule sentences between its intro and 'Facts:'")
	if sentences.is_empty():
		return
	t.assert_true(sys_src.contains("Playful banter"),
		"gauntlet SYS template must carry the 'Playful banter' wording")
	t.assert_true(sys_src.contains("Never deny a person or place named in Facts"),
		"gauntlet SYS template must carry the never-deny wording")
	# Round-2 drift guard: the length cap and the invented-names ban must be
	# in the gauntlet SYS template too (same wording as the game prompt).
	t.assert_true(sys_src.contains("2-4 short sentences"),
		"gauntlet SYS template must carry the '2-4 short sentences' length cap")
	t.assert_true(sys_src.contains("always finish your last sentence"),
		"gauntlet SYS template must carry the 'always finish your last sentence' wording")
	t.assert_true(sys_src.contains("never invent named people, shops, fish or places"),
		"gauntlet SYS template must carry the invented-names ban")
	# No drift: EVERY core rule sentence of the game prompt must appear
	# verbatim in the gauntlet SYS template.
	for sentence in sentences:
		t.assert_true(sys_src.contains(sentence),
			"gauntlet SYS must carry the game prompt's wording verbatim: '%s'" % sentence)