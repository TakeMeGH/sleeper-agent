class_name ArmourBreakData
extends Resource
## Look and sound of the armour-break cue (port of Unity's ArmourBreakLook, enemies_boss.json break_* / plate_*).
## Presentation only. Referenced from EnemyData.armour_break; values live in assets/data/enemies/armour_break.tres.

@export_group("Plates")
## Seconds the detached plates spin and fall before they disappear (Unity plate_fall_seconds).
@export var plate_fall_seconds: float = 1.4
## Speed (m/s) a plate leaves the body at, along (outward + up) normalised (Unity plate_burst_speed).
@export var plate_burst_speed: float = 3.0
## Spin of a falling plate in degrees per second (Unity plate_spin_degrees_per_second).
@export var plate_spin_degrees_per_second: float = 420.0
## Multiplier on the project's 3D gravity for the falling plates.
@export var gravity_scale: float = 1.0

@export_group("Flash")
## Seconds the chest flash light shows (Unity break_flash_seconds).
@export var flash_seconds: float = 0.25
## OmniLight3D energy of the flash. Unity's break_flash_intensity is 12 on a different light scale; tuned by eye.
@export var flash_energy: float = 6.0
## OmniLight3D range in metres (Unity break_flash_range).
@export var flash_range: float = 8.0
## Flash colour (Unity break_flash_color).
@export var flash_color: Color = Color(1.0, 0.7, 0.35, 1.0)
## Height of the flash above the enemy's feet, metres at body_scale 1 (scaled by the enemy's body_scale).
@export var flash_height: float = 1.3

@export_group("Sound")
## The break sound (Unity: Rubberduck bfh1_rock_breaking_03, CC0). Null = silent.
@export var break_sound: AudioStream
## Linear volume 0-1 (Unity break_sound_volume); converted to dB.
@export_range(0.0, 1.0, 0.01) var break_sound_volume: float = 1.0
## Distance within which the sound is at full level (Unity break_sound_min_distance), as AudioStreamPlayer3D.unit_size.
@export var break_sound_min_distance: float = 3.0
## Distance beyond which the sound is silent (Unity break_sound_max_distance).
@export var break_sound_max_distance: float = 50.0
@export var break_sound_bus: StringName = &"SFX"
