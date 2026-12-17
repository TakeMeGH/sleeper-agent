class_name DebugRowToggle
extends DebugRow
## Story 070: an on/off row on the debug panel. A click calls the setter; the toggle always shows what the getter reads,
## so it follows a change made elsewhere (a key, another system) at the next poll.

@onready var _toggle: CheckButton = %Toggle

var _getter: Callable
var _setter: Callable


## Fills the row: [param label] on the toggle, [param getter] returns whether it is on, [param setter] takes the new
## state (a bool).
func setup(label: String, getter: Callable, setter: Callable) -> void:
	_label_text = label
	_getter = getter
	_setter = setter
	_toggle.text = label
	_toggle.toggled.connect(set_value)
	refresh()


## Sets the state from a script, as a click does: calls the setter, then shows what the getter reads back.
func set_value(on: bool) -> void:
	_setter.call(on)
	refresh()


## What the toggle shows (the getter's value at the last refresh).
func get_value() -> bool:
	return _toggle.button_pressed


## Shows what the getter reads now.
func refresh() -> void:
	_toggle.set_pressed_no_signal(bool(_getter.call()))
