class_name Hud
extends Node
## Old-school status bar along the bottom of the screen, five boxes, laid out as Unity's StatusBar
## prefab (Assets/_Game/Prefabs/UI/StatusBar.prefab): substances, heart rate, face, enemies/wave/time,
## weapon and ammo. Every size is a Unity reference pixel at HudData.reference_width, scaled by the
## viewport width (CanvasScaler match width); the bar is rebuilt when the viewport size changes.
## The 3D world is re-rendered by a mirror camera into a rect ABOVE the bar, so it is never
## behind it. The HUD only reads state through signals and getters and changes no game state.

@export var data: HudData
## The player's main camera; the HUD mirrors it into the world view above the bar.
@export var camera: Camera3D
@export var heart: HeartRate
@export var substances: SubstanceInventory
@export var holder: WeaponHolder
@export var run_state: RunState
## Full-screen container of the viewmodel overlay; shrunk to the same rect as the world view.
@export var viewmodel_container: Control
## Optional crosshair; re-centred on the world view above the bar.
@export var crosshair: Control
## Optional Shift ability; shown as a small line in the heart box when HudData.show_shift_text is on.
@export var shift_ability: ShiftAbility

var _glyphs: Dictionary = {}
var _face_textures: Array[Texture2D] = []
var _face_level: int = 0
var _pulse_phase: float = 0.0
var _gun_id: StringName = &""
var _gun_data: GunData
var _held_kind: StringName = &""
var _countdown_seconds: int = -1
var _rate: float = 0.0
var _zone_color: Color = Color.WHITE
var _font: FontVariation
## The bevel tile's centre texels, tiled inside every panel (Unity Tiled image of a bordered sprite).
var _overlay_center: Texture2D
## Reference pixels to screen pixels.
var _s: float = 1.0

var _bar: Control
var _name_labels: Dictionary = {}
var _count_rows: Dictionary = {}
var _held_icon: TextureRect
var _held_icon_kind: StringName = &""
var _held_fill: ColorRect
var _held_track: Control
var _held_percent: Label
var _rate_row: GlyphRow
var _heart_unit: Label
var _zone_label: Label
var _pulse: HudPulse
var _shift_label: Label
var _face: TextureRect
var _enemies_row: GlyphRow
var _wave_label: Label
var _time_label: Label
## Gun slot row (story 025): one frame and label per slot, flash time left per slot, and the live "+N" pops.
var _slot_cells: Array[HudFrame] = []
var _slot_labels: Array[Label] = []
var _slot_flash: Array[float] = []
## Per slot: the flash's full length and colour (a new gun and an upgrade differ), the gun id and grade last drawn,
## and the pip fill of an upgrade (age < 0 = not filling; from / to / last shown pip counts).
var _slot_flash_total: Array[float] = []
var _slot_flash_color: Array[Color] = []
var _shown_gun: Array[StringName] = []
var _shown_grade: Array[int] = []
var _pip_age: Array[float] = []
var _pip_from: Array[int] = []
var _pip_to: Array[int] = []
var _pip_last: Array[int] = []
var _pops: Array[Dictionary] = []
## The big gun-name banner and its time left.
var _banner: Label
var _banner_left: float = 0.0
## Beats of the heart since the HUD started: the Overdose slot glow pulses on them (story 032).
var _od_beats: float = 0.0
## Ammo of the gun in hand as last reported, and the roll-up of its spare after an ammo pickup.
var _ammo_mag: int = 0
var _ammo_spare: int = 0
var _roll_from: int = 0
var _roll_left: float = 0.0
## Punch time left per substance count row, and the count last shown (a rise punches).
var _count_punch: Dictionary[StringName, float] = {}
var _last_count: Dictionary[StringName, int] = {}
## Real-time source for the gun effects (hitstop and slow motion must not stall or stretch them).
var _gun_clock: RealClock = RealClock.new()
var _ammo_row: GlyphRow
## Boxable parts for the tutorial (story 023): id -> Control.
var _target_controls: Dictionary = {}
## Animates the points balance in the sixth box (story 024); null when the bar has no points box.
var _points_counter: PointsCounter

@onready var _world_container: SubViewportContainer = %WorldContainer
@onready var _world_camera: Camera3D = %WorldCamera
@onready var _bar_layer: CanvasLayer = %BarLayer


func _ready() -> void:
	add_to_group(HeartRateScreen.CAMERA_MIRROR_GROUP)
	if data == null or data.pulse_texture == null or data.bevel_texture == null or camera == null or heart == null \
			or substances == null or holder == null or run_state == null:
		push_error("Hud needs data (with pulse and bevel textures), camera, heart, substances, holder and run_state assigned.")
		set_process(false)
		return
	# Run after the player camera has moved so the mirror camera never lags.
	process_priority = 100
	# The window no longer draws 3D itself; the world view renders it above the bar.
	get_tree().root.disable_3d = true
	var view_bottom: float = 1.0 - data.bar_height_ratio
	_world_container.anchor_bottom = view_bottom
	_world_container.offset_bottom = 0.0
	if viewmodel_container != null:
		viewmodel_container.anchor_bottom = view_bottom
		viewmodel_container.offset_bottom = 0.0
	if crosshair != null:
		crosshair.anchor_top = view_bottom * 0.5
		crosshair.anchor_bottom = view_bottom * 0.5
	_held_kind = SubstanceInventory.KINDS[0]
	_load_art()
	_build_bar()
	_connect_signals()
	_refresh_all()
	get_viewport().size_changed.connect(_on_viewport_resized)


func _exit_tree() -> void:
	if is_inside_tree():
		get_tree().root.disable_3d = false


