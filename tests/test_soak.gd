extends RefCounted
# Whole-game soak (the job's test entry): drives the soak engine in
# tools/soak.gd over every season x every reachable area — load, a day of
# ticks, walk every exit, open/close businesses and stations, the fishing
# bite/strike/fight loop, sleep, save/load — and fails on any SCRIPT ERROR,
# push_error, stuck state or unbounded node growth. Red until tools/soak.gd
# exists with a run(t) entry point.

const SOAK_PATH := "res://tools/soak.gd"


func test_soak_seasons_areas_clean(t) -> void:
	var scr: Variant = load(SOAK_PATH)
	t.assert_true(scr is GDScript, "%s must exist and load as a script" % SOAK_PATH)
	if not (scr is GDScript):
		return
	var soak: RefCounted = (scr as Script).new()
	t.assert_true(soak != null, "%s must instantiate" % SOAK_PATH)
	if soak == null:
		return
	var report: Variant = soak.call("run", t)
	t.assert_true(report is Dictionary, "the soak must return a report dictionary")
	if report is Dictionary:
		var rep := report as Dictionary
		print("SOAK REPORT %s" % rep)
		t.assert_eq(int(rep.get("areas_soaked", 0)), int(rep.get("areas_visited", 0)),
				"every reachable area must complete the soak pass")
		t.assert_true(int(rep.get("exits_walked", 0)) > 0, "the soak must walk at least one exit")
		t.assert_true(int(rep.get("catches", 0)) > 0, "the fishing loop must land at least one catch")


## Lane-less areas (town, interiors): Autoplay.run must return the no-lanes
## verdict instead of indexing lanes[0] out of bounds (SCRIPT ERROR). Red until
## game/scripts/autoplay.gd guards the empty lanes list.
func test_autoplay_laneless_area_verdict(t) -> void:
	var verdict: Dictionary = Autoplay.run("town", 5, "balanced")
	t.assert_true(not verdict.is_empty(), "autoplay on town must return a verdict")
	t.assert_eq(bool(verdict.get("finished", true)), false, "town autoplay must not finish")
	var stuck: Array = verdict.get("stuck", []) as Array
	t.assert_true(stuck.has("no lanes"), "town autoplay must report the no-lanes stuck state (got %s)" % str(stuck))
	t.assert_eq(int(verdict.get("catches", 0)), 0, "town autoplay must land no catches")