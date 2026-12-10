@tool
class_name HudFrame
extends Control
## One status-bar panel as Unity's prefab draws it, in the look its HudFrameStyle gives: a flat fill, the bevel tile
## tiled faintly over it (the "panel texture"), and a hollow 9-sliced bevel frame. Draws in the editor too.

## The shared look. Edit the style resource to restyle every frame that uses it.
@export var style: HudFrameStyle:
	set(value):
		if style != null and style.changed.is_connected(queue_redraw):
			style.changed.disconnect(queue_redraw)
		style = value
		if style != null and not style.changed.is_connected(queue_redraw):
			style.changed.connect(queue_redraw)
		queue_redraw()

## Runtime fill (a gun slot's active / idle / Overdose fill); alpha 0 uses the style's fill.
var fill_color: Color = Color(0, 0, 0, 0):
	set(value):
		fill_color = value
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	resized.connect(queue_redraw)


func _draw() -> void:
	if style == null:
		return
	var fill: Color = fill_color if fill_color.a > 0.0 else style.fill_color
	if fill.a > 0.0:
		draw_rect(Rect2(Vector2.ZERO, size), fill)
	if style.overlay_texture != null and style.overlay_scale > 0.0:
		var border: float = style.bevel_margin * style.overlay_scale
		var center: Texture2D = style.get_overlay_center()
		if center != null:
			var inner: Rect2 = Rect2(Vector2.ONE * border, size - Vector2.ONE * border * 2.0)
			if inner.size.x > 0.0 and inner.size.y > 0.0:
				draw_set_transform(inner.position, 0.0, Vector2.ONE * style.overlay_scale)
				draw_texture_rect(center, Rect2(Vector2.ZERO, inner.size / style.overlay_scale), true, style.overlay_tint)
				draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		_draw_nine_slice_frame(style.overlay_texture, border, style.overlay_tint)
	if style.bevel_texture != null and style.bevel_width > 0.0:
		if style.bevel_flipped:
			draw_set_transform(size, PI, Vector2.ONE)
		_draw_nine_slice_frame(style.bevel_texture, style.bevel_width, style.bevel_tint)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _draw_nine_slice_frame(texture: Texture2D, width: float, tint: Color) -> void:
	var t: Vector2 = texture.get_size()
	var m: float = float(style.bevel_margin)
	var b: float = minf(width, minf(size.x, size.y) * 0.5)
	var src_x: PackedFloat32Array = PackedFloat32Array([0.0, m, t.x - m, t.x])
	var src_y: PackedFloat32Array = PackedFloat32Array([0.0, m, t.y - m, t.y])
	var dst_x: PackedFloat32Array = PackedFloat32Array([0.0, b, size.x - b, size.x])
	var dst_y: PackedFloat32Array = PackedFloat32Array([0.0, b, size.y - b, size.y])
	for row: int in 3:
		for col: int in 3:
			if row == 1 and col == 1:
				continue
			var src: Rect2 = Rect2(src_x[col], src_y[row], src_x[col + 1] - src_x[col], src_y[row + 1] - src_y[row])
			var dst: Rect2 = Rect2(dst_x[col], dst_y[row], dst_x[col + 1] - dst_x[col], dst_y[row + 1] - dst_y[row])
			if dst.size.x > 0.0 and dst.size.y > 0.0:
				draw_texture_rect_region(texture, dst, src, tint)
