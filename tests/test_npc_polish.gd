extends RefCounted
# Failing tests for the NPC polish contract in docs/design/2026-12-16-weather-core.md
# ("NPC polish (two approved fixes from planned item 9)"):
#   1. Dot (shopkeeper) must carry the hot-water fact Wren's sheet has (the fact
#      npc_client._hot_water_reply() answers from), and Dot's offline reply to
#      "Where's the hot water?" must name that place — never an unknown fallback.
#   2. No player-facing string may say "Mirror Pond": the notebook record line,
#      the end-screen catch details, every string in data/npc/*.json, and every
#      FactSheet fact for every NPC. The notebook record line must name
#      "Circumference Pond".
# Red now, green after the implementation job.

const NPC_DIR := "res://data/npc"
const UNKNOWN_PHRASES: Array[String] = ["i don't know", "couldn't say", "not sure"]


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _npc_ids() -> Array[String]:
	var out: Array[String] = []
	var dir := DirAccess.open(NPC_DIR)
	if dir == null:
		return out
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			out.append(fname.get_basename())
		fname = dir.get_next()
	dir.list_dir_end()
	return out


func _hot_spots_fact(sheet: Dictionary) -> String:
	# The "Hot spots (good fishing spots / 'hot water'):" fact on a sheet — the
	# hot-water fact _hot_water_reply draws on.
	for raw in sheet.get("facts", []):
		var s := str(raw)
		if s.begins_with("Hot spots"):
			return s
	return ""


func _spot_name(spot: String) -> String:
	var name_part := spot
	if name_part.contains("("):
		name_part = name_part.get_slice("(", 0)
	return name_part.strip_edges()


func _collect_strings(value: Variant, out: Array[String]) -> void:
	match typeof(value):
		TYPE_STRING:
			out.append(str(value))
		TYPE_DICTIONARY:
			var d := value as Dictionary
			for k in d.keys():
				_collect_strings(d[k], out)
		TYPE_ARRAY:
			for v in value as Array:
				_collect_strings(v, out)


# --- Fix 1: Dot's hot-water fact -------------------------------------------------

func test_shopkeeper_sheet_carries_wrens_hot_water_fact(t) -> void:
	var fs := _autoload("FactSheet")
	var client := _autoload("NpcClient")
	t.assert_true(fs != null, "FactSheet autoload missing")
	t.assert_true(client != null, "NpcClient autoload missing")
	if fs == null or client == null:
		return
	var wren_sheet: Dictionary = fs.build("old_ranger", "free")
	var dot_sheet: Dictionary = fs.build("shopkeeper", "free")
	# Wren's hot-water fact: the "Hot spots" fact whose spots are what
	# _hot_water_reply answers the question from.
	var wren_fact := _hot_spots_fact(wren_sheet)
	t.assert_true(wren_fact != "", "Wren's sheet must carry the 'Hot spots' hot-water fact")
	var wren_npc := wren_sheet.get("npc", {}) as Dictionary
	var wren_spots: Array = wren_npc.get("hot_spots", [])
	t.assert_true(not wren_spots.is_empty(), "Wren's sheet must expose npc.hot_spots")
	for spot in wren_spots:
		t.assert_true(wren_fact.contains(str(spot)),
			"Wren's hot-water fact must name each hot spot _hot_water_reply uses")
	# The same fact must be part of Dot's FactSheet so she can answer honestly.
	var dot_has := false
	for raw in dot_sheet.get("facts", []):
		if str(raw) == wren_fact:
			dot_has = true
	t.assert_true(dot_has,
		"Dot's FactSheet must contain the same hot-water fact as Wren's sheet: <%s>" % wren_fact)


