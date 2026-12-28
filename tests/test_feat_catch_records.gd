extends RefCounted
## Catch records skeleton: record/count/biggest/species_caught over a plain state dict (JSON-safe).

const CatchRecords := preload("res://game/scripts/features/catch_records.gd")

func test_record_counts_and_biggest(t) -> void:
	var st: Dictionary = {}
	CatchRecords.record(st, "iwana", 22.0)
	CatchRecords.record(st, "iwana", 30.0)
	CatchRecords.record(st, "yamame", 18.0)
	t.assert_eq(CatchRecords.count(st, "iwana"), 2, "iwana count")
	t.assert_eq(CatchRecords.count(st, "yamame"), 1, "yamame count")
	t.assert_eq(CatchRecords.count(st, "nobody"), 0, "unknown species count")
	t.assert_eq(CatchRecords.biggest(st, "iwana"), 30.0, "iwana biggest")
	t.assert_eq(CatchRecords.biggest(st, "nobody"), 0.0, "unknown biggest")

func test_species_caught_sorted(t) -> void:
	var st: Dictionary = {}
	CatchRecords.record(st, "yamame", 10.0)
	CatchRecords.record(st, "iwana", 12.0)
	t.assert_eq(CatchRecords.species_caught(st), ["iwana", "yamame"], "species_caught sorted")
	t.assert_eq(CatchRecords.species_caught({}), [], "empty state species_caught")

func test_json_safe_roundtrip(t) -> void:
	var st: Dictionary = {}
	CatchRecords.record(st, "iwana", 25.5)
	var back: Dictionary = JSON.parse_string(JSON.stringify(st))
	t.assert_eq(CatchRecords.count(back, "iwana"), 1, "roundtrip count")
	t.assert_eq(CatchRecords.biggest(back, "iwana"), 25.5, "roundtrip biggest")
