class_name SpectateCameraData
extends Resource
## How a player who bled out watches a living teammate (story 053, D4; SpectateCamera). Loaded from
## res://assets/data/player/spectate_camera.tres. The camera sits behind and over the right shoulder of the teammate's
## drawn body and looks the way the teammate looks (its yaw, and a share of its pitch).

@export_group("Input")
## Action that moves to the next living teammate (a click: the fire action).
@export var switch_action: StringName = &"fire"

@export_group("Placement")
## Metres above the teammate's feet of the point the camera orbits (about the head).
@export_range(0.0, 3.0, 0.01) var pivot_height: float = 1.6
## Metres behind that point.
@export_range(0.0, 10.0, 0.05) var distance: float = 2.2
## Metres above that point.
@export_range(-2.0, 3.0, 0.01) var height_offset: float = 0.25
## Metres to the teammate's right (over the shoulder; negative = the left shoulder).
@export_range(-2.0, 2.0, 0.01) var shoulder_offset: float = 0.45
## Share of the teammate's look pitch the camera follows (0 = always level, 1 = the full pitch).
@export_range(0.0, 1.0, 0.05) var follow_pitch_share: float = 0.5
## Most degrees the camera pitches either way.
@export_range(0.0, 89.0, 1.0) var pitch_max_degrees: float = 40.0
## Seconds the camera takes to catch most (about 63 %) of the teammate's move or turn (0 = locked to them). A switch to
## another teammate cuts at once.
@export_range(0.0, 1.0, 0.01) var smoothing_seconds: float = 0.1

@export_group("Walls")
## Radius of the sphere that keeps the camera out of walls between the pivot and the wanted place.
@export_range(0.01, 1.0, 0.01) var camera_radius: float = 0.2
## Physics layers that stop the camera (1 = the world).
@export_flags_3d_physics var collision_mask: int = 1
