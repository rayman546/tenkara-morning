extends RefCounted

# Eco-test (test-first): the new area "stream2" shares the old area "stream"'s
# ecology. stream2's area json gains an "ecology_id": "stream" field and every
# lookup of hatches, fish populations and journal records maps the area id
# through DataLoader.ecology_id(area_id) -> String (the area json's
# "ecology_id" when present, else the area id itself; also the area id itself
# when the area file does not exist). So a fish kept in stream2 lowers the
# same population as one kept in stream, and both share the same hatches and
# journal records. None of this exists yet: these tests must FAIL until the
# feature lands.

const SPECIES := "fish_iwana_t1"
const SEASONS := ["spring", "autumn"]
const HOURS := [6.0, 9.0, 12.0, 15.0, 18.0]


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


# Static funcs on a script class cannot be probed with has_method(), so check
# the script's method list; return the script or null when ecology_id is absent.
func _data_loader_script(t) -> Script:
	var scr = load("res://game/scripts/data_loader.gd") as Script
	if scr == null:
		t.assert_true(false, "DataLoader script missing")
		return null
	for m in scr.get_script_method_list():
		if str(m.get("name", "")) == "ecology_id":
			return scr
	t.assert_true(false, "DataLoader.ecology_id missing")
	return null


func test_dataloader_ecology_id(t) -> void:
	var scr := _data_loader_script(t)
	if scr == null:
		return
	t.assert_eq(scr.ecology_id("stream2"), "stream", "ecology_id(stream2)")
	t.assert_eq(scr.ecology_id("stream"), "stream", "ecology_id(stream)")
	t.assert_eq(scr.ecology_id("pond"), "pond", "ecology_id(pond)")
	t.assert_eq(scr.ecology_id("no_such_area"), "no_such_area", "ecology_id(unknown)")


func test_hatch_shared_between_stream_and_stream2(t) -> void:
	var hatch := _autoload("Hatch")
	if hatch == null:
		t.assert_true(false, "Hatch autoload missing")
		return
	var any_nonempty := false
	for season in SEASONS:
		for hour in HOURS:
			var a: Array = hatch.active("stream2", str(season), float(hour))
			var b: Array = hatch.active("stream", str(season), float(hour))
			t.assert_eq(a, b, "Hatch.active(stream2, %s, %s) vs stream" % [season, str(hour)])
			if not b.is_empty():
				any_nonempty = true
	t.assert_true(any_nonempty, "expected at least one non-empty stream hatch across seasons/hours")


func test_ecology_keep_in_stream2_lowers_shared_stock(t) -> void:
	# Living world: area ids map through the ecology id onto one stock value.
	var eco := _autoload("Ecology")
	if eco == null:
		t.assert_true(false, "Ecology autoload missing")
		return
	t.assert_true(eco.has_method("stock"), "Ecology.stock(area_id, species_id) must exist")
	if not eco.has_method("stock"):
		return
	eco.reset()
	var before: float = float(eco.call("stock", "stream", SPECIES))
	eco.call("keep", "stream2", SPECIES)
	var after_stream: float = float(eco.call("stock", "stream", SPECIES))
	t.assert_true(after_stream < before, "Ecology.keep(stream2, %s) must lower the shared stream stock: %s -> %s" % [SPECIES, str(before), str(after_stream)])
	var after_stream2: float = float(eco.call("stock", "stream2", SPECIES))
	t.assert_near(after_stream2, after_stream, 0.001, "stream2 and stream stocks must match after keep")
	eco.reset()


func test_journal_biggest_shared_between_stream_and_stream2(t) -> void:
	var journal := _autoload("Journal")
	if journal == null:
		t.assert_true(false, "Journal autoload missing")
		return
	journal.clear()
	journal.record({"species_id": SPECIES, "length_cm": 22.5}, "stream2")
	var big_stream: Dictionary = journal.biggest("stream")
	var big_stream2: Dictionary = journal.biggest("stream2")
	t.assert_eq(big_stream.get("length_cm", 0.0), 22.5, "Journal.biggest(stream) after record in stream2")
	t.assert_eq(big_stream2.get("length_cm", 0.0), 22.5, "Journal.biggest(stream2)")
	journal.clear()


func test_pond_hatches_untouched_by_mapping(t) -> void:
	var hatch := _autoload("Hatch")
	if hatch == null:
		t.assert_true(false, "Hatch autoload missing")
		return
	var before: Array = hatch.active("pond", "spring", 9.0)
	# Same call after the mapping exists: the pond ids must not leak stream ids.
	var after: Array = hatch.active("pond", "spring", 9.0)
	t.assert_eq(after, before, "Hatch.active(pond) must be unchanged")
	t.assert_true(after is Array, "Hatch.active(pond) must return an Array")
	for entry in after:
		t.assert_true(not str(entry).begins_with("stream"), "pond hatch must not contain stream ids: %s" % str(entry))