func _process(delta: float) -> void:
	if not (is_instance_valid(camera) and is_instance_valid(heart) and is_instance_valid(run_state)):
		set_process(false)
		return
	sync_camera()
	if not heart.has_ended():
		_pulse_phase = fposmod(_pulse_phase + maxf(0.0, _rate) / 60.0 * delta, 1.0)
	_pulse.set_phase(_pulse_phase)
	_refresh_run_state()
	_refresh_held()
	_refresh_shift()
	_refresh_points()
	_tick_gun_effects(_gun_clock.step(delta))


## Copies the player camera (transform, fov, near, far, cull mask) to the world camera. Called every frame
## and once by HeartRateScreen on run end (this node is pausable, so the last fov would otherwise stay).
func sync_camera() -> void:
	if _world_camera == null or not is_instance_valid(camera):
		return
	_world_camera.global_transform = camera.global_transform
	_world_camera.fov = camera.fov
	_world_camera.near = camera.near
	_world_camera.far = camera.far
	_world_camera.cull_mask = camera.cull_mask


## Global canvas rect of a HUD part the tutorial can box: heart_panel, coffee_row, cigarette_row,
## substance_panel, gun_panel, ammo_row, run_panel, status_bar. Empty Rect2 for an unknown id or a hidden part.
func get_tutorial_target_rect(id: StringName) -> Rect2:
	var entry: Variant = _target_controls.get(id)
	if entry == null or not is_instance_valid(entry):
		return Rect2()
	var control: Control = entry as Control
	if control == null or not control.is_inside_tree():
		return Rect2()
	return control.get_global_rect()


## Whole seconds as mm:ss (each part at least two digits), the time-survived readout.
static func format_time(seconds: float) -> String:
	var whole: int = maxi(0, int(seconds))
	return "%02d:%02d" % [whole / 60, whole % 60]


# --- Build ---------------------------------------------------------------------------------------

func _load_art() -> void:
	for i: int in data.glyph_order.length():
		var path: String = data.glyph_path_format % [i, data.glyph_file_names[i]]
		_glyphs[data.glyph_order[i]] = load(path) as Texture2D
	for level: int in data.face_danger_steps.size() + 2:
		_face_textures.append(load(data.face_path_format % level) as Texture2D)
	var tile: Image = data.bevel_texture.get_image()
	if tile != null:
		var m: int = data.bevel_margin
		_overlay_center = ImageTexture.create_from_image(
				tile.get_region(Rect2i(m, m, tile.get_width() - 2 * m, tile.get_height() - 2 * m)))
	_font = FontVariation.new()
	_font.base_font = data.font if data.font != null else ThemeDB.fallback_font
	_font.variation_embolden = data.font_embolden


func _icon(icon_name: String) -> Texture2D:
	var path: String = data.icon_path_format % icon_name
	if not ResourceLoader.exists(path):
		return null
	return load(path) as Texture2D


func _on_viewport_resized() -> void:
	if _bar == null:
		return
	_bar.queue_free()
	_bar = null
	_build_bar()
	_refresh_all()


func _build_bar() -> void:
	_s = get_viewport().get_visible_rect().size.x / maxf(1.0, data.reference_width)
	_font.spacing_glyph = roundi(data.font_bold_spacing_em * data.label_font_size * _s)
	_target_controls.clear()
	_points_counter = null
	_slot_cells.clear()
	_slot_labels.clear()
	_slot_flash.clear()
	_slot_flash_total.clear()
	_slot_flash_color.clear()
	_shown_gun.clear()
	_shown_grade.clear()
	_pip_age.clear()
	_pip_from.clear()
	_pip_to.clear()
	_pip_last.clear()
	_pops.clear()
	if _banner != null:
		_banner.queue_free()
		_banner = null
	_held_icon_kind = &""
	_name_labels.clear()
	_count_rows.clear()
	_bar = _frame(null, data.bar_color, data.bar_bevel_tint)
	_bar.anchor_left = 0.0
	_bar.anchor_top = 1.0 - data.bar_height_ratio
	_bar.anchor_right = 1.0
	_bar.anchor_bottom = 1.0
	_bar_layer.add_child(_bar)
	_bar.offset_left = 0.0
	_bar.offset_top = 0.0
	_bar.offset_right = 0.0
	_bar.offset_bottom = 0.0
	_target_controls[&"status_bar"] = _bar
	var boxes: Control = _stretched(Control.new(), _bar, data.bar_inset, data.bar_inset, data.bar_inset, data.bar_inset)
	var w: PackedFloat32Array = data.box_width_ratios
	var total: float = 0.0
	for weight: float in w:
		total += weight
	var contents: Array[Control] = []
	var start: float = 0.0
	for i: int in w.size():
		var box: HudFrame = _frame(boxes, data.box_color, data.box_bevel_tint)
		box.set_anchor(SIDE_LEFT, start / total)
		start += w[i]
		box.set_anchor(SIDE_RIGHT, start / total)
		box.set_anchor(SIDE_TOP, 0.0)
		box.set_anchor(SIDE_BOTTOM, 1.0)
		_set_offsets(box, data.box_gap, data.box_gap, -data.box_gap, -data.box_gap)
		contents.append(_stretched(Control.new(), box, data.box_inset, data.box_inset, data.box_inset, data.box_inset))
	_target_controls[&"substance_panel"] = contents[0].get_parent()
	_target_controls[&"heart_panel"] = contents[1].get_parent()
	_target_controls[&"run_panel"] = contents[3].get_parent()
	_target_controls[&"gun_panel"] = contents[4].get_parent()
	_build_substance_box(contents[0])
	_build_heart_box(contents[1])
	_build_face_box(contents[2])
	_build_run_box(contents[3])
	_build_gun_box(contents[4])
	_build_banner()
	_target_controls[&"ammo_row"] = _ammo_row
	if contents.size() > 5 and data.points_feel != null:
		_target_controls[&"points_panel"] = contents[5].get_parent()
		_build_points_box(contents[5])


