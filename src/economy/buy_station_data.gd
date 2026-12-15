class_name BuyStationData
extends Resource
## Data of one thing a station sells (story 026; the weapon box 027 and the doors 029 reuse it): what it is,
## its price, the refusal wording, the sounds of a buy and of a refusal, and the quick gun dip of a buy.

@export_group("Offer")
## Shown on the prompt as the first line.
@export var item_name: String = "Item"
## Shown under the name; what the buy does.
@export var description: String = ""
@export var price: int = 100

@export_group("Refusals")
@export var refuse_poor_text: String = "NOT ENOUGH POINTS"
@export var refuse_pistol_text: String = "PISTOL AMMO IS ENDLESS"
@export var refuse_full_ammo_text: String = "AMMO FULL"
@export var refuse_full_item_text: String = "CAN'T CARRY MORE"
@export var refuse_unavailable_text: String = "UNAVAILABLE"
## Story 052: a shared station a teammate is using (the slot machine online).
@export var refuse_in_use_text: String = "IN USE"

@export_group("Sounds")
## Played at the station when the buy goes through (the cash sound itself is story 024's).
@export var buy_sounds: Array[StationSoundData] = []
@export var refuse_clip: AudioStream
@export_range(0.0, 1.0, 0.01) var refuse_volume: float = 0.7
@export var sound_unit_size: float = 4.0
@export var sound_max_distance: float = 25.0
@export var sound_bus: StringName = &"SFX"

@export_group("Gun dip")
## A quick dip of the gun in hand on a buy, like a short reload. 0 seconds = none.
@export var gun_dip_seconds: float = 0.0
@export var gun_dip_depth: float = 0.12
@export var gun_dip_degrees: float = 18.0
