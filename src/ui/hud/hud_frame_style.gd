@tool
class_name HudFrameStyle
extends Resource
## The look of a HudFrame, shared by every frame that points at it (the bar, the boxes, the gun slots, the held-item
## track): a flat fill, the bevel tile tiled faintly over it, and a hollow 9-sliced bevel frame. Sizes are pixels at
## the project's 1280x720 base; the window stretch scales them. A Theme cannot hold this (it draws a custom 9-slice
## with fractional widths), so it is its own resource.

## Flat fill under everything; alpha 0 draws none.
@export var fill_color: Color = Color(0, 0, 0, 0):
	set(value):
		fill_color = value
		emit_changed()

@export_group("Overlay")
## Faint overlay as Unity's Tiled Image draws a bordered sprite: the texture's border 9-sliced at the edges and its
## centre texels tiled inside, at overlay_scale pixels per texel. Null draws none.
@export var overlay_texture: Texture2D:
	set(value):
		overlay_texture = value
		_overlay_center = null
		emit_changed()
@export var overlay_tint: Color = Color.WHITE:
	set(value):
		overlay_tint = value
		emit_changed()
@export var overlay_scale: float = 1.0:
	set(value):
		overlay_scale = value
		emit_changed()

@export_group("Bevel")
## 9-sliced bevel frame; null draws none.
@export var bevel_texture: Texture2D:
	set(value):
		bevel_texture = value
		emit_changed()
## Texels of the 9-slice border, in both the bevel and the overlay texture.
@export var bevel_margin: int = 1:
	set(value):
		bevel_margin = value
		_overlay_center = null
		emit_changed()
## Width of the bevel border on screen, in pixels.
@export var bevel_width: float = 4.0:
	set(value):
		bevel_width = value
		emit_changed()
@export var bevel_tint: Color = Color.WHITE:
	set(value):
		bevel_tint = value
		emit_changed()
## Turned half a turn: dark top-left, light bottom-right (an inset bevel).
@export var bevel_flipped: bool = false:
	set(value):
		bevel_flipped = value
		emit_changed()

var _overlay_center: Texture2D


## The overlay texture's centre texels (inside bevel_margin), made once and cached; null without an overlay.
func get_overlay_center() -> Texture2D:
	if _overlay_center == null and overlay_texture != null:
		var image: Image = overlay_texture.get_image()
		if image != null:
			var m: int = bevel_margin
			var region: Rect2i = Rect2i(m, m, image.get_width() - 2 * m, image.get_height() - 2 * m)
			if region.size.x > 0 and region.size.y > 0:
				_overlay_center = ImageTexture.create_from_image(image.get_region(region))
	return _overlay_center