## A panel: fill, the faint tiled bevel texture and a bevel frame. Added to parent when not null.
func _frame(parent: Control, fill: Color, bevel_tint: Color) -> HudFrame:
	var frame: HudFrame = HudFrame.new()
	frame.fill_color = fill
	frame.overlay_texture = data.bevel_texture
	frame.overlay_center = _overlay_center
	frame.overlay_tint = data.panel_texture_tint
	frame.overlay_scale = data.panel_texture_scale * _s
	frame.bevel_texture = data.bevel_texture
	frame.bevel_margin = data.bevel_margin
	frame.bevel_width = data.bevel_width * _s
	frame.bevel_tint = bevel_tint
	if parent != null:
		parent.add_child(frame)
	return frame


# Placement in Unity reference pixels (y up from the parent's centre, as a RectTransform), scaled by _s.

func _set_offsets(c: Control, left: float, top: float, right: float, bottom: float) -> void:
	c.offset_left = left * _s
	c.offset_top = top * _s
	c.offset_right = right * _s
	c.offset_bottom = bottom * _s


func _set_anchors(c: Control, left: float, top: float, right: float, bottom: float) -> void:
	c.set_anchor(SIDE_LEFT, left)
	c.set_anchor(SIDE_TOP, top)
	c.set_anchor(SIDE_RIGHT, right)
	c.set_anchor(SIDE_BOTTOM, bottom)


func _adopt(c: Control, parent: Control) -> void:
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(c)


## Stretched over the parent, inset by the margins.
func _stretched(c: Control, parent: Control, left: float, bottom: float, right: float, top: float) -> Control:
	_adopt(c, parent)
	_set_anchors(c, 0.0, 0.0, 1.0, 1.0)
	_set_offsets(c, left, top, -right, -bottom)
	return c


## Across the parent's width (inset left and right), centre y above the parent's centre.
func _row(c: Control, parent: Control, y: float, height: float, left: float = 0.0, right: float = 0.0) -> Control:
	_adopt(c, parent)
	_set_anchors(c, 0.0, 0.5, 1.0, 0.5)
	_set_offsets(c, left, -(y + height * 0.5), -right, -(y - height * 0.5))
	return c


## Fixed size, centre at (x, y) from the parent's centre.
func _centered(c: Control, parent: Control, x: float, y: float, width: float, height: float) -> Control:
	_adopt(c, parent)
	_set_anchors(c, 0.5, 0.5, 0.5, 0.5)
	_set_offsets(c, x - width * 0.5, -(y + height * 0.5), x + width * 0.5, -(y - height * 0.5))
	return c


## Fixed size, left edge `left` from the parent's left edge, centred vertically at y.
func _left_at(c: Control, parent: Control, left: float, y: float, width: float, height: float) -> Control:
	_adopt(c, parent)
	_set_anchors(c, 0.0, 0.5, 0.0, 0.5)
	_set_offsets(c, left, -(y + height * 0.5), left + width, -(y - height * 0.5))
	return c


## Fixed size, right edge `right` from the parent's right edge, centred vertically at y.
func _right_at(c: Control, parent: Control, right: float, y: float, width: float, height: float) -> Control:
	_adopt(c, parent)
	_set_anchors(c, 1.0, 0.5, 1.0, 0.5)
	_set_offsets(c, -(right + width), -(y + height * 0.5), -right, -(y - height * 0.5))
	return c


func _label(text: String, color: Color, font_size: float, align: HorizontalAlignment) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", maxi(1, roundi(font_size * _s)))
	label.add_theme_color_override("font_color", color)
	label.horizontal_alignment = align
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


func _image(texture: Texture2D, color: Color = Color.WHITE) -> TextureRect:
	var image: TextureRect = TextureRect.new()
	image.texture = texture
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	image.modulate = color
	return image


func _glyph_row(cells: int, cell: Vector2, align: GlyphRow.Align) -> GlyphRow:
	var glyph_row: GlyphRow = GlyphRow.new()
	glyph_row.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	glyph_row.setup(_glyphs, cells, cell * _s, data.glyph_spacing * _s, align, data.number_color)
	return glyph_row


func _row_width(cells: int, cell_width: float) -> float:
	return cells * cell_width + (cells - 1) * data.glyph_spacing


## Box 0: one row per substance (name left, "count/max" right), then the held row: < icon > item bar, percent.
func _build_substance_box(content: Control) -> void:
	var cell: Vector2 = data.small_cell
	var kinds: Array[StringName] = SubstanceInventory.KINDS
	var held_height: float = maxf(data.substance_icon_size, cell.y)
	var top: float = (kinds.size() * (cell.y + data.row_spacing) + held_height) * 0.5
	var count_width: float = _row_width(data.count_cells, cell.x)
	for i: int in kinds.size():
		var kind: StringName = kinds[i]
		var y: float = top - cell.y * 0.5 - i * (cell.y + data.row_spacing)
		var row: Control = _row(Control.new(), content, y, cell.y)
		var substance: SubstanceData = substances.get_substance_data(kind)
		var display: String = substance.display_name if substance != null else String(kind).capitalize()
		var name_label: Label = _stretched(_label(display, data.label_color, data.label_font_size,
				HORIZONTAL_ALIGNMENT_LEFT), row, 0.0, 0.0, count_width + data.item_spacing, 0.0) as Label
		name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_CHAR
		name_label.clip_text = true
		_name_labels[kind] = name_label
		_count_rows[kind] = _right_at(_glyph_row(data.count_cells, cell, GlyphRow.Align.RIGHT), row, 0.0, 0.0,
				count_width, cell.y)
		_target_controls[StringName(String(kind) + "_row")] = row

	var held_y: float = top - kinds.size() * (cell.y + data.row_spacing) - held_height * 0.5
	var held: Control = _row(Control.new(), content, held_y, held_height)
	_left_at(_image(_glyphs.get("<"), data.number_color), held, 0.0, 0.0, cell.x, cell.y)
	_held_icon = _left_at(_image(null, data.number_color), held, cell.x, 0.0, data.substance_icon_size,
			data.substance_icon_size) as TextureRect
	_left_at(_image(_glyphs.get(">"), data.number_color), held, cell.x + data.substance_icon_size, 0.0, cell.x, cell.y)
	var track_left: float = 2.0 * cell.x + data.substance_icon_size + data.item_spacing
	var track: HudFrame = HudFrame.new()
	track.fill_color = data.item_track_color
	_row(track, held, 0.0, data.item_bar_height, track_left, data.percent_width + data.item_spacing)
	_held_track = _stretched(Control.new(), track, data.track_bevel_width, data.track_bevel_width,
			data.track_bevel_width, data.track_bevel_width)
	_held_fill = ColorRect.new()
	_held_fill.color = data.item_bar_color
	_stretched(_held_fill, _held_track, 0.0, 0.0, 0.0, 0.0)
	var track_bevel: HudFrame = HudFrame.new()
	track_bevel.bevel_texture = data.bevel_texture
	track_bevel.bevel_margin = data.bevel_margin
	track_bevel.bevel_width = data.track_bevel_width * _s
	track_bevel.bevel_tint = data.box_bevel_tint
	track_bevel.bevel_flipped = true
	_stretched(track_bevel, track, 0.0, 0.0, 0.0, 0.0)
	_held_percent = _right_at(_label("", data.label_color, data.label_font_size, HORIZONTAL_ALIGNMENT_RIGHT), held,
			0.0, 0.0, data.percent_width, data.text_height) as Label


