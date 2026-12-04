class_name CheatData
extends Resource
## Tuning for the cheats (8 skip level, 9 add points, 0 freeze heart rate): amounts, texts and look.

## True keeps the cheats on in release exports too (the itch.io build). False limits them to debug builds.
@export var enabled_in_release: bool = true

@export_group("Amounts")
## Points added by the add-points cheat.
@export var points_amount: int = 10000

@export_group("Messages")
## Seconds a cheat message stays fully visible before it fades.
@export var message_seconds: float = 1.5
## Seconds the message takes to fade out.
@export var message_fade_seconds: float = 0.5
@export var skip_text: String = "LEVEL SKIPPED"
## Format with one %s for the points amount (thousands separated).
@export var points_text_format: String = "+%s POINTS"
@export var frozen_message_text: String = "HEART FROZEN"
@export var unfrozen_message_text: String = "HEART UNFROZEN"
## Persistent label shown while the heart is frozen.
@export var frozen_label_text: String = "HEART FROZEN"

@export_group("Look")
@export var message_font_size: int = 40
@export var frozen_font_size: int = 22
## Vertical anchor (percent of screen height) of the message; the crosshair sits at 40, the level notice at 22.
@export var message_top_percent: float = 12.0
## Vertical anchor (percent of screen height) of the frozen label (below the top edge, above the crosshair).
@export var frozen_top_percent: float = 4.0
@export var text_color: Color = Color(1, 0.84, 0.4, 1)
@export var frozen_color: Color = Color(0.55, 0.85, 1.0, 1)
@export var outline_color: Color = Color(0, 0, 0, 0.85)
@export var outline_width: float = 1.5
