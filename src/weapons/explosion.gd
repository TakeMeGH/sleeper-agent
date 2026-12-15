class_name Explosion
extends Node3D
## The look and sound of a grenade blast (story 035): a flash of light that fades, a fireball, smoke that hangs, sparks
## and debris, a scorch mark that fades (capped), a boom picked by the listener's distance, and a camera shake by
## distance on the player's GunFeel. The nodes and their tuning live in explosion.tscn; the grenade calls play().
## Story 037: it runs on its zone's time: each frame it asks TimeZones for the scale at its centre and scales its own
## delta (flash, scorch fade, lifetime) and the particles' speed_scale by it; the boom is re-pitched per voice by
## TimeZones. It frees itself when everything is done.

## Every explosion still playing is in this group (LevelRotation frees them on a level change).
const GROUP: StringName = &"grenade_explosions"
## Every scorch decal still shown is in this group (the oldest is removed past scorch_cap).
const SCORCH_GROUP: StringName = &"grenade_scorches"

@export var flash: OmniLight3D
@export var fireball: CPUParticles3D
@export var smoke: CPUParticles3D
@export var sparks: CPUParticles3D
@export var debris: CPUParticles3D
@export var scorch: Decal
@export var boom: AudioStreamPlayer3D

@export_group("Flash")
## Light energy at the instant of the blast; it falls off over flash_seconds.
@export var flash_energy: float = 10.0
@export var flash_seconds: float = 0.4
@export_group("Scorch")
## Width in metres of the scorch mark (times the blast's radius scale).
@export var scorch_size: float = 2.6
## Depth in metres the scorch projects across the surface.
@export var scorch_depth: float = 0.6
@export var scorch_color: Color = Color(0.03, 0.025, 0.02, 0.85)
## Seconds the scorch stays at full strength, then seconds it fades.
@export var scorch_seconds: float = 10.0
@export var scorch_fade_seconds: float = 2.0
## Most scorch marks at once; the oldest goes first.
@export var scorch_cap: int = 8
@export_group("Sound")
## The boom heard within far_distance of the blast, and the duller one beyond it.
@export var close_clip: AudioStream
@export var far_clip: AudioStream
@export var far_distance: float = 22.0
@export var close_volume_db: float = 0.0
@export var far_volume_db: float = -3.0
@export_range(0.0, 0.5, 0.01) var pitch_variation: float = 0.06

var _age: float = 0.0
var _life: float = 0.0
var _scorch_alpha: float = 0.0
var _playing: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _time_scale: float = 1.0
var _time_zones: TimeZones


## Plays the blast at `center` on a surface with `normal`. `radius_scale` grows the fireball and the scorch (an
## Overdosed launcher); `tint` (alpha > 0) colours the flash, the fireball and the sparks.
func play(center: Vector3, normal: Vector3, radius_scale: float, tint: Color, data: GrenadeData) -> void:
	_rng.randomize()
	add_to_group(GROUP)
	var up: Vector3 = normal.normalized() if normal.length() > 0.001 else Vector3.UP
	global_transform = Transform3D(ImpactEffects._basis_from_y(up, 0.0), center)
	var tinted: bool = tint.a > 0.0
	if flash != null:
		flash.light_energy = flash_energy
		if tinted:
			flash.light_color = tint
	for particles: CPUParticles3D in [fireball, smoke, sparks, debris]:
		if particles == null:
			continue
		Grenade._use_alpha_texture(particles)
		if particles == fireball:
			particles.emission_sphere_radius *= radius_scale
			particles.scale_amount_min *= radius_scale
			particles.scale_amount_max *= radius_scale
		if tinted and (particles == fireball or particles == sparks):
			particles.color = tint
		particles.restart()
		_life = maxf(_life, particles.lifetime + 0.2)
	_place_scorch(up, radius_scale)
	_time_scale = -1.0
	_latch_time_scale()
	_play_boom(center)
	_shake(center, data)
	_life = maxf(_life, flash_seconds)
	_playing = true


