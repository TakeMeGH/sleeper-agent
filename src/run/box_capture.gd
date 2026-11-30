class_name BoxCapture
extends Node
## Debug-only capture driver for story 027 (child of a capture scene that instances game.tscn): buys the weapon
## box, skips the roll and shows the landed gun on offer. Not used by the game.

var _frame: int = 0
var _game: LevelRotation
var _done: bool = false
var _interactor: Interactor
## What to show: &"offer" (landed gun), &"rare" (shotgun landed), &"idle" (closed box) or &"rolling" (mid-roll).
@export var mode: StringName = &"offer"


func _ready() -> void:
	_game = get_parent() as LevelRotation


func _physics_process(_delta: float) -> void:
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
	if _done and _interactor != null:
		_interactor.update(0.0, false)
		return
	if _done or not _game.is_level_ready() or _frame < 20:
		return
	_done = true
	var level: Node = _game.get_level()
	var box: WeaponBox = level.find_children("*", "WeaponBox", true, false)[0] as WeaponBox
	var player: Node3D = _game.player
	var head: Node3D = player.get_node("Head")
	var from: Vector3 = box.to_global(Vector3(0.0, 0.0, -1.3 if mode == &"take" else -2.8))
	var target: Vector3 = box.global_position + Vector3(0.0, 0.3 if mode == &"take" else 1.0, 0.0)
	player.global_position = from
	var dir: Vector3 = target - (from + Vector3(0.0, 1.6, 0.0))
	player.rotation.y = atan2(-dir.x, -dir.z)
	head.rotation.x = atan2(dir.y, Vector2(dir.x, dir.z).length())
	if mode == &"idle":
		return
	if mode == &"rare":
		var none: Array[StringName] = []
		for seed_try: int in range(1, 200):
			var probe_rng: RandomNumberGenerator = RandomNumberGenerator.new()
			probe_rng.seed = seed_try
			if WeaponBoxPool.new(box.box_data.pool, probe_rng).draw(none).gun.gun_id == &"shotgun":
				var rng: RandomNumberGenerator = RandomNumberGenerator.new()
				rng.seed = seed_try
				box.set_rng(rng)
				break
	if mode == &"take":
		_interactor = _game.get_node("Player/Head/Camera3D/Interactor") as Interactor
		_interactor.set_physics_process(false)
		_interactor.set_process(false)
	var wallet: PointsWallet = _game.run_state.get_wallet()
	wallet.reset(2000)
	var ctx: BuyContext = BuyContext.new(wallet, (_game.player as PlayerController).weapon_holder, null)
	box.buy(ctx)
	box.set_process(false)
	if mode == &"rolling":
		box._process(1.4)
		return
	box._process(box.box_data.roll_seconds + 0.1)
	box._process(1.0)
