@tool
class_name GlyphRow
extends Control
## A fixed row of pixel-glyph cells (digits and / : infinity < > - .), like Unity's HudGlyphRow:
## the cells never move, only which cells show a glyph changes. Text shorter than the row is placed
## left, centred (an odd spare cell goes to the right end) or right. Draws in the editor too, showing
## preview_text until the game sets a value.

enum Align { LEFT, CENTER, RIGHT }

const _UNSET: String = "\u0001"

## The glyph art.
@export var glyphs: GlyphSet:
	set(value):
		if glyphs != null and glyphs.changed.is_connected(queue_redraw):
			glyphs.changed.disconnect(queue_redraw)
		glyphs = value
		if glyphs != null and not glyphs.changed.is_connected(queue_redraw):
			glyphs.changed.connect(queue_redraw)
		queue_redraw()
## Number of cells; the row is exactly this wide.
@export_range(1, 16) var cell_count: int = 3:
	set(value):
		cell_count = maxi(1, value)
		update_minimum_size()
		queue_redraw()
## Size of one cell in pixels; a glyph is fitted inside it, aspect kept.
@export var cell_size: Vector2 = Vector2(30.0, 42.0):
	set(value):
		cell_size = value
		update_minimum_size()
		queue_redraw()
## Gap between cells in pixels.
@export var spacing: float = 2.667:
	set(value):
		spacing = value
		update_minimum_size()
		queue_redraw()
@export var align: Align = Align.RIGHT:
	set(value):
		align = value
		queue_redraw()
## Glyph colour; the game re-tints it at runtime.
@export var tint: Color = Color.WHITE:
	set(value):
		tint = value
		queue_redraw()
## Text shown before the game sets one (what the editor shows).
@export var preview_text: String = "":
	set(value):
		preview_text = value
		queue_redraw()

var _text: String = _UNSET


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _get_minimum_size() -> Vector2:
	return Vector2(cell_count * cell_size.x + maxf(0.0, cell_count - 1) * spacing, cell_size.y)


## Number of cells in the row.
func get_cell_count() -> int:
	return cell_count


## Shows text; characters with no glyph leave their cell empty. Text longer than the row is cut. No-op when unchanged.
func set_text(text: String) -> void:
	if text == _text:
		return
	_text = text
	queue_redraw()


## Re-tints every cell.
func set_tint(new_tint: Color) -> void:
	tint = new_tint


func _draw() -> void:
	if glyphs == null:
		return
	var text: String = preview_text if _text == _UNSET else _text
	var shown: int = mini(text.length(), cell_count)
	var first: int = 0
	match align:
		Align.RIGHT:
			first = cell_count - shown
		Align.CENTER:
			first = (cell_count - shown) / 2
	for i: int in shown:
		var texture: Texture2D = glyphs.get_texture(text[i])
		if texture == null:
			continue
		var cell: Rect2 = Rect2(Vector2((first + i) * (cell_size.x + spacing), 0.0), cell_size)
		draw_texture_rect(texture, _fit(texture.get_size(), cell), false, tint)


## The rect a texture of this size takes inside cell, aspect kept and centred (TextureRect's keep-aspect-centred).
static func _fit(texture_size: Vector2, cell: Rect2) -> Rect2:
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return cell
	var s: float = minf(cell.size.x / texture_size.x, cell.size.y / texture_size.y)
	var fitted: Vector2 = texture_size * s
	return Rect2(cell.position + (cell.size - fitted) * 0.5, fitted)
