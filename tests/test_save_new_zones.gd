extends RefCounted
# Save-and-continue round trip for the three new zones: terraced_pool,
# cascade_steps, reed_marsh. Each test sets Game's current area, saves through
# the Save autoload, reloads, and checks:
#   1. the area id comes back from the reloaded save (migrate must not rewrite
#      it to town),
#   2. the area's scene file exists,
#   3. its ecology stock survives the round trip (a released species comes
#      back at the same level through the save blob and apply_state).
# Isolation mirrors tests/test_interiors.gd: write slot 1 only (never touch
# slot 0, the player's real save), back up Game/Ecology state and restore it,
# remove the test slot afterwards.
# NOTE: data/areas/*_height.json are one ~280 KB line each — never cat/grep
# them here; they are only ever loaded in code by the game itself.

const SAVE_SLOT := 1 # never touch slot 0 (the player's real save)


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node_or_null(node_name)


func _read_area_json(area_id: String) -> Dictionary:
	var p := "res://data/areas/%s.json" % area_id
	if not FileAccess.file_exists(p):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(p))
	return parsed as Dictionary if parsed is Dictionary else {}


# Full round trip for one zone. Returns nothing; every failure lands on `t`.
func _zone_roundtrip(t, area_id: String) -> void:
	var g := _autoload("Game")
	var s := _autoload("Save")
	var eco := _autoload("Ecology")
	t.assert_true(g != null, "Game autoload must exist for %s" % area_id)
	t.assert_true(s != null, "Save autoload must exist for %s" % area_id)
	t.assert_true(eco != null, "Ecology autoload must exist for %s" % area_id)
	if g == null or s == null or eco == null:
		return
	var gnode: Node = g
	var save_node: Node = s
	var econode: Node = eco

	# The zone's own data and scene must exist (assert 2 of the job).
	var area_path := "res://data/areas/%s.json" % area_id
	var scene_path := "res://game/scenes/%s.tscn" % area_id
	t.assert_true(FileAccess.file_exists(area_path), "%s needs %s" % [area_id, area_path])
	t.assert_true(ResourceLoader.exists(scene_path), "%s needs scene %s" % [area_id, scene_path])
	var area := _read_area_json(area_id)
	t.assert_true(not area.is_empty(), "%s: area json must parse" % area_id)
	if area.is_empty():
		return
	var stock_src: Variant = area.get("species_stock", null)
	t.assert_true(stock_src is Dictionary and not (stock_src as Dictionary).is_empty(),
			"%s needs a species_stock object" % area_id)
	if not (stock_src is Dictionary) or (stock_src as Dictionary).is_empty():
		return

	# Pick one species deterministically and mutate its stock so the round trip
	# proves something (a fresh Ecology would pass with default stocks too).
	var sp_ids: Array = (stock_src as Dictionary).keys()
	sp_ids.sort()
	var sp := str(sp_ids[0])
	var start_stock: float = float(econode.call("stock", area_id, sp))
	econode.call("release", area_id, sp, 1.0)
	var mutated: float = float(econode.call("stock", area_id, sp))
	t.assert_true(mutated > start_stock + 0.0001,
			"%s: release() must move %s stock so the round trip proves something" % [area_id, sp])

	# Set Game's current area the way travel does (load_area anchors Ecology).
	gnode.call("load_area", area_id)
	t.assert_eq(str(gnode.get("current_area_id")), area_id, "load_area sets current_area_id")

	# Save through the Save autoload (empty state -> Game.serialize_state()).
	var slot_path := str(save_node.call("slot_path", SAVE_SLOT))
	var had_slot: bool = FileAccess.file_exists(slot_path)
	var slot_backup := ""
	if had_slot:
		slot_backup = FileAccess.get_file_as_string(slot_path)
	var slot0_path := str(save_node.call("slot_path", 0))
	var had_slot0 := FileAccess.file_exists(slot0_path)
	var old_money: int = int(gnode.get("money"))
	var old_area: String = str(gnode.get("current_area_id"))
	var old_pending: Variant = gnode.get("pending_spawn")
	var eco_backup: Dictionary = econode.call("to_dict")

	t.assert_true(bool(save_node.call("write", SAVE_SLOT)),
			"Save.write(slot %d) must succeed for %s" % [SAVE_SLOT, area_id])
	# Reload from disk.
	var loaded: Dictionary = save_node.call("read", SAVE_SLOT)

	# Assert 1: the area id comes back from the reloaded save.
	t.assert_eq(str(loaded.get("area_id", "")), area_id,
			"reloaded save keeps area id %s (migrate must not rewrite it)" % area_id)
	t.assert_eq(int(loaded.get("version", -1)), int(save_node.CURRENT_VERSION),
			"reloaded save carries the current version")

	# Assert 2 (via the reloaded id): the saved area maps to a real scene.
	var reloaded_scene := "res://game/scenes/%s.tscn" % str(loaded.get("area_id", ""))
	t.assert_true(ResourceLoader.exists(reloaded_scene),
			"reloaded area id %s must map to an existing scene" % str(loaded.get("area_id", "")))

	# Assert 3: the ecology stock survives in the save blob.
	var eco_blob: Variant = loaded.get("ecology", null)
	t.assert_true(eco_blob is Dictionary, "save carries an ecology blob for %s" % area_id)
	if eco_blob is Dictionary:
		t.assert_eq(str((eco_blob as Dictionary).get("present_area", "")), area_id,
				"ecology blob records %s as the present area" % area_id)
		var stocks: Variant = (eco_blob as Dictionary).get("stocks", null)
		t.assert_true(stocks is Dictionary, "ecology blob carries a stocks dict")
		if stocks is Dictionary:
			# (a) the zone's own ecology carries the released level; (b) every
			# OTHER ecology in the blob stays at its pre-Save.write level (the
			# live state in eco_backup), so a release in one zone cannot leak
			# into another zone's stock.
			var own_eco := str(DataLoader.ecology_id(area_id))
			var own: Variant = (stocks as Dictionary).get(own_eco, null)
			t.assert_true(own is Dictionary and (own as Dictionary).has(sp),
					"saved ecology stocks must carry %s under ecology %s" % [sp, own_eco])
			if own is Dictionary and (own as Dictionary).has(sp):
				t.assert_near(float((own as Dictionary)[sp]), mutated, 0.0001,
						"saved ecology stock %s[%s] matches the released level" % [own_eco, sp])
			var backup_stocks: Dictionary = eco_backup.get("stocks", {})
			for eco_id in (stocks as Dictionary).keys():
				if str(eco_id) == own_eco:
					continue
				var st: Variant = (stocks as Dictionary)[eco_id]
				if st is Dictionary and (st as Dictionary).has(sp):
					var backup: Variant = backup_stocks.get(eco_id, null)
					t.assert_true(backup is Dictionary and (backup as Dictionary).has(sp),
							"ecology %s carrying %s was live before Save.write" % [str(eco_id), sp])
					if backup is Dictionary and (backup as Dictionary).has(sp):
						t.assert_near(float((st as Dictionary)[sp]),
								float((backup as Dictionary)[sp]), 0.0001,
								"other ecology %s[%s] is unchanged by the %s release" % [str(eco_id), sp, area_id])

	# Apply the reloaded state and check the stock comes back live.
	gnode.call("apply_state", loaded)
	t.assert_eq(str(gnode.get("current_area_id")), area_id, "apply_state restores the area id")
	t.assert_near(float(econode.call("stock", area_id, sp)), mutated, 0.0001,
			"%s: ecology stock %s survives the save round trip" % [area_id, sp])

	# Restore everything we touched; slot 0 untouched, slot 1 cleaned up.
	gnode.set("money", old_money)
	gnode.set("current_area_id", old_area)
	gnode.set("pending_spawn", old_pending)
	econode.call("from_dict", eco_backup)
	t.assert_eq(FileAccess.file_exists(slot0_path), had_slot0, "the test never writes save slot 0")
	var ud := DirAccess.open("user://")
	if ud != null:
		ud.remove("save_%d.json" % SAVE_SLOT)
	if had_slot:
		var f := FileAccess.open(slot_path, FileAccess.WRITE)
		if f != null:
			f.store_string(slot_backup)
			f.close()


func test_save_terraced_pool(t) -> void:
	_zone_roundtrip(t, "terraced_pool")


func test_save_cascade_steps(t) -> void:
	_zone_roundtrip(t, "cascade_steps")


func test_save_reed_marsh(t) -> void:
	_zone_roundtrip(t, "reed_marsh")