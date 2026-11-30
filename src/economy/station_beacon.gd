class_name StationBeacon
extends Node3D
## A station's lamp and looping hum, built from a StationBeaconData. Put it where the light should sit.

var _light: OmniLight3D
var _hum: AudioStreamPlayer3D


## Builds the lamp and the hum from data (null data builds nothing). Call once, after entering the tree.
func setup(data: StationBeaconData) -> void:
	if data == null:
		return
	if data.lamp_energy > 0.0:
		_light = OmniLight3D.new()
		_light.light_color = data.lamp_color
		_light.light_energy = data.lamp_energy
		_light.omni_range = data.lamp_range
		_light.omni_attenuation = data.lamp_attenuation
		_light.shadow_enabled = false
		add_child(_light)
	if data.hum_clip != null:
		_hum = AudioStreamPlayer3D.new()
		_hum.stream = data.hum_clip
		_hum.bus = data.hum_bus
		_hum.volume_db = linear_to_db(maxf(data.hum_volume, 0.0001))
		_hum.unit_size = data.hum_unit_size
		_hum.max_distance = data.hum_max_distance
		add_child(_hum)
		_hum.play()


## The lamp, or null when the data has none.
func get_light() -> OmniLight3D:
	return _light


## The hum voice, or null when the data has none.
func get_hum() -> AudioStreamPlayer3D:
	return _hum
