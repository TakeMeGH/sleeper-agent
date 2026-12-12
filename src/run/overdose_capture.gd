class_name OverdoseCapture
extends Node
## Debug-only capture driver for story 032 (child of a capture scene that instances game.tscn): stops the waves, gives the
## player an Overdosed SMG through the real holder and shows one state. Not used by the game.

## &"hand" (the glow and the HUD slot), &"pierce" (two enemies in a row, one shot through both), &"pierce_side" (the same
## shot seen from a camera to the side, tracer kept up), &"muzzle" (one shot with no enemies) or &"banner".
@export var mode: StringName = &"hand"
## Gun given Overdosed (story 035 captures the launcher). Empty = the SMG.
@export var gun: GunData
## Physics frames after the level is ready: when the gun is given, and when the shot is fired (pierce).
@export var give_after: int = 4
@export var fire_after: int = 70
## Metres from the player to the first and the second enemy.
@export var first_distance: float = 4.0
@export var second_distance: float = 6.5
## Metres each enemy stands to the side of the line of fire (the first to the left, the second to the right), so both show.
@export var side_offset: float = 0.2

## Side camera: metres from the line of fire, and the chest height it looks at.
@export var side_camera_distance: float = 4.0
@export var chest_height: float = 1.2

var _frame: int = 0
var _side_pose: Transform3D
var _side_set: bool = false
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
	if _side_set:
		_holder.camera.global_transform = _side_pose
	if age == give_after:
		var given: GunData = gun if gun != null else load("res://assets/data/weapons/smg.tres") as GunData
		_holder.give_gun(given, mode == &"banner", Gun.Grade.JACKPOT)
		_holder.switch_to(1)
		print("CAPTURE give at frame %d" % _frame)
	if (mode == &"pierce" or mode == &"pierce_side") and age == give_after + 2:
		_place_enemies()
	if mode == &"pierce_side" and age == fire_after - 1:
		# Capture only, in memory: the tracer stays up long enough to be photographed from the side.
		_holder.slots_data.overdose_feel.tracer_seconds = 5.0
	if mode == &"pierce_side" and age == fire_after + 3:
		_side_camera()
		_side_set = true
	if (mode == &"pierce" or mode == &"pierce_side" or mode == &"muzzle") and age == fire_after:
		var exclude: Array[RID] = [(_game.player as CollisionObject3D).get_rid()]
		var fired: bool = _holder.get_current_gun().try_fire(_holder.camera, exclude)
		print("CAPTURE fired=%s at frame %d" % [fired, _frame])


func _place_enemies() -> void:
	var queue: Array[EnemyData] = _game.spawner.build_wave_queue(1)
	var camera: Camera3D = _holder.camera
	var forward: Vector3 = -camera.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var ground: Vector3 = (_game.player as Node3D).global_position
	var right: Vector3 = forward.cross(Vector3.UP)
	var side: float = -side_offset
	for distance: float in [first_distance, second_distance]:
		var enemy: EnemyBase = _game.spawner.spawn_enemy(queue[0], ground + forward * distance + right * side, 1)
		side = -side
		enemy.look_at(ground + Vector3(0.0, enemy.global_position.y - ground.y, 0.0), Vector3.UP, true)
		enemy.set_physics_process(false)


## Works out the side view: to the right of the line of fire, between the two enemies, looking across it. The driver
## then holds the player's own camera there every physics frame (a second current Camera3D did not take over the view).
func _side_camera() -> void:
	var forward: Vector3 = -_holder.camera.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right: Vector3 = forward.cross(Vector3.UP)
	var ground: Vector3 = (_game.player as Node3D).global_position
	var middle: Vector3 = ground + forward * (first_distance + second_distance) * 0.5 + Vector3(0.0, chest_height, 0.0)
	_side_pose = Transform3D(Basis.IDENTITY, middle + right * side_camera_distance).looking_at(middle, Vector3.UP)
	print("CAPTURE side pose at %s" % _side_pose.origin)
