class_name TeammateItem
extends Control
## One teammate in the status bar's teammate row (story 054, online only): a swatch and the name in their slot colour,
## then either their heart rate (glyphs and heart icon tinted by its zone, the icon pulsing while they are in danger) or a
## state line (DOWN with the bleed-out timer, OUT, or "-" before their first state arrived).
## Display only: TeammatePanel spawns one per teammate and calls the show_ methods with values it read through getters;
## this node reads no game state. The layout is in teammate_item.tscn, the pulse is its %Pulse AnimationPlayer, and
## the texts and colours are in TeammatePanelData.

## The looping animation of %Pulse played while the teammate is in danger.
const ANIM_DANGER: StringName = &"danger"
## The animation of %Pulse that puts every pulsed property back.
const ANIM_RESET: StringName = &"RESET"

## Colours and texts. TeammatePanel sets its own before adding the item; the scene's is for the editor.
@export var data: TeammatePanelData

var _peer_id: int = 0
## The state part of get_lines: "<rate> <unit>" or the state line's text.
var _shown: String = ""

@onready var _swatch: ColorRect = %Swatch
@onready var _name_label: Label = %NameLabel
@onready var _heart_box: Control = %HeartBox
@onready var _rate_row: GlyphRow = %RateRow
@onready var _heart_icon: TextureRect = %HeartIcon
@onready var _unit_label: Label = %UnitLabel
@onready var _state_label: Label = %StateLabel
@onready var _pulse: AnimationPlayer = %Pulse


func _ready() -> void:
	if data == null:
		push_error("TeammateItem needs data assigned.")


## Who this item shows: [param peer_id], their [param display_name], and their slot [param color] (swatch and name).
## Call after the item is in the tree.
func setup(peer_id: int, display_name: String, color: Color) -> void:
	_peer_id = peer_id
	_swatch.color = color
	_name_label.text = display_name
	_name_label.add_theme_color_override(&"font_color", color)


## Shows the heart rate: [param rate] in bpm (rounded, 0-999), it and the heart icon tinted [param zone_color].
## [param danger] plays the pulse; [param stale] dims the rate (their newest state is old).
func show_heart(rate: float, zone_color: Color, danger: bool, stale: bool) -> void:
	var text: String = str(clampi(roundi(rate), 0, 999))
	_rate_row.set_text(text)
	if _rate_row.tint != zone_color:
		_rate_row.set_tint(zone_color)
	# The white heart takes the number's colour (story 072); the stale dim rides on _heart_box.modulate.
	_heart_icon.self_modulate = zone_color
	_heart_box.modulate = data.stale_modulate if stale and data != null else Color.WHITE
	_heart_box.visible = true
	_state_label.visible = false
	_set_pulse(danger)
	_shown = "%s %s" % [text, _unit_label.text]


## Shows TeammatePanelData.no_state_text: no state of theirs has arrived yet.
func show_no_state() -> void:
	if data == null:
		return
	_show_line(data.no_state_text, data.no_state_color, Color.WHITE)


## Shows [param text] (their DOWN line with the bleed-out timer); [param paused] dims it (a revive is held on them,
## the timer is paused).
func show_down(text: String, paused: bool) -> void:
	if data == null:
		return
	_show_line(text, data.down_color, data.paused_modulate if paused else Color.WHITE)


## Shows [param text] (they bled out and wait for the next wave).
func show_out(text: String) -> void:
	if data == null:
		return
	_show_line(text, data.out_color, Color.WHITE)


## The peer id this item shows (0 before setup).
func get_peer_id() -> int:
	return _peer_id


## True while the danger pulse plays.
func is_pulsing() -> bool:
	return _pulse.is_playing() and _pulse.current_animation == ANIM_DANGER


## What the item shows, for probes: [name, state] where state is "<rate> <unit>" or the state line.
func get_lines() -> Array[String]:
	var lines: Array[String] = [_name_label.text, _shown]
	return lines


func _show_line(text: String, color: Color, look: Color) -> void:
	_set_pulse(false)
	_heart_box.visible = false
	_state_label.text = text
	_state_label.add_theme_color_override(&"font_color", color)
	_state_label.modulate = look
	_state_label.visible = true
	_shown = text


## Starts the looping danger pulse, or puts the pulsed properties back (RESET applied at once).
func _set_pulse(on: bool) -> void:
	if on:
		if _pulse.current_animation != ANIM_DANGER:
			_pulse.play(ANIM_DANGER)
	elif _pulse.current_animation == ANIM_DANGER:
		_pulse.play(ANIM_RESET)
		_pulse.seek(0.0, true)
