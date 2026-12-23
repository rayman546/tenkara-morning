extends RefCounted
# Creel-full auto-release message (test-first: red until fishing.gd resolves
# the wording). When a full creel meets a caught fish, resolve_catch() releases
# it automatically: when the Ecology autoload took the release (stock moves up)
# the message reads "Creel full — released. The water will thank you.",
# otherwise the old neutral text stays. All autoload state is restored.

const SPECIES_ID := "fish_iwana_t1"
const AREA_ID := "stream2"
const NEW_MESSAGE := "Creel full — released. The water will thank you."
const OLD_MESSAGE := "Creel full — released automatically."
const JOURNAL_FIELDS := ["_entries_by_area", "_biggest_by_area", "_caught_by_species", "_total_count", "_biggest_any", "_latest"]


func _autoload(node_name: String) -> Node:
	var r := (Engine.get_main_loop() as SceneTree).root
	return r.get_node(node_name) if r.has_node(node_name) else null


func _sample_fish() -> Dictionary:
	return {
		"species_id": SPECIES_ID,
		"name": "Iwana Char",
		"tier": 1,
		"length_cm": 22.0,
		"trophy": false,
	}


func _snapshot_journal(j: Node) -> Dictionary:
	var snap := {}
	for f in JOURNAL_FIELDS:
		var v: Variant = j.get(f)
		snap[f] = (v as Dictionary).duplicate(true) if v is Dictionary else v
	return snap


func _restore_journal(j: Node, snap: Dictionary) -> void:
	for f in JOURNAL_FIELDS:
		j.set(f, snap.get(f))


func _backup_state() -> Dictionary:
	var out := {}
	var cr := _autoload("Creel")
	var eco := _autoload("Ecology")
	var j := _autoload("Journal")
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	if cr != null:
		out["creel_items"] = cr.items()
		out["creel_message"] = str(cr.last_message)
	if eco != null:
		out["eco"] = eco.to_dict()
	if j != null:
		out["journal"] = _snapshot_journal(j)
	if g != null:
		out["area_id"] = str(g.current_area_id)
		out["money"] = int(g.money)
	if fsh != null:
		out["catch"] = (fsh.current_catch as Dictionary).duplicate(true)
		out["state"] = str(fsh.state)
	return out


func _restore_state(saved: Dictionary) -> void:
	var cr := _autoload("Creel")
	var eco := _autoload("Ecology")
	var j := _autoload("Journal")
	var g := _autoload("Game")
	var fsh := _autoload("Fishing")
	if cr != null:
		cr.clear()
		for raw in saved.get("creel_items", []):
			cr.add(raw as Dictionary)
		cr.last_message = str(saved.get("creel_message", ""))
	if eco != null:
		eco.reset()
		eco.from_dict(saved.get("eco", {}) as Dictionary)
	if j != null and saved.has("journal"):
		_restore_journal(j, saved.get("journal", {}) as Dictionary)
	if g != null:
		g.current_area_id = str(saved.get("area_id", ""))
		g.money = int(saved.get("money", 0))
	if fsh != null:
		fsh.current_catch = saved.get("catch", {}) as Dictionary
		fsh.state = str(saved.get("state", "IDLE"))


# A full creel + one more kept fish: the fish is auto-released (it never
# enters the creel), Ecology took the release (stock does not fall, it rises
# by ecology_release_k*(1-s)^2), and Creel.last_message is the new
# "the water will thank you" text.
func test_creel_full_release_message(t) -> void:
	var cr := _autoload("Creel")
	var eco := _autoload("Ecology")
	var fsh := _autoload("Fishing")
	var g := _autoload("Game")
	t.assert_true(cr != null and eco != null and fsh != null and g != null,
			"Creel/Ecology/Fishing/Game autoloads must exist")
	if cr == null or eco == null or fsh == null or g == null:
		return
	var saved := _backup_state()
	g.current_area_id = AREA_ID
	cr.clear()
	eco.reset()
	var stock_before := float(eco.stock(AREA_ID, SPECIES_ID))
	t.assert_true(stock_before > 0.0,
			"setup: %s must have stock in %s, got %s" % [SPECIES_ID, AREA_ID, str(stock_before)])
	if stock_before <= 0.0:
		_restore_state(saved)
		return
	for _i in range(cr.capacity()):
		t.assert_true(cr.add(_sample_fish()), "setup: creel must take fish up to capacity")
	t.assert_true(cr.is_full(), "setup: creel must be full")
	# One more fish, kept: the creel is full, so it must be released automatically.
	fsh.reset()
	fsh.current_catch = _sample_fish()
	fsh.resolve_catch(true)
	t.assert_eq(cr.count(), cr.capacity(), "the extra fish must not enter the full creel")
	var stock_after := float(eco.stock(AREA_ID, SPECIES_ID))
	t.assert_true(stock_after >= stock_before,
			"Ecology stock must not fall after the auto-release (before %s, after %s)" % [str(stock_before), str(stock_after)])
	var k_rel := float(g.tuning.get("ecology_release_k", 0.08))
	t.assert_near(stock_after, stock_before + k_rel * (1.0 - stock_before) * (1.0 - stock_before), 0.002,
			"Ecology took the release: stock must rise by ecology_release_k*(1-s)^2")
	t.assert_eq(str(cr.last_message), NEW_MESSAGE,
			"creel-full release must say the water will thank you, got '%s'" % str(cr.last_message))
	t.assert_true(fsh.current_catch.is_empty(), "resolve_catch must clear current_catch")
	t.assert_eq(str(fsh.get_state()), "IDLE", "Fishing must return cleanly to IDLE")
	_restore_state(saved)


# Without the Ecology autoload the release still happens but the old neutral
# text is kept (the "otherwise" branch of the message choice), and the stock
# does not move.
func test_creel_full_message_without_ecology(t) -> void:
	var cr := _autoload("Creel")
	var eco := _autoload("Ecology")
	var fsh := _autoload("Fishing")
	var g := _autoload("Game")
	t.assert_true(cr != null and eco != null and fsh != null and g != null,
			"Creel/Ecology/Fishing/Game autoloads must exist")
	if cr == null or eco == null or fsh == null or g == null:
		return
	var r := (Engine.get_main_loop() as SceneTree).root
	var saved := _backup_state()
	g.current_area_id = AREA_ID
	cr.clear()
	eco.reset()
	var stock_before := float(eco.stock(AREA_ID, SPECIES_ID))
	for _i in range(cr.capacity()):
		cr.add(_sample_fish())
	t.assert_true(cr.is_full(), "setup: creel must be full")
	fsh.reset()
	r.remove_child(eco)
	fsh.current_catch = _sample_fish()
	fsh.resolve_catch(true)
	r.add_child(eco)
	t.assert_eq(str(cr.last_message), OLD_MESSAGE,
			"without Ecology the old release text must be kept, got '%s'" % str(cr.last_message))
	t.assert_eq(cr.count(), cr.capacity(), "the extra fish must not enter the full creel")
	t.assert_near(float(eco.stock(AREA_ID, SPECIES_ID)), stock_before, 0.0001,
			"without Ecology the stock must not move")
	t.assert_eq(str(fsh.get_state()), "IDLE", "Fishing must return cleanly to IDLE")
	_restore_state(saved)