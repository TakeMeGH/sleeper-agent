class_name BuyDoorData
extends BuyStationData
## Data of one buyable door (story 029) or gate (story 066): its price and prompt (inherited), how it opens, how the barred gate and its
## marker lamp look, how the area behind it lights up, the camera shake, the debris and the sounds. The first and
## second door of a level use separate data files (the price differs).

@export_group("Opening")
## Seconds the gate takes to rise.
@export var open_seconds: float = 1.6
## Fraction of the opening after which the gate no longer blocks the player and the shots.
@export_range(0.0, 1.0, 0.05) var passable_after: float = 0.45
## Sideways rattle of the gate while it rises: amplitude in metres and cycles per second.
@export var rattle_amplitude: float = 0.03
@export var rattle_frequency: float = 28.0

@export_group("Gate look")
@export var bar_color: Color = Color(0.22, 0.2, 0.19, 1.0)
@export var bar_count: int = 9
@export var bar_thickness: float = 0.06
@export var rail_thickness: float = 0.09
@export var rail_count: int = 3
## Padlock block at the middle rail.
@export var lock_color: Color = Color(0.75, 0.55, 0.12, 1.0)
@export var lock_size: Vector3 = Vector3(0.16, 0.2, 0.08)

@export_group("Marker lamp")
## The small lamp above the closed gate that marks it as something to buy.
@export var marker_color: Color = Color(1.0, 0.7, 0.15, 1.0)
@export var marker_energy: float = 1.4
@export var marker_range: float = 3.5
@export var marker_size: Vector3 = Vector3(0.3, 0.1, 0.06)
@export var marker_pulse_hz: float = 0.6
## Lowest fraction of the energy during a pulse.
@export_range(0.0, 1.0, 0.05) var marker_pulse_min: float = 0.45

@export_group("Gate light")
## BuyGate (story 066): colour its light takes from the buy on (it keeps its own colour, red, while closed).
@export var open_light_color: Color = Color(0.2, 1.0, 0.3, 1.0)

@export_group("Area lights")
@export var area_light_color: Color = Color(1.0, 0.88, 0.62, 1.0)
@export var area_light_energy: float = 1.5
@export var area_light_range: float = 5.0
## Seconds the lights flicker before they burn steadily, steps per second of the flicker, chance of a step being lit.
@export var flicker_seconds: float = 1.1
@export var flicker_steps_per_second: float = 14.0
@export_range(0.0, 1.0, 0.05) var flicker_on_chance: float = 0.55

@export_group("Shake")
## Camera shake of a player nearby (only the shake_* values of the entry are used).
@export var shake: GunFeelData
## Full strength within this many metres, fading to none at shake_max_distance.
@export var shake_full_distance: float = 6.0
@export var shake_max_distance: float = 16.0

@export_group("Debris")
@export var debris_count: int = 18
@export var debris_seconds: float = 1.1
@export var debris_speed: float = 2.2
@export var debris_size: float = 0.07
@export var debris_color: Color = Color(0.32, 0.3, 0.28, 1.0)
@export var dust_count: int = 14
@export var dust_seconds: float = 2.0
@export var dust_size: float = 0.35
@export var dust_color: Color = Color(0.62, 0.6, 0.56, 0.55)
