extends Node
## Story 068 capture driver (child of a src/run/game_carpark_068_*.tscn capture scene). Stops the waves, freezes the
## heart, holds the player at `stand` looking at `look`, and optionally buys gate `gate_id` buy_after frames after the
## level is ready. Movie Maker's --quit-after ends the capture (the last frame is kept). Debug only.
@export var stand: Vector3 = Vector3.ZERO
@export var look: Vector3 = Vector3.ZERO
@export var gate_id: StringName = &""
@export var buy_after: int = 0
var _frame: int = 0
var _ready_at: int = -1
var _game: LevelRotation

func _ready() -> void:
	_game = get_parent() as LevelRotation
	process_mode = Node.PROCESS_MODE_ALWAYS

func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame <= 3:
		_game.spawner.stop()
	if not _game.is_level_ready():
		return
	if _ready_at < 0:
		_ready_at = _frame
		_game.heart.set_frozen(true)
		_game.spawner.stop()
		_game.debug_kill_enemies()
	if buy_after > 0 and _frame - _ready_at == buy_after:
		for door: BuyDoor in _game.get_level().get_doors():
			if door.door_id == gate_id:
				_game.run_state.get_wallet().reset(door.get_price())
				door.buy((_game.get_node("Player/Head/Camera3D/Interactor") as Interactor).make_context())
	var player: CharacterBody3D = _game.player
	player.global_position = stand + Vector3(0.0, 0.05, 0.0)
	player.velocity = Vector3.ZERO
	var dir: Vector3 = look - (stand + Vector3(0.0, 1.6, 0.0))
	player.rotation.y = atan2(-dir.x, -dir.z)
	(player.get_node("Head") as Node3D).rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
