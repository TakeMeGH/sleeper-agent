class_name TimeZoneLookData
extends Resource
## Story 037: the look of a slow-motion zone (TimeZoneLook). Values: assets/data/player/time_zone_look.tres.
## Placeholder values for the unshaded sphere; the shader that replaces it reads the same colours.

## Edge colour: rgb of the glowing edge and wall; alpha is how strongly the rim glows.
@export var outside_color: Color = Color(0.3, 0.65, 0.8, 0.7)
## Tint colour: rgb of the faint tint over what is inside; alpha is the fill's opacity.
@export var inside_color: Color = Color(0.2, 0.4, 0.65, 0.07)
## Rim sharpness of the edge glow: higher keeps it nearer the silhouette.
@export_range(0.5, 8.0, 0.1) var rim_power: float = 2.5
## Brightness multiplier on the edge colour (values above 1 clip unless the environment enables glow).
@export_range(0.0, 4.0, 0.05) var edge_brightness: float = 1.4
## Opacity of the inner wall seen head-on, as a share of the edge colour's alpha (so the wall shows from 8 m away).
@export_range(0.0, 1.0, 0.01) var wall_base: float = 0.12
## Share of the fill left on the far wall when seen from outside (0 = a single skin, 1 = a full second layer).
@export_range(0.0, 1.0, 0.01) var far_wall_share: float = 0.4
## Strength of the drifting bands and grid on the inner wall, as a share of the edge colour's alpha.
@export_range(0.0, 1.0, 0.01) var pattern_strength: float = 0.22
## Drift speed of the wall bands (bands per second; negative drifts the other way).
@export_range(-2.0, 2.0, 0.01) var band_speed: float = 0.06
## Bands from the equator to the pole; the grid has as many meridians (rounded to a whole number).
@export_range(1.0, 32.0, 1.0) var band_density: float = 6.0
## Brightness of the pulse band and flash, as a multiplier on the edge colour.
@export_range(0.0, 6.0, 0.05) var pulse_brightness: float = 2.5
## Half-width of the pulse band (fraction of the radius).
@export_range(0.01, 0.5, 0.01) var pulse_width: float = 0.12
## Seconds the placing pulse takes to spread from the player to the edge.
@export var pulse_seconds: float = 0.35
## Share of the radius the pulse starts at.
@export_range(0.0, 1.0, 0.01) var pulse_start_fraction: float = 0.05
## Sound played when the zone is placed (none in the project yet; slow motion had no start sound before story 037).
@export var place_sound: AudioStream
@export var place_sound_volume_db: float = 0.0
## AudioStreamPlayer3D unit_size of the place sound (metres at full level).
@export var place_sound_unit_size: float = 8.0
