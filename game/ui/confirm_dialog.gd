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
## confirms the selected button (Buy by default), ui_up/ui_down (and the
## move_up/move_down aliases) move the selection, ui_cancel always cancels.
## The selection itself lives in the PanelNav child (game/ui/panel_nav.gd),
## so the dialog also answers the joypad d-pad/stick through the built-in
## ui_* actions. The dialog is a centred, anchored box that fits an
## 800x600 window.

## Emitted after a confirm (the ask() callback runs alongside).
signal confirmed
## Emitted after a cancel (button, Esc or ui_accept on Cancel).
signal cancelled

## The confirm callback handed to ask(); Callable() once resolved.
var _on_confirm := Callable()

@onready var _msg_label: Label = $VBox/MessageLabel
@onready var _buy_btn: Button = $VBox/Buttons/BuyButton
@onready var _cancel_btn: Button = $VBox/Buttons/CancelButton
## The selection helper (game/ui/panel_nav.gd): owns Buy/Cancel highlight,
## keyboard + joypad movement. Missing only if the scene was edited away.
@onready var _nav: PanelNav = get_node_or_null("PanelNav") as PanelNav


## True while the dialog waits for an answer.
func is_open() -> bool:
	return visible


## Open the dialog: one message line, and the callback that runs only when
## the choice is confirmed (Cancel/Esc never call it).
func ask(message: String, on_confirm: Callable = Callable()) -> void:
	if _msg_label != null:
		_msg_label.text = message
	_on_confirm = on_confirm
	if _nav != null:
		_nav.select(0)  # Buy is the default selection
	visible = true


## Close without confirming (the shop's close() path and Esc both land here).
func cancel() -> void:
	_finish(false)


## Resolve the dialog once: hide, drop the callback, emit + run it on confirm.
## Guarded so a double key event (dialog handler + PanelNav) resolves once.
func _finish(checked_buy: bool) -> void:
	if not visible:
		return
	visible = false
	var cb := _on_confirm
	_on_confirm = Callable()
	if checked_buy:
		confirmed.emit()
		if cb.is_valid():
			cb.call()
	else:
		cancelled.emit()


## True when the PanelNav selection sits on Buy (no nav: Buy is the default).
func _selected_is_buy() -> bool:
	if _nav == null:
		return true
	return _nav.selected() == _buy_btn


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("move_up"):
		if _nav != null:
			_nav.move_up()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("move_down"):
		if _nav != null:
			_nav.move_down()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept"):
		_finish(_selected_is_buy())
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		_finish(false)
		get_viewport().set_input_as_handled()


func _ready() -> void:
	if _buy_btn != null:
		_buy_btn.pressed.connect(func() -> void: _finish(true))
	if _cancel_btn != null:
		_cancel_btn.pressed.connect(func() -> void: _finish(false))
	if _nav != null and _buy_btn != null and _cancel_btn != null:
		_nav.bind([_buy_btn, _cancel_btn])
	visible = false