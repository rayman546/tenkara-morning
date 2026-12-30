extends RefCounted
# prose-list: tools/prose.gd collects every player-facing placeholder string
# (NPC names/personas/greetings, dish/item/pet/outfit names and descriptions,
# hints hard-coded in game/ui) into docs/design/2026-12-29-placeholder-writing.md,
# each entry naming the file Topher edits. Red until the tool exists and the doc
# lists every data/npc name and every recipe name.

const PROSE_PATH := "res://tools/prose.gd"
const DOC_PATH := "res://docs/design/2026-12-29-placeholder-writing.md"
const NPC_DIR := "res://data/npc"
const RECIPES_PATH := "res://data/recipes.json"
# Strings the collector must not miss: short UI labels, spook/museum data,
# scene buttons and hard-coded script messages.
const REQUIRED := [
	"Ask", "Buy", "Cancel", "Close", "Kitchen", "Landed!", "Volume", "Rename", "Quit",
	"New Game", "Footsteps nearby", "Already donated a longer %s.",
	"Try %s if you want steady rises.", "You found a %s.",
]


func _script(t) -> Variant:
	var scr: Variant = load(PROSE_PATH)
	t.assert_true(scr is GDScript, "%s must exist and load as a script" % PROSE_PATH)
	return scr if scr is GDScript else null


func _json(path: String) -> Variant:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func _npc_names() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(NPC_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var parsed: Variant = _json(NPC_DIR.path_join(fname))
			if parsed is Dictionary:
				var nm := str((parsed as Dictionary).get("name", ""))
				if nm != "":
					out.append(nm)
		fname = dir.get_next()
	dir.list_dir_end()
	return out


func _recipe_names() -> Array[String]:
	var out: Array[String] = []
	var parsed: Variant = _json(RECIPES_PATH)
	if not (parsed is Dictionary):
		return out
	for row in (parsed as Dictionary).get("recipes", []) as Array:
		var nm := str((row as Dictionary).get("name", ""))
		if nm != "":
			out.append(nm)
	return out


## Every NPC name in data/npc/*.json is listed by the tool.
func test_every_npc_name_listed(t) -> void:
	var scr: Variant = _script(t)
	if scr == null:
		return
	var entries: Array = (scr as Script).collect()
	t.assert_true(not entries.is_empty(), "the tool collects placeholder entries")
	var names := _npc_names()
	t.assert_true(not names.is_empty(), "data/npc names found to check")
	for nm in names:
		var found := false
		for e in entries:
			if str((e as Dictionary).get("text", "")) == nm:
				found = true
				break
		t.assert_true(found, "NPC name '%s' is listed by the tool" % nm)


## Every recipe name in data/recipes.json is listed by the tool.
func test_every_recipe_name_listed(t) -> void:
	var scr: Variant = _script(t)
	if scr == null:
		return
	var entries: Array = (scr as Script).collect()
	var names := _recipe_names()
	t.assert_true(not names.is_empty(), "recipes found to check")
	for nm in names:
		var found := false
		for e in entries:
			if str((e as Dictionary).get("text", "")) == nm:
				found = true
				break
		t.assert_true(found, "recipe name '%s' is listed by the tool" % nm)


## The written doc exists and carries every NPC name, every recipe name and the
## strings that a heuristic scan would drop.
func test_doc_lists_names_and_recipes(t) -> void:
	t.assert_true(FileAccess.file_exists(DOC_PATH), "%s must exist" % DOC_PATH)
	if not FileAccess.file_exists(DOC_PATH):
		return
	var text := FileAccess.get_file_as_string(DOC_PATH)
	for nm in _npc_names():
		t.assert_true(text.contains(nm), "doc lists NPC name '%s'" % nm)
	for nm in _recipe_names():
		t.assert_true(text.contains(nm), "doc lists recipe name '%s'" % nm)
	for need in REQUIRED:
		t.assert_true(text.contains(need), "doc lists '%s'" % need)
	t.assert_true(text.contains("data/npc/"), "doc points at the npc data files")
	t.assert_true(text.contains("data/recipes.json"), "doc points at the recipe data file")
	t.assert_true(text.contains("data/spook.json"), "doc points at the spook data file")
	t.assert_true(text.contains("data/museum.json"), "doc points at the museum data file")
	t.assert_true(text.contains("game/scripts/area_base.gd"), "doc points at area_base.gd")
	t.assert_true(text.contains("game/scripts/npc/npc_client.gd"), "doc points at npc_client.gd")
	t.assert_true(text.contains("game/scenes/title.tscn"), "doc points at title.tscn")


## Outfit ids are not offered as editable prose; the missing display name is.
func test_outfit_ids_not_offered_as_editable(t) -> void:
	t.assert_true(FileAccess.file_exists(DOC_PATH), "%s must exist" % DOC_PATH)
	if not FileAccess.file_exists(DOC_PATH):
		return
	var text := FileAccess.get_file_as_string(DOC_PATH)
	t.assert_true(text.contains("outfit_name_missing"), "doc flags the missing outfit name field")
	t.assert_true(text.contains("add one to this piece in data/outfits.json"),
			"doc names the display-name source instead of the mutable id")
