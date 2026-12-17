class_name DebugRowReadout
extends DebugRow
## Story 070: a read-only row on the debug panel: a label and a live value, read from its getter at every poll.

@onready var _name: Label = %Name
@onready var _value: Label = %Value

var _getter: Callable


## Fills the row: [param label] in front, [param getter] returns the value to show (shown with str()).
func setup(label: String, getter: Callable) -> void:
	_label_text = label
	_getter = getter
	_name.text = label
	refresh()


## The value as shown now.
func get_value_text() -> String:
	return _value.text


## Shows what the getter returns now.
func refresh() -> void:
	_value.text = str(_getter.call())
