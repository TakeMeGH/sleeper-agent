class_name DebugRowNumber
extends DebugRow
## Story 070: a number row on the debug panel: a slider and a number field kept in step, the default with a Reset
## button, and (for a row with an effect) the value in effect when it differs from the base, e.g. after upgrade cards.
## The field is not rewritten while it has focus, so a value being typed is never overwritten by a poll.

## Text of the default line; one %s for the value.
@export var default_format: String = "default: %s"
## Text of the in-effect line; one %s for the value.
@export var in_effect_format: String = "in effect: %s"
## Fewest decimals the in-effect line shows (an upgrade can make a value finer than the row's step).
@export var in_effect_min_decimals: int = 2

@onready var _name: Label = %Name
@onready var _slider: HSlider = %Slider
@onready var _field: SpinBox = %Field
@onready var _default: Label = %Default
@onready var _in_effect: Label = %InEffect
@onready var _reset: Button = %Reset

var _getter: Callable
var _setter: Callable
var _effect: Callable
var _default_value: float = 0.0
var _decimals: int = 0
## True while refresh() moves the slider and the field, so their value_changed does not call the setter back.
var _syncing: bool = false


## Fills the row. [param getter] returns the value (a float), [param setter] takes a new one. The slider and the field
## run from [param min_value] to [param max_value] in steps of [param step]. Reset goes back to [param default_value].
## [param effect] is optional: it takes the value and returns the value in effect (shown when it differs).
func setup(label: String, getter: Callable, setter: Callable, min_value: float, max_value: float, step: float,
		default_value: float, effect: Callable) -> void:
	_label_text = label
	_getter = getter
	_setter = setter
	_effect = effect
	_default_value = default_value
	_decimals = step_decimals(step)
	_name.text = label
	for range_control: Range in [_slider, _field]:
		range_control.min_value = min_value
		range_control.max_value = max_value
		range_control.step = step
	_default.text = default_format % _format(default_value, _decimals)
	_slider.value_changed.connect(_on_edited)
	_field.value_changed.connect(_on_edited)
	_reset.pressed.connect(reset)
	refresh()


## Sets the value from a script, as the slider or the field does: calls the setter, then shows what the getter reads.
func set_value(value: float) -> void:
	_setter.call(value)
	refresh()


## Back to the default (as the Reset button does).
func reset() -> void:
	set_value(_default_value)


## The value as the getter reads it now.
func get_value() -> float:
	return float(_getter.call())


## The value Reset goes back to (shown on the default line).
func get_default_value() -> float:
	return _default_value


## The value in effect (after the upgrade cards for a data entry with an upgrade_stat); the value itself for a row
## with no effect.
func get_in_effect_value() -> float:
	var value: float = get_value()
	return float(_effect.call(value)) if _effect.is_valid() else value


## True while the in-effect line shows (the value in effect differs from the value).
func is_in_effect_shown() -> bool:
	return _in_effect.visible


## Moves the slider and the field to the value the getter reads now and updates the in-effect line.
func refresh() -> void:
	var value: float = get_value()
	_syncing = true
	if not is_equal_approx(_slider.value, value):
		_slider.value = value
	if not _field.get_line_edit().has_focus() and not is_equal_approx(_field.value, value):
		_field.value = value
	_syncing = false
	var in_effect: float = get_in_effect_value()
	_in_effect.visible = not is_equal_approx(in_effect, value)
	_in_effect.text = in_effect_format % _format(in_effect, maxi(_decimals, in_effect_min_decimals))


func _on_edited(value: float) -> void:
	if _syncing:
		return
	set_value(value)


func _format(value: float, decimals: int) -> String:
	return "%.*f" % [decimals, value]
