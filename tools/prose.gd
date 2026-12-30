extends SceneTree
# tools/prose.gd — placeholder writing inventory (job "prose-list-fix").
# Headless: godot --headless --path . -s tools/prose.gd
# Collects every player-facing placeholder string — NPC names, personas and
# greetings, business titles, dish/item/pet/outfit/insect names and
# descriptions, area and zone names, and the hints hard-coded in game/ui —
# into docs/design/2026-12-29-placeholder-writing.md, one line per string
# with the file Topher edits. Static funcs so tests/test_prose_list.gd can
# call collect() without running the scene tree.
#
# The UI scan is positional: only the string actually assigned to a label
# property, passed to a message-style setter, returned as dialogue, or used
# as a player-readable `.get()` fallback is collected. Dictionary keys, node
# names, action ids and comparison operands on the same line are not prose,
# and dev/bot diagnostics (autoplay.gd, pets.gd result codes) never reach the
# player, so they are excluded too.

const DOC_PATH := "res://docs/design/2026-12-29-placeholder-writing.md"
const NPC_DIR := "res://data/npc"
const BIZ_DIR := "res://data/businesses"
const ITEMS_PATH := "res://data/items.json"
const RECIPES_PATH := "res://data/recipes.json"
const PETS_PATH := "res://data/pets.json"
const OUTFITS_PATH := "res://data/outfits.json"
const INSECTS_PATH := "res://data/insects.json"
const AREAS_DIR := "res://data/areas"
const SPOOK_PATH := "res://data/spook.json"
const MUSEUM_PATH := "res://data/museum.json"
const SCAN_DIRS := ["res://game/ui", "res://game/scripts"]
const SCAN_SCENES := "res://game/scenes"
# Label properties whose assigned literals are prose.
const PROPS := ["placeholder_text", "tooltip_text", "text"]
# Setter function names whose first string argument is prose the player reads.
# Deliberately excludes "label": every `*_label(...)` formatter call would
# drag its mode keys ("arc", "screen", ...) into the inventory.
const SETTER_WORDS := ["message", "msg", "hint", "reply", "toast"]
# Dev/bot diagnostics that never reach the player.
const SKIP_FILES := [
	"res://game/scripts/autoplay.gd",
	"res://game/ui/dev_notes.gd",
]
# Files whose `.get(key, default)` fallbacks feed NPC prose/prompt generation,
# not text the player reads directly (factsheet lines, NPC client templates,
# meal buff display names).
const FALLBACK_SKIP_FILES := [
	"npc/factsheet.gd",
	"npc/npc_client.gd",
	"features/meal_buffs.gd",
]
# Dictionary keys whose `.get(key, default)` fallback is player-readable text.
const FALLBACK_KEYS := [
	"message", "msg", "name", "label", "text", "title", "description", "hint",
	"not_tired_text",
]
# Result codes that read like prose but are machine status strings only.
const SKIP_TEXTS := {
	"res://game/scripts/features/pets.gd": [
		"no such pet:", "already own", "unlock via", "unlocked",
		"too expensive for", "bought",
	],
}

# NPC prose fields, in the order they are read out of each data/npc record.
const NPC_FIELDS := [
	["name", "npc_name"],
	["persona", "npc_persona"],
	["greetings", "npc_greeting"],
	["hot_spots", "npc_hot_spot"],
	["shop_directions", "npc_directions"],
	["suggested_questions", "npc_question"],
	["personal_facts", "npc_fact"],
	["relationships", "npc_relationship"],
	["week_events", "npc_event"],
	["forecast_source", "npc_forecast"],
]

static var _rx_prop_gd: RegEx = null
static var _rx_prop_tscn: RegEx = null
static var _rx_setter_var: RegEx = null
static var _rx_ternary_assign: RegEx = null
static var _rx_get_default: RegEx = null


## One placeholder string: kind, the record it belongs to, the text, the file.
static func _entry(kind: String, id: String, text: String, file: String) -> Dictionary:
	return {"kind": kind, "id": id, "text": text, "file": file}


static func _add(out: Array[Dictionary], kind: String, id: String, text: String, file: String) -> void:
	var trimmed := text.strip_edges()
	if trimmed == "":
		return
	out.append(_entry(kind, id, trimmed, file))