## Box 1: [heart] number unit, the pulse strip under it in a dark window, the zone name under that.
func _build_heart_box(content: Control) -> void:
	var cell: Vector2 = data.large_cell
	var pulse_h: float = data.pulse_size.y
	var top: float = (cell.y + data.row_spacing + pulse_h + data.row_spacing + data.text_height) * 0.5
	var row: Control = _row(Control.new(), content, top - cell.y * 0.5, cell.y)
	var number_width: float = _row_width(data.heart_cells, cell.x)
	var width: float = data.heart_icon_size + data.item_spacing + number_width + data.item_spacing + data.unit_width
	var x: float = -width * 0.5
	_centered(_image(_icon("heart"), data.number_color), row, x + data.heart_icon_size * 0.5, 0.0,
			data.heart_icon_size, data.heart_icon_size)
	x += data.heart_icon_size + data.item_spacing
	_rate_row = _centered(_glyph_row(data.heart_cells, cell, GlyphRow.Align.RIGHT), row, x + number_width * 0.5, 0.0,
			number_width, cell.y) as GlyphRow
	x += number_width + data.item_spacing
	_heart_unit = _centered(_label(data.bpm_unit, data.caption_color, data.label_font_size, HORIZONTAL_ALIGNMENT_LEFT),
			row, x + data.unit_width * 0.5, 0.0, data.unit_width, data.text_height) as Label

	var pulse_y: float = top - cell.y - data.row_spacing - pulse_h * 0.5
	_pulse = HudPulse.new()
	_pulse.back_color = data.pulse_back_color
	_pulse.strip = data.pulse_texture
	_pulse.art_scale = data.pulse_art_scale * _s
	_centered(_pulse, content, 0.0, pulse_y, data.pulse_size.x, pulse_h)

	var zone_y: float = pulse_y - pulse_h * 0.5 - data.row_spacing - data.text_height * 0.5
	_zone_label = _row(_label("", data.label_color, data.zone_font_size, HORIZONTAL_ALIGNMENT_CENTER), content,
			zone_y, data.text_height) as Label

	_shift_label = null
	if data.show_shift_text:
		_shift_label = _row(_label("", data.dim_color, data.shift_font_size, HORIZONTAL_ALIGNMENT_RIGHT), content,
				top - data.shift_font_size * 0.5, data.shift_font_size) as Label


## Box 2: the face, centred.
func _build_face_box(content: Control) -> void:
	_face = _centered(_image(null), content, 0.0, 0.0, data.face_size, data.face_size) as TextureRect


## Box 3: the caption, the enemies-left number, then the wave (left) and the time (right) on one row.
func _build_run_box(content: Control) -> void:
	var cell: Vector2 = data.large_cell
	var th: float = data.text_height
	var top: float = (th + data.row_spacing + cell.y + data.row_spacing + th) * 0.5
	_row(_label(data.enemies_text, data.caption_color, data.label_font_size, HORIZONTAL_ALIGNMENT_CENTER), content,
			top - th * 0.5, th)
	var number_y: float = top - th - data.row_spacing - cell.y * 0.5
	_enemies_row = _centered(_glyph_row(data.enemies_cells, cell, GlyphRow.Align.CENTER), content, 0.0, number_y,
			_row_width(data.enemies_cells, cell.x), cell.y) as GlyphRow
	var row_y: float = number_y - cell.y * 0.5 - data.row_spacing - th * 0.5
	_wave_label = _row(_label("", data.label_color, data.label_font_size, HORIZONTAL_ALIGNMENT_LEFT), content,
			row_y, th) as Label
	_time_label = _row(_label("", data.label_color, data.label_font_size, HORIZONTAL_ALIGNMENT_RIGHT), content,
			row_y, th) as Label


