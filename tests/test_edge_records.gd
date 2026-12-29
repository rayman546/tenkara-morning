extends RefCounted
## Edge-case tests for game/scripts/features/catch_records.gd.
##
## Pins the quiet corners of the static helpers over a plain state Dictionary:
## empty state, never-recorded species id, repeated action on the same species,
## and saved state holding wrong-typed values (the helpers coerce via int()/
## float(), so parseable strings and floats are legal, unparseable strings are
## not exercised here). JSON-safe values only; no autoloads, no scene access.

const CatchRecords := preload("res://game/scripts/features/catch_records.gd")


func test_empty_state_reads_zero(t) -> void:
	var st: Dictionary = {}
	t.assert_eq(CatchRecords.count(st, "iwana"), 0, "empty state count is 0")
	t.assert_eq(CatchRecords.biggest(st, "iwana"), 0.0, "empty state biggest is 0.0")
	t.assert_eq(CatchRecords.species_caught(st), [], "empty state species_caught is empty")


func test_unknown_id_reads_zero(t) -> void:
	var st: Dictionary = {}
	CatchRecords.record(st, "iwana", 20.0)
	# An id that was never recorded reads as zero even after real records exist.
	t.assert_eq(CatchRecords.count(st, "no_such_species"), 0, "unknown id count is 0")
	t.assert_eq(CatchRecords.biggest(st, "no_such_species"), 0.0, "unknown id biggest is 0.0")


func test_repeat_action_keeps_biggest(t) -> void:
	var st: Dictionary = {}
	CatchRecords.record(st, "iwana", 30.0)
	CatchRecords.record(st, "iwana", 25.0)  # shorter fish: count grows, biggest stays
	t.assert_eq(CatchRecords.count(st, "iwana"), 2, "repeat record counts twice")
	t.assert_eq(CatchRecords.biggest(st, "iwana"), 30.0, "repeat record keeps the biggest")
	CatchRecords.record(st, "iwana", 25.0)  # same length again
	t.assert_eq(CatchRecords.biggest(st, "iwana"), 30.0, "a repeat of the same length does not lower biggest")
	# A new biggest still lands on top.
	CatchRecords.record(st, "iwana", 41.0)
	t.assert_eq(CatchRecords.biggest(st, "iwana"), 41.0, "a longer repeat raises biggest")
	t.assert_eq(CatchRecords.count(st, "iwana"), 4, "a longer repeat still counts")


func test_wrong_type_saved_state_coerces(t) -> void:
	# Saved state (loaded from JSON) may hold a count as string or float: the
	# helpers coerce with int()/float(), so parseable values read correctly.
	var st: Dictionary = {"by_species": {"iwana": {"count": "2", "biggest_cm": "30"}}}
	t.assert_eq(CatchRecords.count(st, "iwana"), 2, "string count coerces to int")
	t.assert_eq(CatchRecords.biggest(st, "iwana"), 30.0, "string biggest coerces to float")
	var st2: Dictionary = {"by_species": {"iwana": {"count": 2.0, "biggest_cm": 30.0}}}
	t.assert_eq(CatchRecords.count(st2, "iwana"), 2, "float count coerces to int")


func test_missing_entry_fields_default(t) -> void:
	# An entry stored without the count/biggest keys reads as the defaults.
	var st: Dictionary = {"by_species": {"iwana": {}}}
	t.assert_eq(CatchRecords.count(st, "iwana"), 0, "missing count key defaults to 0")
	t.assert_eq(CatchRecords.biggest(st, "iwana"), 0.0, "missing biggest key defaults to 0.0")


func test_species_caught_sorted_on_mixed_state(t) -> void:
	var st: Dictionary = {}
	CatchRecords.record(st, "yamame", 10.0)
	CatchRecords.record(st, "iwana", 12.0)
	CatchRecords.record(st, "ayu", 8.0)
	t.assert_eq(CatchRecords.species_caught(st), ["ayu", "iwana", "yamame"], "species_caught sorted")
	var empty: Array = CatchRecords.species_caught({})
	t.assert_eq(empty.size(), 0, "empty state species_caught size is 0")
