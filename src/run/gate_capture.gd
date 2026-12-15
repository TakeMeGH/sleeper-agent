class_name GateCapture
extends Node
## Debug-only capture driver for story 066 (child of a capture scene that instances game_test_areas.tscn): stops the
## waves, freezes the heart and stands the player in room 1 facing the level's first gate. It can buy the gate, spawn an
## enemy in the room behind it once the area is open, and quits the game itself at the moment to capture (Movie Maker
## keeps the last frame). Not used by the game.

## Metres in front of the gate (its buyer side) the player stands, and the height on the gate it looks at.
@export var stand_distance: float = 1.8
@export var aim_height: float = 1.3
## Sideways metres (along the gate's width) the player stands off the gate's centre.
@export var stand_side: float = 0.0
## Buys the gate this many frames after the level is ready (0 = never).
@export var buy_after_frames: int = 0
## Quits this many frames after the buy, or after the level is ready when nothing is bought (0 = never).
@export var quit_after_frames: int = 120
## Enemy spawned at enemy_at once the gate's area is open (null = none); the game quits when it is this close to the gate.
@export var enemy: EnemyData
@export var enemy_at: Vector3 = Vector3.ZERO
@export var enemy_quit_distance: float = 1.5

var _frame: int = 0
var _ready_at: int = -1
var _buy_at: int = -1
var _game: LevelRotation
var _gate: BuyGate
var _enemy: EnemyBase


func _ready() -> void:
	_game = get_parent() as LevelRotation
	process_mode = Node.PROCESS_MODE_ALWAYS


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
	if not _game.is_level_ready():
		return
	if _ready_at < 0:
		_ready_at = _frame
		_game.heart.set_frozen(true)
		_gate = _game.get_level().get_doors()[0] as BuyGate
		_stand()
	var step: int = _frame - _ready_at
	if buy_after_frames > 0 and step == buy_after_frames:
		_game.run_state.get_wallet().reset(_gate.get_price())
		var interactor: Interactor = _game.get_node("Player/Head/Camera3D/Interactor") as Interactor
		_gate.buy(interactor.make_context())
		_buy_at = _frame
	if enemy != null and _enemy == null and _gate.area.is_open():
		_enemy = _game.spawner.spawn_enemy(enemy, enemy_at, 1)
	if _enemy != null and is_instance_valid(_enemy) and _enemy.global_position.distance_to(_gate.global_position) <= enemy_quit_distance:
		get_tree().quit()
	var since: int = _frame - (_buy_at if buy_after_frames > 0 else _ready_at)
	if quit_after_frames > 0 and (buy_after_frames == 0 or _buy_at >= 0) and since >= quit_after_frames:
		get_tree().quit()


func _stand() -> void:
	var player: Node3D = _game.player
	var from: Vector3 = _gate.global_position + _gate.global_basis.z * stand_distance + _gate.global_basis.x * stand_side
	player.global_position = from
	var dir: Vector3 = _gate.global_position + Vector3(0.0, aim_height, 0.0) - (from + Vector3(0.0, 1.6, 0.0))
	player.rotation.y = atan2(-dir.x, -dir.z)
	(player.get_node("Head") as Node3D).rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
