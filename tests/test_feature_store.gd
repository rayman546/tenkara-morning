extends RefCounted
# feature-store contract (skeleton): live named sections, save/restore through
# Game.serialize_state()/apply_state() (the real save path), a new game clears
# the store, and old saves without the "features" key load fine.


const FeatureStore := preload("res://game/scripts/features/feature_store.gd")


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


# 1. section() returns the live dictionary: mutations stick.
func test_section_returns_live_dict(t) -> void:
	FeatureStore.clear()
	var s := FeatureStore.section("quests")
	s["flag_a"] = 3
	t.assert_eq(FeatureStore.section("quests").get("flag_a"), 3,
			"section() returns the live dict (mutation sticks)")
	t.assert_eq(FeatureStore.section("other").size(), 0, "unknown section starts empty")
	FeatureStore.clear()


# 2. to_dict()/from_dict() round trip; clear() empties.
func test_to_dict_from_dict_roundtrip(t) -> void:
	FeatureStore.clear()
	FeatureStore.section("quests")["flag_a"] = 3
	FeatureStore.section("meta")["count"] = 2
	var d := FeatureStore.to_dict()
	t.assert_eq(int((d.get("quests", {}) as Dictionary).get("flag_a", -1)), 3,
			"to_dict() carries section data")
	FeatureStore.clear()
	t.assert_true(FeatureStore.to_dict().is_empty(), "clear() empties the store")
	FeatureStore.from_dict(d)
	t.assert_eq(FeatureStore.section("quests").get("flag_a"), 3, "from_dict() restores sections")
	t.assert_eq(FeatureStore.section("meta").get("count"), 2, "from_dict() restores every section")
	FeatureStore.clear()


# 3. Real save path: serialize_state() writes "features" (JSON round trip),
# apply_state() restores the sections.
func test_serialize_apply_state_roundtrip(t) -> void:
	var game := _autoload("Game")
	if game == null:
		t.assert_true(false, "Game autoload missing")
		return
	FeatureStore.clear()
	FeatureStore.section("quests")["flag_a"] = 3
	var state: Dictionary = game.serialize_state()
	t.assert_true(state.has("features"), "serialize_state() writes the 'features' key")
	if not state.has("features"):
		return
	var parsed: Variant = JSON.parse_string(JSON.stringify(state))
	t.assert_true(parsed is Dictionary, "state survives a JSON round trip")
	if not parsed is Dictionary:
		return
	game.apply_state(parsed as Dictionary)
	t.assert_eq(FeatureStore.section("quests").get("flag_a"), 3,
			"apply_state() restores the saved features")
	FeatureStore.clear()


# 4. Old saves without the "features" key load fine (no crash) and leave the
# store cleared for this session.
func test_old_save_without_features_loads(t) -> void:
	var game := _autoload("Game")
	if game == null:
		t.assert_true(false, "Game autoload missing")
		return
	FeatureStore.section("quests")["flag_a"] = 3
	var state: Dictionary = game.serialize_state()
	state.erase("features")
	game.apply_state(state)
	t.assert_true(FeatureStore.to_dict().is_empty(),
			"old save without 'features' clears the store and loads fine")
	FeatureStore.clear()


# 5. New game clears the store: travel out of the title scene WITHOUT a save
# applied (Game._begin_travel's new-game branch — the path title New Game uses)
# must wipe the static store. Leaving the title must not autosave.
func test_new_game_clears_store(t) -> void:
	var game := _autoload("Game")
	if game == null:
		t.assert_true(false, "Game autoload missing")
		return
	FeatureStore.section("quests")["flag_a"] = 3
	var old_seed: int = game.world_seed
	var tree := Engine.get_main_loop() as SceneTree
	var root := _root()
	var title_scene: PackedScene = load("res://game/scenes/title.tscn")
	t.assert_true(title_scene != null, "title.tscn should load")
	if title_scene == null:
		return
	var fake_title := title_scene.instantiate()
	root.add_child(fake_title)
	tree.current_scene = fake_title
	game.call("_begin_travel", "res://game/scenes/town.tscn")
	root.remove_child(fake_title)
	fake_title.free()
	tree.current_scene = null
	t.assert_true(FeatureStore.to_dict().is_empty(),
			"new game (title travel, no save applied) clears the feature store")
	game.world_seed = old_seed
	FeatureStore.clear()