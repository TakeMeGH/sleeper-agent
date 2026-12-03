class_name MaxAmmoCapture
extends Node
## Debug-only capture driver for story 034 (child of a capture scene that instances game.tscn): stops the waves and
## shows one Max Ammo state. Not used by the game.

## &"ground" (a Max Ammo and a coffee on the plaza floor), &"collected" (two guns with spent spare, then collect),
## &"blink" (the last seconds) or &"puff" (just after it vanishes).
@export var mode: StringName = &"ground"
@export var drop_data: DropData
## Physics frames after the level is ready at which the pickups are spawned.
@export var spawn_after: int = 6
## Metres ahead of the player (and to the right) of the Max Ammo, and of the coffee beside it.
@export var max_ammo_distance: float = 8.0
@export var coffee_distance: float = 6.0
@export var coffee_side: float = 2.5
## In-memory lifetime override for blink and puff (seconds the case lies); 0 = the data's.
@export var lifetime_override: float = 0.0
## Rounds to leave in each given gun's spare in the collected capture.
@export var spent_spare: int = 5

var _frame: int = 0
var _ready_at: int = -1
var _game: LevelRotation
var _holder: WeaponHolder


func _ready() -> void:
	_game = get_parent() as LevelRotation
	_holder = _game.get_node("Player/Head/Camera3D/WeaponHolder") as WeaponHolder
	process_mode = Node.PROCESS_MODE_ALWAYS


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
	if not _game.is_level_ready():
		return
	if _ready_at < 0:
		_ready_at = _frame
		(_game.get_node("Player/Head/Camera3D/Interactor") as Interactor).set_physics_process(false)
	var age: int = _frame - _ready_at
	if age == spawn_after - 3 and mode == &"collected":
		for path: String in ["res://assets/data/weapons/smg.tres", "res://assets/data/weapons/shotgun.tres"]:
			_holder.give_gun(load(path) as GunData, false, Gun.Grade.PLAIN)
		for slot: int in range(1, _holder.guns.size()):
			if _holder.guns[slot] != null:
				_holder.guns[slot].spare = spent_spare
		_holder.switch_to(1)
	if age != spawn_after:
		return
	var data: DropData = drop_data.duplicate() as DropData
	if lifetime_override > 0.0:
		data.max_ammo_lifetime = lifetime_override
	var player: Node3D = _game.player as Node3D
	var forward: Vector3 = -_holder.camera.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right: Vector3 = forward.cross(Vector3.UP)
	var ground: Vector3 = player.global_position
	if mode == &"collected":
		DropPickup.spawn(_game, &"max_ammo", ground, data)
		return
	DropPickup.spawn(_game, &"max_ammo", ground + forward * max_ammo_distance, data)
	if mode == &"ground":
		DropPickup.spawn(_game, &"coffee", ground + forward * coffee_distance + right * coffee_side, data)
	print("CAPTURE spawned at frame %d, %.1f m ahead" % [_frame, max_ammo_distance])
