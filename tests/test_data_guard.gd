extends RefCounted
## data-guard: the new cross-reference groups (area scene targets, per-season
## hatch+biter per water, hatch insects and preferred flies, business keeper /
## sprite / voice, bite-style species, spook source ids) all resolve on the real
## data, so problems() is empty; every broken reference in a group is flagged.

const DataCheck := preload("res://game/scripts/features/data_check.gd")


func test_problems_empty_on_real_data(t) -> void:
	var problems := DataCheck.problems({"money": 500})
	t.assert_eq(problems.size(), 0, "data-guard problems: " + ", ".join(problems))


func test_broken_scene_target_flagged(t) -> void:
	var out: Array[String] = []
	var areas: Array = [
		{"id": "a", "exits": [{"id": "e", "target_scene": "res://game/scenes/ghost.tscn"}],
			"signposts": [{"id": "s", "target_scene": "res://game/scenes/ghost.tscn"}]},
	]
	DataCheck._check_scenes(out, areas)
	t.assert_eq(out.size(), 2, "expected exit + signpost scene flagged: " + ", ".join(out))
	t.assert_true(out[0].contains("ghost.tscn"), "scene not named: " + out[0])


func test_broken_season_hatch_or_biter_flagged(t) -> void:
	var out: Array[String] = []
	var areas: Array = [
		{"id": "stream", "ecology_id": "stream", "species_stock": {"fish_real_t1": 1.0}},
	]
	var species: Array = [{"id": "fish_real_t1", "trophy": false,
		"bite": {"season": {"spring": [1.0], "summer": [1.0], "autumn": [1.0], "winter": [1.0]}}}]
	var hatches: Array = [
		{"area_id": "stream", "season_id": "spring", "insects": ["bwo"]},
		{"area_id": "stream", "season_id": "summer", "insects": ["bwo"]},
		{"area_id": "stream", "season_id": "autumn", "insects": ["bwo"]},
	]  # winter hatch missing
	DataCheck._check_seasons(out, areas, hatches, species, {"spring": true, "summer": true, "autumn": true, "winter": true})
	t.assert_eq(out.size(), 1, "expected only the winter gap flagged: " + ", ".join(out))
	t.assert_true(out[0].contains("winter"), "season not named: " + out[0])


func test_broken_hatch_insect_and_preferred_fly_flagged(t) -> void:
	var out: Array[String] = []
	DataCheck._check_hatch_insects(out, [{"area_id": "s", "season_id": "spring", "insects": ["ghost_insect"]}], {"bwo": true})
	t.assert_eq(out.size(), 1, "expected hatch insect flagged: " + ", ".join(out))
	t.assert_true(out[0].contains("ghost_insect"), "insect not named: " + out[0])
	var fly_out: Array[String] = []
	var species: Array = [{"id": "fish_x", "preferred_flies": ["kebari", "ghost_pattern"]}]
	DataCheck._check_preferred_flies(fly_out, species, {"fly_kebari_t1": true}, {"bwo": true})
	t.assert_eq(fly_out.size(), 1, "expected preferred fly flagged: " + ", ".join(fly_out))
	t.assert_true(fly_out[0].contains("ghost_pattern"), "fly not named: " + fly_out[0])


func test_broken_keeper_sprite_voice_flagged(t) -> void:
	var out: Array[String] = []
	var biz: Array = [{"id": "shop", "keeper": "ghost_keeper"}]
	DataCheck._check_keepers(out, biz)
	t.assert_eq(out.size(), 1, "expected keeper flagged: " + ", ".join(out))
	t.assert_true(out[0].contains("ghost_keeper"), "keeper not named: " + out[0])


func test_broken_bite_style_species_flagged(t) -> void:
	var out: Array[String] = []
	var cfg := {"default_style": "sharp_tap", "styles": {"sharp_tap": 1.2},
		"species": {"fish_ghost_t9": "sharp_tap"}}
	DataCheck._check_bite_styles(out, cfg, {"fish_real_t1": true})
	t.assert_eq(out.size(), 1, "expected ghost species flagged: " + ", ".join(out))
	t.assert_true(out[0].contains("fish_ghost_t9"), "species not named: " + out[0])


func test_broken_spook_source_flagged(t) -> void:
	var out: Array[String] = []
	DataCheck._check_spook(out, {"sources": {"run": {}, "teleport": {}}})
	t.assert_eq(out.size(), 1, "expected spook source flagged: " + ", ".join(out))
	t.assert_true(out[0].contains("teleport"), "source not named: " + out[0])