func test_dot_offline_hot_water_reply_names_the_spot(t) -> void:
	var fs := _autoload("FactSheet")
	var client := _autoload("NpcClient")
	t.assert_true(fs != null, "FactSheet autoload missing")
	t.assert_true(client != null, "NpcClient autoload missing")
	if fs == null or client == null:
		return
	var dot_sheet: Dictionary = fs.build("shopkeeper", "free")
	var reply := str(client.call("_offline_reply", "Where's the hot water?", dot_sheet))
	t.assert_true(reply != "", "Dot's offline reply to 'Where's the hot water?' must not be empty")
	var low := reply.to_lower()
	for phrase in UNKNOWN_PHRASES:
		t.assert_true(not low.contains(phrase),
			"Dot must answer the hot-water question honestly, got: <%s>" % reply)
	# _hot_water_reply() names the first spot of Dot's own sheet; that named
	# place must appear in the reply.
	var dot_npc := dot_sheet.get("npc", {}) as Dictionary
	var dot_spots: Array = dot_npc.get("hot_spots", [])
	t.assert_true(not dot_spots.is_empty(),
		"Dot's sheet must expose npc.hot_spots for the hot-water reply")
	if dot_spots.is_empty():
		return
	var expected := _spot_name(str(dot_spots[0]))
	t.assert_true(reply.contains(expected),
		"Dot's hot-water reply must name the spot '%s' from her sheet, got: <%s>" % [expected, reply])


# --- Fix 2: no player-facing "Mirror Pond" ---------------------------------------

func test_notebook_record_line_is_mirror_pond_free(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	t.assert_true(root != null, "scene tree root missing")
	if root == null:
		return
	var panel = load("res://game/ui/notebook_panel.tscn").instantiate()
	root.add_child(panel)
	panel.call("refresh")
	var label := panel.get_node_or_null("NotebookBox/VBox/Tabs/Catalog/VBox/CatalogLabel") as Label
	t.assert_true(label != null, "notebook catalog label must exist after refresh()")
	if label != null:
		t.assert_true(not label.text.contains("Mirror Pond"),
			"the notebook record line must not say 'Mirror Pond', got: <%s>" % label.text)
		t.assert_true(label.text.contains("Circumference Pond"),
			"the notebook record line must name 'Circumference Pond', got: <%s>" % label.text)
	root.remove_child(panel)
	panel.queue_free()


func test_end_screen_details_are_mirror_pond_free(t) -> void:
	var root := (Engine.get_main_loop() as SceneTree).root
	t.assert_true(root != null, "scene tree root missing")
	if root == null:
		return
	var screen = load("res://game/ui/end_screen.tscn").instantiate()
	root.add_child(screen)
	var pond_catch := {"name": "Golden Pond Koi", "length_cm": 55.0}
	screen.call("open_with", pond_catch)
	var label := screen.get_node_or_null("EndBox/VBox/DetailsLabel") as Label
	t.assert_true(label != null, "end-screen details label must exist after open_with()")
	if label != null:
		t.assert_true(not label.text.contains("Mirror Pond"),
			"the end-screen catch details must not say 'Mirror Pond', got: <%s>" % label.text)
		t.assert_true(label.text.contains("Golden Pond Koi"),
			"the end-screen details must name the caught fish, got: <%s>" % label.text)
	root.remove_child(screen)
	screen.queue_free()


func test_npc_json_files_have_no_mirror_pond_strings(t) -> void:
	var dir := DirAccess.open(NPC_DIR)
	t.assert_true(dir != null, "data/npc/ must be openable")
	if dir == null:
		return
	var offenders: Array[String] = []
	dir.list_dir_begin()
	var fname := dir.get_next()
	while fname != "":
		if not dir.current_is_dir() and fname.ends_with(".json"):
			var data: Variant = DataLoader.load_json(NPC_DIR.path_join(fname))
			var strings: Array[String] = []
			_collect_strings(data, strings)
			for s in strings:
				if s.contains("Mirror Pond"):
					offenders.append("%s: %s" % [fname, s])
		fname = dir.get_next()
	dir.list_dir_end()
	t.assert_true(offenders.is_empty(),
		"no player-facing string in data/npc/*.json may say 'Mirror Pond': %s" % str(offenders))


func test_fact_sheets_have_no_mirror_pond_strings(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	var ids := _npc_ids()
	t.assert_true(not ids.is_empty(), "data/npc/ must hold NPC records to check")
	for npc_id in ids:
		var sheet: Dictionary = fs.build(npc_id, "free")
		for raw in sheet.get("facts", []):
			t.assert_true(not str(raw).contains("Mirror Pond"),
				"%s fact must not say 'Mirror Pond': %s" % [npc_id, str(raw)])
