class_name BuyPrompt
extends Control
## The prompt of the station in reach (story 026): what it sells, the price (red when the player cannot pay), the
## key to hold with a ring that fills while held, and a refusal line. A refused press shakes the panel and flashes
## the price. Display only; runs on real time. AREA: full rect over the 3D view (a child of the Hud layer).

@export var data: BuyPromptData
@export var interactor: Interactor

var _font: FontVariation
var _clock: RealClock = RealClock.new()
var _shake_left: float = 0.0
var _target: BuyStation
var _key: String = "?"


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if data == null or interactor == null:
		push_error("BuyPrompt needs data and an interactor.")
		set_process(false)
		return
	_font = FontVariation.new()
	_font.base_font = data.font if data.font != null else ThemeDB.fallback_font
	_font.variation_embolden = data.font_embolden
	interactor.refused.connect(_on_refused)
	_key = _key_text(interactor.action)


func _process(delta: float) -> void:
	_shake_left = maxf(0.0, _shake_left - _clock.step(delta))
	_target = interactor.get_target()
	queue_redraw()


## Seconds of refusal shake left (probes).
func get_shake_left() -> float:
	return _shake_left


## True while the prompt is drawn.
func is_showing() -> bool:
	return _target != null


func _on_refused(_station: BuyStation, _reason: BuyStation.Refusal) -> void:
	_shake_left = data.shake_seconds


func _draw() -> void:
	if _target == null:
		return
	var s: float = size.y / maxf(data.reference_height, 1.0)
	var refusal: BuyStation.Refusal = interactor.get_refusal()
	var shake: float = 0.0
	var flash: float = 0.0
	if _shake_left > 0.0:
		flash = _shake_left / maxf(data.shake_seconds, 0.001)
		shake = sin((data.shake_seconds - _shake_left) * data.shake_hz * TAU) * data.shake_amplitude * flash * s
	var psize: Vector2 = data.panel_size * s
	var centre: Vector2 = size * 0.5 + data.offset * s + Vector2(shake, 0.0)
	var rect: Rect2 = Rect2(centre - psize * 0.5, psize)
	draw_rect(rect, data.panel_color)
	draw_rect(rect, data.border_color, false, data.border_width * s)
	var pad: float = data.padding * s
	# Hold ring with the key inside, on the left.
	var ring_c: Vector2 = Vector2(rect.position.x + pad + data.ring_radius * s, centre.y)
	var ring_w: float = data.ring_width * s
	draw_arc(ring_c, data.ring_radius * s, 0.0, TAU, 48, data.ring_back_color, ring_w, true)
	var progress: float = interactor.get_hold_progress()
	if progress > 0.0:
		draw_arc(ring_c, data.ring_radius * s, -PI * 0.5, -PI * 0.5 + TAU * progress, 48, data.ring_color, ring_w, true)
	var key: String = _key
	var ksize: int = roundi(data.key_size * s)
	var kw: float = _font.get_string_size(key, HORIZONTAL_ALIGNMENT_CENTER, -1, ksize).x
	draw_string(_font, ring_c + Vector2(-kw * 0.5, ksize * 0.35), key, HORIZONTAL_ALIGNMENT_LEFT, -1, ksize, data.name_color)
	# Texts to the right of the ring.
	var left: float = ring_c.x + (data.ring_radius + 18.0) * s
	var nsize: int = roundi(data.name_size * s)
	var dsize: int = roundi(data.detail_size * s)
	var psz: int = roundi(data.price_size * s)
	var y: float = rect.position.y + pad + nsize
	draw_string(_font, Vector2(left, y), _target.get_prompt_text(), HORIZONTAL_ALIGNMENT_LEFT, -1, nsize, data.name_color)
	if _target.shows_price():
		var price_text: String = data.price_format.replace("{price}", str(_target.get_price()))
		var pcolor: Color = data.price_poor_color if refusal == BuyStation.Refusal.CANNOT_AFFORD else data.price_color
		pcolor = pcolor.lerp(data.flash_color, flash)
		var pw: float = _font.get_string_size(price_text, HORIZONTAL_ALIGNMENT_LEFT, -1, psz).x
		draw_string(_font, Vector2(rect.end.x - pad - pw, y), price_text, HORIZONTAL_ALIGNMENT_LEFT, -1, psz, pcolor)
	y += dsize + 12.0 * s
	var detail: String = _target.get_description()
	var dcolor: Color = data.detail_color
	if refusal != BuyStation.Refusal.NONE:
		detail = _target.get_refusal_text(refusal)
		dcolor = data.refusal_color
	draw_string(_font, Vector2(left, y), detail, HORIZONTAL_ALIGNMENT_LEFT, -1, dsize, dcolor)


func _key_text(action_name: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action_name):
		if event is InputEventKey:
			var key_event: InputEventKey = event as InputEventKey
			var code: Key = key_event.physical_keycode if key_event.physical_keycode != KEY_NONE else key_event.keycode
			return OS.get_keycode_string(code)
	return "?"
