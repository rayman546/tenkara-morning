extends RefCounted
# Save robustness: a truncated, empty, non-JSON, wrong-type or newer-version
# save must never crash and never half-apply. A corrupt main file falls back
# to the .bak of the last good save; with no good backup the read comes back
# empty ("start clean and say so", via Save.last_load_note). Writes are atomic
# (temp file, then rename) and rotate .bak from the previous good save. Also
# covers an older-version save without the newer 'features' key (fixture).
#
# Saves land under a throwaway XDG_DATA_HOME (same trick as test_save_roundtrip)
# so the real user://save_0.json is never touched.

const FeatureStore := preload("res://game/scripts/features/feature_store.gd")

const BACKUP_SLOTS: Array[int] = [0, 1]
const BACKUP_SUFFIXES: Array[String] = ["", ".bak", ".tmp"]

var _tmp_dir := ""
var _old_xdg := ""
## Backups of the real slot files, taken before the first wipe of each test
## and restored in _cleanup(): user:// is resolved once at startup and may not
## follow the XDG switch, so the suite must put whatever it finds in the real
## folder back — never erase a player's save.
var _save_backups: Dictionary = {}


func _root() -> Node:
	return (Engine.get_main_loop() as SceneTree).root


func _autoload(node_name: String) -> Node:
	var r := _root()
	return r.get_node(node_name) if r.has_node(node_name) else null