## Every string field of one data/npc record, keyed by the record id.
static func _collect_npc(out: Array[Dictionary], path: String) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	var rec := parsed as Dictionary
	var npc_id := str(rec.get("id", path.get_file()))
	for field in NPC_FIELDS:
		var key := str((field as Array)[0])
		var kind := str((field as Array)[1])
		var value: Variant = rec.get(key, null)
		if value is String:
			_add(out, kind, npc_id, value, path)
		elif value is Array:
			for item in value as Array:
				_add(out, kind, npc_id, str(item), path)
	# stories and quest_lines are keyed dicts of prose.
	for group in ["stories", "quest_lines"]:
		var sub: Variant = rec.get(group, null)
		if sub is Dictionary:
			for key in (sub as Dictionary):
				_add(out, "npc_" + group, npc_id + "." + str(key), str(sub[key]), path)


## Business titles (shop names the player reads on the panel).
static func _collect_businesses(out: Array[Dictionary]) -> void:
	var dir := DirAccess.open(BIZ_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var path := BIZ_DIR.path_join(fname)
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				var rec := parsed as Dictionary
				var biz_id := str(rec.get("id", fname.get_file()))
				_add(out, "business_title", biz_id, str(rec.get("title", "")), path)
		fname = dir.get_next()
	dir.list_dir_end()


static func _collect_items(out: Array[Dictionary]) -> void:
	var path := ITEMS_PATH
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	for row in (parsed as Dictionary).get("items", []) as Array:
		var rec := row as Dictionary
		var item_id := str(rec.get("id", ""))
		_add(out, "item_name", item_id, str(rec.get("name", "")), path)
		_add(out, "item_description", item_id, str(rec.get("description", "")), path)


static func _collect_recipes(out: Array[Dictionary]) -> void:
	var path := RECIPES_PATH
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	for row in (parsed as Dictionary).get("recipes", []) as Array:
		var rec := row as Dictionary
		var dish_id := str(rec.get("id", ""))
		_add(out, "recipe_name", dish_id, str(rec.get("name", "")), path)
		_add(out, "recipe_description", dish_id, str(rec.get("description", "")), path)


static func _collect_pets(out: Array[Dictionary]) -> void:
	var path := PETS_PATH
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	for row in (parsed as Dictionary).get("pets", []) as Array:
		var rec := row as Dictionary
		_add(out, "pet_name", str(rec.get("id", "")), str(rec.get("name", "")), path)


static func _collect_insects(out: Array[Dictionary]) -> void:
	var path := INSECTS_PATH
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	for row in (parsed as Dictionary).get("insects", []) as Array:
		var rec := row as Dictionary
		_add(out, "insect_name", str(rec.get("id", "")), str(rec.get("name", "")), path)


## Area names and fishing-lane (zone) names from data/areas; height grids
## carry no prose and are skipped.
static func _collect_areas(out: Array[Dictionary]) -> void:
	var dir := DirAccess.open(AREAS_DIR)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json") and not fname.ends_with("_height.json"):
			var path := AREAS_DIR.path_join(fname)
			var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
			if parsed is Dictionary:
				var rec := parsed as Dictionary
				var area_id := str(rec.get("id", fname.get_file()))
				_add(out, "area_name", area_id, str(rec.get("name", "")), path)
				for lane in rec.get("lanes", []) as Array:
					if lane is Dictionary:
						_add(out, "zone_name", area_id + "." + str((lane as Dictionary).get("id", "")),
								str((lane as Dictionary).get("name", "")), path)
		fname = dir.get_next()
	dir.list_dir_end()


## Outfit pieces: collect name/description when the record carries them and
## flag only the pieces that really lack a `name` field.
static func _collect_outfits(out: Array[Dictionary]) -> void:
	var path := OUTFITS_PATH
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	for row in (parsed as Dictionary).get("pieces", []) as Array:
		var rec := row as Dictionary
		var piece_id := str(rec.get("id", ""))
		var name_val: Variant = rec.get("name", null)
		if name_val is String and (name_val as String).strip_edges() != "":
			_add(out, "outfit_name", piece_id, name_val, path)
		else:
			_add(out, "outfit_name_missing", piece_id,
					"no `name` field — add one to this piece in data/outfits.json", path)
		var desc_val: Variant = rec.get("description", null)
		if desc_val is String and (desc_val as String).strip_edges() != "":
			_add(out, "outfit_description", piece_id, desc_val, path)


## Player-readable labels in data/spook.json (nested under "sources").
static func _collect_spook(out: Array[Dictionary], node: Variant, prefix: String) -> void:
	if node is Dictionary:
		for key in (node as Dictionary):
			var sub: Variant = (node as Dictionary)[key]
			if sub is Dictionary and (sub as Dictionary).has("label"):
				_add(out, "spook_label", prefix + str(key), str((sub as Dictionary).get("label", "")), SPOOK_PATH)
			_collect_spook(out, sub, prefix + str(key) + ".")


static func _collect_spook_labels(out: Array[Dictionary]) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SPOOK_PATH))
	if not (parsed is Dictionary):
		return
	_collect_spook(out, (parsed as Dictionary).get("sources", null), "")


