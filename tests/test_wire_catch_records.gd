extends RefCounted
# Wire job (skeleton): every landed fish — kept, released or abandoned back to
# IDLE — is recorded once via CatchRecords into FeatureStore.section("records");
# the records survive the real save path (Game.serialize_state()/apply_state()),
# and the notebook catalog shows count + biggest per species.
# Red until fishing.gd records landings. New APIs are reached dynamically where
# useful so failures come through assertion lines, not parse errors.


const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const CatchRecords := preload("res://game/scripts/features/catch_records.gd")

const SP := "fish_amago_t2"


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


# The game's landing path: a bite sets current_fish_id, the fish is fought to
# NETTING, and complete_net() builds the catch (the one place every landed fish
# passes through, kept, released or reset to IDLE).
func _land(fsh: Node, species_id: String = SP) -> Dictionary:
	fsh.set("current_fish_id", species_id)
	fsh.call("complete_net")
	var catch: Variant = fsh.get("current_catch")
	return catch as Dictionary if catch is Dictionary else {}


# 1. A kept fish is recorded once, with its landed length as the biggest.
func test_kept_fish_recorded(t) -> void:
	var fsh := _autoload("Fishing")
	t.assert_true(fsh != null, "Fishing autoload missing")
	if fsh == null:
		return
	FeatureStore.clear()
	fsh.call("reset")
	var catch := _land(fsh)
	t.assert_true(not catch.is_empty(), "complete_net must build a catch")
	if catch.is_empty():
		FeatureStore.clear()
		return
	var len_cm := float(catch.get("length_cm", 0.0))
	t.assert_eq(str(catch.get("species_id", "")), SP, "landed species id")
	fsh.call("resolve_catch", true)
	var recs := FeatureStore.section("records")
	t.assert_eq(CatchRecords.count(recs, SP), 1, "kept fish recorded exactly once")
	t.assert_eq(CatchRecords.biggest(recs, SP), len_cm, "biggest matches the landed length")
	FeatureStore.clear()


# 2. A released fish and one abandoned back to IDLE (reset without resolving,
# the travel path) are both recorded too: every landed fish counts, once.
func test_released_and_idle_fish_recorded(t) -> void:
	var fsh := _autoload("Fishing")
	t.assert_true(fsh != null, "Fishing autoload missing")
	if fsh == null:
		return
	FeatureStore.clear()
	fsh.call("reset")
	var c1 := _land(fsh)
	t.assert_true(not c1.is_empty(), "first landing builds a catch")
	fsh.call("resolve_catch", false) # released
	var c2 := _land(fsh)
	t.assert_true(not c2.is_empty(), "second landing builds a catch")
	fsh.call("reset") # abandoned: fish goes back to IDLE unresolved
	var recs := FeatureStore.section("records")
	t.assert_eq(CatchRecords.count(recs, SP), 2, "released + idle fish both recorded, once each")
	t.assert_near(CatchRecords.biggest(recs, SP),
			maxf(float(c1.get("length_cm", 0.0)), float(c2.get("length_cm", 0.0))),
			0.001, "biggest is the longer of the two landings")
	FeatureStore.clear()


# 3. The records survive the real save path: serialize_state() -> JSON ->
# apply_state() restores the "records" section.
func test_records_survive_save_roundtrip(t) -> void:
	var fsh := _autoload("Fishing")
	var game := _autoload("Game")
	t.assert_true(fsh != null and game != null, "Fishing/Game autoload missing")
	if fsh == null or game == null:
		return
	FeatureStore.clear()
	fsh.call("reset")
	var catch := _land(fsh)
	t.assert_true(not catch.is_empty(), "landing builds a catch")
	if catch.is_empty():
		FeatureStore.clear()
		return
	fsh.call("resolve_catch", true)
	var len_cm := float(catch.get("length_cm", 0.0))
	var state: Dictionary = game.call("serialize_state")
	var parsed: Variant = JSON.parse_string(JSON.stringify(state))
	t.assert_true(parsed is Dictionary, "state survives JSON round trip")
	if not parsed is Dictionary:
		FeatureStore.clear()
		return
	game.call("apply_state", parsed as Dictionary)
	var recs := FeatureStore.section("records")
	t.assert_eq(CatchRecords.count(recs, SP), 1, "saved records restore through apply_state()")
	t.assert_eq(CatchRecords.biggest(recs, SP), len_cm, "saved biggest restores")
	FeatureStore.clear()


