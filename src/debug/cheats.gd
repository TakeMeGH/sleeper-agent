class_name Cheats
extends Node
## Cheats, active in debug builds, and in release exports (the itch.io build) while CheatData.enabled_in_release
## is true. Keys are the number row, which has no browser meaning: 8 (cheat_skip_level) clears the visit and
## travels to the next level, 9 (cheat_add_points) pays CheatData.points_amount into the run's wallet,
## 0 (cheat_freeze_heart) toggles a heart-rate freeze.
## Feedback: a persistent label while frozen and a short fading message per cheat, on its own CanvasLayer.

@export var data: CheatData
## The game root (owns level travel).
@export var rotation: LevelRotation
@export var run_state: RunState
@export var heart: HeartRate

## False turns every cheat off and hides the feedback. Set in _ready: on in debug builds, and in release builds
## while data.enabled_in_release is true.
var enabled: bool = false

var _layer: CanvasLayer
var _message_label: Label
var _frozen_label: Label
var _tween: Tween


func _ready() -> void:
	enabled = OS.is_debug_build() or (data != null and data.enabled_in_release)
	if not enabled:
		return
	_layer = CanvasLayer.new()
	_layer.layer = 30
	add_child(_layer)
	_message_label = _make_label(data.message_font_size, data.message_top_percent, data.text_color)
	_frozen_label = _make_label(data.frozen_font_size, data.frozen_top_percent, data.frozen_color)
	_frozen_label.text = data.frozen_label_text
	_message_label.visible = false
	_frozen_label.visible = false
	_layer.add_child(_message_label)
	_layer.add_child(_frozen_label)


func _unhandled_input(event: InputEvent) -> void:
	if not enabled:
		return
	if event.is_action_pressed(&"cheat_skip_level"):
		skip_level()
	elif event.is_action_pressed(&"cheat_add_points"):
		add_points()
	elif event.is_action_pressed(&"cheat_freeze_heart"):
		toggle_freeze()


## Clears the current visit and travels to the next level. Ignored while traveling or after the run ended.
func skip_level() -> void:
	if not enabled or rotation.is_traveling() or run_state.has_ended():
		return
	rotation.debug_force_visit_cleared()
	rotation.travel_to_next_level()
	_show_message(data.skip_text)


## Adds data.points_amount to the run's wallet (the usual points pop shows).
func add_points() -> void:
	if not enabled:
		return
	var wallet: PointsWallet = run_state.get_wallet()
	if wallet == null:
		return
	wallet.earn(data.points_amount)
	_show_message(data.points_text_format % _group_digits(data.points_amount))


## Toggles the heart-rate freeze and updates the persistent label.
func toggle_freeze() -> void:
	if not enabled:
		return
	heart.set_frozen(not heart.is_frozen())
	_frozen_label.visible = heart.is_frozen()
	_show_message(data.frozen_message_text if heart.is_frozen() else data.unfrozen_message_text)


func _show_message(text: String) -> void:
	if _tween != null:
		_tween.kill()
	_message_label.text = text
	_message_label.modulate.a = 1.0
	_message_label.visible = true
	_tween = create_tween().set_ignore_time_scale(true)
	_tween.tween_interval(data.message_seconds)
	_tween.tween_property(_message_label, "modulate:a", 0.0, data.message_fade_seconds)
	_tween.tween_callback(func() -> void: _message_label.visible = false)


func _make_label(font_size: int, top_percent: float, color: Color) -> Label:
	var label: Label = Label.new()
	label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	label.anchor_top = top_percent / 100.0
	label.anchor_bottom = top_percent / 100.0
	label.offset_top = 0.0
	label.offset_bottom = float(font_size) * 1.4
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override(&"font_size", font_size)
	label.add_theme_color_override(&"font_color", color)
	label.add_theme_color_override(&"font_outline_color", data.outline_color)
	label.add_theme_constant_override(&"outline_size", int(ceil(data.outline_width * 4.0)))
	return label


## 10000 -> "10,000".
func _group_digits(value: int) -> String:
	var digits: String = str(absi(value))
	var out: String = ""
	for i: int in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			out += ","
		out += digits[i]
	return ("-" if value < 0 else "") + out
