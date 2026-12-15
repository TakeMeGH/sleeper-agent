@tool
class_name ReviveRing
extends Control
## The progress ring of a revive (story 053): a dim full circle with the filled part running clockwise from the top.
## It fills the node's rect, so its size is the node's size in the scene. Drawn in code (an arc has no node), and
## @tool so the editor shows it. Display only: CoopOverlay sets progress.

const ARC_POINTS: int = 48

## How much of the ring is filled, 0 to 1.
@export_range(0.0, 1.0) var progress: float = 0.35:
	set(value):
		progress = clampf(value, 0.0, 1.0)
		queue_redraw()
## Line width of the ring, in canvas pixels.
@export var ring_width: float = 5.0:
	set(value):
		ring_width = value
		queue_redraw()
## The empty part of the ring.
@export var back_color: Color = Color(0.05, 0.05, 0.06, 1.0):
	set(value):
		back_color = value
		queue_redraw()
## The filled part of the ring.
@export var fill_color: Color = Color(0.9, 0.72, 0.3, 1.0):
	set(value):
		fill_color = value
		queue_redraw()


func _draw() -> void:
	var radius: float = minf(size.x, size.y) * 0.5 - ring_width * 0.5
	if radius <= 0.0:
		return
	var centre: Vector2 = size * 0.5
	draw_arc(centre, radius, 0.0, TAU, ARC_POINTS, back_color, ring_width, true)
	if progress > 0.0:
		draw_arc(centre, radius, -PI * 0.5, -PI * 0.5 + TAU * progress, ARC_POINTS, fill_color, ring_width, true)
