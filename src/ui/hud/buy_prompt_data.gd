class_name BuyPromptData
extends Resource
## Look of the buy prompt (story 026): matches the status bar (same font and palette).

@export var font: Font
@export var font_embolden: float = 0.9
@export var reference_height: float = 1080.0
@export_group("Layout")
## Centre of the panel from the screen centre, in reference pixels (y down).
@export var offset: Vector2 = Vector2(0.0, 150.0)
@export var panel_size: Vector2 = Vector2(560.0, 150.0)
@export var padding: float = 14.0
@export var ring_radius: float = 34.0
@export var ring_width: float = 7.0
@export_group("Text")
@export var name_size: float = 34.0
@export var detail_size: float = 22.0
@export var price_size: float = 34.0
@export var key_size: float = 34.0
@export var price_format: String = "{price} PTS"
@export var name_color: Color = Color(1.0, 1.0, 1.0, 1.0)
@export var detail_color: Color = Color(0.85, 0.85, 0.82, 1.0)
@export var price_color: Color = Color(1.0, 0.84, 0.4, 1.0)
@export var price_poor_color: Color = Color(1.0, 0.25, 0.22, 1.0)
@export var refusal_color: Color = Color(1.0, 0.25, 0.22, 1.0)
@export_group("Panel")
@export var panel_color: Color = Color(0.11, 0.11, 0.12, 0.92)
@export var border_color: Color = Color(0.46, 0.46, 0.46, 1.0)
@export var border_width: float = 3.0
@export var ring_back_color: Color = Color(0.05, 0.05, 0.06, 1.0)
@export var ring_color: Color = Color(0.9, 0.72, 0.3, 1.0)
@export_group("Refusal")
## Shake of the panel, in reference pixels, how fast, and how long (real seconds); the price flashes red as long.
@export var shake_amplitude: float = 10.0
@export var shake_hz: float = 28.0
@export var shake_seconds: float = 0.3
@export var flash_color: Color = Color(1.0, 0.1, 0.1, 1.0)
