extends SceneTree
# tools/prose.gd — placeholder writing inventory (job "prose-list").
# Headless: godot --headless --path . -s tools/prose.gd
# Collects every player-facing placeholder string — NPC names, personas and
# greetings, business titles, dish/item/pet/outfit names and descriptions, and
# the hints hard-coded in game/ui — into docs/design/2026-12-29-placeholder-
# writing.md, one line per string with the file Topher edits. Static funcs so
# tests/test_prose_list.gd can call collect() without running the scene tree.

const DOC_PATH := "res://docs/design/2026-12-29-placeholder-writing.md"
const NPC_DIR := "res://data/npc"
const BIZ_DIR := "res://data/businesses"
const ITEMS_PATH := "res://data/items.json"
const RECIPES_PATH := "res://data/recipes.json"
const PETS_PATH := "res://data/pets.json"
const OUTFITS_PATH := "res://data/outfits.json"
const SPOOK_PATH := "res://data/spook.json"
const MUSEUM_PATH := "res://data/museum.json"
const SCAN_DIRS := ["res://game/ui", "res://game/scripts"]
const SCAN_SCENES := "res://game/scenes"
# Player-facing properties and setters whose literals are prose.
const PROPS := ["text", "placeholder_text", "tooltip_text"]
const SETTERS := ["message", "msg", "hint", "reply", "toast", "label"]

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


## Outfit pieces carry no name field, so the display name has no source yet:
## flag it as a missing `name` field instead of offering the id as editable prose.
static func _collect_outfits(out: Array[Dictionary]) -> void:
	var path := OUTFITS_PATH
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not (parsed is Dictionary):
		return
	for row in (parsed as Dictionary).get("pieces", []) as Array:
		var rec := row as Dictionary
		var piece_id := str(rec.get("id", ""))
		_add(out, "outfit_name_missing", piece_id,
				"no `name` field — add one to this piece in data/outfits.json", path)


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


## One literal on one line: which player-facing slot it fills, or "" if none.
static func _kind_of(line: String, text: String) -> String:
	var stripped := line.strip_edges()
	if stripped.begins_with("#"):
		return ""
	for prop in PROPS:
		if stripped.contains(prop + " = \""):
			return "prop"
	for setter in SETTERS:
		if stripped.contains(setter + "(") or stripped.contains("set_" + setter):
			return "setter"
	# NPC dialogue returns: prose with a space and a word of four or more letters.
	if stripped.begins_with("return "):
		var letters := 0
		for ch in text:
			if ch.to_upper() != ch.to_lower():
				letters += 1
		if text.contains(" ") and letters >= 4:
			return "dialogue"
	return ""


## Quoted literals in one source file, in order, honouring backslash escapes.
static func _strings_in(source: String) -> Array[String]:
	var out: Array[String] = []
	var i := 0
	var len := source.length()
	while i < len:
		if source[i] != "\"":
			i += 1
			continue
		var buf := ""
		i += 1
		while i < len:
			var ch := source[i]
			if ch == "\\" and i + 1 < len:
				var nxt := source[i + 1]
				buf += ("\\n" if nxt == "n" else nxt)
				i += 2
				continue
			if ch == "\"":
				break
			buf += ch
			i += 1
		i += 1
		out.append(buf)
	return out


static func _collect_ui(out: Array[Dictionary], root: String) -> void:
	var dir := DirAccess.open(root)
	if dir == null:
		return
	var seen: Array[String] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		var path := root.path_join(fname)
		if dir.current_is_dir():
			_collect_ui(out, path)
		elif fname.ends_with(".gd") or fname.ends_with(".tscn"):
			if fname != "dev_notes.gd":
				for line in FileAccess.get_file_as_string(path).split("\n"):
					for text in _strings_in(line):
						var kind := _kind_of(line, text)
						if kind == "":
							continue
						if not seen.has(text):
							seen.append(text)
							_add(out, "ui_" + kind, fname, text, path)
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
	_collect_outfits(out)
	_collect_spook_labels(out)
	_collect_museum(out)
	for root in SCAN_DIRS:
		_collect_ui(out, root)
	_collect_ui(out, SCAN_SCENES)
	return out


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
					str(rec.get("text", "")), str(rec.get("file", ""))])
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
