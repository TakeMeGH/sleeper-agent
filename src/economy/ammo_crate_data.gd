class_name AmmoCrateData
extends BuyStationData
## The ammo crate (story 026): fills the spare ammo of the gun in hand. Adds the lamp and the lid motion.

@export_group("Lamp")
@export var beacon: StationBeaconData
@export_group("Lid")
## Degrees the lid opens, seconds to open, seconds it stays open, seconds to close (real time).
@export var lid_open_degrees: float = 70.0
@export var lid_open_seconds: float = 0.12
@export var lid_hold_seconds: float = 0.6
@export var lid_close_seconds: float = 0.25
