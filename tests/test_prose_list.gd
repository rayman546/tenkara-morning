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
# Player-readable data the scan used to miss: insect names, area and lane
# names, and the fallbacks hard-coded in the UI scripts.
const REQUIRED_DATA := [
	"Tan Caddis", "Stream Midge", "Blue Damselfly", "Pond Mayfly",
	"Cedar Brook (upper)", "Riffle Run", "Cedar Town",
	"Bamboo Tenkara", "Level Line", "4X Tippet", "Sakasa Kebari", "Cedar Brook",
	"None yet", "free (unlocked)",
	"Tip too low: line dragging · %s sasoi · %s lift",
	"Tip too high: fly skating · %s sasoi · %s lift",
	"Tip just right: dead drift · %s sasoi · %s lift",
	"E sit & idle fish", "E talk", "E talk · B %s",
	"Press %s to lock aim", "Right Stick", "Left/Right Arrows", "Cooked.",
]
# `.get(key, default)` fallbacks that feed NPC prose/prompt generation or
# machine verbs — not text the player reads (prose-list-fix review item 4).
const NOT_FALLBACKS := [
	"starter rod", "the pond", "a local angler", "these waters", "a meal", "exit to",
]
# Dictionary keys, node names and mode strings that sit on prose lines but
# are not prose (prose-list-fix review item 1).
const NOT_PROSE := [
	"name", "length_cm", "tier", "money", "count", "persona", "unlock", "Label",
	"Game", ",", "screen", "relative", "front", "arc",
]
# Dev/bot diagnostics that never reach the player (review item 2).
const NOT_PLAYER_FACING := [
	"no SceneTree", "missing autoload", "no lanes", "stuck",
	"no such pet:", "already own", "bought", "unlocked", "too expensive for",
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


## The committed doc exists and lists every data/npc name and every recipe
## name. Only that check reads the doc on disk; content and escaping are
## asserted against render(collect()) below, so editing the doc never breaks
## the suite.
func test_doc_lists_names_and_recipes(t) -> void:
	t.assert_true(FileAccess.file_exists(DOC_PATH), "%s must exist" % DOC_PATH)
	if not FileAccess.file_exists(DOC_PATH):
		return
	var text := FileAccess.get_file_as_string(DOC_PATH)
	for nm in _npc_names():
		t.assert_true(text.contains(nm), "doc lists NPC name '%s'" % nm)
	for nm in _recipe_names():
		t.assert_true(text.contains(nm), "doc lists recipe name '%s'" % nm)


## The rendered inventory carries the strings a heuristic scan would drop and
## points at the data files — asserted on render(collect()), not the committed
## doc (review item 7).
func test_rendered_inventory_content(t) -> void:
	var scr: Variant = _script(t)
	if scr == null:
		return
	var rendered: String = (scr as Script).render((scr as Script).collect())
	for need in REQUIRED:
		t.assert_true(rendered.contains(need), "rendered inventory lists '%s'" % need)
	t.assert_true(rendered.contains("data/npc/"), "inventory points at the npc data files")
	t.assert_true(rendered.contains("data/recipes.json"), "inventory points at the recipe data file")
	t.assert_true(rendered.contains("data/spook.json"), "inventory points at the spook data file")
	t.assert_true(rendered.contains("data/museum.json"), "inventory points at the museum data file")
	t.assert_true(rendered.contains("game/scripts/area_base.gd"), "inventory points at area_base.gd")
	t.assert_true(rendered.contains("game/scripts/npc/npc_client.gd"), "inventory points at npc_client.gd")
	t.assert_true(rendered.contains("game/scenes/title.tscn"), "inventory points at title.tscn")


## Dictionary keys, node names and mode strings on prose lines are not prose
## and must not be listed (review item 1).
func test_ui_noise_not_collected(t) -> void:
	var scr: Variant = _script(t)
	if scr == null:
		return
	var entries: Array = (scr as Script).collect()
	for bad in NOT_PROSE:
		for e in entries:
			t.assert_true(str((e as Dictionary).get("text", "")) != bad,
					"non-prose literal '%s' is not collected" % bad)


## Dev/bot diagnostics (autoplay.gd, pets.gd result codes) never reach the
## player and are not collected (review item 2).
func test_diagnostics_not_collected(t) -> void:
	var scr: Variant = _script(t)
	if scr == null:
		return
	var entries: Array = (scr as Script).collect()
	for bad in NOT_PLAYER_FACING:
		for e in entries:
			t.assert_true(str((e as Dictionary).get("text", "")) != bad,
					"diagnostic '%s' is not collected" % bad)


## Insect names, area/lane names and hard-coded UI fallbacks are collected
## (review item 3).
func test_missing_player_text_collected(t) -> void:
	var scr: Variant = _script(t)
	if scr == null:
		return
	var entries: Array = (scr as Script).collect()
	for need in REQUIRED_DATA:
		var found := false
		for e in entries:
			if str((e as Dictionary).get("text", "")) == need:
				found = true
				break
		t.assert_true(found, "player-facing text '%s' is collected" % need)


## Non-player-facing prompt fallbacks (NPC prose generation, machine verbs)
## are not collected (review item 4).
func test_prompt_fallbacks_excluded(t) -> void:
	var scr: Variant = _script(t)
	if scr == null:
		return
	var entries: Array = (scr as Script).collect()
	for bad in NOT_FALLBACKS:
		for e in entries:
			t.assert_true(str((e as Dictionary).get("text", "")) != bad,
					"prompt fallback '%s' is not collected" % bad)


## The same string in two files is listed once per file, so the writer sees
## every edit target (review item 4).
func test_shared_string_lists_every_file(t) -> void:
	var scr: Variant = _script(t)
	if scr == null:
		return
	var entries: Array = (scr as Script).collect()
	var files: Array[String] = []
	for e in entries:
		var rec := e as Dictionary
		if str(rec.get("text", "")) == "Coins: %d":
			var f := str(rec.get("file", ""))
			if not files.has(f):
				files.append(f)
	t.assert_true(files.size() >= 2,
			"'Coins: %%d' is listed for every file that shows it (got %d)" % [files.size()])


## Quotes inside entry text are escaped in the rendered doc so nested quotes
## never break the markdown line (review item 6).
func test_rendered_quotes_are_escaped(t) -> void:
	var scr: Variant = _script(t)
	if scr == null:
		return
	var one: Array[Dictionary] = [{"kind": "ui_prop", "id": "outfit_panel.tscn",
			"text": "Rin: \"Fine...\"", "file": "res://game/ui/outfit_panel.tscn"}]
	var rendered: String = (scr as Script).render(one)
	t.assert_true(rendered.contains("Rin: \\\"Fine...\\\""),
			"rendered entry escapes inner quotes")


## Outfit ids are not offered as editable prose; the missing display name is.
func test_outfit_ids_not_offered_as_editable(t) -> void:
	t.assert_true(FileAccess.file_exists(DOC_PATH), "%s must exist" % DOC_PATH)
	if not FileAccess.file_exists(DOC_PATH):
		return
	var text := FileAccess.get_file_as_string(DOC_PATH)
	t.assert_true(text.contains("outfit_name_missing"), "doc flags the missing outfit name field")
	t.assert_true(text.contains("add one to this piece in data/outfits.json"),
			"doc names the display-name source instead of the mutable id")
