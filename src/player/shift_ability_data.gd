class_name ShiftAbilityData
extends Resource
## Tuning for the Shift ability (slow motion / superspeed). Durations and cooldown are REAL seconds.

@export_group("Slow motion")
## Story 037: slow motion places a zone; its radius and time scale inside are in TimeZoneData (time_zone.tres). The
## player is never slowed (story 016's player_time_scale is retired).
## Real seconds slow motion (the zone) lasts.
@export var slow_seconds: float = 7.0

@export_group("Superspeed")
## Player move speed multiplier while superspeed runs.
@export var superspeed_multiplier: float = 1.8
## Real seconds superspeed lasts.
@export var superspeed_seconds: float = 8.0

@export_group("Cooldown")
## Real seconds after an effect ends before Shift can start another.
@export var cooldown_seconds: float = 8.0