## Box 4 (story 025): a row of the three gun slots (active highlighted, empty ones a dimmed dash), then magazine / spare.
func _build_gun_box(content: Control) -> void:
	var cell: Vector2 = data.large_cell
	var slots: GunSlotsData = _slots_data()
	var row_h: float = slots.slot_row_height
	var top: float = (row_h + data.row_spacing + cell.y) * 0.5
	var row: Control = _row(Control.new(), content, top - row_h * 0.5, row_h)
	var count: int = maxi(1, holder.get_slot_count())
	for i: int in count:
		var frame: HudFrame = _frame(null, slots.slot_idle_fill, data.box_bevel_tint)
		_adopt(frame, row)
		_set_anchors(frame, float(i) / count, 0.0, float(i + 1) / count, 1.0)
		_set_offsets(frame, 2.0, 0.0, -2.0, 0.0)
		var label: Label = _stretched(_label("", data.label_color, slots.slot_font_size, HORIZONTAL_ALIGNMENT_CENTER),
				frame, 2.0, 0.0, 2.0, 0.0) as Label
		_slot_cells.append(frame)
		_slot_labels.append(label)
		_slot_flash.append(0.0)
		_slot_flash_total.append(slots.slot_flash_seconds)
		_slot_flash_color.append(slots.slot_flash_color)
		_shown_gun.append(&"")
		_shown_grade.append(0)
		_pip_age.append(-1.0)
		_pip_from.append(0)
		_pip_to.append(0)
		_pip_last.append(0)
	var ammo_y: float = top - row_h - data.row_spacing - cell.y * 0.5
	_ammo_row = _centered(_glyph_row(data.ammo_cells, cell, GlyphRow.Align.CENTER), content, 0.0, ammo_y,
			_row_width(data.ammo_cells, cell.x), cell.y) as GlyphRow
	# The slots have no width until laid out; refit the names then.
	row.resized.connect(_refresh_slots)
	_refresh_slots()


## The big gun-name banner, hidden until a gun is acquired.
func _build_banner() -> void:
	var slots: GunSlotsData = _slots_data()
	_banner = _label("", slots.banner_color, slots.banner_font_size, HORIZONTAL_ALIGNMENT_CENTER)
	_banner.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
	_banner.add_theme_constant_override("outline_size", roundi(8.0 * _s))
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var y: float = slots.banner_height_ratio * (1.0 - data.bar_height_ratio)
	_banner.set_anchor(SIDE_LEFT, 0.0)
	_banner.set_anchor(SIDE_RIGHT, 1.0)
	_banner.set_anchor(SIDE_TOP, y)
	_banner.set_anchor(SIDE_BOTTOM, y)
	_banner.grow_vertical = Control.GROW_DIRECTION_BOTH
	_banner.visible = false
	_bar_layer.add_child(_banner)


func _slots_data() -> GunSlotsData:
	return holder.slots_data if holder.slots_data != null else GunSlotsData.new()


## Box 5 (story 024): the caption with the "-N" of a spend on its right, the balance as glyph cells, and under it
## the heart bonus multiplier (hidden at x1). PointsCounter animates them from the run's wallet.
func _build_points_box(content: Control) -> void:
	var feel: PointsFeelData = data.points_feel
	var cell: Vector2 = data.points_cell
	var th: float = data.text_height
	var top: float = (th + data.row_spacing + cell.y + data.row_spacing + th) * 0.5
	_row(_label(data.points_text, data.caption_color, data.label_font_size, HORIZONTAL_ALIGNMENT_LEFT), content,
			top - th * 0.5, th)
	var delta_label: Label = _row(_label("", feel.delta_color, data.points_delta_font_size, HORIZONTAL_ALIGNMENT_RIGHT),
			content, top - th * 0.5, th) as Label
	var number_y: float = top - th - data.row_spacing - cell.y * 0.5
	var number_row: GlyphRow = _centered(_glyph_row(data.points_cells, cell, GlyphRow.Align.RIGHT), content, 0.0,
			number_y, _row_width(data.points_cells, cell.x), cell.y) as GlyphRow
	number_row.set_tint(feel.rest_color)
	var multiplier_y: float = number_y - cell.y * 0.5 - data.row_spacing - th * 0.5
	var multiplier_label: Label = _row(_label("", feel.rest_color, data.points_multiplier_font_size,
			HORIZONTAL_ALIGNMENT_CENTER), content, multiplier_y, th) as Label
	_points_counter = PointsCounter.new()
	content.add_child(_points_counter)
	_points_counter.setup(feel, number_row, delta_label, multiplier_label)
	var wallet: PointsWallet = run_state.get_wallet()
	if wallet != null:
		_points_counter.bind(wallet)
	else:
		_points_counter.set_balance(0)


# --- Update --------------------------------------------------------------------------------------

func _connect_signals() -> void:
	substances.count_changed.connect(_on_count_changed)
	substances.consume_started.connect(_on_consume_started)
	heart.heart_rate_changed.connect(_on_heart_rate_changed)
	heart.zone_changed.connect(_on_zone_changed)
	heart.danger_countdown_changed.connect(_on_countdown_changed)
	holder.gun_switched.connect(_on_gun_switched)
	holder.ammo_changed.connect(_on_ammo_changed)
	holder.slots_changed.connect(_refresh_slots)
	holder.grade_changed.connect(_on_grade_changed)
	holder.gun_acquired.connect(_on_gun_acquired)
	holder.ammo_gained.connect(_on_ammo_gained)


## The inventory and holder send no initial signal, so read everything once through getters.
func _refresh_all() -> void:
	for kind: StringName in SubstanceInventory.KINDS:
		_on_count_changed(kind, substances.get_count(kind))
	_on_zone_changed(heart.get_zone(), heart.get_zone())
	var reason: StringName = &""
	match heart.get_zone():
		HeartRate.Zone.LOW:
			reason = HeartRate.REASON_PASSED_OUT
		HeartRate.Zone.HIGH:
			reason = HeartRate.REASON_HEART_ATTACK
	_on_countdown_changed(heart.get_countdown_left(), reason)
	_on_heart_rate_changed(heart.get_rate())
	var gun: Gun = holder.get_current_gun()
	if gun != null:
		_on_gun_switched(gun.data)
		_on_ammo_changed(gun.data.gun_id, gun.magazine, gun.get_spare_display())
	elif _gun_data != null:
		_on_gun_switched(_gun_data)
	_refresh_run_state()
	_refresh_held()
	_refresh_shift()


