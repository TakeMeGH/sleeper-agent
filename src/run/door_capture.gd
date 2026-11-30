class_name DoorCapture
extends Node
## Debug-only capture driver for story 029 (child of a capture scene that instances game.tscn): stops the waves,
## stands the player in front of the level's door and either leaves it closed (prompt in reach) or buys it and
## shows the open, lit area. Not used by the game.

## &"closed", &"open", &"hint" or &"overview" (a high vantage over the room and the hall).
@export var mode: StringName = &"closed"
## Metres in front of the gate the player stands (closed) and the extra distance for the open view.
@export var stand_distance: float = 2.0
@export var open_distance: float = 4.5
## Overview vantage: metres back from the room along the gate axis and eye height.
@export var overview_back: float = 9.0
@export var overview_height: float = 7.0

var _frame: int = 0
var _game: LevelRotation
var _interactor: Interactor
var _ready_at: int = -1
var _door: BuyDoor


func _ready() -> void:
	_game = get_parent() as LevelRotation
	_interactor = _game.get_node("Player/Head/Camera3D/Interactor") as Interactor
	process_mode = Node.PROCESS_MODE_ALWAYS


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
	if not _game.is_level_ready():
		return
	if _ready_at < 0:
		_ready_at = _frame
		_interactor.set_physics_process(false)
		_interactor.set_process(false)
		_door = _game.get_level().get_doors()[0]
		if mode == &"overview":
			_overview()
		else:
			_stand(stand_distance, 1.3)
	var step: int = _frame - _ready_at
	if mode == &"open" and step == 4:
		var wallet: PointsWallet = _game.run_state.get_wallet()
		wallet.reset(2000)
		_door.buy(_interactor.make_context())
		_stand(open_distance, 1.1)
	_interactor.update(0.0, false)


func _stand(distance: float, aim_height: float) -> void:
	var player: Node3D = _game.player
	var head: Node3D = player.get_node("Head")
	var from: Vector3 = _door.global_position + _door.global_basis.z * distance
	player.global_position = from
	var target: Vector3 = _door.global_position + Vector3(0.0, aim_height, 0.0) - _door.global_basis.z * (0.0 if mode != &"open" else 1.0)
	var dir: Vector3 = target - (from + Vector3(0.0, 1.6, 0.0))
	player.rotation.y = atan2(-dir.x, -dir.z)
	head.rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())


func _overview() -> void:
	var player: Node3D = _game.player
	var head: Node3D = player.get_node("Head")
	var area: Node3D = _door.get_parent() as Node3D
	var from: Vector3 = area.global_position + _door.global_basis.z * overview_back + Vector3(0.0, overview_height - 1.6, 0.0)
	player.global_position = from
	var target: Vector3 = area.global_position + Vector3(0.0, 1.0, 0.0)
	var dir: Vector3 = target - (from + Vector3(0.0, 1.6, 0.0))
	player.rotation.y = atan2(-dir.x, -dir.z)
	head.rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
