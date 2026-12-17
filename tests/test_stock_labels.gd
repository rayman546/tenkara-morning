extends RefCounted
# Failing tests for the Thriving/Steady/Sparse stock labels (test-first: red
# until the stock-label build lands). Contract: docs/design/2026-12-16-stock-
# labels.md (Topher 2026-12-16). New APIs are reached dynamically (has_method
# + assert) so a missing method FAILS the test instead of raising a script
# error. No await anywhere. State is reset the way tests/test_living_world_
# stock.gd does (Ecology.reset + Journal.clear) and restored at the end.

const POND_AREA := "pond"                 # alias of the circumference_pond ecology
const MINNOW := "fish_minnow_t1"          # pond, starting stock 0.70
const GRASS_CARP := "fish_grass_carp_t4"  # pond, starting stock 0.10
const KOI_TROPHY := "fish_koi_trophy_t4"  # pond trophy: no stock, no label
const IWANA := "fish_iwana_t1"            # stream2 only: no stock in pond
const MINNOW_START := 0.70
const CARP_START := 0.10
const THRIVING_GAIN_DEFAULT := 0.15
const SPARSE_RATIO_DEFAULT := 0.80


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _tuning_of() -> Dictionary:
	var g := _autoload("Game")
	return g.tuning if g != null else {}


func _thriving_threshold(start: float) -> float:
	var gain := float(_tuning_of().get("stock_label_thriving_gain", THRIVING_GAIN_DEFAULT))
	return start + gain * (1.0 - start)


func _sparse_threshold(start: float) -> float:
	var ratio := float(_tuning_of().get("stock_label_sparse_ratio", SPARSE_RATIO_DEFAULT))
	return start * ratio


func _require_stock_label_api(eco: Node, t) -> bool:
	if eco != null and eco.has_method("stock_label"):
		return true
	t.assert_true(eco != null, "Ecology autoload missing")
	if eco != null:
		t.assert_true(false, "Ecology.stock_label(area_id, species_id) must exist")
	return false


# Journal has no save blob, so tests snapshot its private state and put it
# back afterwards (brief: restore state at the end).
func _journal_backup(j: Node) -> Dictionary:
	var d := {}
	for key in ["_entries_by_area", "_biggest_by_area", "_caught_by_species", "_biggest_any", "_latest"]:
		d[key] = j.get(key).duplicate(true)
	d["_total_count"] = j.get("_total_count")
	return d


func _journal_restore(j: Node, backup: Dictionary) -> void:
	for key in backup.keys():
		j.set(key, backup[key])


## Keeps until stock drops to/below the sparse line (bounded, never hangs);
## `already_kept` counts keeps the caller already applied.
func _keep_until_sparse(t, eco: Node, area_id: String, sp_id: String, threshold: float, already_kept: int) -> void:
	var s := float(eco.call("stock", area_id, sp_id))
	var guard := already_kept
	while s > threshold and guard < 20:
		eco.call("keep", area_id, sp_id)
		s = float(eco.call("stock", area_id, sp_id))
		guard += 1
	t.assert_true(s <= threshold,
		"setup: keeps drop stock to the sparse line %s (got %s after %d keeps)" % [str(threshold), str(s), str(guard)])


# One release landing epsilon BELOW target, sized from ecology_release_k, so
# the caller can prove the just-below-the-line state is still "steady".
func _release_to_just_below(eco: Node, t, area_id: String, sp_id: String, target: float) -> float:
	var k_rel := float(_tuning_of().get("ecology_release_k", 0.08))
	var s0 := float(eco.call("stock", area_id, sp_id))
	var eps := 0.0001
	var mul := (target - eps - s0) / (k_rel * (1.0 - s0) * (1.0 - s0))
	eco.call("release", area_id, sp_id, mul)
	var s1 := float(eco.call("stock", area_id, sp_id))
	t.assert_near(s1, target - eps, 0.0005, "setup: one release lands just below the threshold")
	return s1


# --- TUNING ------------------------------------------------------------------

# The label thresholds live in Game.tuning under the documented keys.
func test_tuning_carries_stock_label_thresholds(t) -> void:
	var g := _autoload("Game")
	t.assert_true(g != null, "Game autoload missing")
	if g == null:
		return
	var tuning: Dictionary = g.tuning
	t.assert_true(tuning.has("stock_label_thriving_gain"), "Game.tuning needs stock_label_thriving_gain")
	if tuning.has("stock_label_thriving_gain"):
		t.assert_near(float(tuning["stock_label_thriving_gain"]), THRIVING_GAIN_DEFAULT, 0.0001,
			"stock_label_thriving_gain default")
	t.assert_true(tuning.has("stock_label_sparse_ratio"), "Game.tuning needs stock_label_sparse_ratio")
	if tuning.has("stock_label_sparse_ratio"):
		t.assert_near(float(tuning["stock_label_sparse_ratio"]), SPARSE_RATIO_DEFAULT, 0.0001,
			"stock_label_sparse_ratio default")


