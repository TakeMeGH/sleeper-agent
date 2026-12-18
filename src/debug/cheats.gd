class_name Cheats
extends Node
## Cheats, active in debug builds, and in release exports (the itch.io build) while CheatData.enabled_in_release
## is true. Keys are the number row, which has no browser meaning: 8 (cheat_skip_level) clears the visit and
## travels to the next level, 9 (cheat_add_points) pays CheatData.points_amount into the run's wallet,
## 0 (cheat_freeze_heart) toggles a heart-rate freeze.
## Feedback: a persistent label while frozen and a short fading message per cheat, on its own CanvasLayer.
## Story 070: the same three cheats are rows on the debug panel (F1, DebugPanel), registered in _ready through the
## panel's code way, with the live heart rate and zone as a read-out. The buttons call the same methods as the keys.

## The custom feature the shipping export presets (Web, Windows Shipping) set; cheats follow
## CheatData.enabled_in_shipping there.
const SHIPPING_FEATURE: String = "shipping"

@export var data: CheatData
## The game root (owns level travel).
@export var rotation: LevelRotation
@export var run_state: RunState
@export var heart: HeartRate

## False turns every cheat off and hides the feedback. Set in _ready from is_allowed(): on in debug builds, in
## release builds while data.enabled_in_release is true, and in shipping builds only while data.enabled_in_shipping.
var enabled: bool = false

var _layer: CanvasLayer
var _message_label: Label
var _frozen_label: Label
var _tween: Tween


## True where the cheats (and the debug panel with them) exist: debug builds, and release builds while
## [param cheat_data].enabled_in_release is true. Shipping builds (custom feature SHIPPING_FEATURE) only while
## [param cheat_data].enabled_in_shipping is true.
static func is_allowed(cheat_data: CheatData) -> bool:
	return is_allowed_in(cheat_data, OS.is_debug_build(), OS.has_feature(SHIPPING_FEATURE))


## [method is_allowed] with the build's flags passed in, so tests can try every kind of build.
static func is_allowed_in(cheat_data: CheatData, debug_build: bool, shipping: bool) -> bool:
	if cheat_data == null:
		return debug_build and not shipping
	if shipping:
		return cheat_data.enabled_in_shipping
	return debug_build or cheat_data.enabled_in_release


func _ready() -> void:
	enabled = is_allowed(data)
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
	_register_panel_rows()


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


## Story 070: the three cheats and the heart read-out on the debug panel, through its code way (one call each).
func _register_panel_rows() -> void:
	var panel: DebugPanel = DebugPanel.find_for(self)
	if panel == null:
		return
	panel.add_button(data.panel_page, data.skip_row_label, skip_level, self, _skip_blocked_reason)
	panel.add_button(data.panel_page, data.points_row_label, add_points, self)
	panel.add_toggle(data.panel_page, data.freeze_row_label, heart.is_frozen, _set_frozen, self)
	panel.add_readout(data.readout_page, data.readout_label, _heart_readout, self)


## "" while skip level can act; else why not (the panel greys its button out with this as the tooltip).
func _skip_blocked_reason() -> String:
	if rotation.data.endless:
		return data.skip_endless_reason
	if run_state.has_ended():
		return data.skip_ended_reason
	if rotation.is_traveling():
		return data.skip_traveling_reason
	return ""


## The freeze toggle's setter: toggles through toggle_freeze (same message and label as the 0 key) when it differs.
func _set_frozen(frozen: bool) -> void:
	if frozen != heart.is_frozen():
		toggle_freeze()


## The live heart rate and zone, for the panel's read-out.
func _heart_readout() -> String:
	return data.readout_format % [heart.get_rate(), HeartRate.Zone.keys()[heart.get_zone()]]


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
