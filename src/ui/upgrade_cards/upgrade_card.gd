class_name UpgradeCard
extends Control
## One upgrade card of the offer (story 038): icon, title at the level after the pick, one line, level pips and the
## key that picks it. The root is the click target and takes the container's layout; every visual sits under
## `visual`, which stays free of the container so stage 3b can tween its position, scale, rotation and modulate.
## Display only: it reports clicks and hover, the offer decides what they do.

## Emitted when the card is clicked with the left mouse button.
signal picked(card: UpgradeCard)
## Emitted when the mouse enters (true) or leaves (false) the card.
signal hover_changed(card: UpgradeCard, hovering: bool)

## Item scene of one level pip (a ColorRect), instanced into the pip row.
@export var pip_scene: PackedScene

## The upgrade this card shows (null before setup).
var card_data: UpgradeCardData
## Level the upgrade reaches when this card is picked.
var level_after_pick: int = 0
## True while the mouse is over the card.
var hovered: bool = false
## When true a hover lifts and lights the card (the offer turns it on once the cards accept a pick).
var hover_enabled: bool = false

var _offer_data: UpgradeOfferData
var _hover_tween: Tween

@onready var visual: Control = %Visual
@onready var frame: Control = %Frame
@onready var icon: TextureRect = %Icon
@onready var title: Label = %Title
@onready var description: Label = %Description
@onready var key_hint: Label = %KeyHint
@onready var _pips: HBoxContainer = %Pips


func _ready() -> void:
	mouse_entered.connect(_on_mouse_entered)
	mouse_exited.connect(_on_mouse_exited)


## Fills the card. Call after add_child. level is the level after the pick; key_text is the key shown at the bottom.
func setup(card: UpgradeCardData, level: int, key_text: String, offer_data: UpgradeOfferData) -> void:
	card_data = card
	_offer_data = offer_data
	level_after_pick = level
	icon.texture = card.icon
	title.text = card.get_title(level)
	description.text = card.describe(level)
	key_hint.text = key_text
	for child: Node in _pips.get_children():
		_pips.remove_child(child)
		child.queue_free()
	for i: int in card.max_level:
		var pip: Control = pip_scene.instantiate() as Control
		_pips.add_child(pip)
		var fill: ColorRect = pip.get_node("%Fill") as ColorRect
		var pip_level: int = i + 1
		if pip_level < level:
			fill.color = offer_data.pip_owned_color
		elif pip_level == level:
			fill.color = offer_data.pip_new_color
		else:
			fill.color = offer_data.pip_empty_color


## Shows or hides the card's visuals while its slot in the row stays, so the row does not shift as cards deal in.
func set_dealt(dealt: bool) -> void:
	visual.visible = dealt


## Deals the card in: it starts below its place, smaller and transparent, and settles with an ease out.
func play_deal() -> void:
	visual.pivot_offset = visual.size * 0.5
	visual.visible = true
	visual.position = Vector2(0.0, _offer_data.deal_from_below_pixels)
	visual.scale = Vector2.ONE * _offer_data.deal_start_scale
	visual.modulate = Color(1.0, 1.0, 1.0, 0.0)
	var tween: Tween = _new_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual, "position", Vector2.ZERO, _offer_data.deal_seconds)
	tween.tween_property(visual, "scale", Vector2.ONE, _offer_data.deal_seconds)
	tween.tween_property(visual, "modulate", Color.WHITE, _offer_data.deal_seconds)


## Turns hover lift on or off. Turning it on while the mouse is already over the card lifts it at once.
func set_hover_enabled(enabled: bool) -> void:
	hover_enabled = enabled
	if enabled and hovered:
		_animate_hover(true)
	elif not enabled:
		_kill_hover()


## The pick: the card pulses up and back and flashes.
func play_picked() -> void:
	hover_enabled = false
	_kill_hover()
	visual.pivot_offset = visual.size * 0.5
	var half: float = _offer_data.pick_pulse_seconds * 0.5
	var tween: Tween = _new_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(visual, "scale", Vector2.ONE * _offer_data.pick_pulse_scale, half)
	tween.parallel().tween_property(visual, "modulate", _offer_data.pick_flash_color, half)
	tween.parallel().tween_property(visual, "position", Vector2.ZERO, half)
	tween.tween_property(visual, "scale", Vector2.ONE, half).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(visual, "modulate", Color.WHITE, half).set_trans(Tween.TRANS_QUAD)


## Another card was picked: this one tilts, falls away and fades. direction is -1 for a card left of the pick, 1 right.
func play_dismissed(direction: float) -> void:
	hover_enabled = false
	_kill_hover()
	visual.pivot_offset = visual.size * 0.5
	var tween: Tween = _new_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tween.tween_property(visual, "position", Vector2(0.0, _offer_data.dismiss_fall_pixels), _offer_data.dismiss_seconds)
	tween.tween_property(visual, "rotation", deg_to_rad(_offer_data.dismiss_tilt_degrees) * direction, _offer_data.dismiss_seconds)
	tween.tween_property(visual, "modulate", Color(1.0, 1.0, 1.0, 0.0), _offer_data.dismiss_seconds)


## A tween that runs while the tree is paused and ignores Engine.time_scale.
func _new_tween() -> Tween:
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_ignore_time_scale(true)
	return tween


func _kill_hover() -> void:
	if _hover_tween != null and _hover_tween.is_valid():
		_hover_tween.kill()


func _animate_hover(on: bool) -> void:
	_kill_hover()
	visual.pivot_offset = visual.size * 0.5
	_hover_tween = _new_tween().set_parallel(true).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var lift: Vector2 = Vector2(0.0, -_offer_data.hover_lift_pixels) if on else Vector2.ZERO
	var zoom: Vector2 = Vector2.ONE * (_offer_data.hover_scale if on else 1.0)
	var tint: Color = _offer_data.hover_modulate if on else Color.WHITE
	_hover_tween.tween_property(visual, "position", lift, _offer_data.hover_seconds)
	_hover_tween.tween_property(visual, "scale", zoom, _offer_data.hover_seconds)
	_hover_tween.tween_property(visual, "modulate", tint, _offer_data.hover_seconds)


func _gui_input(event: InputEvent) -> void:
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and button.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		picked.emit(self)


func _on_mouse_entered() -> void:
	hovered = true
	if hover_enabled:
		_animate_hover(true)
	hover_changed.emit(self, true)


func _on_mouse_exited() -> void:
	hovered = false
	if hover_enabled:
		_animate_hover(false)
	hover_changed.emit(self, false)