## Player-readable messages in data/museum.json.
static func _collect_museum(out: Array[Dictionary]) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MUSEUM_PATH))
	if not (parsed is Dictionary):
		return
	var msgs: Variant = (parsed as Dictionary).get("messages", null)
	if msgs is Dictionary:
		for key in (msgs as Dictionary):
			_add(out, "museum_message", str(key), str((msgs as Dictionary)[key]), MUSEUM_PATH)


# --------------------------------------------------------------------------
# UI scan: positional extraction of the strings a player can read.
# --------------------------------------------------------------------------

static func _prop_gd() -> RegEx:
	if _rx_prop_gd == null:
		_rx_prop_gd = RegEx.new()
		_rx_prop_gd.compile("\\.(placeholder_text|tooltip_text|text)\\s*=\\s*")
	return _rx_prop_gd


static func _prop_tscn() -> RegEx:
	if _rx_prop_tscn == null:
		_rx_prop_tscn = RegEx.new()
		_rx_prop_tscn.compile("^\\s*(placeholder_text|tooltip_text|text)\\s*=\\s*")
	return _rx_prop_tscn


static func _setter_var() -> RegEx:
	if _rx_setter_var == null:
		_rx_setter_var = RegEx.new()
		_rx_setter_var.compile("^\\s*(var\\s+)?[A-Za-z0-9_]*(message|msg|hint|reply|toast)"
				+ "\\s*(:\\s*[A-Za-z_][A-Za-z0-9_]*\\s*)?:?=(?!=)")
	return _rx_setter_var


static func _ternary_assign() -> RegEx:
	if _rx_ternary_assign == null:
		_rx_ternary_assign = RegEx.new()
		_rx_ternary_assign.compile("^\\s*(var\\s+)?[A-Za-z_][A-Za-z0-9_]*\\s*(:\\s*[A-Za-z_][A-Za-z0-9_]*\\s*)?:?=\\s*(?=\")")
	return _rx_ternary_assign


static func _get_default_rx() -> RegEx:
	if _rx_get_default == null:
		_rx_get_default = RegEx.new()
		_rx_get_default.compile("\\.get\\(\\s*\"([^\"]*)\"\\s*,\\s*\"([^\"]*)\"")
	return _rx_get_default


