extends RefCounted
# Catch news (placeholder prose): the fact sheet adds, from the catch records,
# how many fish the player has released and the longest trophy landed
# (species, cm). Nothing when there is nothing to say; existing facts stay.
#
# DEPENDENCY (not coverable here): the real release paths — Fishing.resolve_catch
# keep=false and the creel-full auto-release, and Idle's auto-release — must call
# CatchRecords.record_release for the "Released fish" fact to appear in live play.
# Those files are outside this job's owned list (NEEDS emitted), so these tests
# exercise the helper directly and state the wiring gap rather than masking it.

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


# 1. Nothing recorded: no released fact, no trophy fact, existing facts unchanged.
func test_no_news_facts_when_nothing_recorded(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	FeatureStore.clear()
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Released fish") == -1, "no released-fish fact when nothing released")
	t.assert_true(joined.find("Trophy landed") == -1, "no trophy-landed fact when nothing landed")
	t.assert_true(joined.find("Fish in Cedar Brook (upper)") >= 0, "existing area facts unchanged")
	FeatureStore.clear()


# 2. Releases and a trophy landed: the released count and the trophy species
# (name, cm) are stated. Existing facts unchanged.
func test_news_states_released_count_and_trophy(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	FeatureStore.clear()
	var recs := FeatureStore.section("records")
	CatchRecords.record_release(recs, "fish_iwana_t1", 24.0)
	CatchRecords.record_release(recs, "fish_ayu_t1", 18.0)
	CatchRecords.record(recs, "fish_char_trophy_t3", 42.0)
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Released fish: 2") >= 0,
		"facts must state the released count (2 released fish)")
	t.assert_true(joined.find("Trophy landed: Old Cedar Char, 42.0 cm") >= 0,
		"facts must name the trophy landed with its cm")
	t.assert_true(joined.find("Fish in Cedar Brook (upper)") >= 0, "existing area facts unchanged")
	FeatureStore.clear()


# 3. Only non-trophy fish landed: no trophy fact, but the released count stands.
func test_news_no_trophy_fact_when_no_trophy_landed(t) -> void:
	var fs := _autoload("FactSheet")
	t.assert_true(fs != null, "FactSheet autoload missing")
	if fs == null:
		return
	FeatureStore.clear()
	var recs := FeatureStore.section("records")
	CatchRecords.record_release(recs, "fish_iwana_t1", 24.0)
	CatchRecords.record(recs, "fish_iwana_t1", 26.0)
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Released fish: 1") >= 0,
		"facts must state the released count (1)")
	t.assert_true(joined.find("Trophy landed") == -1,
		"no trophy-landed fact when only non-trophy fish landed")
	FeatureStore.clear()
