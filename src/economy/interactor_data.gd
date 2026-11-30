class_name InteractorData
extends Resource
## How the player interacts with stations (story 026): how far the look ray reaches and how long F is held.

@export_group("Reach")
## Metres from the camera a station can be used at.
@export var reach_meters: float = 2.0
@export_group("Hold")
## Seconds F is held to buy. Letting go early cancels.
@export var hold_seconds: float = 0.4
