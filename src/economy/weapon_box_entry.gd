class_name WeaponBoxEntry
extends Resource
## One gun the weapon box can land on (story 027): the gun, how often it comes up and how good it is.

## The gun given when taken.
@export var gun: GunData
## Relative chance. Strong guns get a lower weight. Renormalised over the guns left after exclusions.
@export_range(0.0, 100.0, 0.1) var weight: float = 1.0
## Rarity class; indexes WeaponBoxData.rarity_glow_colors and rarity_sting_volumes.
@export_range(0, 8, 1) var rarity: int = 0
## Model shown above the box while cycling and offering (null = name only).
@export var world_model: PackedScene
## Longest side of the model in metres; the model is centred on its mesh bounds and scaled to this.
@export var world_length: float = 0.65
@export var world_rotation_degrees: Vector3 = Vector3.ZERO
## Material put on every surface of the model (null = keep the imported materials); the viewmodel uses bot.tres.
@export var world_material: Material
