class_name TimeZoneData
extends Resource
## Story 037: one kind of slow-motion zone (the Shift ability's). A sphere of slowed time placed at the caster's feet;
## everything whose centre is inside runs at time_scale_inside, the caster never does. Values:
## assets/data/player/time_zone.tres. How long it lasts and the cooldown stay in ShiftAbilityData (slow_seconds,
## cooldown_seconds), where the run upgrades already modify them.

@export_group("Zone")
## Radius of the sphere in metres, centred on the caster's feet when Shift is pressed.
@export var radius: float = 8.0
## Time scale of everything inside (0.3 = 30 % speed; 0 freezes everything inside). Brief feature 39.
@export_range(0.0, 1.0, 0.01) var time_scale_inside: float = 0.3
## Height in metres above the caster's feet of the sphere's centre (0 = at the feet, as the brief says).
@export var center_height: float = 0.0

@export_group("Sound inside")
## How far a positional voice inside the zone follows the zone's time scale in pitch: 0 = untouched, 1 = pitch x scale.
@export_range(0.0, 1.0, 0.01) var voice_pitch_follow: float = 0.6
## Lowest pitch multiplier a voice inside the zone is given (so a frozen zone does not stop the sound).
@export var voice_min_pitch: float = 0.35

@export_group("Look")
## The zone's look (TimeZoneLook scene): the sphere's edge and the tint inside. Optional; none = no look.
@export var look_scene: PackedScene
