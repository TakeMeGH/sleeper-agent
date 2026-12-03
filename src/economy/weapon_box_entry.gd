class_name WeaponBoxEntry
extends Resource
## One gun the weapon box can land on (story 027): the gun, how often it comes up and how good it is.

## The gun given when taken.
@export var gun: GunData
## Relative chance within its tier (a pull first draws the tier, then a gun of that tier by this weight).
@export_range(0.0, 100.0, 0.1) var weight: float = 1.0
## Tier of the gun, 0-based; indexes WeaponBoxData.tiers. This is the one place a gun's tier is set
## (WeaponBoxData.get_tier_of finds it by gun id).
@export_range(0, 8, 1) var tier: int = 0
## Model shown above the box while cycling and offering (null = name only).
@export var world_model: PackedScene
## Longest side of the model in metres; the model is centred on its mesh bounds and scaled to this.
@export var world_length: float = 0.65
@export var world_rotation_degrees: Vector3 = Vector3.ZERO
## Material put on every surface of the model (null = keep the imported materials); the viewmodel uses bot.tres.
@export var world_material: Material
