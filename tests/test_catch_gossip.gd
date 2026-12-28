extends RefCounted
# Catch gossip (placeholder prose): the fact sheet adds, from the catch
# records, how many species the player has landed and their biggest fish
# (species name, cm). Nothing when nothing is caught; existing facts stay.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const CatchRecords := preload("res://game/scripts/features/catch_records.gd")


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _joined(sheet: Dictionary) -> String:
	var parts: Array[String] = []
	for f in sheet.get("facts", []):
		parts.append(str(f))
	return "\n".join(parts)


# 1. Nothing caught: no gossip facts at all, existing facts unchanged.
func test_no_gossip_facts_when_nothing_caught(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	FeatureStore.clear()
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Species landed") == -1, "no species-count fact when nothing caught")
	t.assert_true(joined.find("Biggest fish landed") == -1, "no biggest-fish fact when nothing caught")
	t.assert_true(joined.find("Fish in Cedar Brook (upper)") >= 0, "existing area facts unchanged")
	FeatureStore.clear()


# 2. Catches recorded: the count is distinct species (not total fish) and the
# biggest fish is named with its longest length. Existing facts unchanged.
func test_gossip_counts_species_and_names_biggest(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	FeatureStore.clear()
	var recs := FeatureStore.section("records")
	CatchRecords.record(recs, "fish_iwana_t1", 22.0)
	CatchRecords.record(recs, "fish_iwana_t1", 30.0)
	CatchRecords.record(recs, "fish_char_trophy_t3", 42.0)
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Species landed so far: 2") >= 0,
		"facts must state the landed species count (2 distinct species, 3 fish)")
	t.assert_true(joined.find("Biggest fish landed: Old Cedar Char, 42.0 cm") >= 0,
		"facts must name the biggest fish with its longest length")
	t.assert_true(joined.find("Fish in Cedar Brook (upper)") >= 0, "existing area facts unchanged")
	FeatureStore.clear()


# 3. The biggest fish is the longest caught, not the newest: a small fish
# recorded last must not win the biggest-fish fact.
func test_gossip_biggest_is_longest_not_latest(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	FeatureStore.clear()
	var recs := FeatureStore.section("records")
	CatchRecords.record(recs, "fish_iwana_t1", 30.0)
	CatchRecords.record(recs, "fish_ayu_t1", 18.0)
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Biggest fish landed: Iwana Char, 30.0 cm") >= 0,
		"biggest fish must be the longest caught (Iwana Char 30.0), not the latest (Ayu Sweetfish 18.0)")
	t.assert_true(joined.find("Species landed so far: 2") >= 0,
		"facts must state the landed species count (2)")
	FeatureStore.clear()