# 4. The notebook catalog shows count and biggest per species for caught fish.
func test_notebook_shows_count_and_biggest(t) -> void:
	var fsh := _autoload("Fishing")
	var root := (Engine.get_main_loop() as SceneTree).root
	t.assert_true(fsh != null, "Fishing autoload missing")
	if fsh == null:
		return
	FeatureStore.clear()
	fsh.call("reset")
	var c1 := _land(fsh)
	t.assert_true(not c1.is_empty(), "first landing builds a catch")
	fsh.call("resolve_catch", true) # kept: the real path journals it too
	var c2 := _land(fsh)
	t.assert_true(not c2.is_empty(), "second landing builds a catch")
	fsh.call("resolve_catch", false) # released
	var recs := FeatureStore.section("records")
	t.assert_eq(CatchRecords.count(recs, SP), 2, "setup: two fish recorded")
	if CatchRecords.count(recs, SP) != 2:
		FeatureStore.clear()
		return
	var nb_scene := load("res://game/ui/notebook_panel.tscn") as PackedScene
	t.assert_true(nb_scene != null, "notebook_panel.tscn must load")
	if nb_scene == null:
		FeatureStore.clear()
		return
	var nb := nb_scene.instantiate()
	root.add_child(nb)
	nb.call("refresh")
	var grid := nb.find_child("CatalogGrid", true, false)
	t.assert_true(grid != null, "CatalogGrid node missing in NotebookPanel")
	if grid != null:
		var card: Node = grid.find_child(SP, false, false)
		t.assert_true(card != null, "caught species card missing from catalog")
		if card != null:
			var lbl := card.find_child("NameLabel", true, false) as Label
			t.assert_true(lbl != null, "NameLabel missing on the card")
			if lbl != null:
				t.assert_true(lbl.text.find("×2") >= 0, "catalog label shows the catch count (got %s)" % lbl.text)
				var biggest_txt := ("%.1f" % CatchRecords.biggest(recs, SP)) + " cm"
				t.assert_true(lbl.text.find(biggest_txt) >= 0,
						"catalog label shows the biggest length %s (got %s)" % [biggest_txt, lbl.text])
	nb.queue_free()
	FeatureStore.clear()


# 5. A fish landed once and then abandoned via reset() (no resolve_catch, so
# it never reaches the journal) still shows as caught with count + biggest in
# the catalog: the records gate, not Journal.has_caught, lights the card.
func test_notebook_shows_idle_abandoned_fish(t) -> void:
	var fsh := _autoload("Fishing")
	var j := _autoload("Journal")
	var root := (Engine.get_main_loop() as SceneTree).root
	t.assert_true(fsh != null and j != null, "Fishing/Journal autoload missing")
	if fsh == null or j == null:
		return
	FeatureStore.clear()
	j.call("clear") # journal-only gate would leave this card dimmed "???"
	fsh.call("reset")
	var catch := _land(fsh)
	t.assert_true(not catch.is_empty(), "landing builds a catch")
	if catch.is_empty():
		FeatureStore.clear()
		return
	var len_cm := float(catch.get("length_cm", 0.0))
	fsh.call("reset") # abandoned: back to IDLE without resolve_catch
	var recs := FeatureStore.section("records")
	t.assert_eq(CatchRecords.count(recs, SP), 1, "setup: the idle fish is recorded")
	t.assert_true(not j.call("has_caught", SP), "setup: the idle fish never reached the journal")
	if CatchRecords.count(recs, SP) != 1:
		FeatureStore.clear()
		return
	var nb_scene := load("res://game/ui/notebook_panel.tscn") as PackedScene
	t.assert_true(nb_scene != null, "notebook_panel.tscn must load")
	if nb_scene == null:
		FeatureStore.clear()
		return
	var nb := nb_scene.instantiate()
	root.add_child(nb)
	nb.call("refresh")
	var grid := nb.find_child("CatalogGrid", true, false)
	t.assert_true(grid != null, "CatalogGrid node missing in NotebookPanel")
	if grid != null:
		var card: Node = grid.find_child(SP, false, false)
		t.assert_true(card != null, "species card missing from catalog")
		if card != null:
			var icon := card.find_child("Icon", true, false) as TextureRect
			t.assert_true(icon != null and icon.modulate.r > 0.8,
					"idle-landed fish card must not stay a dimmed silhouette")
			var lbl := card.find_child("NameLabel", true, false) as Label
			t.assert_true(lbl != null, "NameLabel missing on the card")
			if lbl != null:
				t.assert_true(lbl.text.find("×1") >= 0, "catalog label shows the catch count (got %s)" % lbl.text)
				t.assert_true(lbl.text.find(("%.1f" % len_cm) + " cm") >= 0,
						"catalog label shows the biggest length (got %s)" % lbl.text)
	nb.queue_free()
	FeatureStore.clear()