class_name StationFx
extends RefCounted
## Small static helpers for station feel: a positional one-shot at a station, on real time.


## Plays clip at host's position after delay_seconds of real time (not stalled by hitstop or slow motion),
## on the SFX bus with the station data's distance settings. Frees itself when done.
static func play_sound(host: Node3D, clip: AudioStream, volume: float, delay_seconds: float,
		pitch_variation: float, data: BuyStationData) -> void:
	if clip == null or not host.is_inside_tree():
		return
	if delay_seconds > 0.0:
		await host.get_tree().create_timer(delay_seconds, true, false, true).timeout
		if not is_instance_valid(host) or not host.is_inside_tree():
			return
	var voice: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	voice.stream = clip
	voice.bus = data.sound_bus
	voice.unit_size = data.sound_unit_size
	voice.max_distance = data.sound_max_distance
	voice.volume_db = linear_to_db(maxf(volume, 0.0001))
	voice.pitch_scale = 1.0 + randf_range(-pitch_variation, pitch_variation)
	host.add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
