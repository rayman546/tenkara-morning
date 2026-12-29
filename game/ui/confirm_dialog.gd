extends PanelContainer
## Small reusable confirm dialog (job "confirm-buy"): one line of text, Buy /
## Cancel, nothing is charged until Buy is confirmed. Built for the shop
## panel's purchase rows ("Buy <name> for <price> coins?") but anything can
## ask() it with its own text and confirm callback.
##
## Contract: ask(message, on_confirm) opens the dialog; the Buy button,
## Cancel button, Esc (ui_cancel) and ui_accept on the selected button all
## resolve it exactly once. Buttons are FOCUS_NONE — the keyboard rides
## _unhandled_input like every other custom panel in this game: ui_accept
## confirms the selected button (Buy by default), move_up/move_down toggle
## the selection, ui_cancel always cancels. The dialog is a centred,
## anchored box that fits an 800x600 window.

## Emitted after a confirm (the ask() callback runs alongside).
signal confirmed
## Emitted after a cancel (button, Esc or ui_accept on Cancel).
signal cancelled

## The confirm callback handed to ask(); Callable() once resolved.
var _on_confirm := Callable()
## Which button the keyboard selection sits on (Buy by default).
var _sel_buy := true

@onready var _msg_label: Label = $VBox/MessageLabel
@onready var _buy_btn: Button = $VBox/Buttons/BuyButton
@onready var _cancel_btn: Button = $VBox/Buttons/CancelButton


## True while the dialog waits for an answer.
func is_open() -> bool:
	return visible


## Open the dialog: one message line, and the callback that runs only when
## the choice is confirmed (Cancel/Esc never call it).
func ask(message: String, on_confirm: Callable = Callable()) -> void:
	if _msg_label != null:
		_msg_label.text = message
	_on_confirm = on_confirm
	_sel_buy = true
	_update_selection()
	visible = true


## Close without confirming (the shop's close() path and Esc both land here).
func cancel() -> void:
	_finish(false)


## Resolve the dialog once: hide, drop the callback, emit + run it on confirm.
func _finish(checked_buy: bool) -> void:
	visible = false
	var cb := _on_confirm
	_on_confirm = Callable()
	if checked_buy:
		confirmed.emit()
		if cb.is_valid():
			cb.call()
	else:
		cancelled.emit()


## Brighten the selected button, dim the other (the panel's own highlight
## idiom, modulate-only so no theme or focus state changes).
func _update_selection() -> void:
	if _buy_btn != null:
		_buy_btn.modulate = Color(1.25, 1.25, 1.05) if _sel_buy else Color(0.78, 0.78, 0.78)
	if _cancel_btn != null:
		_cancel_btn.modulate = Color(1.25, 1.25, 1.05) if not _sel_buy else Color(0.78, 0.78, 0.78)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("move_up") or event.is_action_pressed("move_down"):
		_sel_buy = not _sel_buy
		_update_selection()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_finish(_sel_buy)
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_finish(false)
		get_viewport().set_input_as_handled()


func _ready() -> void:
	if _buy_btn != null:
		_buy_btn.pressed.connect(func() -> void: _finish(true))
	if _cancel_btn != null:
		_cancel_btn.pressed.connect(func() -> void: _finish(false))
	visible = false
	_update_selection()