func _process(engine_delta: float) -> void:
	if not _playing:
		return
	var delta: float = engine_delta * _latch_time_scale()
	_age += delta
	if flash != null:
		var k: float = clampf(1.0 - _age / maxf(flash_seconds, 0.001), 0.0, 1.0)
		flash.light_energy = flash_energy * k * k
		flash.visible = k > 0.0
	if scorch != null and is_instance_valid(scorch):
		var fade: float = clampf((_age - scorch_seconds) / maxf(scorch_fade_seconds, 0.001), 0.0, 1.0)
		scorch.modulate.a = _scorch_alpha * (1.0 - fade)
	if _age >= _life:
		queue_free()


## The time scale at the blast's centre (1.0 outside every zone). Story 037.
func get_time_scale() -> float:
	return _time_scale


## Asks TimeZones for the scale at the centre and hands it to the particles.
func _latch_time_scale() -> float:
	if _time_zones == null or not is_instance_valid(_time_zones):
		_time_zones = TimeZones.find_for(self)
	var value: float = 1.0 if _time_zones == null else _time_zones.time_scale_at(global_position)
	if not is_equal_approx(value, _time_scale):
		_time_scale = value
		for particles: CPUParticles3D in [fireball, smoke, sparks, debris]:
			if particles != null:
				particles.speed_scale = _time_scale
	return _time_scale


## Seconds since the blast (its own time).
func get_age() -> float:
	return _age


func _place_scorch(up: Vector3, radius_scale: float) -> void:
	if scorch == null:
		return
	if scorch_size <= 0.0 or scorch_cap <= 0:
		scorch.visible = false
		return
	scorch.texture_albedo = AlphaTextureCache.get_alpha(scorch.texture_albedo)
	scorch.top_level = true
	scorch.global_transform = Transform3D(ImpactEffects._basis_from_y(up, _rng.randf() * TAU), global_position)
	scorch.size = Vector3(scorch_size * radius_scale, scorch_depth, scorch_size * radius_scale)
	scorch.modulate = scorch_color
	_scorch_alpha = scorch_color.a
	scorch.add_to_group(SCORCH_GROUP)
	var all: Array[Node] = get_tree().get_nodes_in_group(SCORCH_GROUP)
	for i: int in maxi(all.size() - scorch_cap, 0):
		var old: Node = all[i]
		old.remove_from_group(SCORCH_GROUP)
		(old as Node3D).visible = false
	_life = maxf(_life, scorch_seconds + scorch_fade_seconds)


func _play_boom(center: Vector3) -> void:
	if boom == null:
		return
	var camera: Camera3D = get_viewport().get_camera_3d() if get_viewport() != null else null
	var distance: float = camera.global_position.distance_to(center) if camera != null else 0.0
	var far: bool = distance > far_distance and far_clip != null
	boom.stream = far_clip if far else close_clip
	if boom.stream == null:
		return
	boom.volume_db = far_volume_db if far else close_volume_db
	boom.pitch_scale = 1.0 + _rng.randf_range(-pitch_variation, pitch_variation)
	boom.play()
	_life = maxf(_life, boom.stream.get_length() / maxf(boom.pitch_scale, 0.01) + 0.1)


func _shake(center: Vector3, data: GrenadeData) -> void:
	if data == null or data.shake == null:
		return
	var player: Node3D = get_tree().get_first_node_in_group(&"player") as Node3D
	if player == null:
		return
	var distance: float = player.global_position.distance_to(center)
	var span: float = maxf(data.shake_max_distance - data.shake_full_distance, 0.01)
	var strength: float = clampf(1.0 - (distance - data.shake_full_distance) / span, 0.0, 1.0)
	var feel: GunFeel = player.find_child("GunFeel", true, false) as GunFeel
	if feel != null and strength > 0.0:
		feel.add_external_shake(data.shake, strength)