## Point user:// at a throwaway XDG_DATA_HOME so the real save slot is safe.
## Backs the real slot files up FIRST: whatever lands in the real folder (if
## user:// ignores the switch) gets restored by _cleanup().
func _switch_to_temp_user_dir() -> void:
	_backup_real_saves()
	_old_xdg = OS.get_environment("XDG_DATA_HOME")
	_tmp_dir = OS.get_temp_dir().path_join("tenkara_save_rb_%d_%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	DirAccess.make_dir_recursive_absolute(_tmp_dir)
	OS.set_environment("XDG_DATA_HOME", _tmp_dir)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://"))


func _cleanup() -> void:
	OS.set_environment("XDG_DATA_HOME", _old_xdg)
	if _tmp_dir != "" and DirAccess.dir_exists_absolute(_tmp_dir):
		_rmdir_recursive(_tmp_dir)
	_tmp_dir = ""
	# user:// is resolved once and may not follow the XDG switch, so this
	# test's leftovers may be sitting in the real folder: restore the files
	# backed up before the test (deleting leftovers, then rewriting the
	# backups). A blind delete here would erase a player's real save.
	_restore_real_saves()


## Capture the real slot files before the first wipe of the test.
func _backup_real_saves() -> void:
	_save_backups.clear()
	for s in BACKUP_SLOTS:
		for suffix in BACKUP_SUFFIXES:
			var p := "user://save_%d.json%s" % [s, suffix]
			if FileAccess.file_exists(p):
				_save_backups[p] = FileAccess.get_file_as_string(p)


## Delete the slot leftovers and put the pre-test files back (the
## test_save_slot.gd pattern): the suite never erases what it found.
func _restore_real_saves() -> void:
	for s in BACKUP_SLOTS:
		for suffix in BACKUP_SUFFIXES:
			var p := "user://save_%d.json%s" % [s, suffix]
			if FileAccess.file_exists(p):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	for p in _save_backups.keys():
		var f := FileAccess.open(str(p), FileAccess.WRITE)
		if f != null:
			f.store_string(str(_save_backups[p]))
			f.close()


## Recursive delete without DirAccess.remove_recursive (not available here).
func _rmdir_recursive(path: String) -> void:
	var d := DirAccess.open(path)
	if d == null:
		return
	d.list_dir_begin()
	var fname := d.get_next()
	while fname != "":
		var full := path.path_join(fname)
		if d.current_is_dir():
			_rmdir_recursive(full)
		else:
			d.remove(full)
		fname = d.get_next()
	d.list_dir_end()
	DirAccess.remove_absolute(path)


func _save() -> Node:
	return _autoload("Save")


func _slot_file(suffix: String = "") -> String:
	return ProjectSettings.globalize_path("user://save_0.json" + suffix)


## Delete every file of the slot. The suite runs in one process and user://
## may not be re-resolved per test, so each test wipes the slot instead of
## trusting the temp-dir switch alone.
func _wipe_slot() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		var p := _slot_file(suffix)
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(p)


func _write_raw(content: String, suffix: String = "") -> void:
	var f := FileAccess.open(_slot_file(suffix), FileAccess.WRITE)
	if f == null:
		return
	f.store_string(content)
	f.close()


func _read_raw(suffix: String = "") -> String:
	var p := _slot_file(suffix)
	return FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else ""


## Wipe the persisted bits apply_state touches so tests do not leak state.
func _reset_minimal() -> void:
	var game := _autoload("Game")
	if game == null:
		return
	FeatureStore.clear()
	game.money = 0
	game.owned_items.clear()
	for id in ["rod_bamboo_t1", "line_level_t1", "tippet_4x_t1", "fly_kebari_t1"]:
		game.owned_items.append(id)
	game.loadouts.clear()
	game.loadouts.append(Loadout.new())
	game.active_loadout_index = 0
	game.journal = {}
	game.populations = {}
	game.current_area_id = ""
	var creel := _autoload("Creel")
	if creel != null:
		creel.call("clear")


## Atomic write + .bak rotation: the previous good save survives as .bak, the
## new one is the main file, and no .tmp is left behind.
func test_write_is_atomic_and_rotates_backup(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	t.assert_true(bool(save.call("write", 0, {"money": 11})), "first write succeeds")
	t.assert_true(bool(save.call("write", 0, {"money": 22})), "second write succeeds")
	t.assert_true(not FileAccess.file_exists(_slot_file(".tmp")), "no .tmp left behind after write")
	var main = JSON.parse_string(_read_raw())
	t.assert_true(main is Dictionary and int((main as Dictionary).get("money", -1)) == 22, "main file is the newest state")
	t.assert_true(FileAccess.file_exists(_slot_file(".bak")), "previous good save rotated to .bak")
	var bak = JSON.parse_string(_read_raw(".bak"))
	t.assert_true(bak is Dictionary and int((bak as Dictionary).get("money", -1)) == 11, ".bak holds the previous state")
	_cleanup()


## has_save() accounts for a usable backup: true when only a valid .bak is
## left (the title can still Continue), false when nothing usable exists.
func test_has_save_accounts_for_backup(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	t.assert_true(not bool(save.call("has_save", 0)), "fresh slot: no save yet")
	save.call("write", 0, {"money": 11})
	save.call("write", 0, {"money": 22})
	DirAccess.remove_absolute(_slot_file()) # main vanishes, .bak stays
	t.assert_true(bool(save.call("has_save", 0)), "only a valid .bak left: has_save is true")
	_write_raw("garbage") # corrupt main + good bak: Continue still possible
	t.assert_true(bool(save.call("has_save", 0)), "corrupt main with good .bak: has_save is true")
	DirAccess.remove_absolute(_slot_file())
	DirAccess.remove_absolute(_slot_file(".bak"))
	_write_raw("[1]") # wrong-type main, no backup at all
	# The file is present, so Continue is offered; read() then reports the clean
	# start through last_load_note ("start clean and say so").
	t.assert_true(bool(save.call("has_save", 0)), "present main file: Continue is offered (read() reports the state)")
	_cleanup()


## A main that read() would reject (empty dict, future version) never rotates
## over a good .bak: write() validates with the same rules as read().
func test_bad_main_never_overwrites_good_backup(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	save.call("write", 0, {"money": 11})
	save.call("write", 0, {"money": 22}) # .bak = 11
	for bad in ["{}", JSON.stringify({"version": int(save.CURRENT_VERSION) + 5, "money": 99})]:
		_write_raw(bad)
		t.assert_true(bool(save.call("write", 0, {"money": 33})), "write over a bad main succeeds")
		var bak = JSON.parse_string(_read_raw(".bak"))
		t.assert_true(bak is Dictionary and int((bak as Dictionary).get("money", -1)) == 11,
				"bad main (%s): good .bak survives the rotation" % bad.left(12))
		var main = JSON.parse_string(_read_raw())
		t.assert_true(main is Dictionary and int((main as Dictionary).get("money", -1)) == 33,
				"bad main (%s): new save is the main file" % bad.left(12))
	_cleanup()


## Corrupt (non-JSON) main falls back to the .bak, and the fallback says so.
func test_corrupt_main_falls_back_to_backup(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	save.call("write", 0, {"money": 11})
	save.call("write", 0, {"money": 22})
	_write_raw("{not json at all")
	var loaded: Dictionary = save.call("read", 0)
	t.assert_eq(int(loaded.get("money", -1)), 11, "corrupt main: last good save (.bak) is returned")
	t.assert_eq(str(save.get("last_load_note")), "recovered from backup", "corrupt main: fallback is announced")
	t.assert_eq(int(loaded.get("version", -1)), int(save.CURRENT_VERSION), "fallback save carries the current version")
	_cleanup()


## Truncated save (valid JSON cut mid-file, so parse fails) falls back to .bak.
func test_truncated_main_falls_back_to_backup(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	save.call("write", 0, {"money": 11})
	save.call("write", 0, {"money": 22})
	var whole := _read_raw()
	_write_raw(whole.substr(0, whole.length() / 2)) # truncated JSON -> parse error
	var loaded: Dictionary = save.call("read", 0)
	t.assert_eq(int(loaded.get("money", -1)), 11, "truncated main: last good save (.bak) is returned")
	t.assert_eq(str(save.get("last_load_note")), "recovered from backup", "truncated main: fallback is announced")
	_cleanup()


## Empty save file falls back to .bak.
func test_empty_main_falls_back_to_backup(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	save.call("write", 0, {"money": 11})
	save.call("write", 0, {"money": 22})
	_write_raw("")
	var loaded: Dictionary = save.call("read", 0)
	t.assert_eq(int(loaded.get("money", -1)), 11, "empty main: last good save (.bak) is returned")
	t.assert_eq(str(save.get("last_load_note")), "recovered from backup", "empty main: fallback is announced")
	_cleanup()


## Wrong-type save (valid JSON, but an array instead of an object) falls back.
func test_wrong_type_main_falls_back_to_backup(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	save.call("write", 0, {"money": 11})
	save.call("write", 0, {"money": 22})
	_write_raw("[1, 2, 3]")
	var loaded: Dictionary = save.call("read", 0)
	t.assert_eq(int(loaded.get("money", -1)), 11, "array main: last good save (.bak) is returned")
	t.assert_eq(str(save.get("last_load_note")), "recovered from backup", "array main: fallback is announced")
	_cleanup()


## A save file with no readable backup anywhere: read comes back empty, says
## so, and does not crash (the caller then starts a clean game).
func test_unreadable_without_backup_starts_clean_and_says_so(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	_write_raw("<<< truncated garbage, no valid backup anywhere >>>")
	var loaded: Dictionary = save.call("read", 0)
	t.assert_true(loaded.is_empty(), "no backup: read returns an empty state")
	t.assert_true(str(save.get("last_load_note")) != "", "no backup: the clean start is announced")
	# A second read with nothing on disk at all is silent (fresh game, no note).
	_write_raw("")
	DirAccess.remove_absolute(_slot_file())
	if FileAccess.file_exists(_slot_file(".bak")):
		DirAccess.remove_absolute(_slot_file(".bak"))
	loaded = save.call("read", 0)
	t.assert_true(loaded.is_empty(), "missing save: read returns an empty state")
	t.assert_eq(str(save.get("last_load_note")), "", "missing save: no note, this is a fresh game")
	_cleanup()


## A save from a NEWER build than this one must never half-apply: rejected,
## empty read (nothing newer can be understood safely).
func test_future_version_save_is_rejected(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	_write_raw(JSON.stringify({"version": int(save.CURRENT_VERSION) + 99, "money": 77}))
	var loaded: Dictionary = save.call("read", 0)
	t.assert_true(loaded.is_empty(), "newer-version save is rejected, not half-applied")
	_cleanup()


## Instantiate the title screen and add it to the root (null when the scene
## will not load). Callers remove + free it; _ready() runs Save.read(0) and
## builds the SaveNote label when a recovery note is set.
func _make_title(t) -> Control:
	var scene: PackedScene = load("res://game/scenes/title.tscn")
	if scene == null:
		t.assert_true(false, "title.tscn must load")
		return null
	var title := scene.instantiate() as Control
	if title == null:
		t.assert_true(false, "title.tscn must instantiate")
		return null
	_root().add_child(title)
	return title


## Settle the engine's real layout for the title (test_ui_fit pattern): nudge
## the window size so anchored controls re-resolve synchronously, propagate
## SORT_CHILDREN so the Buttons VBox really sorts, then re-place the note with
## the settled rects. Afterwards every rect under the title is real.
func _settle_title(title: Control) -> void:
	var win := _root() as Window
	if win == null:
		return
	var saved: Vector2i = win.size
	win.size = saved + Vector2i(1, 1)
	win.size = saved
	title.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)
	title.call("_reposition_save_note")
	title.propagate_notification(Container.NOTIFICATION_SORT_CHILDREN)


## Instantiate the title screen and return its SaveNote label text (or a
## marker when the label is missing). The note is what the player sees for
## Save.last_load_note; the label must not eat clicks (MOUSE_FILTER_IGNORE).
func _title_note(t) -> String:
	var title := _make_title(t)
	if title == null:
		return "<no title>"
	var label := title.find_child("SaveNote", true, false) as Label
	if label == null:
		t.assert_true(false, "title must show a SaveNote label when a recovery path was taken")
	else:
		t.assert_eq(int(label.mouse_filter), int(Control.MOUSE_FILTER_IGNORE),
				"the save note must not intercept clicks around the buttons")
	var text := str(label.text) if label != null else "<no SaveNote label>"
	_root().remove_child(title)
	title.free()
	return text


## Title flow: a slot whose main file is gone but whose .bak is valid still
## offers Continue, and the title says the save was recovered from backup.
func test_title_shows_recovered_from_backup_note(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	save.call("write", 0, {"money": 11})
	save.call("write", 0, {"money": 22})
	DirAccess.remove_absolute(_slot_file()) # main vanishes, .bak stays
	t.assert_true(bool(save.call("has_save", 0)), "valid .bak only: Continue is offered")
	t.assert_eq(_title_note(t), "Recovered from backup", "title shows the recovered-from-backup note")
	_cleanup()


## Title flow: a corrupt save with no usable backup starts fresh, and the
## title says so instead of silently dropping the player's progress.
func test_title_shows_could_not_be_read_note(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	_write_raw("<<< truncated garbage, no valid backup anywhere >>>")
	t.assert_true(bool(save.call("has_save", 0)), "present (corrupt) main: Continue is offered")
	t.assert_eq(_title_note(t), "Saved game could not be read \u2014 starting fresh",
			"title shows the could-not-be-read note")
	_cleanup()


## Title flow: the SaveNote rect must never intersect ANY visible button — the
## button stack's separation is only 12 px, so a note stacked inside it lands
## on the next button (text-only checks miss that). Also asserts every
## measured rect is real (settled layout, not stale zero rects).
func test_title_save_note_never_overlaps_buttons(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	_write_raw("<<< truncated garbage, no valid backup anywhere >>>")
	var title := _make_title(t)
	if title == null:
		_cleanup()
		return
	_settle_title(title)
	var label := title.find_child("SaveNote", true, false) as Label
	t.assert_true(label != null, "corrupt save: the SaveNote label exists")
	if label != null:
		var lr := label.get_global_rect()
		t.assert_true(lr.size.x > 0.0 and lr.size.y > 0.0, "SaveNote has a real settled rect")
		# The wrapped placeholder copy must actually FIT the fixed rect: no
		# clipped lines and the rect covers the autowrap text minimum.
		t.assert_true(label.get_line_count() <= label.get_visible_line_count(),
				"the wrapped note text fits the label rect (no clipped lines)")
		t.assert_true(lr.size.y >= label.get_minimum_size().y - 0.5,
				"the label rect covers the wrapped text minimum height")
		var btns: Array = title.call("_visible_buttons")
		t.assert_true(btns.size() >= 2, "title shows at least two buttons to overlap against")
		for raw in btns:
			var b := raw as Button
			var br := b.get_global_rect()
			t.assert_true(br.size.x > 0.0 and br.size.y > 0.0, "button %s has a settled rect" % b.name)
			t.assert_true(not lr.intersects(br),
					"SaveNote rect must not intersect the %s button" % b.name)
	_root().remove_child(title)
	title.free()
	_cleanup()


## Title flow: a NORMAL save (valid main, no recovery) shows no note at all —
## the note is only for recovery/fresh-start paths.
func test_title_normal_save_shows_no_note(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	save.call("write", 0, {"money": 11})
	var title := _make_title(t)
	if title == null:
		_cleanup()
		return
	t.assert_true(title.find_child("SaveNote", true, false) == null,
			"normal save: no SaveNote label")
	var cont := title.get_node_or_null("Buttons/ContinueButton") as Button
	t.assert_true(cont != null and cont.visible, "normal save: Continue is offered")
	_root().remove_child(title)
	title.free()
	_cleanup()


## Title flow: a FRESH game (no save file at all) shows no note and hides
## Continue.
func test_title_fresh_game_shows_no_note(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	var title := _make_title(t)
	if title == null:
		_cleanup()
		return
	t.assert_true(title.find_child("SaveNote", true, false) == null,
			"fresh game: no SaveNote label")
	var cont := title.get_node_or_null("Buttons/ContinueButton") as Button
	t.assert_true(cont != null and not cont.visible, "fresh game: Continue is hidden")
	_root().remove_child(title)
	title.free()
	_cleanup()


## Title flow: re-calling _show_save_note() with a changed note UPDATES the
## existing SaveNote label in place (never stacks a second one) and removes it
## when the note becomes empty — the path a re-read of the slot takes.
func test_title_show_save_note_updates_existing_label(t) -> void:
	var save := _save()
	if save == null:
		t.assert_true(false, "Save autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	_write_raw("<<< truncated garbage, no valid backup anywhere >>>")
	var title := _make_title(t)
	if title == null:
		_cleanup()
		return
	var label := title.find_child("SaveNote", true, false) as Label
	t.assert_true(label != null, "corrupt save: the SaveNote label exists")
	if label == null:
		_root().remove_child(title)
		title.free()
		_cleanup()
		return
	t.assert_eq(str(label.text), "Saved game could not be read \u2014 starting fresh",
			"setup: the could-not-be-read note is up")
	# A re-read that recovers from a backup changes the note: the existing
	# label is updated, not duplicated.
	save.set("last_load_note", "recovered from backup")
	title.call("_show_save_note")
	var labels := title.find_children("SaveNote", "Label", true, false)
	t.assert_eq(labels.size(), 1, "the note label is updated in place, never stacked")
	if labels.size() == 1:
		t.assert_eq(str((labels[0] as Label).text), "Recovered from backup",
				"the existing label text updates to the new note")
	# An empty note removes the label (queued: still in the tree this frame).
	save.set("last_load_note", "")
	title.call("_show_save_note")
	var stale := title.find_child("SaveNote", true, false) as Label
	t.assert_true(title.get("_save_note_label") == null,
			"an empty note clears the title's note reference")
	t.assert_true(stale != null and stale.is_queued_for_deletion(),
			"an empty note removes the SaveNote label")
	_root().remove_child(title)
	title.free()
	_cleanup()


## Regression for the old cleanup bug: a sentinel file sitting in the real
## user:// slot when the test runs must survive the whole switch -> wipe ->
## cleanup cycle (backed up before the first wipe, restored in _cleanup).
## The machine's own state is stashed first and put back at the end, so this
## test never touches a real save either.
func test_real_save_sentinel_survives_cleanup(t) -> void:
	_backup_real_saves()
	var stash := _save_backups.duplicate()
	var sentinel := "{\"sentinel\": \"a real save must survive the suite\"}"
	_write_raw(sentinel)
	_switch_to_temp_user_dir() # backs the sentinel up before anything is wiped
	_wipe_slot()
	_cleanup() # restores XDG, removes the temp dir, restores the backups
	t.assert_eq(_read_raw(), sentinel, "the sentinel in the real user:// slot survives cleanup")
	_save_backups = stash
	_restore_real_saves() # put the machine's own state back, whatever it was


## Older-version save without the newer 'features' key (fixture): migrates to
## the current version, applies cleanly with an empty feature store, and does
## not crash anywhere in apply_state.
func test_old_save_without_features_fixture_loads(t) -> void:
	var save := _save()
	var game := _autoload("Game")
	if save == null or game == null:
		t.assert_true(false, "Save/Game autoload missing")
		return
	_switch_to_temp_user_dir()
	_wipe_slot()
	_reset_minimal()
	var fixture_text := FileAccess.get_file_as_string("res://tests/fixtures/old_save_no_features.json")
	t.assert_true(fixture_text != "", "old-save fixture is readable")
	_write_raw(fixture_text)
	var loaded: Dictionary = save.call("read", 0)
	t.assert_true(not loaded.is_empty(), "old save without features loads")
	t.assert_eq(int(loaded.get("version", -1)), int(save.CURRENT_VERSION), "old save migrates to the current version")
	t.assert_true(not loaded.has("features"), "migration does not invent a features blob")
	game.call("apply_state", loaded)
	t.assert_eq(int(game.get("money")), 320, "fixture money survives the load")
	t.assert_true(FeatureStore.to_dict().is_empty(), "no features key starts an empty feature store")
	_reset_minimal()
	_cleanup()