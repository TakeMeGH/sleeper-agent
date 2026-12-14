class_name PointsPop
extends Control
## The "+N" pops by the crosshair (story 024). Each payout pops a number to one side of the aim point that rises
## and fades; payouts close together merge into one running pop instead of a stream. Kill pops are bigger than
## hit pops; the colour follows the heart bonus band (white x1, amber x1.5, red x2) with a "x1.5" / "x2" tag.
## The labels are built once in a pool; nothing is created per hit. Runs on real time (RealClock). Display only.
## AREA: full rect above the status bar (like ScreenBlood), so its centre is the crosshair.

## Angle between successive pop positions on the scatter ellipse (the golden angle, 137.5 degrees: it never
## repeats a direction, so pops do not stack).
const GOLDEN_ANGLE: float = 2.39996323

@export var feel: PointsFeelData
@export var earner: PointsEarner
## Gives the bar height ratio so the area ends where the status bar starts.
@export var hud: Hud

var _slots: Array[PopSlot] = []
var _newest: PopSlot
var _scatter_angle: float = 0.0
var _font: FontVariation
var _clock: RealClock = RealClock.new()


## One pooled pop: a root at the pop's left-centre, an amount label and a tag label.
class PopSlot extends RefCounted:
	var root: Control
	var amount_label: Label
	var tag_label: Label
	var active: bool = false
	var total: int = 0
	var killed: bool = false
	var band: int = 0
	var multiplier: float = 1.0
	var start: Vector2 = Vector2.ZERO
	var age: float = 0.0
	var idle: float = 0.0
	var punch_left: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	if hud != null and hud.data != null:
		anchor_bottom = 1.0 - hud.get_bar_height_ratio()
	offset_bottom = 0.0
	if feel == null:
		push_error("PointsPop needs feel data.")
		set_process(false)
		return
	_font = FontVariation.new()
	_font.base_font = feel.font if feel.font != null else ThemeDB.fallback_font
	_font.variation_embolden = feel.font_embolden
	for i: int in feel.pool_size:
		_slots.append(_build_slot(i))
	set_process(false)
	if earner != null:
		earner.payout_made.connect(on_payout)


## Pops currently on screen (holding or fading).
func get_active_count() -> int:
	var count: int = 0
	for slot: PopSlot in _slots:
		if slot.active:
			count += 1
	return count


## Number of pooled pops (fixed after _ready).
func get_pool_size() -> int:
	return _slots.size()


## The pops on screen as dictionaries {text, tag, color, font_size, alpha, position, total}, for probes.
func get_active_pops() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for slot: PopSlot in _slots:
		if slot.active:
			result.append({
				"text": slot.amount_label.text,
				"tag": slot.tag_label.text if slot.tag_label.visible else "",
				"color": slot.amount_label.get_theme_color("font_color"),
				"font_size": slot.amount_label.get_theme_font_size("font_size"),
				"alpha": slot.root.modulate.a,
				"position": slot.root.position,
				"total": slot.total,
			})
	return result


## A payout arrived (the earner's signal): adds to the running pop or starts a new one.
func on_payout(amount: int, killed: bool, band: PointsData.Band, multiplier: float) -> void:
	if feel == null or _slots.is_empty():
		return
	var slot: PopSlot = _newest
	if slot == null or not slot.active or slot.idle > feel.merge_window_seconds:
		slot = _start_slot()
	slot.total += amount
	slot.killed = slot.killed or killed
	if band >= slot.band:
		slot.band = band
		slot.multiplier = multiplier
	slot.idle = 0.0
	slot.punch_left = feel.pop_punch_seconds
	_refresh_slot(slot)
	if not is_processing():
		# The clock went stale while idle (its last scale may be a hitstop or slow-motion one).
		_clock = RealClock.new()
	set_process(true)


func _process(delta: float) -> void:
	step(_clock.step(delta))