func _refresh_run_state() -> void:
	_enemies_row.set_text(str(clampi(run_state.enemies_left, 0, 999)))
	_wave_label.text = data.wave_format.replace("{wave}", str(run_state.wave))
	_time_label.text = data.time_format.replace("{time}", format_time(run_state.time_survived))


## The heart bonus multiplier the heart rate pays now, and the heartbeat phase it pulses with.
func _refresh_points() -> void:
	if _points_counter == null or run_state.points_data == null:
		return
	var band: PointsData.Band = run_state.points_data.band_for(heart.get_rate())
	_points_counter.set_bonus(band, run_state.points_data.multiplier_for_band(band))
	_points_counter.set_beat_phase(_pulse_phase)


func _refresh_shift() -> void:
	if _shift_label == null or shift_ability == null or not is_instance_valid(shift_ability):
		return
	if shift_ability.is_active():
		var format: String = data.shift_active_formats.get(shift_ability.get_active_kind(), "")
		_shift_label.text = format % shift_ability.get_effect_left()
		_shift_label.add_theme_color_override("font_color", data.highlight_color)
	elif shift_ability.get_cooldown_left() > 0.0:
		_shift_label.text = data.shift_cooldown_format % shift_ability.get_cooldown_left()
		_shift_label.add_theme_color_override("font_color", data.dim_color)
	else:
		_shift_label.text = data.shift_ready_text
		_shift_label.add_theme_color_override("font_color", data.label_color)


## Held item row: its icon, the share of the current item left as a bar and a percent ("EMPTY" at 0 items).
func _refresh_held() -> void:
	var count: int = substances.get_count(_held_kind)
	var empty: bool = count <= 0
	var percent: int = 0
	if not empty:
		var left: float = 1.0 - clampf(substances.get_hold_progress(_held_kind), 0.0, 1.0)
		percent = 100 if left >= 1.0 else clampi(ceili(left * 100.0), 1, 100)
	if _held_icon_kind != _held_kind:
		_held_icon_kind = _held_kind
		_held_icon.texture = _icon(String(_held_kind))
	_held_icon.modulate = data.dim_color if empty else data.number_color
	_held_fill.set_anchor(SIDE_RIGHT, percent / 100.0)
	_held_fill.offset_right = 0.0
	_held_percent.text = data.item_empty_text if empty else data.item_left_format.replace("{percent}", str(percent))
	_held_percent.add_theme_color_override("font_color", data.dim_color if empty else data.label_color)


## A substance row: "count/max", dimmed when empty; the held substance's name highlighted.
func _refresh_slot(kind: StringName) -> void:
	var count_row: GlyphRow = _count_rows.get(kind) as GlyphRow
	var name_label: Label = _name_labels.get(kind) as Label
	if count_row == null or name_label == null:
		return
	var count: int = substances.get_count(kind)
	var substance: SubstanceData = substances.get_substance_data(kind)
	var digits: int = maxi(1, (count_row.get_cell_count() - 1) / 2)
	var cap: int = int(pow(10.0, digits)) - 1
	var max_count: int = substance.max_count if substance != null else count
	count_row.set_text("%d/%d" % [clampi(count, 0, cap), clampi(max_count, 0, cap)])
	var empty: bool = count <= 0
	count_row.set_tint(data.dim_color if empty else data.number_color)
	var color: Color = data.dim_color if empty else (data.highlight_color if kind == _held_kind else data.label_color)
	name_label.add_theme_color_override("font_color", color)


func _on_count_changed(kind: StringName, count: int) -> void:
	if count > int(_last_count.get(kind, count)):
		_count_punch[kind] = data.count_punch_seconds
	_last_count[kind] = count
	_refresh_slot(kind)
	if kind == _held_kind:
		_refresh_held()


## The substance being consumed becomes the held one (Godot has no item selection; Unity's held slot).
func _on_consume_started(kind: StringName) -> void:
	if kind == _held_kind:
		return
	_held_kind = kind
	for k: StringName in SubstanceInventory.KINDS:
		_refresh_slot(k)
	_refresh_held()


func _on_heart_rate_changed(rate: float) -> void:
	_rate = rate
	_show_heart_number()
	_update_face(rate)


func _show_heart_number() -> void:
	if _countdown_seconds >= 0:
		_rate_row.set_text(str(mini(_countdown_seconds, 999)))
		_heart_unit.text = data.countdown_unit
	else:
		_rate_row.set_text(str(clampi(roundi(_rate), 0, 999)))
		_heart_unit.text = data.bpm_unit


func _on_zone_changed(zone: HeartRate.Zone, _previous: HeartRate.Zone) -> void:
	_zone_color = data.zone_colors[zone]
	_zone_label.text = data.zone_names[zone]
	_zone_label.add_theme_color_override("font_color", _zone_color)
	_rate_row.set_tint(_zone_color)
	_pulse.tint = _zone_color


## While a danger countdown runs, its whole seconds (rounded up) replace the bpm and the unit reads SEC.
func _on_countdown_changed(seconds_left: float, reason: StringName) -> void:
	var active: bool = reason != &"" and seconds_left > 0.0
	_countdown_seconds = ceili(seconds_left) if active else -1
	_show_heart_number()


func _on_gun_switched(gun_data: GunData) -> void:
	_gun_data = gun_data
	_gun_id = gun_data.gun_id
	_roll_left = 0.0
	_refresh_slots()


func _on_ammo_changed(gun_id: StringName, magazine: int, spare: int) -> void:
	if gun_id != _gun_id:
		return
	_ammo_mag = magazine
	_ammo_spare = spare
	_render_ammo(spare)


func _render_ammo(spare_shown: int) -> void:
	var digits: int = maxi(1, (_ammo_row.get_cell_count() - 1) / 2)
	var cap: int = int(pow(10.0, digits)) - 1
	_ammo_row.set_text("%d/%s" % [clampi(_ammo_mag, 0, cap), "∞" if _ammo_spare < 0 else str(clampi(spare_shown, 0, cap))])


