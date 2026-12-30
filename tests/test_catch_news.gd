extends RefCounted
# Catch news (placeholder prose): the fact sheet adds, from the catch records,
# how many fish the player has released and the longest trophy landed
# (species, cm). Nothing when there is nothing to say; existing facts stay.
#
# The release wiring is in place: Fishing.resolve_catch (keep=false and the
# creel-full auto-release) and Idle (creel-full / release policy) call
# CatchRecords.record_release, and tests 4-6 below drive those real release
# paths (not the helper) to prove the "Released fish" fact appears in live
# play. All autoload state touched here is backed up and restored.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")
const CatchRecords := preload("res://game/scripts/features/catch_records.gd")

const SPECIES_ID := "fish_iwana_t1"
const AREA_ID := "stream2"
const JOURNAL_FIELDS := ["_entries_by_area", "_biggest_by_area", "_caught_by_species", "_total_count", "_biggest_any", "_latest"]


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _joined(sheet: Dictionary) -> String:
	var parts: Array[String] = []
	for f in sheet.get("facts", []):
		parts.append(str(f))
	return "\n".join(parts)


func _sample_fish() -> Dictionary:
	return {
		"species_id": SPECIES_ID,
		"name": "Iwana Char",
		"tier": 1,
		"length_cm": 22.0,
		"trophy": false,
	}


# The real release paths touch Creel, Ecology, Journal, Game money and Fishing
# state; snapshot everything they can move so the suite stays clean.
func _backup_state() -> Dictionary:
	var out := {}
	var cr := _autoload("Creel")
	var eco := _autoload("Ecology")
	var j := _autoload("Journal")
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	var idle := _autoload("Idle")
	if cr != null:
		out["creel_items"] = cr.items()
		out["creel_message"] = str(cr.last_message)
	if eco != null:
		out["eco"] = eco.to_dict()
	if j != null:
		var snap := {}
		for f in JOURNAL_FIELDS:
			var v: Variant = j.get(f)
			snap[f] = (v as Dictionary).duplicate(true) if v is Dictionary else v
		out["journal"] = snap
	if g != null:
		out["area_id"] = str(g.current_area_id)
		out["money"] = int(g.money)
	if fsh != null:
		out["catch"] = (fsh.current_catch as Dictionary).duplicate(true)
		out["state"] = str(fsh.state)
	if idle != null:
		out["idle_policy"] = str(idle.policy)
		out["idle_active"] = bool(idle.active)
	return out


func _restore_state(saved: Dictionary) -> void:
	var cr := _autoload("Creel")
	var eco := _autoload("Ecology")
	var j := _autoload("Journal")
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	var idle := _autoload("Idle")
	if cr != null:
		cr.clear()
		for raw in saved.get("creel_items", []):
			cr.add(raw as Dictionary)
		cr.last_message = str(saved.get("creel_message", ""))
	if eco != null:
		eco.reset()
		eco.from_dict(saved.get("eco", {}) as Dictionary)
	if j != null and saved.has("journal"):
		var snap: Dictionary = saved.get("journal", {})
		for f in JOURNAL_FIELDS:
			j.set(f, snap.get(f))
	if g != null:
		g.current_area_id = str(saved.get("area_id", ""))
		g.money = int(saved.get("money", 0))
	if fsh != null:
		fsh.current_catch = saved.get("catch", {}) as Dictionary
		fsh.state = str(saved.get("state", "IDLE"))
	if idle != null:
		idle.stop()
		idle.policy = str(saved.get("idle_policy", "release"))


# The game's landing path: a bite sets current_fish_id, complete_net() builds
# the catch (the one place every landed fish passes through).
func _land(fsh: Node, species_id: String = SPECIES_ID) -> Dictionary:
	fsh.set("current_fish_id", species_id)
	fsh.call("complete_net")
	var catch: Variant = fsh.get("current_catch")
	return catch as Dictionary if catch is Dictionary else {}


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


# 4. Real release path: Fishing.resolve_catch(false) records the release, so
# the "Released fish" fact shows up in live play (not via the helper).
func test_release_via_resolve_catch_keep_false(t) -> void:
	var fs := _autoload("FactSheet")
	var fsh := _autoload("Fishing")
	t.assert_true(fs != null and fsh != null, "FactSheet/Fishing autoloads must exist")
	if fs == null or fsh == null:
		return
	var saved := _backup_state()
	FeatureStore.clear()
	fsh.call("reset")
	var catch := _land(fsh)
	t.assert_true(not catch.is_empty(), "setup: landing must build a catch")
	if catch.is_empty():
		_restore_state(saved)
		FeatureStore.clear()
		return
	fsh.call("resolve_catch", false) # released through the real path
	var recs := FeatureStore.section("records")
	t.assert_eq(CatchRecords.released_count(recs), 1,
			"resolve_catch(false) must record exactly one release")
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Released fish: 1") >= 0,
			"the released fish must appear as a fact in live play")
	_restore_state(saved)
	FeatureStore.clear()


# 5. Real release path: a full creel auto-releases the kept fish and records
# it too — once, not twice.
func test_release_via_creel_full_auto_release(t) -> void:
	var fs := _autoload("FactSheet")
	var cr := _autoload("Creel")
	var fsh := _autoload("Fishing")
	t.assert_true(fs != null and cr != null and fsh != null, "FactSheet/Creel/Fishing autoloads must exist")
	if fs == null or cr == null or fsh == null:
		return
	var saved := _backup_state()
	FeatureStore.clear()
	for _i in range(cr.capacity()):
		t.assert_true(cr.add(_sample_fish()), "setup: creel must take fish up to capacity")
	t.assert_true(cr.is_full(), "setup: creel must be full")
	fsh.call("reset")
	var catch := _land(fsh)
	t.assert_true(not catch.is_empty(), "setup: landing must build a catch")
	if catch.is_empty():
		_restore_state(saved)
		FeatureStore.clear()
		return
	fsh.call("resolve_catch", true) # kept, but the creel is full -> auto-release
	var recs := FeatureStore.section("records")
	t.assert_eq(CatchRecords.released_count(recs), 1,
			"the creel-full auto-release must record exactly one release")
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Released fish: 1") >= 0,
			"the creel-full auto-release must appear as a fact in live play")
	_restore_state(saved)
	FeatureStore.clear()


# 6. Real release path: an idle session on the release policy auto-releases
# its fish and records it, once.
func test_release_via_idle_release_policy(t) -> void:
	var fs := _autoload("FactSheet")
	var idle := _autoload("Idle")
	t.assert_true(fs != null and idle != null, "FactSheet/Idle autoloads must exist")
	if fs == null or idle == null:
		return
	var saved := _backup_state()
	FeatureStore.clear()
	idle.call("start", AREA_ID, "deep_pool", "release")
	var rate := float(idle.call("effective_rate_per_min"))
	var produced: Array = idle.call("tick", 60.0 / rate + 0.001)
	idle.stop()
	t.assert_eq(produced.size(), 1, "setup: one idle fish must be produced")
	if produced.size() != 1:
		_restore_state(saved)
		FeatureStore.clear()
		return
	var recs := FeatureStore.section("records")
	t.assert_eq(CatchRecords.released_count(recs), 1,
			"the released idle fish must record exactly one release")
	var sheet: Dictionary = fs.build("old_ranger", "free")
	var joined := _joined(sheet)
	t.assert_true(joined.find("Released fish: 1") >= 0,
			"the released idle fish must appear as a fact in live play")
	_restore_state(saved)
	FeatureStore.clear()