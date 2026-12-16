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

@export_group("Follow")
## Story 069 (brief feature 39, changed 2026-12-16): the zone moves with its owner (the caster) for its whole duration,
## centred under them. False gives story 037's zone, which stays where it was placed.
@export var follows_owner: bool = true
## Story 069: metres below the owner's feet the zone looks for the ground it stands on. Within it (a floor, a ramp, a
## hop down a ramp, the low part of a dive) the zone sits on that ground; with none in reach (a fall off an upper floor,
## the top of a dive) it keeps its height, so it never flies with them.
@export var height_ground_reach: float = 0.6
## Story 069: real seconds a following zone takes to settle onto a new floor whose height differs by more than
## height_settle_min_metres (landing after a fall off an upper floor).
@export var height_settle_seconds: float = 0.25
## Story 069: metres the ground's height may change in one tick and be followed at once (a ramp, a small step); a
## larger change is settled over height_settle_seconds.
@export var height_settle_min_metres: float = 0.15

@export_group("Sound inside")
## How far a positional voice inside the zone follows the zone's time scale in pitch: 0 = untouched, 1 = pitch x scale.
@export_range(0.0, 1.0, 0.01) var voice_pitch_follow: float = 0.6
## Lowest pitch multiplier a voice inside the zone is given (so a frozen zone does not stop the sound).
@export var voice_min_pitch: float = 0.35

@export_group("Look")
## The zone's look (TimeZoneLook scene): the sphere's edge and the tint inside. Optional; none = no look.
@export var look_scene: PackedScene