# --- ECOLOGY -----------------------------------------------------------------

# Fresh stock is "steady"; one release BELOW the thriving line stays "steady";
# crossing stock >= start + gain*(1-start) is "thriving"; stock dropping to
# <= start*sparse_ratio is "sparse". Relative to each species' own start.
func test_ecology_stock_label_steady_thriving_sparse(t) -> void:
	var eco := _autoload("Ecology")
	if not _require_stock_label_api(eco, t):
		return
	eco.reset()
	# Pond Minnow (start 0.70): fresh stock reads "steady".
	t.assert_eq(str(eco.call("stock_label", POND_AREA, MINNOW)), "steady",
		"fresh pond minnow stock is steady")
	# One release just below the thriving line (0.70 + 0.15*0.30 = 0.745):
	# still steady.
	var thr_minnow := _thriving_threshold(MINNOW_START)
	_release_to_just_below(eco, t, POND_AREA, MINNOW, thr_minnow)
	t.assert_eq(str(eco.call("stock_label", POND_AREA, MINNOW)), "steady",
		"minnow one release below the thriving line is still steady")
	# One more plain release crosses the line: thriving.
	eco.call("release", POND_AREA, MINNOW)
	var s_hi := float(eco.call("stock", POND_AREA, MINNOW))
	t.assert_true(s_hi >= thr_minnow, "setup: minnow stock crossed the thriving threshold, got %s" % str(s_hi))
	t.assert_eq(str(eco.call("stock_label", POND_AREA, MINNOW)), "thriving",
		"minnow at/above the thriving line is thriving")
	# Grass Carp (start 0.10): keeps pull stock to <= start*0.80 (0.08) -> sparse.
	var thr_carp_sparse := _sparse_threshold(CARP_START)
	eco.call("keep", POND_AREA, GRASS_CARP)
	eco.call("keep", POND_AREA, GRASS_CARP)
	var s_mid := float(eco.call("stock", POND_AREA, GRASS_CARP))
	t.assert_true(s_mid > thr_carp_sparse,
		"setup: two keeps leave grass carp above the sparse line, got %s" % str(s_mid))
	t.assert_eq(str(eco.call("stock_label", POND_AREA, GRASS_CARP)), "steady",
		"grass carp above start*0.80 is not sparse yet")
	# Keep until the sparse line is crossed (bounded; the default ecology_keep_k
	# 0.055 needs 4 keeps from 0.10, so never assume a fixed count).
	_keep_until_sparse(t, eco, POND_AREA, GRASS_CARP, thr_carp_sparse, 2)
	t.assert_eq(str(eco.call("stock_label", POND_AREA, GRASS_CARP)), "sparse",
		"grass carp at/below start*0.80 is sparse")
	# The threshold is relative: a 0.10 starter reaches "thriving" with a few
	# releases (absolute 0.745-style thresholds would call it Sparse forever).
	eco.reset()
	for i in range(6):
		eco.call("release", POND_AREA, GRASS_CARP)
	t.assert_eq(str(eco.call("stock_label", POND_AREA, GRASS_CARP)), "thriving",
		"a few releases take the low-starting grass carp to thriving")
	eco.reset()


# Trophies and species without stock in the water have NO label ("").
func test_ecology_stock_label_empty_for_trophy_and_other_water(t) -> void:
	var eco := _autoload("Ecology")
	if not _require_stock_label_api(eco, t):
		return
	eco.reset()
	t.assert_eq(str(eco.call("stock_label", POND_AREA, KOI_TROPHY)), "",
		"the pond trophy has no stock and no label")
	t.assert_eq(str(eco.call("stock_label", POND_AREA, IWANA)), "",
		"a stream species has no stock in the pond, so no label")
	t.assert_eq(str(eco.call("stock_label", "stream2", MINNOW)), "",
		"a pond species has no stock in Cedar Brook, so no label")
	eco.reset()


# --- JOURNAL (notebook Catalog) ----------------------------------------------

