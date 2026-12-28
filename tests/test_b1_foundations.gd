extends RefCounted


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


func test_registry_tier_range(t) -> void:
	var reg := _autoload("Registry")
	t.assert_true(reg != null, "Registry autoload missing")
	if reg == null:
		return
	var all_items: Array = reg.all_items()
	t.assert_true(all_items.size() > 0, "Registry should load items")
	for item in all_items:
		t.assert_true(item.has("id") and str(item["id"]) != "", "item missing id")
		t.assert_true(item.has("type") and str(item["type"]) != "", "item missing type")
		t.assert_true(item.has("name") and str(item["name"]) != "", "item missing name")
		t.assert_true(item.has("tier"), "item missing tier")
		var tier := int(item.get("tier", 0))
		t.assert_true(tier >= 1 and tier <= 5, "tier out of 1..5 for %s: %d" % [str(item.get("id", "?")), tier])
	var rods: Array = reg.items_of_type("rod")
	t.assert_true(rods.size() >= 1, "expected at least 1 rod in Registry")


func test_modifiers_stack(t) -> void:
	var mods := _autoload("Modifiers")
	t.assert_true(mods != null, "Modifiers autoload missing")
	if mods == null:
		return
	mods.clear()
	mods.add("gear_a", "bite_window", "mul", 1.2)
	mods.add("gear_b", "bite_window", "add", 0.1)
	t.assert_near(mods.get_stat("bite_window", 0.6), 0.82, 0.001, "stacked bite_window")
	mods.remove("gear_a")
	mods.remove("gear_b")
	t.assert_near(mods.get_stat("bite_window", 0.6), 0.6, 0.001, "restored bite_window")


func test_save_roundtrip(t) -> void:
	var save_node := _autoload("Save")
	t.assert_true(save_node != null, "Save autoload missing")
	if save_node == null:
		return
	var state := {
		"money": 150,
		"clock": {"hour": 8.5, "day": 2, "season_index": 1, "season_id": "autumn"},
		"loadouts": [{"rod_id": "rod_bamboo_t1", "line_id": "line_level_t1", "tippet_id": "tippet_4x_t1", "fly_or_bait_id": "fly_kebari_t1"}],
		"active_loadout_index": 0,
		"journal": {"fish_iwana_t1": {"count": 3, "best_cm": 24.5}},
		"populations": {"stream": {"fish_iwana_t1": 18.0}}
	}
	t.assert_true(save_node.write(99, state), "Save.write(99) should succeed")
	var loaded: Dictionary = save_node.read(99)
	t.assert_eq(int(loaded.get("version", -1)), int(save_node.CURRENT_VERSION), "saved version")
	t.assert_eq(int(loaded.get("money", -1)), 150, "saved money")
	t.assert_eq(str(loaded.get("clock", {}).get("season_id", "")), "autumn", "saved season_id")
	t.assert_eq(int(loaded.get("journal", {}).get("fish_iwana_t1", {}).get("count", 0)), 3, "saved journal count")
	var path := ProjectSettings.globalize_path("user://save_99.json")
	if FileAccess.file_exists("user://save_99.json"):
		DirAccess.remove_absolute(path)


func test_save_migrates_old_version(t) -> void:
	var save_node := _autoload("Save")
	t.assert_true(save_node != null, "Save autoload missing")
	if save_node == null:
		return
	var old_data := {"version": 0, "money": 42}
	var migrated: Dictionary = save_node.migrate(old_data)
	t.assert_eq(int(migrated.get("version", -1)), int(save_node.CURRENT_VERSION), "migrated version")
	t.assert_eq(int(migrated.get("money", -1)), 42, "preserved money")
	t.assert_true(migrated.has("loadouts"), "migrated has loadouts")
	t.assert_true(migrated.has("journal"), "migrated has journal")
	t.assert_true(migrated.has("populations"), "migrated has populations")
	t.assert_true(migrated.has("clock"), "migrated has clock")