static func _is_ident_char(ch: String) -> bool:
	return (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") \
			or (ch >= "0" and ch <= "9") or ch == "_"


## Identifier ending right before pos.
static func _ident_ending_at(line: String, pos: int) -> String:
	var i := pos
	while i > 0 and _is_ident_char(line[i - 1]):
		i -= 1
	return line.substr(i, pos - i)


## Does this literal read as player prose? (a space and four or more letters)
static func _reads_as_prose(text: String) -> bool:
	if not text.contains(" "):
		return false
	var letters := 0
	for ch in text:
		if ch.to_upper() != ch.to_lower():
			letters += 1
	return letters >= 4


## Read the string literal at line[i] (which must be the opening quote).
## Returns [decoded_text, index_after_closing_quote], or [] if not a quote.
static func _read_string(line: String, i: int) -> Array:
	if i < 0 or i >= line.length() or line[i] != "\"":
		return []
	var buf := ""
	i += 1
	while i < line.length():
		var ch := line[i]
		if ch == "\\" and i + 1 < line.length():
			var nxt := line[i + 1]
			if nxt == "n":
				buf += "\n"
			elif nxt == "t":
				buf += "\t"
			elif nxt == "r":
				buf += "\r"
			else:
				buf += nxt
			i += 2
			continue
		if ch == "\"":
			return [buf, i + 1]
		buf += ch
		i += 1
	return [buf, i]


## Start offset of the prose region on a .tscn property line, or -1.
static func _tscn_region(line: String) -> int:
	var m := _prop_tscn().search(line)
	return m.get_end(0) if m != null else -1


## Prose region on a .gd line: [start_offset, setter_paren_offset, kind] or [].
## setter_paren is the opening paren of the setter call whose first argument
## is prose (only set for direct setter-call regions).
static func _gd_region(line: String) -> Array:
	var stripped := line.strip_edges()
	if stripped.begins_with("#") or stripped.begins_with("return "):
		return []
	var m := _prop_gd().search(line)
	if m != null:
		return [m.get_end(0), -1, "prop"]
	# Setter call: first `(` (outside strings) whose identifier ends with a
	# setter word, e.g. _set_msg(, _wire_insect_message(, _finish_reply(.
	var in_str := false
	var i := 0
	while i < line.length():
		var ch := line[i]
		if in_str:
			if ch == "\\":
				i += 2
				continue
			if ch == "\"":
				in_str = false
			i += 1
			continue
		if ch == "\"":
			in_str = true
			i += 1
			continue
		if ch == "(":
			var ident := _ident_ending_at(line, i)
			for word in SETTER_WORDS:
				if ident.ends_with(word):
					return [i + 1, i, "setter"]
		i += 1
	# .call("<setter-ish>", "..."): the method name is the first argument,
	# the prose follows it.
	var call_idx := line.find(".call(\"")
	if call_idx >= 0:
		var parsed := _read_string(line, call_idx + 6)
		if not parsed.is_empty():
			var method_name := str(parsed[0])
			for word in SETTER_WORDS:
				if method_name.ends_with(word):
					return [int(parsed[1]), -1, "setter"]
	# Assignment to a setter-named variable: hint = "Tip too low...".
	var vm := _setter_var().search(line)
	if vm != null:
		return [vm.get_end(0), -1, "setter"]
	# Ternary assigned from a string literal: var s := "fmt" ... else "None yet".
	if line.contains(" else "):
		var tm := _ternary_assign().search(line)
		if tm != null:
			return [tm.get_end(0), -1, "ternary"]
	return []


## Literal positions that are `.get(key, default)` fallbacks; those are only
## player-readable when the fallback rule collects them.
static func _get_default_positions(line: String) -> Dictionary:
	var out: Dictionary = {}
	for m in _get_default_rx().search_all(line):
		out[int(m.get_start(2)) - 1] = true
	return out


## Is this literal a comparison operand (`== "x"` / `!= "x"`)?
static func _is_comparison_operand(line: String, start: int) -> bool:
	var k := start - 1
	while k >= 0 and line[k] == " ":
		k -= 1
	return k >= 1 and line[k] == "=" and (line[k - 1] == "=" or line[k - 1] == "!")


## Is this literal the receiver of a method call (`", ".join(...)`)?
static func _is_call_receiver(line: String, end: int) -> bool:
	var m := end
	while m < line.length() and line[m] == " ":
		m += 1
	if m + 1 >= line.length() or line[m] != "." or not _is_ident_char(line[m + 1]):
		return false
	var p := m + 1
	while p < line.length() and _is_ident_char(line[p]):
		p += 1
	return p < line.length() and line[p] == "("


## Is this literal the first argument of a method call (`.get("key", ...)`,
## `cr.call("count")`)? Grouping parens and bare identifiers are not call
## contexts; only a `.` right before the paren counts for an empty ident.
static func _is_first_call_arg(line: String, start: int, setter_paren: int) -> bool:
	var p := start - 1
	while p >= 0 and line[p] == " ":
		p -= 1
	if p < 0 or line[p] != "(" or p == setter_paren:
		return false
	var ident := _ident_ending_at(line, p)
	if ident == "":
		return p >= 1 and line[p - 1] == "."  # `.get(`, `.call(`
	return ident != "else" and ident != "if" and ident != "return"


## Is this literal a ternary branch (`else "x"`) inside some other call's
## argument list? Those are formatter mode keys ("relative"), not prose.
static func _is_call_arg_ternary(line: String, start: int, setter_paren: int) -> bool:
	var depth := 0
	var i := start - 1
	while i >= 0:
		var ch := line[i]
		if ch == "\"":
			# skip backwards over the string this sits in
			var j := i - 1
			while j >= 0 and line[j] != "\"":
				j -= 1
			i = j
			if i < 0:
				break
			i -= 1
			continue
		if ch == ")":
			depth += 1
		elif ch == "(":
			if depth == 0:
				return i != setter_paren
			depth -= 1
		i -= 1
	return false

static func _ends_with_else(line: String, start: int) -> bool:
	var k := start - 1
	while k >= 0 and line[k] == " ":
		k -= 1
	return k >= 3 and line.substr(k - 3, 4) == "else"

## Keep/drop one literal of a prose region. Get-defaults are dropped here and
## picked up by the fallback rule when they read as prose.
static func _keep_region_literal(line: String, start: int, end: int, text: String,
		setter_paren: int, get_defaults: Dictionary) -> bool:
	if text.strip_edges() == "":
		return false
	if get_defaults.has(start):
		return false
	if _is_comparison_operand(line, start):
		return false
	if _is_call_receiver(line, end):
		return false
	if _is_first_call_arg(line, start, setter_paren):
		return false
	# Ternary else-branches inside another call's parens: drop mode keys
	# ("relative"), keep prose ("E sit & idle fish").
	if _is_call_arg_ternary(line, start, setter_paren) and _ends_with_else(line, start) \
			and not _reads_as_prose(text):
		return false
	return true


## Literals of one region slice of one line, in order.
static func _slice_literals(line: String, start: int, setter_paren: int,
		get_defaults: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var i := start
	while i < line.length():
		var ch := line[i]
		if ch != "\"":
			i += 1
			continue
		var parsed := _read_string(line, i)
		if parsed.is_empty():
			break
		var lit_start := i
		i = int(parsed[1])
		if _keep_region_literal(line, lit_start, i, str(parsed[0]), setter_paren, get_defaults):
			out.append(str(parsed[0]))
	return out


## Open `[` depth from start (format-argument blocks span lines), skipping
## string literals.
static func _open_block_depth(line: String, start: int) -> int:
	var depth := 0
	var i := start
	while i < line.length():
		var ch := line[i]
		if ch == "\"":
			var parsed := _read_string(line, i)
			if parsed.is_empty():
				break
			i = int(parsed[1])
			continue
		if ch == "[":
			depth += 1
		elif ch == "]":
			depth -= 1
		i += 1
	return depth


## Player-readable `.get(key, "default")` fallbacks on one line of one file:
## only display-ish keys, and never in NPC prose/prompt-generation files.
static func _get_defaults(line: String, path: String) -> Array[String]:
	var out: Array[String] = []
	for f in FALLBACK_SKIP_FILES:
		if path.ends_with(f):
			return out
	for m in _get_default_rx().search_all(line):
		var key := m.get_string(1)
		var text := m.get_string(2)
		if text.strip_edges() == "" or not FALLBACK_KEYS.has(key) or out.has(text):
			continue
		out.append(text)
	return out


## Collect every player-facing literal of one scanned file.
static func _collect_ui_file(out: Array[Dictionary], path: String, fname: String) -> void:
	if SKIP_FILES.has(path):
		return
	var skip_texts: Array = SKIP_TEXTS.get(path, [])
	var seen: Dictionary = {}  # dedupe per FILE: the same string in two files
	# names two edit targets, and one entry per file is what a writer needs.
	var lines := FileAccess.get_file_as_string(path).split("\n")
	var is_tscn := fname.ends_with(".tscn")
	var block := 0
	var i := 0
	while i < lines.size():
		var line := lines[i]
		var texts: Array[String] = []
		var kind := ""
		var stripped := line.strip_edges()
		if block > 0:
			texts = _slice_literals(line, 0, -1, _get_default_positions(line))
			kind = "prop"
			block += _open_block_depth(line, 0)
			if block <= 0:
				block = 0
		elif not is_tscn and stripped.begins_with("return "):
			# `.get(key, default)` literals are never standalone prose here;
			# only the fallback rule below may collect them.
			for text in _slice_literals(line, 0, -1, _get_default_positions(line)):
				if _reads_as_prose(text):
					texts.append(text)
			kind = "dialogue"
		else:
			var start := -1
			var setter_paren := -1
			if is_tscn:
				start = _tscn_region(line)
				kind = "prop"
			else:
				var region := _gd_region(line)
				if not region.is_empty():
					start = int(region[0])
					setter_paren = int(region[1])
					kind = str(region[2])
			if start >= 0:
				var get_defaults := _get_default_positions(line)
				texts = _slice_literals(line, start, setter_paren, get_defaults)
				if kind == "ternary":
					# Ternary-from-literal lines: keep prose-reading literals
					# and format strings, so mode keys ("front", "weak_hook",
					# "arc") stay out.
					var kept: Array[String] = []
					for text in texts:
						if _reads_as_prose(text) or text.contains("%"):
							kept.append(text)
					texts = kept
				block = _open_block_depth(line, start) if not is_tscn else 0
		if not is_tscn:
			for text in _get_defaults(line, path):
				if not texts.has(text):
					texts.append(text)
					if kind == "":
						kind = "fallback"
		for text in texts:
			var trimmed := text.strip_edges()
			if trimmed == "" or seen.has(trimmed):
				continue
			if skip_texts.has(trimmed):
				seen[trimmed] = true
				continue
			seen[trimmed] = true
			_add(out, "ui_" + kind, fname, trimmed, path)
		i += 1


static func _collect_ui(out: Array[Dictionary], root: String) -> void:
	var dir := DirAccess.open(root)
	if dir == null:
		return
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		var path := root.path_join(fname)
		if dir.current_is_dir():
			_collect_ui(out, path)
		elif fname.ends_with(".gd") or fname.ends_with(".tscn"):
			_collect_ui_file(out, path, fname)
		fname = dir.get_next()
	dir.list_dir_end()


## Every placeholder string, grouped by source.
static func collect() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var dir := DirAccess.open(NPC_DIR)
	if dir != null:
		dir.list_dir_begin()
		var fname := dir.get_next()
		while fname != "":
			if not dir.current_is_dir() and fname.ends_with(".json"):
				_collect_npc(out, NPC_DIR.path_join(fname))
			fname = dir.get_next()
		dir.list_dir_end()
	_collect_businesses(out)
	_collect_items(out)
	_collect_recipes(out)
	_collect_pets(out)
	_collect_insects(out)
	_collect_outfits(out)
	_collect_areas(out)
	_collect_spook_labels(out)
	_collect_museum(out)
	for root in SCAN_DIRS:
		_collect_ui(out, root)
	_collect_ui(out, SCAN_SCENES)
	return out


## Markdown-safe entry text: escape quotes and real newlines so nested
## quotes never break the rendered line.
static func _md_escape(text: String) -> String:
	return text.replace("\\", "\\\\").replace("\"", "\\\"") \
			.replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t")


## The markdown inventory: one line per string, each naming the file to edit.
static func render(entries: Array[Dictionary]) -> String:
	var lines: Array[String] = []
	lines.append("# Placeholder writing inventory (2026-12-29)")
	lines.append("")
	lines.append("Every player-facing string that is placeholder text, with the file to edit.")
	lines.append("Generated by `tools/prose.gd`; rewrite the text in the listed file.")
	lines.append("")
	var kinds: Array[String] = []
	for e in entries:
		var kind := str((e as Dictionary).get("kind", ""))
		if not kinds.has(kind):
			kinds.append(kind)
	kinds.sort()
	for kind in kinds:
		var count := 0
		for e in entries:
			if str((e as Dictionary).get("kind", "")) == kind:
				count += 1
		lines.append("## %s (%d)" % [kind, count])
		lines.append("")
		for e in entries:
			var rec := e as Dictionary
			if str(rec.get("kind", "")) != kind:
				continue
			lines.append("- `%s` — \"%s\" — edit `%s`" % [str(rec.get("id", "")),
					_md_escape(str(rec.get("text", ""))), str(rec.get("file", ""))])
		lines.append("")
	return "\n".join(lines) + "\n"


static func write_doc() -> String:
	var text := render(collect())
	var file := FileAccess.open(DOC_PATH, FileAccess.WRITE)
	if file == null:
		return ""
	file.store_string(text)
	return text


func _initialize() -> void:
	var entries := collect()
	var text := write_doc()
	print("PROSE entries=%d doc=%s" % [entries.size(), DOC_PATH])
	quit(0 if text != "" else 1)