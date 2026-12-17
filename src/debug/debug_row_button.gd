class_name DebugRowButton
extends DebugRow
## Story 070: a button row on the debug panel. Calls its action when pressed. While its enabled check returns a reason,
## the button is greyed out and the reason is its tooltip.

@onready var _button: Button = %Button

var _action: Callable
var _enabled_check: Callable


## Fills the row: [param label] on the button, [param action] called on a press. [param enabled_check] is optional:
## it returns "" while the button may act, else the reason it cannot.
func setup(label: String, action: Callable, enabled_check: Callable) -> void:
	_label_text = label
	_action = action
	_enabled_check = enabled_check
	_button.text = label
	_button.pressed.connect(press)
	refresh()


## Presses the button from a script, as a click does: calls the action unless the button is greyed out.
func press() -> void:
	refresh()
	if _button.disabled:
		return
	_action.call()
	refresh()


## True while the button is greyed out.
func is_disabled() -> bool:
	return _button.disabled


## Why the button is greyed out (its tooltip); "" while it may act.
func get_disabled_reason() -> String:
	return _button.tooltip_text


## Asks the enabled check again and greys the button out (with the reason as tooltip) or not.
func refresh() -> void:
	var reason: String = ""
	if _enabled_check.is_valid():
		reason = str(_enabled_check.call())
	_button.disabled = reason != ""
	_button.tooltip_text = reason
