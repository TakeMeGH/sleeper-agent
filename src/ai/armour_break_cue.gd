class_name ArmourBreakCue
extends Node3D
## The cue when an enemy's armour breaks: the plates leave the body and burst outward, spin and fall for
## plate_fall_seconds, a short OmniLight3D flashes at the chest and a 3D break sound plays. Presentation only:
## the plates carry no collider, so they never block a shot. The cue node lives in the level (not on the enemy),
## so it keeps playing if the boss dies at once, and frees itself when everything has finished.

var _look: ArmourBreakData
var _plates: Array[Node3D] = []
var _velocity: Array[Vector3] = []
var _spin_axis: Array[Vector3] = []
var _age: float = 0.0
var _light: OmniLight3D
var _player: AudioStreamPlayer3D
var _gravity: Vector3 = Vector3.ZERO


## Builds a cue under parent. plates are the plate nodes (already freed from their old parent or still in the
## tree; they are reparented here keeping their global transform). body_origin is the enemy's feet position,
## chest the flash position. Returns the cue (already in the tree).
static func start(parent: Node, look: ArmourBreakData, plates: Array[Node3D], body_origin: Vector3,
		chest: Vector3) -> ArmourBreakCue:
	var cue: ArmourBreakCue = ArmourBreakCue.new()
	cue.name = &"ArmourBreakCue"
	parent.add_child(cue)
	cue.global_transform = Transform3D.IDENTITY
	cue._begin(look, plates, body_origin, chest)
	return cue


## Plates still falling.
func get_plate_count() -> int:
	var count: int = 0
	for plate: Node3D in _plates:
		if is_instance_valid(plate):
			count += 1
	return count


## The plate nodes (some may be freed once the fall is over).
func get_plates() -> Array[Node3D]:
	return _plates


## The flash light, or null once it has gone.
func get_flash() -> OmniLight3D:
	return _light if is_instance_valid(_light) else null


## The break sound player (null when the data has no sound).
func get_sound_player() -> AudioStreamPlayer3D:
	return _player


func _begin(look: ArmourBreakData, plates: Array[Node3D], body_origin: Vector3, chest: Vector3) -> void:
	_look = look
	var g: float = float(ProjectSettings.get_setting(&"physics/3d/default_gravity", 9.8))
	_gravity = Vector3.DOWN * g * look.gravity_scale
	for plate: Node3D in plates:
		if plate == null or not is_instance_valid(plate):
			continue
		plate.reparent(self, true)
		var outward: Vector3 = plate.global_position - body_origin
		outward.y = 0.0
		if outward.length_squared() < 0.000001:
			outward = Vector3.FORWARD
		outward = outward.normalized()
		_plates.append(plate)
		_velocity.append((outward + Vector3.UP).normalized() * look.plate_burst_speed)
		_spin_axis.append(Vector3.UP.cross(outward).normalized())
	_light = OmniLight3D.new()
	_light.light_color = look.flash_color
	_light.light_energy = look.flash_energy
	_light.omni_range = look.flash_range
	_light.shadow_enabled = false
	add_child(_light)
	_light.global_position = chest
	if look.break_sound != null:
		_player = AudioStreamPlayer3D.new()
		_player.stream = look.break_sound
		_player.volume_db = linear_to_db(maxf(look.break_sound_volume, 0.0001))
		_player.unit_size = look.break_sound_min_distance
		_player.max_distance = look.break_sound_max_distance
		_player.bus = look.break_sound_bus
		add_child(_player)
		_player.global_position = chest
		_player.play()


func _process(delta: float) -> void:
	if _look == null:
		return
	_age += delta
	var over: bool = _age >= _look.plate_fall_seconds
	for i: int in _plates.size():
		var plate: Node3D = _plates[i]
		if not is_instance_valid(plate):
			continue
		if over:
			plate.queue_free()
			continue
		_velocity[i] += _gravity * delta
		plate.global_position += _velocity[i] * delta
		plate.global_basis = Basis(_spin_axis[i], deg_to_rad(_look.plate_spin_degrees_per_second) * delta) * plate.global_basis
	if is_instance_valid(_light) and _age >= _look.flash_seconds:
		_light.queue_free()
	if over and not is_instance_valid(_light) and (_player == null or not _player.playing):
		queue_free()
