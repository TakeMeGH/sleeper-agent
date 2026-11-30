class_name StationSoundData
extends Resource
## One sound of a buy station's purchase: the clip, its volume and when it starts after the buy.

@export var clip: AudioStream
@export_range(0.0, 1.0, 0.01) var volume: float = 0.8
## Real seconds between the buy and this sound.
@export var delay_seconds: float = 0.0
@export_range(0.0, 0.3, 0.01) var pitch_variation: float = 0.04
