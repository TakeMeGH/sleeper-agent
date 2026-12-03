class_name UpgradeCapture
extends Node
## Debug-only capture driver for story 033 (child of a capture scene that instances game.tscn): stands the player at
## the slot machine's luck buttons and drives the REAL interactor so a windowed capture shows the pips, the buy prompt,
## a buy in flight, a MAXED button, the hint and the marquee. Not used by the game.

## What to show: &"level0", &"prompt", &"after_buy", &"maxed", &"hint", &"marquee_max" or &"marquee_zero".
@export var mode: StringName = &"level0"
## Frames after the level is ready at which &"after_buy" buys.
@export var buy_step: int = 4

var _frame: int = 0
var _game: LevelRotation
var _interactor: Interactor
var _ready_at: int = -1
var _box: WeaponBox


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
		_box = _game.get_level().find_children("*", "WeaponBox", true, false)[0] as WeaponBox
		_stand()
		print("upgrade_capture ready at frame ", _ready_at)
	var step: int = _frame - _ready_at
	if mode == &"after_buy" and step == buy_step:
		var wallet: PointsWallet = _game.run_state.get_wallet()
		wallet.reset(2000)
		_box.tier_button.buy(BuyContext.new(wallet, (_game.player as PlayerController).weapon_holder, null))
	if mode != &"level0":
		_interactor.update(0.0, false)


func _stand() -> void:
	var player: Node3D = _game.player
	var head: Node3D = player.get_node("Head")
	var state: RunState = _game.run_state
	if mode == &"prompt" or mode == &"hint":
		state.get_wallet().reset(2000)
	if mode == &"maxed" or mode == &"marquee_max":
		for button: SlotUpgradeButton in [_box.tier_button, _box.line_button]:
			for i: int in button.get_upgrade().max_level:
				state.raise_slot_upgrade(button.get_upgrade().upgrade_id, button.get_upgrade().max_level)
	if mode == &"marquee_max" or mode == &"marquee_zero":
		_face(player, head, _box.to_global(Vector3(0.0, 0.0, -6.0)), _box.to_global(Vector3(0.0, 1.8, 0.0)))
	elif mode == &"after_buy":
		_face(player, head, _box.to_global(Vector3(0.0, 0.0, -2.8)), _box.to_global(Vector3(0.0, 1.1, 0.0)))
	elif mode == &"level0":
		_face(player, head, _box.to_global(Vector3(0.0, 0.0, -2.0)), _box.to_global(Vector3(0.0, 0.75, -0.38)))
	else:
		_face(player, head, _box.to_global(Vector3(-0.25, 0.0, -1.4)), _box.tier_button.global_position)


func _face(player: Node3D, head: Node3D, from: Vector3, target: Vector3) -> void:
	player.global_position = from
	var dir: Vector3 = target - (from + Vector3(0.0, 1.6, 0.0))
	player.rotation.y = atan2(-dir.x, -dir.z)
	head.rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
