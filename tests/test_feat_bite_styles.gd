extends RefCounted
# Bite styles (skeleton): exact species -> style pairs and exact strike windows
# from data/bite_styles.json. Pure static helpers; no autoloads, no scene access.


var _mod = preload("res://game/scripts/features/bite_styles.gd")


func _json() -> Dictionary:
	return load("res://game/scripts/data_loader.gd").load_json("res://data/bite_styles.json")


func test_style_for_exact_pairs(t) -> void:
	# Exact species -> style pairs, including the unmapped fallback.
	t.assert_eq(_mod.style_for("fish_iwana_t1"), "sharp_tap", "iwana style")
	t.assert_eq(_mod.style_for("fish_carp_t3"), "violent_pull", "carp style")
	t.assert_eq(_mod.style_for("fish_minnow_t1"), "sip", "minnow style")
	t.assert_eq(_mod.style_for("fish_koi_trophy_t4"), "slow_draw", "koi style")
	t.assert_eq(_mod.style_for("fish_unknown_species_t1"), "sharp_tap", "unmapped falls back to default")
	t.assert_eq(_mod.style_for(""), "sharp_tap", "empty id falls back to default")


func test_window_for_exact(t) -> void:
	# Exact strike windows: mapped species resolve to their style window, an
	# unmapped species resolves to the default style's window (not base_window).
	var json := _json()
	var styles: Dictionary = json.get("styles", {})
	t.assert_eq(_mod.window_for("fish_iwana_t1", 0.8), float(styles.get("sharp_tap", -1.0)), "iwana window")
	t.assert_eq(_mod.window_for("fish_carp_t3", 0.8), float(styles.get("violent_pull", -1.0)), "carp window")
	t.assert_eq(_mod.window_for("fish_minnow_t1", 0.8), float(styles.get("sip", -1.0)), "minnow window")
	t.assert_eq(_mod.window_for("fish_koi_trophy_t4", 0.8), float(styles.get("slow_draw", -1.0)), "koi window")
	t.assert_eq(_mod.window_for("fish_unknown_species_t1", 0.8), float(styles.get("sharp_tap", -1.0)),
		"unmapped resolves to default style window")
	t.assert_eq(_mod.window_for("", 0.8), float(styles.get("sharp_tap", -1.0)), "empty id resolves to default style window")


func test_mapped_styles_exist(t) -> void:
	# Every style mapped in data/bite_styles.json exists in the styles table.
	var json := _json()
	var styles: Dictionary = json.get("styles", {})
	var species_map: Dictionary = json.get("species", {})
	for species_id in species_map.keys():
		var style_id = species_map[species_id]
		t.assert_true(styles.has(style_id), "mapped style missing: " + str(style_id))


func test_window_for_default_style_window(t) -> void:
	# The default style's window from JSON matches the configured default style.
	var json := _json()
	var styles: Dictionary = json.get("styles", {})
	t.assert_eq(str(json.get("default_style", "")), "sharp_tap", "default style id")
	t.assert_eq(_mod.window_for("fish_unknown_species_t1", 0.8), float(styles.get("sharp_tap", -1.0)),
		"default style window")
	t.assert_near(_mod.window_for("", 0.8), float(styles.get("sharp_tap", -1.0)), 0.001, "default style window")