func test_seasons_are_data(t) -> void:
	var clk := _autoload("Clock")
	t.assert_true(clk != null, "Clock autoload missing")
	if clk == null:
		return
	var tuning: Dictionary = DataLoader.load_tuning()
	var day_len := float(tuning.get("day_length_seconds", 720.0))
	var days_per_season := int(tuning.get("days_per_season", 6))
	var start_hour := float(tuning.get("start_hour", 6.5))
	var tmp_path := "user://test_seasons_3.json"
	var abs_tmp := ProjectSettings.globalize_path(tmp_path)
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	t.assert_true(f != null, "could not write temp seasons file")
	if f == null:
		return
	f.store_string(JSON.stringify({
		"seasons": [
			{"id": "spring", "name": "Spring", "sky_color": [0.6, 0.8, 0.9], "ambient_color": [0.7, 0.8, 0.9], "sun_color": [1.0, 0.9, 0.8], "fog_color": [0.7, 0.8, 0.9], "fog_density": 0.004},
			{"id": "autumn", "name": "Autumn", "sky_color": [0.8, 0.7, 0.6], "ambient_color": [0.8, 0.7, 0.6], "sun_color": [1.0, 0.8, 0.6], "fog_color": [0.8, 0.7, 0.6], "fog_density": 0.005},
			{"id": "monsoon", "name": "Monsoon", "sky_color": [0.4, 0.5, 0.6], "ambient_color": [0.5, 0.6, 0.7], "sun_color": [0.8, 0.85, 0.9], "fog_color": [0.5, 0.6, 0.7], "fog_density": 0.01}
		]
	}))
	f.close()

	clk.load_seasons(tmp_path)
	clk.day = 1
	clk.hour = 0.0
	clk.season_index = 0
	clk.season_id = "spring"
	# Advance 2 seasons of real seconds (pacing read from the tuning, not hard-coded)
	for i in range(days_per_season * 2):
		clk.advance(day_len)
	t.assert_eq(clk.season_id, "monsoon", "third fake season should be reachable from data")

	# Shipped seasons data: exactly 4 seasons (spring, summer, autumn, winter)
	# with look fields.
	var seasons_dict: Dictionary = DataLoader.load_dict("res://data/seasons.json", ["seasons"])
	var seasons_arr: Array = seasons_dict.get("seasons", [])
	t.assert_eq(seasons_arr.size(), 4, "shipped seasons data carries exactly 4 seasons")
	if seasons_arr.size() == 4:
		var shipped_ids := ["spring", "summer", "autumn", "winter"]
		for i in range(4):
			t.assert_eq(str((seasons_arr[i] as Dictionary).get("id", "")), shipped_ids[i],
					"shipped season %d must be %s" % [i, shipped_ids[i]])
		var rec: Dictionary = seasons_arr[0]
		for key in ["sky_color", "ambient_color", "sun_color", "fog_color", "fog_density"]:
			t.assert_true(rec.has(key), "season record carries the %s look field" % key)

	clk.load_seasons("res://data/seasons.json")
	clk.day = 1
	clk.hour = start_hour
	clk.season_index = 0
	clk.season_id = "spring"
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(abs_tmp)
	# Living-world pacing: the season rolls once days_per_season days complete
	t.assert_eq(days_per_season, 14, "Living-world tuning: 14 days per season")
	clk.advance(day_len * float(days_per_season))
	t.assert_eq(clk.season_id, "summer", "season rolls once the first season of days completes")
	clk.advance(day_len * float(days_per_season))
	t.assert_eq(clk.season_id, "autumn", "the cycle steps through the 4 shipped seasons")


func test_area_loads_from_json(t) -> void:
	var game := _autoload("Game")
	t.assert_true(game != null, "Game autoload missing")
	if game == null:
		return
	var area: Dictionary = game.load_area("stream2")
	t.assert_eq(str(area.get("id", "")), "stream2", "area id")
	t.assert_true(area.has("spawn"), "area has spawn")
	t.assert_true(area.has("bounds"), "area has bounds")
	t.assert_true(area.has("lanes"), "area has lanes")
	t.assert_true(area.has("water"), "area has water")


func test_loadout_roundtrip(t) -> void:
	var game := _autoload("Game")
	t.assert_true(game != null, "Game autoload missing")
	if game == null:
		return
	t.assert_true(game.active_loadout != null, "Game.active_loadout should not be null")
	var lo := Loadout.new("rod_carbon_t2", "line_level_t1", "tippet_4x_t1", "fly_bwo_t1")
	var d: Dictionary = lo.to_dict()
	var lo2 := Loadout.from_dict(d)
	t.assert_eq(lo2.rod_id, "rod_carbon_t2", "loadout rod_id")
	t.assert_eq(lo2.fly_or_bait_id, "fly_bwo_t1", "loadout fly_or_bait_id")


func test_angler_layers_and_anim(t) -> void:
	var scene: PackedScene = load("res://game/scenes/angler.tscn")
	t.assert_true(scene != null, "angler.tscn should load")
	if scene == null:
		return
	var angler := scene.instantiate()
	t.assert_true(angler != null, "angler should instantiate")
	var layers := angler.get_node_or_null("SpriteLayers")
	t.assert_true(layers != null, "SpriteLayers node missing")
	if layers != null:
		for n in ["Body", "Hat", "Vest", "Rod"]:
			t.assert_true(layers.get_node_or_null(n) != null, "missing layer " + n)
	angler.setup_character("angler")
	angler.play("strike")
	t.assert_eq(angler.current_anim, "hookset", "strike maps to hookset")
	angler.free()