## Redraws the slot row: the active slot highlighted, filled slots with number and short name, empty ones dimmed
## with a dash.
func _refresh_slots() -> void:
	var slots: GunSlotsData = _slots_data()
	for i: int in _slot_labels.size():
		var gun: GunData = holder.get_slot_data(i)
		var active: bool = holder.current_index == i
		var text: String = slots.empty_slot_text
		if gun != null:
			text = gun.short_name if gun.short_name != "" else gun.display_name.to_upper()
			if holder.get_slot_grade(i) == Gun.Grade.JACKPOT and slots.overdose_slot_mark != "":
				text += " " + slots.overdose_slot_mark
		var pips: String = slots.get_pips_text(_pips_shown(i, slots)) if gun != null else ""
		_slot_labels[i].text = "%d %s%s" % [i + 1, text, " " + pips if pips != "" else ""]
		_fit_slot_label(_slot_labels[i], slots)
		var color: Color = data.dim_color
		if gun != null:
			color = data.highlight_color if active else data.label_color
			var tier_color: Color = slots.get_tier_color(gun.gun_id)
			if tier_color.a > 0.0:
				color = tier_color if active else tier_color * Color(slots.slot_inactive_tier_scale, slots.slot_inactive_tier_scale, slots.slot_inactive_tier_scale, 1.0)
		var overdose: OverdoseFeelData = slots.overdose_feel
		var overdosed: bool = gun != null and overdose != null and holder.get_slot_grade(i) == Gun.Grade.JACKPOT
		if overdosed:
			color = overdose.hud_label_color
		_slot_labels[i].add_theme_color_override("font_color", color)
		_slot_cells[i].fill_color = overdose.hud_fill_color if overdosed else (slots.slot_active_fill if active else slots.slot_idle_fill)
		_slot_cells[i].queue_redraw()
		_shown_gun[i] = gun.gun_id if gun != null else &""
		_shown_grade[i] = int(holder.get_slot_grade(i)) if gun != null else 0


## Pips of slot i to draw: the full grade, or the count the upgrade fill has reached.
func _pips_shown(i: int, slots: GunSlotsData) -> int:
	if _pip_age[i] >= 0.0:
		return _pip_last[i]
	return slots.get_pip_count(int(holder.get_slot_grade(i)))


## A slot's grade changed. A carried gun whose grade rose (the slot machine's upgrade) flashes its slot and fills its
## pips one by one; a new gun's grade (the slot was just redrawn with it) only redraws.
func _on_grade_changed(slot: int, grade: Gun.Grade) -> void:
	var slots: GunSlotsData = _slots_data()
	var gun: GunData = holder.get_slot_data(slot) if slot >= 0 and slot < _shown_gun.size() else null
	if gun != null and _shown_gun[slot] == gun.gun_id and int(grade) > _shown_grade[slot]:
		_slot_flash[slot] = slots.upgrade_flash_seconds
		_slot_flash_total[slot] = slots.upgrade_flash_seconds
		_slot_flash_color[slot] = slots.upgrade_flash_color
		var from: int = slots.get_pip_count(_shown_grade[slot])
		var to: int = slots.get_pip_count(int(grade))
		if to > from:
			_pip_age[slot] = 0.0
			_pip_from[slot] = from
			_pip_to[slot] = to
			_pip_last[slot] = from
		if grade == Gun.Grade.JACKPOT:
			# A carried gun Overdosed where it is gets no acquire banner: show its new name now.
			_show_banner(slots.get_gun_name(gun, grade), slots, _banner_color_for(grade, slots))
	_refresh_slots()


## Shrinks a slot label from slot_font_size down to slot_font_min_size until its text fits the slot width.
func _fit_slot_label(label: Label, slots: GunSlotsData) -> void:
	var width: float = label.size.x
	var size_px: int = maxi(1, roundi(slots.slot_font_size * _s))
	var min_px: int = maxi(1, roundi(slots.slot_font_min_size * _s))
	if width > 1.0:
		while size_px > min_px and _font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, size_px).x > width:
			size_px -= 1
	label.add_theme_font_size_override("font_size", size_px)


## A gun was given: its slot flashes and its name shows big for a moment.
func _on_gun_acquired(gun_data: GunData, slot: int) -> void:
	var slots: GunSlotsData = _slots_data()
	if slot >= 0 and slot < _slot_flash.size():
		_slot_flash[slot] = slots.slot_flash_seconds
		_slot_flash_total[slot] = slots.slot_flash_seconds
		_slot_flash_color[slot] = slots.slot_flash_color
	if _banner != null:
		var grade: Gun.Grade = holder.get_slot_grade(slot)
		_show_banner(slots.get_gun_name(gun_data, grade), slots, _banner_color_for(grade, slots))


## Banner colour of a gun with this grade: the Overdose colour for an Overdosed gun, else none (the usual colour).
func _banner_color_for(grade: Gun.Grade, slots: GunSlotsData) -> Color:
	if grade == Gun.Grade.JACKPOT and slots.overdose_feel != null:
		return slots.overdose_feel.banner_color
	return Color(0.0, 0.0, 0.0, 0.0)


## Tints the cell of an Overdosed gun with the Overdose colour, pulsing with the heart rate; any other cell is plain.
## Only called while the slot's upgrade flash is over, so the flash plays first and the glow takes over after it.
func _apply_overdose_glow(slot: int, slots: GunSlotsData) -> void:
	var overdose: OverdoseFeelData = slots.overdose_feel
	var overdosed: bool = overdose != null and holder.get_slot_data(slot) != null \
			and holder.get_slot_grade(slot) == Gun.Grade.JACKPOT
	if not overdosed:
		if _slot_cells[slot].modulate != Color.WHITE:
			_slot_cells[slot].modulate = Color.WHITE
		return
	var intensity: float = lerpf(overdose.hud_glow_min_intensity, 1.0, overdose.get_pulse(_od_beats))
	_slot_cells[slot].modulate = Color.WHITE.lerp(overdose.hud_glow_color * overdose.hud_glow_gain, intensity)


