class_name StationBeaconData
extends Resource
## What makes a station easy to find in the desaturated levels: a lamp and an optional low positional hum.

@export_group("Lamp")
@export var lamp_color: Color = Color(1.0, 0.8, 0.4)
## 0 = no lamp.
@export var lamp_energy: float = 1.0
@export var lamp_range: float = 4.0
@export var lamp_attenuation: float = 1.2
@export_group("Hum")
## Looping clip; null = silent.
@export var hum_clip: AudioStream
@export_range(0.0, 1.0, 0.01) var hum_volume: float = 0.25
## Metres at which the hum is at its set volume, and the distance it is silent beyond.
@export var hum_unit_size: float = 3.0
@export var hum_max_distance: float = 18.0
@export var hum_bus: StringName = &"SFX"