## Advances every pop by real seconds (the frame step calls this; probes may too).
func step(real_delta: float) -> void:
	if feel == null:
		return
	var any: bool = false
	var view_scale: float = _view_scale()
	for slot: PopSlot in _slots:
		if not slot.active:
			continue
		slot.age += real_delta
		slot.idle += real_delta
		slot.punch_left = maxf(slot.punch_left - real_delta, 0.0)
		if slot.idle >= feel.hold_seconds + feel.fade_seconds:
			slot.active = false
			slot.root.visible = false
			continue
		any = true
		var rise: float = 1.0 - pow(1.0 - clampf(slot.age / maxf(feel.rise_seconds, 0.001), 0.0, 1.0), 2.0)
		slot.root.position = slot.start + Vector2(0.0, -feel.rise_pixels * view_scale * rise)
		var p: float = slot.punch_left / maxf(feel.pop_punch_seconds, 0.001)
		var punch: float = 1.0 + (feel.pop_punch_scale - 1.0) * p
		slot.root.scale = Vector2(punch, punch)
		slot.root.modulate.a = 1.0 if slot.idle <= feel.hold_seconds \
				else 1.0 - (slot.idle - feel.hold_seconds) / maxf(feel.fade_seconds, 0.001)
	if not any:
		_newest = null
		set_process(false)


func _view_scale() -> float:
	return maxf(size.y, 1.0) / maxf(feel.reference_height, 1.0)


func _build_slot(index: int) -> PopSlot:
	var slot: PopSlot = PopSlot.new()
	slot.root = Control.new()
	slot.root.name = "Pop%d" % index
	slot.root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slot.root.visible = false
	add_child(slot.root)
	slot.amount_label = _make_label()
	slot.tag_label = _make_label()
	slot.root.add_child(slot.amount_label)
	slot.root.add_child(slot.tag_label)
	return slot


func _make_label() -> Label:
	var label: Label = Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_font_override("font", _font)
	label.add_theme_color_override("font_outline_color", feel.outline_color)
	return label


## Takes the next pooled pop (the oldest when all are in use) and puts it on the scatter ellipse.
func _start_slot() -> PopSlot:
	var slot: PopSlot = null
	for candidate: PopSlot in _slots:
		if not candidate.active:
			slot = candidate
			break
	if slot == null:
		# All in use: the pop that has waited longest since its last payout is reused (never the merging one).
		var longest_idle: float = -1.0
		for candidate: PopSlot in _slots:
			if candidate.idle > longest_idle:
				longest_idle = candidate.idle
				slot = candidate
	var view_scale: float = _view_scale()
	_scatter_angle += GOLDEN_ANGLE
	var scatter: Vector2 = Vector2(cos(_scatter_angle) * feel.scatter.x, sin(_scatter_angle) * feel.scatter.y)
	slot.start = size * 0.5 + (feel.offset + scatter) * view_scale
	slot.active = true
	slot.total = 0
	slot.killed = false
	slot.band = 0
	slot.multiplier = 1.0
	slot.age = 0.0
	slot.idle = 0.0
	slot.root.visible = true
	slot.root.position = slot.start
	_newest = slot
	return slot


func _refresh_slot(slot: PopSlot) -> void:
	var view_scale: float = _view_scale()
	var size_px: int = maxi(roundi((feel.kill_font_size if slot.killed else feel.hit_font_size) * view_scale), 1)
	var tag_px: int = maxi(roundi(size_px * feel.tag_size_ratio), 1)
	var color: Color = feel.color_for_band(slot.band)
	var outline: int = maxi(roundi(feel.outline_size * view_scale), 0)
	slot.amount_label.text = "+%d" % slot.total
	slot.amount_label.add_theme_font_size_override("font_size", size_px)
	slot.amount_label.add_theme_color_override("font_color", color)
	slot.amount_label.add_theme_constant_override("outline_size", outline)
	var tagged: bool = slot.band != PointsData.Band.CALM
	slot.tag_label.visible = tagged
	if tagged:
		slot.tag_label.text = feel.tag_format.replace("{multiplier}", PointsData.format_multiplier(slot.multiplier))
		slot.tag_label.add_theme_font_size_override("font_size", tag_px)
		slot.tag_label.add_theme_color_override("font_color", color)
		slot.tag_label.add_theme_constant_override("outline_size", maxi(outline * 2 / 3, 0))
	# Left-centre of the text sits on the root; the tag follows the amount at its top edge.
	var amount_size: Vector2 = slot.amount_label.get_minimum_size()
	slot.amount_label.position = Vector2(0.0, -amount_size.y * 0.5)
	slot.amount_label.size = amount_size
	if tagged:
		slot.tag_label.size = slot.tag_label.get_minimum_size()
		slot.tag_label.position = Vector2(amount_size.x + 6.0 * view_scale, -amount_size.y * 0.5)