## Shows the big gun-name banner with this text.
func _show_banner(text: String, slots: GunSlotsData, color: Color = Color(0.0, 0.0, 0.0, 0.0)) -> void:
	if _banner != null:
		_banner.text = text
		_banner.add_theme_color_override("font_color", color if color.a > 0.0 else slots.banner_color)
		_banner.visible = true
		_banner.modulate = Color.WHITE
		_banner_left = slots.banner_seconds + slots.banner_fade_seconds


## An ammo pickup filled a slot: a "+N" rises from it, and the spare of the gun in hand rolls up.
func _on_ammo_gained(gun_id: StringName, slot: int, amount: int) -> void:
	var slots: GunSlotsData = _slots_data()
	if slot >= 0 and slot < _slot_cells.size():
		var pop: Label = _label("+%d" % amount, slots.pop_color, slots.pop_font_size, HORIZONTAL_ALIGNMENT_CENTER)
		pop.add_theme_color_override("font_outline_color", Color(0.0, 0.0, 0.0, 1.0))
		pop.add_theme_constant_override("outline_size", roundi(6.0 * _s))
		pop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_slot_cells[slot].add_child(pop)
		_set_anchors(pop, 0.0, 0.0, 1.0, 1.0)
		_pops.append({&"label": pop, &"age": 0.0})
	if gun_id == _gun_id:
		_roll_from = _ammo_spare - amount
		_roll_left = slots.ammo_roll_seconds
		_render_ammo(_roll_from)


## Per-frame slot flash, "+N" rise, name banner fade and spare roll-up (real time, so hitstop does not stall them).
func _tick_gun_effects(delta: float) -> void:
	for kind: StringName in _count_punch.keys():
		var row: Control = _count_rows.get(kind) as Control
		var left: float = maxf(0.0, _count_punch[kind] - delta)
		_count_punch[kind] = left
		if row != null:
			row.pivot_offset = row.size * 0.5
			var u: float = left / maxf(data.count_punch_seconds, 0.001)
			row.scale = Vector2.ONE * lerpf(1.0, data.count_punch_scale, u)
	var slots: GunSlotsData = _slots_data()
	if slots.overdose_feel != null and heart != null:
		_od_beats += delta * slots.overdose_feel.beats_per_second(heart.get_rate())
	for i: int in _slot_flash.size():
		if _slot_flash[i] <= 0.0:
			_apply_overdose_glow(i, slots)
		if _slot_flash[i] > 0.0:
			_slot_flash[i] = maxf(0.0, _slot_flash[i] - delta)
			var t: float = _slot_flash[i] / maxf(_slot_flash_total[i], 0.001)
			var flash: Color = Color.WHITE.lerp(_slot_flash_color[i] * 2.2, t)
			_slot_cells[i].modulate = flash
		if _pip_age[i] >= 0.0:
			_pip_age[i] += delta
			var shown: int = mini(_pip_from[i] + int(_pip_age[i] / maxf(slots.pip_step_seconds, 0.001)), _pip_to[i])
			if shown != _pip_last[i]:
				_pip_last[i] = shown
				if shown >= _pip_to[i]:
					_pip_age[i] = -1.0
				_refresh_slots()
	for k: int in range(_pops.size() - 1, -1, -1):
		var pop: Dictionary = _pops[k]
		var label: Label = pop[&"label"] as Label
		var age: float = (pop[&"age"] as float) + delta
		pop[&"age"] = age
		if not is_instance_valid(label) or age >= slots.pop_seconds:
			if is_instance_valid(label):
				label.queue_free()
			_pops.remove_at(k)
			continue
		var t: float = age / slots.pop_seconds
		var lift: float = (slots.slot_row_height * 0.9 + slots.pop_rise * t) * _s
		label.offset_top = -lift
		label.offset_bottom = -lift
		label.modulate.a = 1.0 - smoothstep(0.5, 1.0, t)
	if _banner_left > 0.0:
		_banner_left = maxf(0.0, _banner_left - delta)
		if _banner_left <= slots.banner_fade_seconds:
			_banner.modulate.a = _banner_left / maxf(slots.banner_fade_seconds, 0.001)
		if _banner_left <= 0.0:
			_banner.visible = false
	if _roll_left > 0.0:
		_roll_left = maxf(0.0, _roll_left - delta)
		var u: float = 1.0 - _roll_left / maxf(slots.ammo_roll_seconds, 0.001)
		_render_ammo(roundi(lerpf(float(_roll_from), float(_ammo_spare), smoothstep(0.0, 1.0, u))))


## Face level 0 (calm) to steps+1 (past a danger limit), with a bpm hysteresis when improving.
func _update_face(rate: float) -> void:
	var resting: float = heart.data.resting_rate
	var rising: int = _face_level_for(rate)
	var falling: int = _face_level_for(move_toward(rate, resting, data.face_hysteresis_bpm))
	if rising > _face_level:
		_face_level = rising
	elif falling < _face_level:
		_face_level = falling
	_face.texture = _face_textures[_face_level]


func _face_level_for(rate: float) -> int:
	var resting: float = heart.data.resting_rate
	var ratio: float
	if rate <= resting:
		ratio = (resting - rate) / (resting - heart.data.slow_from)
	else:
		ratio = (rate - resting) / (heart.data.heart_attack_above - resting)
	if ratio >= 1.0:
		return data.face_danger_steps.size() + 1
	var level: int = 0
	for step: float in data.face_danger_steps:
		if ratio >= step:
			level += 1
	return level
