class_name RangedGunData
extends Resource
## How one kind of ranged enemy fires and what its gun prop looks and sounds like (story 019).
## Referenced from EnemyData.gun; values live in assets/data/enemies/ranged_{pistol,shotgun,smg}.tres.

## SINGLE: one bullet per trigger pull. SPREAD: pellets_per_shot pellets in a cone per pull.
## BURST: burst_shots bullets burst_interval_seconds apart, then burst_pause_seconds of quiet.
enum Pattern { SINGLE, SPREAD, BURST }

@export var id: StringName = &"pistol"
@export var pattern: Pattern = Pattern.SINGLE

@export_group("Firing")
## Bullets fired per trigger pull (SPREAD). Every pellet that reaches the player is one take_hit call.
@export var pellets_per_shot: int = 1
## Cone half-angle (degrees) the pellets are spread across (SPREAD).
@export var pellet_spread_degrees: float = 0.0
## Bullets per burst (BURST).
@export var burst_shots: int = 1
## Seconds between bullets inside a burst (BURST).
@export var burst_interval_seconds: float = 0.1
## Seconds after the last bullet of a burst before the next burst may start (BURST).
@export var burst_pause_seconds: float = 1.0
## Distance from the player (metres) the enemy would like to fire from; spot choice picks the
## spot whose distance is closest to this. 0 = no preference (nearest spot to the enemy).
@export var preferred_distance: float = 0.0

@export_group("Bullet")
## Speed of this gun's bullets in m/s of their own time (story 042). Inside a slow-motion zone it is scaled by the
## zone's time scale, so a shot can be seen coming and side-stepped.
@export_range(0.1, 1000.0, 0.1, "or_greater") var bullet_speed: float = 60.0
## Colour of the short bright streak each bullet is drawn as.
@export var bullet_color: Color = Color(1.0, 0.5, 0.3, 1.0)
## Width of the streak in metres.
@export_range(0.001, 1.0, 0.001, "or_greater") var bullet_width: float = 0.035

@export_group("Look")
## Gun prop (placeholder FBX until story 020). Null = a coloured box is built instead.
@export var prop_scene: PackedScene
@export var prop_position: Vector3 = Vector3(0.35, 1.1, -0.4)
@export var prop_rotation_degrees: Vector3 = Vector3.ZERO
@export var prop_scale: float = 1.0
## Colour of the fallback box and of the muzzle-side accent.
@export var prop_color: Color = Color(0.1, 0.1, 0.1)
## Size of the fallback box (metres, before body_scale).
@export var prop_box_size: Vector3 = Vector3(0.1, 0.15, 0.5)

@export_group("Hand")
## Prop placement in the right hand bone frame (the FBX props are authored at the palm).
@export var hand_position: Vector3 = Vector3.ZERO
@export var hand_rotation_degrees: Vector3 = Vector3.ZERO
@export var hand_scale: float = 1.0
## Attack animation clip played on every trigger pull.
@export var attack_clip: StringName = &"enemy_attack_pistol_001"

@export_group("Sound")
## Positional shot sound (existing player gun sounds until story 012 adds more).
@export var shot_sound: AudioStream
@export var shot_volume_db: float = 0.0
@export var shot_pitch: float = 1.0
## Random pitch change per shot, as a fraction either way (0.06 = about +-6 %); 0 = every shot identical.
## Applied per playback by an AudioStreamRandomizer, so overlapping shots do not bend each other.
@export_range(0.0, 0.5, 0.005) var shot_pitch_variation: float = 0.0
@export var sound_max_distance: float = 40.0
@export var sound_unit_size: float = 6.0
## Overlapping shot sounds the enemy can play at once (fast SMG bursts need several).
@export var shot_polyphony: int = 1
@export var sound_bus: StringName = &"SFX"


## Bullets one trigger pull fires (the name predates story 042). SINGLE and BURST fire one per pull.
func get_rays_per_pull() -> int:
	return maxi(pellets_per_shot, 1) if pattern == Pattern.SPREAD else 1
