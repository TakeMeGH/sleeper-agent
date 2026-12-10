class_name PointsCounter
extends Node
## Animates the points balance on the status bar (story 024). The layout is in hud.tscn (a glyph row for the
## number, a label for the "-N" of a spend, a label for the heart bonus multiplier); the Hud hands the controls over;
## this node rolls the number to a new balance, punches it (scale) and flashes it (white on a gain, red on a
## spend), shows "-N" beside it on a spend, and shows the current heart bonus multiplier pulsing on the
## heartbeat. Display only: it reads a PointsWallet and changes nothing. Everything runs on real time
## (RealClock), so hitstop and slow motion do not stall it.

var _feel: PointsFeelData
var _number: GlyphRow
var _delta_label: Label
var _multiplier_label: Label
var _clock: RealClock = RealClock.new()
var _cap: int = 999999
var _target: int = 0
var _shown: float = 0.0
var _roll_from: float = 0.0
var _roll_elapsed: float = 0.0
var _rolling: bool = false
var _punch_left: float = 0.0
var _flash_left: float = 0.0
var _flash_color: Color = Color.WHITE
var _delta_left: float = 0.0
var _band: PointsData.Band = PointsData.Band.CALM
var _bonus_multiplier: float = 1.0
var _beat_phase: float = 0.0
var _last_tint: Color = Color(-1.0, 0.0, 0.0)


## Hands over the feel numbers and the controls the Hud built.
func setup(feel: PointsFeelData, number_row: GlyphRow, delta_label: Label, multiplier_label: Label) -> void:
	_feel = feel
	_number = number_row
	_delta_label = delta_label
	_multiplier_label = multiplier_label
	_cap = int(pow(10.0, float(number_row.get_cell_count()))) - 1
	_delta_label.modulate.a = 0.0
	_multiplier_label.visible = false
	_apply_tint(_feel.rest_color)


## Shows this wallet's balance now (no roll) and follows its changes.
func bind(wallet: PointsWallet) -> void:
	set_balance(wallet.get_balance())
	wallet.points_changed.connect(_on_points_changed)


## Shows a balance at once, without a roll or a punch.
func set_balance(value: int) -> void:
	_target = value
	_shown = float(value)
	_rolling = false
	_show_number()


## The heart bonus band and multiplier now; ×1 (calm) hides the indicator.
func set_bonus(band: PointsData.Band, multiplier: float) -> void:
	if band == _band and is_equal_approx(multiplier, _bonus_multiplier):
		return
	_band = band
	_bonus_multiplier = multiplier
	_multiplier_label.text = _feel.tag_format.replace("{multiplier}", PointsData.format_multiplier(multiplier))
	_multiplier_label.add_theme_color_override("font_color", _feel.color_for_band(band))
	_multiplier_label.visible = band != PointsData.Band.CALM


## The heartbeat phase (0-1 of a beat, the HUD pulse trace's phase); the indicator peaks at 0.
func set_beat_phase(phase: float) -> void:
	_beat_phase = phase


## The balance the number shows right now (mid-roll values included).
func get_displayed_value() -> int:
	return clampi(roundi(_shown), 0, _cap)


## True while the number is rolling.
func is_rolling() -> bool:
	return _rolling


## Seconds of punch left (0 when at rest).
func get_punch_left() -> float:
	return _punch_left


## Seconds of flash left (0 when at rest).
func get_flash_left() -> float:
	return _flash_left


## Text of the "-N" label while it shows, or "" when hidden.
func get_delta_text() -> String:
	return _delta_label.text if _delta_label.modulate.a > 0.0 else ""


## True while the heart bonus indicator is on the status bar.
func is_bonus_visible() -> bool:
	return _multiplier_label.visible


func _process(delta: float) -> void:
	step(_clock.step(delta))


## Advances the animation by real seconds (the frame step calls this; probes may too).
func step(real_delta: float) -> void:
	if _feel == null:
		return
	if _rolling:
		_roll_elapsed += real_delta
		var t: float = clampf(_roll_elapsed / maxf(_feel.roll_seconds, 0.001), 0.0, 1.0)
		var eased: float = 1.0 - pow(1.0 - t, 3.0)
		_shown = lerpf(_roll_from, float(_target), eased)
		if t >= 1.0:
			_shown = float(_target)
			_rolling = false
		_show_number()
	_punch_left = maxf(_punch_left - real_delta, 0.0)
	_flash_left = maxf(_flash_left - real_delta, 0.0)
	var scale_now: float = 1.0
	if _punch_left > 0.0:
		var p: float = _punch_left / maxf(_feel.punch_seconds, 0.001)
		scale_now = 1.0 + (_feel.punch_scale - 1.0) * p * p
	_number.pivot_offset = _number.size * 0.5
	_number.scale = Vector2(scale_now, scale_now)
	var tint: Color = _feel.rest_color
	if _flash_left > 0.0:
		tint = _feel.rest_color.lerp(_flash_color, _flash_left / maxf(_feel.flash_seconds, 0.001))
	_apply_tint(tint)
	_update_delta(real_delta)
	_update_bonus()


func _on_points_changed(balance: int, delta: int) -> void:
	_roll_from = _shown
	_target = balance
	_roll_elapsed = 0.0
	_rolling = true
	_punch_left = _feel.punch_seconds
	_flash_left = _feel.flash_seconds
	if delta < 0:
		_flash_color = _feel.spend_flash_color
		_delta_label.text = _feel.spend_format.replace("{amount}", str(-delta))
		_delta_left = _feel.delta_hold_seconds + _feel.delta_fade_seconds
		_delta_label.modulate.a = 1.0
	else:
		_flash_color = _feel.gain_flash_color


func _show_number() -> void:
	_number.set_text(str(get_displayed_value()))


func _apply_tint(tint: Color) -> void:
	if tint != _last_tint:
		_last_tint = tint
		_number.set_tint(tint)


func _update_delta(real_delta: float) -> void:
	if _delta_left <= 0.0:
		return
	_delta_left = maxf(_delta_left - real_delta, 0.0)
	_delta_label.modulate.a = clampf(_delta_left / maxf(_feel.delta_fade_seconds, 0.001), 0.0, 1.0)


func _update_bonus() -> void:
	if not _multiplier_label.visible:
		return
	var pulse: float = pow(1.0 - clampf(_beat_phase, 0.0, 1.0), _feel.beat_curve)
	var scale_now: float = 1.0 + _feel.beat_scale * pulse
	_multiplier_label.pivot_offset = _multiplier_label.size * 0.5
	_multiplier_label.scale = Vector2(scale_now, scale_now)
	_multiplier_label.modulate.a = lerpf(_feel.beat_min_alpha, 1.0, pulse)
