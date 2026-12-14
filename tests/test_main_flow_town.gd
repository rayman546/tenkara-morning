extends RefCounted
# Failing tests for milestone m22-t4b-main-flow-town (Pillar 3: a diorama at dawn,
# Pillar 5: unhurried, never punished). The main flow must start in Cedar Town:
# the title screen routes new games to town.tscn, the shop UI keys off a shop_area
# data flag (not the hub literal), the stream areas carry a return signpost to town
# (the old to_hub signposts were removed 2026-12-13, Topher), and the bots run the campaign through town.
# These tests fail cleanly while data/areas/town.json and hub.json lack shop_area,
# stream.json lacks a town signpost, title_screen.gd still routes to hub.tscn,
# area_base.gd still uses `area_id == "hub"`, and the bots still load the hub.

const TOWN_SCENE := "res://game/scenes/town.tscn"
const HUB_SCENE := "res://game/scenes/hub.tscn"


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _game() -> Node:
	var r := _root()
	return r.get_node_or_null("Game") if r != null else null


func _restore_stream(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g != null:
		g.call("load_area", "stream")


func _read_text(t, path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	t.assert_true(f != null, "%s must exist and be readable" % path)
	if f == null:
		return ""
	return f.get_as_text()


func _has_town_signpost(t, area: Dictionary, area_id: String) -> void:
	var town_scenes := 0
	var has_to_hub := false
	for raw in area.get("signposts", []):
		if not (raw is Dictionary):
			continue
		var sp := raw as Dictionary
		if str(sp.get("target_area", "")) == "town":
			t.assert_eq(str(sp.get("target_scene", "")), TOWN_SCENE,
					"%s town signpost must target %s" % [area_id, TOWN_SCENE])
			town_scenes += 1
		if str(sp.get("id", "")) == "to_hub":
			has_to_hub = true
	t.assert_true(town_scenes >= 1,
			"%s must keep a signpost with target_area 'town' (found %d)" % [area_id, town_scenes])
	t.assert_true(not has_to_hub, "%s must not have a to_hub signpost (Topher removed the old hub exits 2026-12-13)" % area_id)


# 1) The data: town and hub declare shop_area, and the water areas carry a return
# signpost to town and no longer have a to_hub signpost.
func test_shop_area_flag_and_return_signposts(t) -> void:
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var town: Dictionary = g.call("load_area", "town")
	t.assert_eq(bool(town.get("shop_area", false)), true, "town.json must declare shop_area == true")
	var hub: Dictionary = g.call("load_area", "hub")
	t.assert_eq(bool(hub.get("shop_area", false)), true, "hub.json must declare shop_area == true")
	_restore_stream(t)
	var stream: Dictionary = g.call("load_area", "stream")
	_has_town_signpost(t, stream, "stream")
	_restore_stream(t)
	var stream2: Dictionary = g.call("load_area", "stream2")
	_has_town_signpost(t, stream2, "stream2")
	_restore_stream(t)
	var pond: Dictionary = g.call("load_area", "pond")
	_has_town_signpost(t, pond, "pond")
	_restore_stream(t)


# 2) The title screen routes a new game into town, never the hub, and the title
# scene still instantiates cleanly.
func test_title_screen_starts_in_town(t) -> void:
	var text := _read_text(t, "res://game/ui/title_screen.gd")
	if text != "":
		t.assert_true(text.contains(TOWN_SCENE),
				"title_screen.gd must route _start_new_game to %s" % TOWN_SCENE)
		t.assert_true(not text.contains(HUB_SCENE),
				"title_screen.gd must no longer reference %s" % HUB_SCENE)
	var scene: PackedScene = load("res://game/scenes/title.tscn") as PackedScene
	t.assert_true(scene != null, "title.tscn must load")
	if scene != null:
		var inst := scene.instantiate()
		t.assert_true(inst != null, "title.tscn must instantiate")
		if inst != null:
			inst.free()


# 3) area_base keys the shop off the shop_area data flag instead of the hub literal,
# and both town and hub mount the shop UI (hub keeps the shopkeeper, town the fishmonger).
func test_area_base_uses_shop_area_flag_not_hub_literal(t) -> void:
	var text := _read_text(t, "res://game/scripts/area_base.gd")
	if text != "":
		t.assert_true(not text.contains('area_id == "hub"'),
				"area_base.gd must not branch on the hub literal `area_id == \"hub\"`")
		t.assert_true(text.contains("shop_area"),
				"area_base.gd must read the shop_area data flag")
	var r := _root()
	if r == null:
		t.assert_true(false, "SceneTree root missing")
		return
	var town := (load(TOWN_SCENE) as PackedScene).instantiate()
	t.assert_true(town != null, "town.tscn must instantiate")
	if town != null:
		r.add_child(town)
		t.assert_true(town.get_node_or_null("ShopPanel") != null,
				"town must mount ShopPanel")
		var is_shop_town := false
		if town.has_method("_is_shop_area"):
			is_shop_town = bool(town.call("_is_shop_area"))
		t.assert_true(is_shop_town, "town must report _is_shop_area() == true")
		t.assert_true(town.get_node_or_null("Npc_fishmonger") != null,
				"town must spawn Npc_fishmonger")
		town.free()
	var hub := (load(HUB_SCENE) as PackedScene).instantiate()
	t.assert_true(hub != null, "hub.tscn must instantiate")
	if hub != null:
		r.add_child(hub)
		t.assert_true(hub.get_node_or_null("ShopPanel") != null,
				"hub must mount ShopPanel")
		var is_shop_hub := false
		if hub.has_method("_is_shop_area"):
			is_shop_hub = bool(hub.call("_is_shop_area"))
		t.assert_true(is_shop_hub, "hub must report _is_shop_area() == true")
		t.assert_true(hub.get_node_or_null("Npc_shopkeeper") != null,
				"hub must still spawn Npc_shopkeeper")
		hub.free()
	_restore_stream(t)


# 4) The bots run the campaign through town: autoplay loads town (not the hub),
# keybot waits for town after the title, and a campaign run still finishes.
func test_autoplay_and_keybot_use_town(t) -> void:
	var ap_text := _read_text(t, "res://game/scripts/autoplay.gd")
	if ap_text != "":
		var uses_town := ap_text.contains('load_area("town")') or ap_text.contains("load_area('town')")
		t.assert_true(uses_town, 'autoplay.gd must use load_area("town")')
		var still_hub := ap_text.contains('load_area("hub")') or ap_text.contains("load_area('hub')")
		t.assert_true(not still_hub, 'autoplay.gd must no longer use load_area("hub")')
	var kb_text := _read_text(t, "res://game/scripts/keybot.gd")
	if kb_text != "":
		t.assert_true(kb_text.contains('_wait_area("town")') or kb_text.contains("_wait_area('town')"),
				"keybot.gd must wait for town after the title screen")
	var g := _game()
	t.assert_true(g != null, "Game autoload missing")
	if g != null:
		var verdict: Dictionary = g.call("autoplay", "campaign", 1)
		t.assert_eq(bool(verdict.get("finished", false)), true,
				"Game.autoplay('campaign', 1) must finish (verdict: %s)" % str(verdict))
		g.call("load_area", "stream")
		g.set("end_screen_reached", false)
		g.set("free_play", false)