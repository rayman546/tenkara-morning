extends RefCounted
# Old Wren (old_ranger) points anglers at the Cedar Town Fish Market (Hana) for
# selling, and at Dot's tackle shop in Cedar Town for gear: the NPC JSON's
# shop_directions and level2_gate carry the new wording, and the rebuilt truth
# suite carries the new shop-directions fact.

const NPC_PATH := "res://data/npc/old_ranger.json"
const SUITE_PATH := "res://tests/npc/truth_suite.json"


func _load_npc(t) -> Dictionary:
	var f := FileAccess.open(NPC_PATH, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % NPC_PATH)
	if f == null:
		return {}
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(parsed is Dictionary, "%s must parse to a JSON object" % NPC_PATH)
	return parsed as Dictionary if parsed is Dictionary else {}


func test_old_ranger_points_at_cedar_town_fish_market(t) -> void:
	var npc := _load_npc(t)
	var shop_dirs := str(npc.get("shop_directions", ""))
	t.assert_true(shop_dirs.contains("Cedar Town"),
			"shop_directions must mention Cedar Town (got '%s')" % shop_dirs)
	t.assert_true(shop_dirs.contains("Hana"),
			"shop_directions must mention Hana (got '%s')" % shop_dirs)
	t.assert_true(not shop_dirs.contains("Cedar Trading Post"),
			"shop_directions must not mention Cedar Trading Post (got '%s')" % shop_dirs)
	t.assert_true(not shop_dirs.contains("Dot"),
			"shop_directions must not mention Dot (got '%s')" % shop_dirs)

	var gate := ""
	var ql: Variant = npc.get("quest_lines", {})
	if ql is Dictionary:
		gate = str((ql as Dictionary).get("level2_gate", ""))
	t.assert_true(gate != "", "quest_lines.level2_gate must exist (got '%s')" % gate)
	t.assert_true(gate.contains("Dot's tackle shop") and gate.contains("Cedar Town"),
			"quest_lines.level2_gate must point at Dot's tackle shop in Cedar Town (got '%s')" % gate)

	var f := FileAccess.open(SUITE_PATH, FileAccess.READ)
	t.assert_true(f != null, "%s must exist (rebuilt truth suite)" % SUITE_PATH)
	if f == null:
		return
	var suite: Variant = JSON.parse_string(f.get_as_text())
	t.assert_true(suite is Array, "%s must parse to an array" % SUITE_PATH)
	if not (suite is Array):
		return
	var entries := suite as Array
	var expected_fact := "Shop directions: " + shop_dirs
	var found := false
	for raw in entries:
		if not (raw is Array) or (raw as Array).size() <= 2:
			continue
		var facts: Variant = (raw as Array)[2]
		if facts is Array:
			for fact in (facts as Array):
				if str(fact) == expected_fact:
					found = true
	t.assert_true(found,
			"truth suite must contain the updated old_ranger fact '%s' (got none)" % expected_fact)