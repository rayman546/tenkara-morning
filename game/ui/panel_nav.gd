class_name PanelNav
extends Control
## Reusable controller/keyboard navigation helper (job "panel-nav"): give it
## the list of buttons of a panel and it keeps a highlighted selection on
## them, driven by the built-in ui_up, ui_down, ui_accept and ui_cancel
## actions — the engine defaults already carry the joypad d-pad and stick, and
## _init() adds the joypad A/B buttons to ui_accept/ui_cancel at runtime
## (idempotent; this build maps those actions to keys only). No custom input
## actions are added. Disabled rows are skipped when
## moving, and the selection survives the list being rebuilt (the same
## button object wins when it is in the new list, otherwise the kept index
## is reused). Highlight is the panel idiom: the selected row is brightened,
## the others dimmed (modulate only, no theme or focus state changes).
##
## Input rides _unhandled_input like every other custom panel in this game,
## and the helper only acts while it is visible in the tree (a hidden
## dialog's nav stays silent). ui_up / ui_down move the selection and are
## consumed; ui_accept emits accepted(index) and ui_cancel emits
## cancelled() without consuming them, so the owner keeps its own resolve
## semantics (confirm_dialog resolves on the same keys itself).

## Emitted on ui_accept with the selected row's index (-1 when nothing is
## selectable).
signal accepted(index: int)
## Emitted on ui_cancel.
signal cancelled()

## The selected-row highlight / dim colours (the confirm dialog's idiom).
const _BRIGHT := Color(1.25, 1.25, 1.05)
const _DIM := Color(0.78, 0.78, 0.78)

func _init() -> void:
	_ensure_joypad_accept_cancel()


## Controller accept/cancel bindings: this Godot build's engine defaults map
## ui_accept/ui_cancel to keyboard keys only (measured via
## InputMap.action_get_events), so the joypad A/B buttons ride the actions
## through a runtime mapping added here — idempotent (action_has_event first),
## so every PanelNav (and therefore every panel that owns one) gets it without
## editing project.godot.
static func _ensure_joypad_accept_cancel() -> void:
	var a := InputEventJoypadButton.new()
	a.button_index = JOY_BUTTON_A
	a.pressed = true
	if not InputMap.action_has_event("ui_accept", a):
		InputMap.action_add_event("ui_accept", a)
	var b := InputEventJoypadButton.new()
	b.button_index = JOY_BUTTON_B
	b.pressed = true
	if not InputMap.action_has_event("ui_cancel", b):
		InputMap.action_add_event("ui_cancel", b)


## The bound rows, in list order.
var _rows: Array[Button] = []
## The selected row's index (-1 when nothing is selectable).
var _index := -1
## The last selectable index kept across rebuilds.
var _keep := -1


## (Re)bind the button list. The selection survives: the previously selected
## button wins when it is in the new list, otherwise the kept index is
## reused, otherwise the first selectable row is selected. Every row is
## re-highlighted (selected bright, the rest dim).
func bind(buttons: Array) -> void:
	var prev := selected()
	_rows.clear()
	for b in buttons:
		var btn := b as Button
		if btn != null:
			_rows.append(btn)
	_index = -1
	if prev != null and _rows.has(prev):
		select(_rows.find(prev))
	else:
		select(_keep if _keep >= 0 else 0)
	_refresh()


## Drop every row and the selection (no highlight left).
func clear() -> void:
	_rows.clear()
	_index = -1
	_keep = -1
	_refresh()


## Select row i (out-of-range indices wrap; a disabled row is skipped over).
## select() with nothing selectable leaves no selection.
func select(index: int) -> void:
	if _rows.is_empty():
		_index = -1
		return
	var n := _rows.size()
	var i := wrapi(index, 0, n)
	if not _rows[i].disabled:
		_set_index(i)
		return
	# A disabled row was asked for: step forward to the next selectable one.
	for step in range(n):
		var j := wrapi(i + 1 + step, 0, n)
		if not _rows[j].disabled:
			_set_index(j)
			return
	_index = -1


## Move the selection one row up, wrapping and skipping disabled rows.
func move_up() -> void:
	_step(-1)


## Move the selection one row down, wrapping and skipping disabled rows.
func move_down() -> void:
	_step(1)


## The selected button, or null when nothing is selectable.
func selected() -> Button:
	if _index < 0 or _index >= _rows.size():
		return null
	return _rows[_index]


## The selected row's index, or -1 when nothing is selectable.
func selected_index() -> int:
	return _index


func _step(dir: int) -> void:
	if _rows.is_empty():
		return
	if _index < 0:
		select(0)
		return
	var n := _rows.size()
	for step in range(n):
		var j := wrapi(_index + dir + step * dir, 0, n)
		if not _rows[j].disabled:
			_set_index(j)
			return


func _set_index(i: int) -> void:
	_index = i
	_keep = i
	_refresh()


func _refresh() -> void:
	for i in range(_rows.size()):
		_rows[i].modulate = _BRIGHT if i == _index else _DIM


func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or _rows.is_empty():
		return
	if event.is_action_pressed("ui_down"):
		move_down()
		_consume()
	elif event.is_action_pressed("ui_up"):
		move_up()
		_consume()
	elif event.is_action_pressed("ui_accept"):
		accepted.emit(_index)
	elif event.is_action_pressed("ui_cancel"):
		cancelled.emit()


func _consume() -> void:
	var vp := get_viewport()
	if vp != null:
		vp.set_input_as_handled()