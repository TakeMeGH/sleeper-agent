class_name PointsFeelData
extends Resource
## Feel numbers of the points display (story 024): the counter's roll and punch, the "+N" pops by the crosshair,
## their colours and the merge window. Data file: assets/data/ui/points_feel.tres. All times are real seconds
## (hitstop and slow motion do not stall them). Pop sizes are Unity reference pixels (a 1080-high canvas),
## scaled by view height / reference_height.

@export_group("Font")
@export var font: Font
## Faux-bold strength (FontVariation.variation_embolden), as the status bar.
@export var font_embolden: float = 0.9

@export_group("Counter")
## Seconds the number takes to roll to a new balance.
@export var roll_seconds: float = 0.45
## Scale of the number at the start of the punch (1 = none), and the seconds it takes to settle.
@export var punch_scale: float = 1.3
@export var punch_seconds: float = 0.25
## Number colour at rest, right after a gain and right after a spend.
@export var rest_color: Color = Color(1.0, 0.84, 0.4)
@export var gain_flash_color: Color = Color(1.0, 1.0, 1.0)
@export var spend_flash_color: Color = Color(1.0, 0.2, 0.18)
## Seconds the flash takes to fade back to the rest colour.
@export var flash_seconds: float = 0.35
## The "-N" beside the number on a spend: text ({amount} is the price), colour, seconds held, seconds fading.
@export var spend_format: String = "−{amount}"
@export var delta_color: Color = Color(1.0, 0.25, 0.22)
@export var delta_hold_seconds: float = 0.8
@export var delta_fade_seconds: float = 0.4

@export_group("Heart bonus indicator")
## Text of the multiplier on the status bar ({multiplier} is "1.5" or "2").
@export var tag_format: String = "×{multiplier}"
## Extra scale at the top of each heartbeat, and the curve (higher = a sharper beat).
@export var beat_scale: float = 0.22
@export var beat_curve: float = 3.0
## Alpha between beats (1 at the top of the beat).
@export_range(0.0, 1.0) var beat_min_alpha: float = 0.55

@export_group("Pops")
## Height of the Unity reference canvas the pixel sizes are given in.
@export var reference_height: float = 1080.0
## Pooled pop labels; the oldest is reused when all are in use.
@export var pool_size: int = 8
## Font size of a hit pop and of a kill pop (bigger), and the tag's size as a share of the pop's.
@export var hit_font_size: float = 40.0
@export var kill_font_size: float = 64.0
@export_range(0.2, 1.0) var tag_size_ratio: float = 0.55
## Black outline around the text, reference pixels.
@export var outline_size: float = 7.0
## Where a new pop starts, from the crosshair (x right, y down), and the ellipse its position is scattered on.
@export var offset: Vector2 = Vector2(150.0, -70.0)
@export var scatter: Vector2 = Vector2(36.0, 22.0)
## Rise in reference pixels, and the seconds it takes (from the pop's start; it then stays up).
@export var rise_pixels: float = 90.0
@export var rise_seconds: float = 0.7
## Seconds a pop stays fully visible after its last payout, then seconds it fades. Keep hold above merge_window.
@export var hold_seconds: float = 0.6
@export var fade_seconds: float = 0.5
## A payout arriving within this many seconds of the pop's last payout adds to it instead of starting a new pop.
@export var merge_window_seconds: float = 0.4
## Scale at the start of a pop's punch (on every payout it takes), and seconds to settle.
@export var pop_punch_scale: float = 1.3
@export var pop_punch_seconds: float = 0.14
@export var outline_color: Color = Color(0.0, 0.0, 0.0, 0.9)
## Pop colour per heart bonus band (PointsData.Band): white x1, amber x1.5, red x2.
@export var band_colors: PackedColorArray = PackedColorArray([
	Color(1.0, 1.0, 1.0), Color(1.0, 0.72, 0.15), Color(1.0, 0.22, 0.18)])


## Colour of a heart bonus band.
func color_for_band(band: int) -> Color:
	return band_colors[clampi(band, 0, band_colors.size() - 1)] if not band_colors.is_empty() else Color.WHITE
