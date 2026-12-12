class_name GrenadeCapture
extends Node
## Debug-only capture driver for story 035 (child of a capture scene that instances game.tscn): stops the waves, gives
## the player the grenade launcher through the real holder, fires it once and pauses the tree at the moment the mode
## asks for, so the last Movie Maker frame shows it. Not used by the game.

## &"recoil" (pause a few frames after the shot), &"arc" (pause while the grenade flies) or &"blast" (three enemies
## stand together; pause a few frames after the blast).
@export var mode: StringName = &"blast"
## Physics frames after the level is ready: when the gun is given, and when it fires.
@export var give_after: int = 4
@export var fire_after: int = 60
## Frames after the shot (recoil, arc) or after the blast (blast) at which the tree pauses.
@export var pause_frames: int = 4
## Degrees the view is pitched up before the shot (arc shows the drop better aimed a little up).
@export var aim_pitch_degrees: float = 0.0
## Give the launcher Overdosed (the tinted trail and blast, the bigger radius).
@export var overdosed: bool = false
## Metres ahead of the player where the enemies stand (blast), and their side offsets.
@export var enemy_distance: float = 9.0
@export var enemy_offsets: PackedFloat32Array = PackedFloat32Array([-1.1, 0.0, 1.2])

var _frame: int = 0
var _ready_at: int = -1
var _game: LevelRotation
var _holder: WeaponHolder
var _fired_at: int = -1
var _blast_at: int = -1
var _target: Vector3 = Vector3.ZERO


func _ready() -> void:
	_game = get_parent() as LevelRotation
	_holder = _game.get_node("Player/Head/Camera3D/WeaponHolder") as WeaponHolder
	_holder.blast_landed.connect(_on_blast_landed)
	process_mode = Node.PROCESS_MODE_ALWAYS


func _physics_process(_delta: float) -> void:
	if get_tree().paused:
		return
	_frame += 1
	if _frame == 2:
		_game.spawner.stop()
	if not _game.is_level_ready():
		return
	if _ready_at < 0:
		_ready_at = _frame
		(_game.get_node("Player/Head/Camera3D/Interactor") as Interactor).set_physics_process(false)
	var age: int = _frame - _ready_at
	if age == give_after:
		_holder.give_gun(load("res://assets/data/weapons/grenade_launcher.tres") as GunData, false,
				Gun.Grade.JACKPOT if overdosed else Gun.Grade.PLAIN)
		_holder.switch_to(1)
		if mode == &"blast":
			_place_enemies()
	if age == fire_after - 1:
		_aim()
	if age == fire_after:
		var exclude: Array[RID] = [(_game.player as CollisionObject3D).get_rid()]
		var fired: bool = _holder.get_current_gun().try_fire(_holder.camera, exclude)
		_fired_at = _frame
		print("CAPTURE fired=%s at frame %d" % [fired, _frame])
	if mode != &"blast" and _fired_at >= 0 and _frame - _fired_at == pause_frames:
		_pause()
	if mode == &"blast" and _blast_at >= 0 and _frame - _blast_at == pause_frames:
		_pause()


func _place_enemies() -> void:
	var queue: Array[EnemyData] = _game.spawner.build_wave_queue(1)
	var player: Node3D = _game.player as Node3D
	var forward: Vector3 = -_holder.camera.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var right: Vector3 = forward.cross(Vector3.UP)
	var ground: Vector3 = player.global_position
	for offset: float in enemy_offsets:
		var spot: Vector3 = ground + forward * (enemy_distance + absf(offset) * 0.4) + right * offset
		var enemy: EnemyBase = _game.spawner.spawn_enemy(queue[0], spot, 1)
		enemy.debug_freeze_ai = true
		enemy.look_at(ground + Vector3(0.0, enemy.global_position.y - ground.y, 0.0), Vector3.UP)
	_target = ground + forward * enemy_distance + Vector3(0.0, 0.5, 0.0)


## Turns the player toward the enemies' middle (blast) or pitches the view up by aim_pitch_degrees.
func _aim() -> void:
	var player: Node3D = _game.player as Node3D
	var head: Node3D = player.get_node("Head") as Node3D
	if mode == &"blast":
		var to: Vector3 = _target - head.global_position
		player.rotation.y = atan2(-to.x, -to.z)
		head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	else:
		head.rotation.x = deg_to_rad(aim_pitch_degrees)


func _on_blast_landed(_data: GunData, position: Vector3) -> void:
	_blast_at = _frame
	print("CAPTURE blast at frame %d at %s" % [_frame, position])


func _pause() -> void:
	get_tree().paused = true
	print("CAPTURE paused at frame %d" % _frame)
	for node: Node in get_tree().get_nodes_in_group(Explosion.GROUP):
		var e: Explosion = node as Explosion
		print("CAPTURE explosion at %s age %.3f flash %.2f visible %s fireball emitting %s particles %s" % [e.global_position,
				e.get_age(), e.flash.light_energy, e.flash.is_visible_in_tree(), e.fireball.emitting, e.fireball.global_position])
