extends RefCounted
# NPC voices must be distinct: every data/npc/*.json carries a non-empty
# "voice", and no two NPCs share the same Kokoro voice. Red now (Hana and Dot
# both use af_heart); green once the voice assignments are unique.


const NPC_DIR := "res://data/npc"


func _npc_paths() -> Array[String]:
	var paths: Array[String] = []
	var dir := DirAccess.open(NPC_DIR)
	if dir == null:
		return paths
	for f in dir.get_files():
		if f.ends_with(".json"):
			paths.append("%s/%s" % [NPC_DIR, f])
	paths.sort()
	return paths


func _load_npc(t, path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	var npc := parsed as Dictionary
	t.assert_true(npc != null, "%s must parse to a JSON object" % path)
	return npc if npc != null else {}


func test_every_npc_has_non_empty_voice(t) -> void:
	var paths := _npc_paths()
	t.assert_true(not paths.is_empty(), "data/npc/ must contain at least one JSON record")
	for path in paths:
		var npc := _load_npc(t, path)
		var voice := str(npc.get("voice", ""))
		t.assert_true(voice != "", "%s must declare a non-empty \"voice\" (got '<%s>')" % [path, voice])


func test_npc_voices_are_unique(t) -> void:
	var owner_of: Dictionary = {}
	for path in _npc_paths():
		var npc := _load_npc(t, path)
		var voice := str(npc.get("voice", ""))
		if voice == "":
			continue  # reported by the non-empty test
		var prev := str(owner_of.get(voice, ""))
		t.assert_true(prev == "",
				"voices must be distinct: %s and %s both use voice '%s'" % [prev, path, voice])
		owner_of[voice] = path