# A caught species whose stock is thriving gets its card NameLabel ending
# " · Thriving"; an uncaught species still shows "???" whatever its stock.
func test_journal_catalog_name_label_shows_thriving(t) -> void:
	var j := _autoload("Journal")
	var eco := _autoload("Ecology")
	t.assert_true(j != null and eco != null, "Journal/Ecology autoload missing")
	if j == null or eco == null:
		return
	var j_backup := _journal_backup(j)
	if not _require_stock_label_api(eco, t):
		return
	j.clear()
	eco.reset()
	# Make the pond minnow thrive, then record it as caught.
	eco.call("release", POND_AREA, MINNOW, 100.0)
	t.assert_eq(str(eco.call("stock_label", POND_AREA, MINNOW)), "thriving",
		"setup: pond minnow is thriving before the catalog check")
	j.record({"species_id": MINNOW, "name": "Pond Minnow", "tier": 1, "length_cm": 12.0}, "pond")

	var nb_scene := load("res://game/ui/notebook_panel.tscn") as PackedScene
	t.assert_true(nb_scene != null, "notebook_panel.tscn must load")
	if nb_scene == null:
		_journal_restore(j, j_backup)
		eco.reset()
		return
	var nb := nb_scene.instantiate()
	var st := Engine.get_main_loop() as SceneTree
	st.root.add_child(nb)
	nb.refresh()

	var grid := nb.find_child("CatalogGrid", true, false)
	t.assert_true(grid != null, "CatalogGrid node missing in NotebookPanel")
	if grid != null:
		var caught_label := ""
		var uncaught_label := ""
		for card in grid.get_children():
			var lbl := card.find_child("NameLabel", true, false) as Label
			if lbl == null:
				continue
			if str(card.name) == MINNOW:
				caught_label = lbl.text
			elif str(card.name) == GRASS_CARP:
				uncaught_label = lbl.text
		t.assert_true(caught_label.ends_with(" · Thriving"),
			"caught thriving minnow card label must end with ' · Thriving', got '%s'" % caught_label)
		t.assert_true(caught_label.contains("Pond Minnow"),
			"caught minnow card label must still name the species, got '%s'" % caught_label)
		t.assert_eq(uncaught_label, "???",
			"uncaught grass carp card label stays '???' despite its stock state")

	_journal_restore(j, j_backup)
	nb.queue_free()
	eco.reset()


# --- NPC FACT SHEET -----------------------------------------------------------

# One fact per fishing water with non-steady species: "Circumference Pond
# stock: thriving: <names>; sparse: <names>" (both halves on one line).
func test_factsheet_pond_stock_fact_names_non_steady_species(t) -> void:
	var fs := _autoload("FactSheet")
	var j := _autoload("Journal")
	var eco := _autoload("Ecology")
	t.assert_true(fs != null and j != null and eco != null, "FactSheet/Journal/Ecology autoload missing")
	if fs == null or j == null or eco == null:
		return
	var j_backup := _journal_backup(j)
	if not _require_stock_label_api(eco, t):
		return
	j.clear()
	eco.reset()
	# Pond Minnow thriving, Grass Carp sparse in the same water.
	eco.call("release", POND_AREA, MINNOW, 100.0)
	_keep_until_sparse(t, eco, POND_AREA, GRASS_CARP, _sparse_threshold(CARP_START), 0)
	t.assert_eq(str(eco.call("stock_label", POND_AREA, MINNOW)), "thriving", "setup: minnow thriving")
	t.assert_eq(str(eco.call("stock_label", POND_AREA, GRASS_CARP)), "sparse", "setup: grass carp sparse")

	var sheet: Dictionary = fs.build("old_ranger", "free")
	var stock_line := ""
	for f in sheet.get("facts", []):
		if str(f).contains("Circumference Pond stock:"):
			stock_line = str(f)
			break
	t.assert_true(stock_line != "",
		"a fact must contain 'Circumference Pond stock:' when the pond has non-steady species")
	if stock_line != "":
		t.assert_true(stock_line.contains("thriving: Pond Minnow"),
			"the pond stock fact must list 'thriving: Pond Minnow', got '%s'" % stock_line)
		t.assert_true(stock_line.contains("sparse: Grass Carp"),
			"the pond stock fact must list 'sparse: Grass Carp', got '%s'" % stock_line)
	# A water with non-steady species does not also claim to be steady.
	for f in sheet.get("facts", []):
		t.assert_true(str(f).find("Fish in Circumference Pond are holding steady.") < 0,
			"the steady line must not appear for a pond with non-steady species")

	_journal_restore(j, j_backup)
	eco.reset()


# With everything fresh, the sheet says the water is holding steady.
func test_factsheet_all_fresh_water_says_holding_steady(t) -> void:
	var fs := _autoload("FactSheet")
	var j := _autoload("Journal")
	var eco := _autoload("Ecology")
	t.assert_true(fs != null and j != null and eco != null, "FactSheet/Journal/Ecology autoload missing")
	if fs == null or j == null or eco == null:
		return
	var j_backup := _journal_backup(j)
	if not _require_stock_label_api(eco, t):
		return
	j.clear()
	eco.reset()

	var sheet: Dictionary = fs.build("old_ranger", "free")
	var steady_line := false
	for f in sheet.get("facts", []):
		if str(f).contains("Fish in Circumference Pond are holding steady."):
			steady_line = true
			break
	t.assert_true(steady_line,
		"a fresh pond must get the fact 'Fish in Circumference Pond are holding steady.'")
	# And no stock breakdown line for a fully steady water.
	for f in sheet.get("facts", []):
		t.assert_true(str(f).find("Circumference Pond stock:") < 0,
			"a fully steady pond must not get a stock breakdown line")

	_journal_restore(j, j_backup)
	eco.reset()
