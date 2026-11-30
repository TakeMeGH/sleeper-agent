class_name BuyCapture
extends Node
## Debug-only capture driver for story 026 (child of a capture scene that instances game.tscn). It stops the waves,
## stands the player in front of a station and drives the REAL interactor so a windowed capture shows the prompt,
## the hold ring and a refusal. Not used by the game.

## What to show: &"prompt", &"hold", &"refused", &"crate" or &"plaza".
@export var mode: StringName = &"prompt"

var _frame: int = 0
var _game: LevelRotation
var _interactor: Interactor
var _ready_at: int = -1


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
		_stand()
	var step: int = _frame - _ready_at
	var held: bool = false
	var amount: float = 0.0
	match mode:
		&"hold":
			held = step >= 6
			amount = 0.2 if step == 7 else 0.0
		&"refused":
			held = step >= 24 and step <= 26
			if step == 6:
				var wallet: PointsWallet = _game.run_state.get_wallet()
				wallet.try_spend(wallet.get_balance())
	_interactor.update(amount, held)


func _stand() -> void:
	var player: Node3D = _game.player
	var head: Node3D = player.get_node("Head")
	var level: Node = _game.get_level()
	var crate: AmmoCrate = level.find_children("*", "AmmoCrate", true, false)[0] as AmmoCrate
	var machine: VendingMachine = level.find_children("*", "VendingMachine", true, false)[0] as VendingMachine
	match mode:
		&"crate":
			_face(player, head, Vector3(5.2, 0.0, 7.5), crate.global_position + Vector3(0.0, 0.3, 0.0))
		&"plaza":
			_face(player, head, Vector3(0.5, 0.0, 13.0), Vector3(0.5, 1.0, 0.0))
		_:
			var spot: Vector3 = machine.to_global(Vector3(-0.22, 0.0, -1.3))
			_face(player, head, spot, machine.to_global(Vector3(-0.22, 1.1, -0.47)))


func _face(player: Node3D, head: Node3D, from: Vector3, target: Vector3) -> void:
	player.global_position = from
	var dir: Vector3 = target - (from + Vector3(0.0, 1.6, 0.0))
	player.rotation.y = atan2(-dir.x, -dir.z)
	head.rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
